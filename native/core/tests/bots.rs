use serde_json::{json, Value};
use shadowcode_core::{
    config::Config,
    paths::{AppPaths, Canonical},
    service::{Request, Service},
};

async fn call(s: &Service, method: &str, path: &str, body: Value) -> anyhow::Result<Value> {
    s.dispatch(Request {
        method: method.into(),
        path: path.into(),
        body,
    })
    .await
}

#[tokio::test]
async fn bot_photo_round_trips_only_in_profiles_and_can_be_removed() -> anyhow::Result<()> {
    use base64::{engine::general_purpose::STANDARD, Engine as _};

    let root = tempfile::tempdir()?;
    let project = root.path().canonical()?;
    let paths = AppPaths::isolated(&root.path().join("profile"))?;
    let svc = Service::open(paths.clone(), Some(project.clone()))?;
    // A 1 × 1 JPEG with a quantization table, frame, Huffman tables and scan.
    let encoded = "/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/wAALCAABAAEBAREA/8QAFAABAAAAAAAAAAAAAAAAAAAABv/EABQQAQAAAAAAAAAAAAAAAAAAAAD/2gAIAQEAAD8AFP/Z";
    let image = format!("data:image/jpeg;base64,{encoded}");
    let profile = json!({"name":"Portrait","shape":"hex","color":"Blue","avatar_image":image});
    let created = call(
        &svc,
        "POST",
        "/api/sessions/bots",
        json!({"workspace":project,"profile":profile}),
    )
    .await?;
    assert_eq!(created["bots"][0]["profile"]["avatar_image"], image);
    let sid = created["id"].as_str().unwrap();
    drop(svc);
    let svc = Service::open(paths, Some(project.clone()))?;
    let list = call(&svc, "GET", "/api/sessions/bots", Value::Null).await?;
    assert_eq!(list["bots"][0]["profile"]["avatar_image"], image);
    let before = chrono::Local::now().date_naive();
    let guidance = svc.engine.store().bot_guidance(sid)?.unwrap();
    let after = chrono::Local::now().date_naive();
    assert!([before, after]
        .iter()
        .any(|date| guidance.starts_with(&format!(
            "The current local date on this computer is {date}."
        ))));
    assert!(guidance.contains("Portrait"));
    assert!(!guidance.contains(encoded));
    assert!(!call(&svc, "GET", "/api/sessions", Value::Null)
        .await?
        .to_string()
        .contains(encoded));

    let route = format!("/api/sessions/{sid}/bot-profile");
    let mut large_dimensions = STANDARD.decode(encoded)?;
    let frame = large_dimensions
        .windows(2)
        .position(|m| m == [0xff, 0xc0])
        .unwrap();
    large_dimensions[frame + 5..frame + 7].copy_from_slice(&1024u16.to_be_bytes());
    for invalid in [
        "https://example.com/photo.jpg".to_owned(),
        format!("data:image/svg+xml;base64,{encoded}"),
        format!("data:image/jpeg;base64,{}", STANDARD.encode(b"<svg/>")),
        format!(
            "data:image/jpeg;base64,{}",
            STANDARD.encode(large_dimensions)
        ),
        format!("{image}="),
        format!("data:image/jpeg;base64,{}", "A".repeat(65_536)),
    ] {
        let mut changed = profile.clone();
        changed["avatar_image"] = json!(invalid);
        assert!(call(&svc, "POST", &route, json!({"profile":changed}))
            .await
            .is_err());
    }
    assert_eq!(
        call(&svc, "GET", "/api/sessions/bots", Value::Null).await?["bots"][0]["profile"]
            ["avatar_image"],
        image
    );
    let mut original_shape = profile;
    original_shape
        .as_object_mut()
        .unwrap()
        .remove("avatar_image");
    let changed = call(&svc, "POST", &route, json!({"profile":original_shape})).await?;
    assert!(changed["bots"][0]["profile"].get("avatar_image").is_none());
    Ok(())
}

