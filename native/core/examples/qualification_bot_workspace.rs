//! Exercise a disposable native project for a requested duration, without inference or networking.
//! Usage: cargo run -p shadowcode-core --locked --example qualification_bot_workspace -- 3600
use anyhow::{ensure, Context, Result};
use serde_json::{json, Value};
use shadowcode_core::{
    config::Config,
    paths::{AppPaths, Canonical},
    service::{Request, Service},
};
use std::{
    fs,
    io::{self, Write},
    path::Path,
    time::{Duration, Instant},
};

async fn call(
    service: &Service,
    method: &str,
    path: &str,
    body: Value,
    calls: &mut Vec<f64>,
) -> Result<Value> {
    let start = Instant::now();
    let result = service
        .dispatch(Request {
            method: method.into(),
            path: path.into(),
            body,
        })
        .await
        .with_context(|| format!("{method} {path}"))?;
    calls.push(start.elapsed().as_secs_f64() * 1000.0);
    Ok(result)
}

fn emit(value: Value) -> Result<()> {
    writeln!(io::stdout().lock(), "{value}")?;
    io::stdout().flush()?;
    Ok(())
}

fn room_url(project: &Path) -> String {
    let mut url =
        reqwest::Url::parse("http://localhost/api/sessions/bot-room").expect("constant URL");
    url.query_pairs_mut()
        .append_pair("workspace", &project.to_string_lossy())
        .append_pair("limit", "1");
    format!("{}?{}", url.path(), url.query().expect("query appended"))
}

