//! Retried posts share their request identity across clients and after restart.
use anyhow::Result;
use serde_json::json;
use shadowcode_core::{
    paths::{AppPaths, Canonical},
    service::{Request, Service},
};
use std::{path::PathBuf, sync::Arc};
use tokio::{sync::Barrier, task::JoinSet};

const CLIENTS: usize = 8;
const POSTS: usize = 64;

async fn send_retries(
    service: Service,
    project: PathBuf,
    recipients: Vec<String>,
    start: Arc<Barrier>,
) -> Result<Vec<i64>> {
    start.wait().await;
    let mut ids = Vec::with_capacity(POSTS);
    for n in 0..POSTS {
        let result = service.dispatch(Request {
            method: "POST".into(), path: "/api/sessions/bot-room".into(),
            body: json!({"workspace":project,"request_id":uuid::Uuid::from_u128(n as u128+1).to_string(),
                "recipient_ids":recipients,"message":format!("Daily update {n}")}),
        }).await?;
        ids.push(
            result["message"]["id"]
                .as_i64()
                .expect("a persisted receipt"),
        );
    }
    Ok(ids)
}

#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn overlapping_room_retries_write_each_post_and_recipient_exactly_once() -> Result<()> {
    let root = tempfile::tempdir()?;
    let project = root.path().canonical()?;
    let paths = AppPaths::isolated(&root.path().join("profile"))?;
    let service = Service::open(paths.clone(), Some(project.clone()))?;
    let mut recipients = Vec::with_capacity(CLIENTS);
    for index in 0..CLIENTS {
        let profile = serde_json::from_value(
            json!({"name":format!("Editor {index}"),"shape":"cloud","color":"Blue"}),
        )?;
        recipients.push(
            service
                .engine
                .store()
                .save_bot(None, &project, &profile, "")?,
        );
    }
    let start = Arc::new(Barrier::new(CLIENTS));
    let mut clients = JoinSet::new();
    for _ in 0..CLIENTS {
        clients.spawn(send_retries(
            service.clone(),
            project.clone(),
            recipients.clone(),
            start.clone(),
        ));
    }
    let expected = clients.join_next().await.expect("first response")??;
    while let Some(result) = clients.join_next().await {
        assert_eq!(result??, expected);
    }
    assert!(expected.windows(2).all(|ids| ids[0] < ids[1]));
    service.engine.shutdown().await?;
    drop(service);
    let reopened = Service::open(paths.clone(), Some(project.clone()))?;
    assert_eq!(
        send_retries(
            reopened.clone(),
            project.clone(),
            recipients.clone(),
            Arc::new(Barrier::new(1))
        )
        .await?,
        expected
    );
    let db = rusqlite::Connection::open(paths.database())?;
    let posts: usize = db.query_row(
        "SELECT count(*) FROM events WHERE type='bot.room.post'",
        [],
        |r| r.get(0),
    )?;
    assert_eq!(posts, POSTS);
    for id in recipients {
        let (total, distinct): (usize,usize) = db.query_row("SELECT count(*),count(DISTINCT json_extract(payload,'$.post_id')) FROM events WHERE type='bot.room.receipt' AND session_id=?", [&id], |r| Ok((r.get(0)?,r.get(1)?)))?;
        assert_eq!((total, distinct), (POSTS, POSTS));
        assert!(reopened.engine.store().current_job(&id, false)?.is_none());
    }
    let integrity: String = db.query_row("PRAGMA integrity_check", [], |r| r.get(0))?;
    assert_eq!(integrity, "ok");
    reopened.engine.shutdown().await?;
    Ok(())
}
