//! Compare per-turn peer inbox reads before and after indexing a long local history.
//! Run with `cargo run -p shadowcode-core --locked --example qualification_bot_inbox`.
use anyhow::{ensure, Result};
use rusqlite::Connection;
use serde_json::{json, Value};
use shadowcode_core::store::{BotProfile, Store};
use std::time::Instant;

fn measure(store: &Store, db: &Connection, recipient: &str) -> Result<Value> {
    let plan: String = db.query_row(
        "EXPLAIN QUERY PLAN SELECT payload FROM events WHERE session_id=? AND type='bot.message' ORDER BY id DESC LIMIT 4",
        [recipient], |row| row.get(3),
    )?;
    let mut timings = Vec::with_capacity(80);
    for repetition in 0..86 {
        let start = Instant::now();
        let guidance = store.bot_guidance(recipient)?.expect("fixture bot");
        let elapsed = start.elapsed().as_secs_f64() * 1000.;
        for event in [140_000, 160_000, 180_000, 200_000] {
            ensure!(guidance.contains(&format!("mark-{event}-end")));
        }
        ensure!(!guidance.contains("mark-120000-end"));
        if repetition >= 6 {
            timings.push(elapsed);
        }
    }
    timings.sort_by(f64::total_cmp);
    Ok(json!({"plan":plan, "p50_ms":(timings[39]+timings[40])/2., "p95_ms":timings[75]}))
}

fn main() -> Result<()> {
    let root = tempfile::tempdir()?;
    let path = root.path().join("fixture.sqlite");
    let store = Store::open(&path)?;
    let profile: BotProfile = serde_json::from_value(json!({
        "name":"Research", "shape":"cloud", "color":"Blue"
    }))?;
    let recipient = store.save_bot(None, root.path(), &profile, "")?;
    let db = Connection::open(&path)?;
    db.execute_batch("DROP INDEX events_bot_inbox")?;
    db.execute(
        "WITH RECURSIVE rows(i) AS (VALUES(1) UNION ALL SELECT i+1 FROM rows WHERE i<200000)
         INSERT INTO events(ts,type,session_id,payload)
         SELECT i, CASE WHEN i%20000=0 THEN 'bot.message' ELSE 'task.progress' END, ?1,
           CASE WHEN i%20000=0 THEN json_object('message',printf('mark-%d-end',i)) ELSE '{}' END FROM rows",
        [&recipient],
    )?;
    let before = measure(&store, &db, &recipient)?;
    drop(db);
    drop(store);
    let store = Store::open(&path)?;
    let db = Connection::open(&path)?;
    let after = measure(&store, &db, &recipient)?;
    println!(
        "{}",
        json!({
            "sqlite":rusqlite::version(), "events":200_000, "warmup_reads":6,
            "measured_reads":80, "before":before, "after":after
        })
    );
    Ok(())
}