#[tokio::main(flavor = "multi_thread", worker_threads = 2)]
async fn main() -> Result<()> {
    let seconds = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "3600".into())
        .parse::<u64>()?;
    ensure!((1..=3600).contains(&seconds), "Choose 1 to 3600 seconds");
    let root = tempfile::tempdir()?;
    let project = root.path().join("team");
    fs::create_dir(&project)?;
    let project = project.canonical()?;
    fs::write(project.join("brief.md"), "Synthetic release brief")?;
    fs::write(project.join("draft.md"), "Draft")?;
    let paths = AppPaths::isolated(&root.path().join("profile"))?;
    Config::patch(
        &paths,
        json!({"network":{"mode":"offline"},"cli_agents":{"enabled":false},"trusted_workspaces":[project]}),
    )?;
    let mut service = Service::open(paths.clone(), Some(project.clone()))?;
    let mut times = Vec::new();
    let mut bots = Vec::new();
    for name in ["Producer", "Editor", "Researcher"] {
        let response = call(&service,"POST","/api/sessions/bots",json!({"workspace":project,"profile":{
            "name":name,"shape":"cloud","color":"Blue","knowledge_files":["brief.md"],
            "procedures":[{"name":"Review draft","steps":"Read the current draft and identify one unclear sentence."}]
        }}),&mut times).await?;
        bots.push(
            response["id"]
                .as_str()
                .context("Bot ID missing")?
                .to_string(),
        );
    }
    let history = room_url(&project);
    let run = Duration::from_secs(seconds);
    let cadence = Duration::from_secs(3);
    let started = Instant::now();
    let mut cycles = 0u64;
    let mut reopens = 0;
    let mut conflicts = 0;
    let mut archived = 0u64;
    let mut last_receipt = Value::Null;
    let mut elapsed_calls = Vec::new();
    let mut post_ms = Vec::new();
    loop {
        let cycle_start = Instant::now();
        let current = &bots[cycles as usize % bots.len()];
        let roster = call(
            &service,
            "GET",
            "/api/sessions/bots",
            Value::Null,
            &mut times,
        )
        .await?;
        ensure!(roster["bots"].as_array().is_some_and(|b| b.len() == 3));
        call(
            &service,
            "POST",
            &format!("/api/sessions/{current}/activate"),
            json!({}),
            &mut times,
        )
        .await?;
        let old = call(
            &service,
            "GET",
            "/api/workspace/file?path=draft.md&full=true",
            Value::Null,
            &mut times,
        )
        .await?;
        let text = format!(
            "Revision {cycles}\n{}",
            "A bounded draft.\n".repeat(10 + (cycles % 30) as usize)
        );
        let write = call(
            &service,
            "PUT",
            "/api/workspace/file?path=draft.md",
            json!({"expected_hash":old["hash"],"content":text}),
            &mut times,
        )
        .await?;
        ensure!(
            write["bytes"] == text.len() && fs::read_to_string(project.join("draft.md"))? == text
        );
        if cycles.is_multiple_of(12) {
            let stale = service
                .dispatch(Request {
                    method: "PUT".into(),
                    path: "/api/workspace/file?path=draft.md".into(),
                    body: json!({"expected_hash":old["hash"],"content":"outdated"}),
                })
                .await;
            ensure!(stale.is_err() && fs::read_to_string(project.join("draft.md"))? == text);
            conflicts += 1;
        }
        for slot in 0..12 {
            service.engine.store().add_event(
                "qualification.marker",
                &json!({"cycle":cycles,"slot":slot}),
                Some(current),
                None,
            )?;
        }
        let events = call(
            &service,
            "GET",
            &format!("/api/sessions/{current}/events?view=window"),
            Value::Null,
            &mut times,
        )
        .await?;
        ensure!(events["events"]
            .as_array()
            .is_some_and(|v| !v.is_empty() && v.len() <= 128));
        if cycles.is_multiple_of(4) {
            let packet = json!({"workspace":project,"request_id":uuid::Uuid::from_u128(u128::from(cycles)+1).to_string(),"recipient_ids":bots,"message":format!("Room update {cycles}")});
            let t = Instant::now();
            last_receipt = call(
                &service,
                "POST",
                "/api/sessions/bot-room",
                packet.clone(),
                &mut times,
            )
            .await?;
            post_ms.push(t.elapsed().as_secs_f64() * 1000.0);
            ensure!(
                last_receipt
                    == call(
                        &service,
                        "POST",
                        "/api/sessions/bot-room",
                        packet,
                        &mut times
                    )
                    .await?
            );
            archived += 1;
        }
        let room = call(&service, "GET", &history, Value::Null, &mut times).await?;
        ensure!(room["messages"][0] == last_receipt["message"]);
        ensure!(service
            .engine
            .store()
            .bot_guidance(current)?
            .context("bot guidance")?
            .contains("Review draft"));
        cycles += 1;
        elapsed_calls.append(&mut times);
        if started.elapsed().as_secs() / 1200 > reopens {
            service.engine.shutdown().await?;
            drop(service);
            service = Service::open(paths.clone(), Some(project.clone()))?;
            reopens += 1;
        }
        emit(
            json!({"cycle":cycles,"elapsed_s":started.elapsed().as_secs_f64(),"calls":elapsed_calls.len(),"posts":archived,"reopens":reopens,"cycle_ms":cycle_start.elapsed().as_secs_f64()*1000.0}),
        )?;
        if started.elapsed() >= run {
            break;
        }
        tokio::time::sleep(
            cadence
                .saturating_sub(cycle_start.elapsed())
                .min(run.saturating_sub(started.elapsed())),
        )
        .await;
    }
    service.engine.shutdown().await?;
    drop(service);
    let check = Service::open(paths.clone(), Some(project))?;
    ensure!(
        call(&check, "GET", &history, Value::Null, &mut elapsed_calls).await?["messages"][0]
            == last_receipt["message"]
    );
    for bot in &bots {
        ensure!(check.engine.store().current_job(bot, false)?.is_none());
    }
    let db = rusqlite::Connection::open(paths.database())?;
    let count = |kind: &str| {
        db.query_row("SELECT COUNT(*) FROM events WHERE type=?", [kind], |row| {
            row.get::<_, u64>(0)
        })
    };
    ensure!(
        count("qualification.marker")? == cycles * 12
            && count("bot.room.post")? == archived
            && count("bot.room.receipt")? == archived * 3
    );
    ensure!(db.query_row("PRAGMA integrity_check", [], |r| r.get::<_, String>(0))? == "ok");
    check.engine.shutdown().await?;
    elapsed_calls.sort_by(f64::total_cmp);
    post_ms.sort_by(f64::total_cmp);
    let percentile = |times: &[f64], p: usize| times[(times.len() * p).div_ceil(100) - 1];
    emit(
        json!({"complete":true,"elapsed_s":started.elapsed().as_secs_f64(),"cycles":cycles,"calls":elapsed_calls.len(),"markers":cycles*12,"posts":archived,"receipts":archived*3,"conflicts":conflicts,"reopens":reopens+1,"p50_ms":percentile(&elapsed_calls,50),"p95_ms":percentile(&elapsed_calls,95),"p99_ms":percentile(&elapsed_calls,99),"post_p95_ms":percentile(&post_ms,95),"integrity":"ok"}),
    )
}