#[tokio::test]
async fn roster_model_mail_routine_and_history_survive_reopening() {
    let root = tempfile::tempdir().unwrap();
    let folder = root.path().join("project");
    std::fs::create_dir(&folder).unwrap();
    let project = folder.canonical().unwrap();
    let paths = AppPaths::isolated(&root.path().join("profile")).unwrap();
    Config::patch(&paths, json!({"trusted_workspaces":[project]})).unwrap();
    let svc = Service::open(paths.clone(), Some(project.clone())).unwrap();
    let profile = json!({"name":"Producer","color":"Violet","shape":"hex","instructions":"Check the local deliverables"});
    let created = call(
        &svc,
        "POST",
        "/api/sessions/bots",
        json!({"workspace":project,"profile":profile}),
    )
    .await
    .unwrap();
    assert_eq!(created["bots"][0]["profile"]["primary"], true);
    let sid = created["id"].as_str().unwrap();
    let editor=call(&svc,"POST","/api/sessions/bots",json!({"workspace":project,"profile":{"name":"Editor","shape":"cloud","color":"Blue","primary":true}})).await.unwrap();
    let peer = editor["id"].as_str().unwrap();
    let rows = editor["bots"].as_array().unwrap();
    assert_eq!(
        rows.iter()
            .filter(|b| b["profile"]["primary"] == true)
            .count(),
        1
    );
    let store = svc.engine.store();
    store
        .set_session_meta(
            sid,
            shadowcode_core::store::keys::EXECUTION_TARGET,
            "local:fixture",
        )
        .unwrap();
    let active = call(
        &svc,
        "POST",
        &format!("/api/sessions/{sid}/activate"),
        json!({}),
    )
    .await
    .unwrap();
    assert_eq!(active["execution_target"], "local:fixture");
    store.message_bot(sid, peer, "The cut is ready").unwrap();
    assert!(store
        .bot_guidance(peer)
        .unwrap()
        .unwrap()
        .contains("The cut is ready"));
    assert!(!store
        .bot_guidance(sid)
        .unwrap()
        .unwrap()
        .contains("The cut is ready"));
    assert!(store.message_bot(sid, sid, "self").is_err());
    let routine=call(&svc,"POST","/api/automations",json!({"name":"Morning review","bot_session":sid,"prompt":"Review the cut","schedule":{"kind":"daily","time":"09:00"},"mode":"code","options":{"checkout":"main"}})).await.unwrap();
    assert_eq!(routine["bot_session"], sid);
    assert!(
        call(&svc, "DELETE", &format!("/api/sessions/{sid}"), Value::Null)
            .await
            .is_err()
    );
    store
        .add_event(
            "files.changed",
            &json!({"paths":["cut.md"]}),
            Some(sid),
            None,
        )
        .unwrap();
    assert_eq!(store.bot_files(sid).unwrap()[0]["path"], "cut.md");
    assert!(store.bot_files(peer).unwrap().is_empty());
    drop(store);
    drop(svc);
    let reopened = Service::open(paths, Some(project)).unwrap();
    assert_eq!(
        call(&reopened, "GET", "/api/sessions/bots", Value::Null)
            .await
            .unwrap()["bots"]
            .as_array()
            .unwrap()
            .len(),
        2
    );
    let invalid = call(
        &reopened,
        "POST",
        &format!("/api/sessions/{peer}/bot-profile"),
        json!({"profile":{"name":"bad","shape":"invalid","color":"Blue"}}),
    )
    .await;
    assert!(invalid.is_err());
    call(
        &reopened,
        "DELETE",
        &format!("/api/automations/{}", routine["id"].as_str().unwrap()),
        Value::Null,
    )
    .await
    .unwrap();
    call(
        &reopened,
        "DELETE",
        &format!("/api/sessions/{sid}"),
        Value::Null,
    )
    .await
    .unwrap();
    assert_eq!(
        call(&reopened, "GET", "/api/sessions/bots", Value::Null)
            .await
            .unwrap()["bots"]
            .as_array()
            .unwrap()
            .len(),
        1
    );
}

#[tokio::test]
async fn exchange_reads_only_recorded_handoffs_between_two_current_project_bots(
) -> anyhow::Result<()> {
    let root = tempfile::tempdir()?;
    let project = root.path().canonical()?;
    let other = project.join("other-project");
    std::fs::create_dir(&other)?;
    let service = Service::open(
        AppPaths::isolated(&project.join("profile"))?,
        Some(project.clone()),
    )?;
    let store = service.engine.store();
    let profile =
        |name: &str| serde_json::from_value(json!({"name":name, "shape":"hex", "color":"Violet"}));
    let cedar = store.save_bot(None, &project, &profile("Cedar")?, "")?;
    let rowan = store.save_bot(None, &project, &profile("Rowan")?, "")?;
    let june = store.save_bot(None, &project, &profile("June")?, "")?;
    let foreign = store.save_bot(None, &other, &profile("Other")?, "")?;
    let foreign2 = store.save_bot(None, &other, &profile("Other 2")?, "")?;
    let ordinary = store.create_session(&project, "", "Ordinary conversation")?;
    store.message_bot(&cedar, &rowan, "First")?;
    store.message_bot(&june, &rowan, "Private to another pair")?;
    store.message_bot(&rowan, &cedar, "Second")?;
    store.add_event(
        "user.message",
        &json!({"from":cedar, "message":"Unrelated prompt"}),
        Some(&rowan),
        None,
    )?;
    store.message_bot(&cedar, &rowan, "Third")?;
    let route = |a: &str, b: &str| format!("/api/sessions/{a}/bot-exchange?peer={b}");
    let newest = call(
        &service,
        "GET",
        &format!("{}&limit=2", route(&cedar, &rowan)),
        Value::Null,
    )
    .await?;
    assert_eq!(newest["has_older"], true);
    let rows = newest["messages"].as_array().unwrap();
    assert_eq!(rows.len(), 2);
    assert_eq!(rows[0]["sender"], "Rowan");
    assert_eq!(rows[0]["sender_id"], rowan);
    assert_eq!(rows[0]["message"], "Second");
    assert_eq!(rows[1]["message"], "Third");
    let older = call(
        &service,
        "GET",
        &format!("{}&before={}", route(&rowan, &cedar), rows[0]["id"]),
        Value::Null,
    )
    .await?;
    assert_eq!(older["has_older"], false);
    assert_eq!(older["messages"].as_array().unwrap().len(), 1);
    assert_eq!(older["messages"][0]["message"], "First");
    let empty = call(&service, "GET", &route(&cedar, &june), Value::Null).await?;
    assert_eq!(empty, json!({"messages":[], "has_older":false}));
    for path in [
        route(&cedar, &cedar),
        route(&cedar, &foreign),
        route(&foreign, &foreign2),
        route(&cedar, ordinary["id"].as_str().unwrap()),
        route(&cedar, "missing"),
        format!("{}&before=0", route(&cedar, &rowan)),
        format!("{}&before=invalid", route(&cedar, &rowan)),
    ] {
        assert!(call(&service, "GET", &path, Value::Null).await.is_err());
    }
    Ok(())
}
