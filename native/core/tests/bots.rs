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

#[tokio::test]
async fn saved_knowledge_and_procedures_follow_their_bot_and_survive_reopening(
) -> anyhow::Result<()> {
    let root = tempfile::tempdir()?;
    let project = root.path().join("project");
    std::fs::create_dir_all(project.join("docs"))?;
    let project = project.canonical()?;
    let path = "docs/release notes.md";
    std::fs::write(project.join(path), "Private document body fixture")?;
    let paths = AppPaths::isolated(&root.path().join("profile"))?;
    let service = Service::open(paths.clone(), Some(project.clone()))?;
    let profile = json!({
        "name":"Editor","shape":"hex","color":"Blue","instructions":"Keep existing guidance",
        "knowledge_files":[path],
        "procedures":[{"name":"  Review copy  ","steps":"  Check the headline  "}]
    });
    let created = call(
        &service,
        "POST",
        "/api/sessions/bots",
        json!({"workspace":project,"profile":profile}),
    )
    .await?;
    let sid = created["id"].as_str().unwrap();
    assert_eq!(
        created["bots"][0]["profile"]["procedures"][0],
        json!({"name":"Review copy","steps":"Check the headline"})
    );
    let peer = call(
        &service,
        "POST",
        "/api/sessions/bots",
        json!({"workspace":project,"profile":{"name":"Reporter","shape":"cloud","color":"Blue"}}),
    )
    .await?;
    let peer_id = peer["id"].as_str().unwrap();
    drop(service);

    let reopened = Service::open(paths, Some(project.clone()))?;
    let store = reopened.engine.store();
    let owner = store.bot_guidance(sid)?.unwrap();
    assert!(owner.contains(path));
    assert!(owner.contains("Review copy") && owner.contains("Check the headline"));
    assert!(owner.contains("Keep existing guidance"));
    assert!(!owner.contains("Private document body fixture"));
    let other = store.bot_guidance(peer_id)?.unwrap();
    assert!(!other.contains(path) && !other.contains("Check the headline"));

    std::fs::remove_file(project.join(path))?;
    let after_move = store.bot_guidance(sid)?.unwrap();
    assert!(!after_move.contains(path));
    let mut renamed = profile.clone();
    renamed["name"] = json!("Copy editor");
    let route = format!("/api/sessions/{sid}/bot-profile");
    call(&reopened, "POST", &route, json!({"profile":renamed})).await?;
    std::fs::write(project.join(path), "Restored content")?;
    assert!(store.bot_guidance(sid)?.unwrap().contains(path));
    renamed["knowledge_files"] = json!([]);
    renamed["procedures"] = json!([]);
    call(&reopened, "POST", &route, json!({"profile":renamed})).await?;
    let cleared = store.bot_guidance(sid)?.unwrap();
    assert!(!cleared.contains(path) && !cleared.contains("Check the headline"));
    Ok(())
}

#[tokio::test]
async fn bot_profile_rejects_invalid_knowledge_and_procedures_atomically() -> anyhow::Result<()> {
    let root = tempfile::tempdir()?;
    let project = root.path().join("project");
    std::fs::create_dir(&project)?;
    let project = project.canonical()?;
    std::fs::write(project.join("readme.md"), "Ordinary file")?;
    std::fs::write(project.join(".env"), "Fixture")?;
    let service = Service::open(
        AppPaths::isolated(&root.path().join("profile"))?,
        Some(project.clone()),
    )?;
    let profile =
        json!({"name":"Editor","shape":"cloud","color":"Blue","knowledge_files":["readme.md"]});
    let created = call(
        &service,
        "POST",
        "/api/sessions/bots",
        json!({"workspace":project,"profile":profile}),
    )
    .await?;
    let route = format!(
        "/api/sessions/{}/bot-profile",
        created["id"].as_str().unwrap()
    );
    for refs in [
        json!(["missing.md"]),
        json!(["."]),
        json!([".env"]),
        json!([project.join("readme.md")]),
        json!(["readme.md", "readme.md"]),
        json!(vec!["readme.md"; 17]),
        json!(["a".repeat(2049)]),
    ] {
        let mut changed = profile.clone();
        changed["knowledge_files"] = refs;
        assert!(call(&service, "POST", &route, json!({"profile":changed}))
            .await
            .is_err());
    }
    #[cfg(unix)]
    {
        std::os::unix::fs::symlink(project.join("readme.md"), project.join("linked.md"))?;
        let mut changed = profile.clone();
        changed["knowledge_files"] = json!(["linked.md"]);
        assert!(call(&service, "POST", &route, json!({"profile":changed}))
            .await
            .is_err());
    }
    for procedures in [
        json!([{"name":"  ","steps":"check"}]),
        json!([{"name":"label","steps":" "}]),
        json!([{"name":"a".repeat(81),"steps":"check"}]),
        json!([{"name":"label","steps":"é".repeat(1001)}]),
        json!([{"name":"Plan","steps":"A"},{"name":" plan ","steps":"B"}]),
        json!((0..13)
            .map(|i| json!({"name":i.to_string(),"steps":"check"}))
            .collect::<Vec<_>>()),
        json!((0..5)
            .map(|i| json!({"name":i.to_string(),"steps":"a".repeat(1800)}))
            .collect::<Vec<_>>()),
    ] {
        let mut changed = profile.clone();
        changed["procedures"] = procedures;
        assert!(call(&service, "POST", &route, json!({"profile":changed}))
            .await
            .is_err());
    }
    let rows = call(&service, "GET", "/api/sessions/bots", Value::Null).await?;
    assert_eq!(rows["bots"], created["bots"]);
    Ok(())
}

#[tokio::test]
async fn profile_precondition_preserves_concurrent_edits_and_supports_legacy_saves(
) -> anyhow::Result<()> {
    let root = tempfile::tempdir()?;
    let project = root.path().canonical()?;
    let service = Service::open(
        AppPaths::isolated(&root.path().join("profile"))?,
        Some(project.clone()),
    )?;
    let profile = json!({"name":"Editor","shape":"cloud","color":"Blue"});
    let created = call(
        &service,
        "POST",
        "/api/sessions/bots",
        json!({"workspace":project,"profile":profile}),
    )
    .await?;
    let saved = &created["bots"][0]["profile"];
    let route = format!(
        "/api/sessions/{}/bot-profile",
        created["id"].as_str().unwrap()
    );
    let mut first = saved.clone();
    first["instructions"] = json!("Updated guidance");
    let mut second = saved.clone();
    second["label"] = json!("Another editor");
    let result = call(
        &service,
        "POST",
        &route,
        json!({"profile":first,"expected_profile":saved}),
    )
    .await?;
    let conflict = call(
        &service,
        "POST",
        &route,
        json!({"profile":second,"expected_profile":saved}),
    )
    .await
    .unwrap_err();
    assert!(conflict.to_string().contains("changed in another view"));
    assert_eq!(
        call(&service, "GET", "/api/sessions/bots", Value::Null).await?["bots"],
        result["bots"]
    );
    second["instructions"] = first["instructions"].clone();
    call(
        &service,
        "POST",
        &route,
        json!({"profile":second,"expected_profile":result["bots"][0]["profile"]}),
    )
    .await?;
    let legacy = call(&service, "POST", &route, json!({"profile":profile})).await?;
    assert_eq!(legacy["bots"][0]["profile"]["instructions"], "");
    Ok(())
}

#[tokio::test]
async fn bot_library_requires_a_bot_in_the_selected_project() -> anyhow::Result<()> {
    let root = tempfile::tempdir()?;
    let project = root.path().canonical()?;
    let other = project.join("other");
    std::fs::create_dir(&other)?;
    let service = Service::open(
        AppPaths::isolated(&project.join("profile"))?,
        Some(project.clone()),
    )?;
    let store = service.engine.store();
    let profile = serde_json::from_value(json!({"name":"Editor","shape":"cloud","color":"Blue"}))?;
    let sid = store.save_bot(None, &project, &profile, "")?;
    let foreign = store.save_bot(None, &other, &profile, "")?;
    let regular = store.create_session(&project, "", "Conversation")?;
    for (id, file) in [(&sid, "own.md"), (&foreign, "other.md")] {
        store.add_event("files.changed", &json!({"paths":[file]}), Some(id), None)?;
    }
    let route = |id: &str| format!("/api/sessions/{id}/bot-files");
    assert_eq!(
        call(&service, "GET", &route(&sid), Value::Null).await?["files"][0]["path"],
        "own.md"
    );
    for id in [foreign.as_str(), regular["id"].as_str().unwrap()] {
        assert!(call(&service, "GET", &route(id), Value::Null)
            .await
            .is_err());
    }
    Ok(())
}

#[tokio::test]
async fn project_knowledge_picker_returns_bounded_project_file_names_only() -> anyhow::Result<()> {
    let root = tempfile::tempdir()?;
    let project = root.path().join("project");
    std::fs::create_dir_all(project.join("doc-folder"))?;
    std::fs::write(project.join("doc.key"), "secret fixture")?;
    for n in 0..15 {
        std::fs::write(project.join(format!("doc-{n}.md")), "example fixture text")?;
    }
    std::fs::write(root.path().join("doc-outside.md"), "other project")?;
    #[cfg(unix)]
    std::os::unix::fs::symlink(project.join("doc-0.md"), project.join("doc-alias.md"))?;
    let service = Service::open(
        AppPaths::isolated(&root.path().join("profile"))?,
        Some(project.canonical()?),
    )?;
    let route = "/api/workspace/mentions?purpose=bot-knowledge&q=doc";
    let results = call(&service, "GET", &format!("{route}&limit=8"), Value::Null).await?;
    assert_eq!(results["items"].as_array().unwrap().len(), 8);
    let all = call(&service, "GET", &format!("{route}&limit=100"), Value::Null).await?;
    let rows = all["items"].as_array().unwrap();
    assert_eq!(rows.len(), 15);
    assert!(rows
        .iter()
        .all(|row| row["kind"] == "file" && row["path"].as_str().unwrap().ends_with(".md")));
    assert!(!all.to_string().contains("example fixture text"));
    Ok(())
}

#[tokio::test]
async fn project_room_commits_once_and_paginates_retained_posts_without_model_jobs(
) -> anyhow::Result<()> {
    use shadowcode_core::data::{create_backup, BackupOptions};
    let root = tempfile::tempdir()?;
    let project = root.path().join("team");
    let other = root.path().join("other");
    std::fs::create_dir(&project)?;
    std::fs::create_dir(&other)?;
    let project = project.canonical()?;
    let paths = AppPaths::isolated(&root.path().join("profile"))?;
    let service = Service::open(paths.clone(), Some(project.clone()))?;
    let store = service.engine.store();
    let create = |w: &std::path::Path, name: &str| -> anyhow::Result<String> {
        store.save_bot(
            None,
            w,
            &serde_json::from_value(json!({"name":name,"shape":"cloud","color":"Blue"}))?,
            "",
        )
    };
    let editor = create(&project, "Editor")?;
    let producer = create(&project, "Producer")?;
    let other_bot = create(&other, "Outside")?;
    let ordinary = store.create_session(&project, "", "Standard")?;
    let route = "/api/sessions/bot-room";
    let mut url = reqwest::Url::parse("http://localhost/api/sessions/bot-room")?;
    url.query_pairs_mut()
        .append_pair("workspace", project.to_str().unwrap());
    let history = format!("{route}?{}", url.query().unwrap());
    let mut post = json!({"workspace":project,"request_id":uuid::Uuid::new_v4().to_string(),"message":"  Review the brief  ","recipient_ids":[editor,producer]});
    for invalid in [
        json!({"workspace":other}),
        json!({"recipient_ids":[editor,other_bot]}),
        json!({"recipient_ids":[editor,editor]}),
        json!({"recipient_ids":[editor,ordinary["id"]]}),
        json!({"recipient_ids":[editor]}),
        json!({"message":"  "}),
        json!({"message":"é".repeat(1001)}),
        json!({"request_id":"missing UUID"}),
    ] {
        let mut bad = post.clone();
        bad.as_object_mut()
            .unwrap()
            .extend(invalid.as_object().unwrap().clone());
        assert!(call(&service, "POST", route, bad).await.is_err());
    }
    assert_eq!(
        call(&service, "GET", &history, Value::Null).await?["messages"],
        json!([])
    );
    let (first, another) = tokio::join!(
        call(&service, "POST", route, post.clone()),
        call(&service, "POST", route, post.clone())
    );
    let first = first?;
    assert_eq!(another?, first);
    assert_eq!(first["message"]["sender"], "user");
    assert_eq!(first["message"]["message"], "Review the brief");
    assert_eq!(
        first["message"]["recipients"],
        json!([{"id":editor,"name":"Editor"},{"id":producer,"name":"Producer"}])
    );
    let first_id = first["message"]["id"].as_i64().unwrap();
    post["recipient_ids"] = json!([producer, editor]);
    assert_eq!(call(&service, "POST", route, post.clone()).await?, first);
    post["message"] = json!("Next note");
    assert!(call(&service, "POST", route, post.clone()).await.is_err());
    post["request_id"] = json!(uuid::Uuid::new_v4().to_string());
    let next = call(&service, "POST", route, post).await?;
    assert!(store.current_job(&editor, false)?.is_none());
    assert!(store.current_job(&producer, false)?.is_none());
    let recent = call(&service, "GET", &format!("{history}&limit=1"), Value::Null).await?;
    assert_eq!(
        recent,
        json!({"messages":[next["message"]],"has_older":true})
    );
    let next_id = next["message"]["id"].as_i64().unwrap();
    assert!(next_id > first_id);
    let previous = call(
        &service,
        "GET",
        &format!("{history}&before={next_id}"),
        Value::Null,
    )
    .await?;
    assert_eq!(
        previous,
        json!({"messages":[first["message"]],"has_older":false})
    );
    for bad in [
        route.to_string(),
        format!("{history}&before=0"),
        format!("{history}&before=invalid"),
    ] {
        assert!(call(&service, "GET", &bad, Value::Null).await.is_err());
    }
    drop(store);
    drop(service);
    let reopened = Service::open(paths.clone(), Some(project.clone()))?;
    let all = call(&reopened, "GET", &history, Value::Null).await?;
    assert_eq!(all["messages"].as_array().unwrap().len(), 2);
    call(
        &reopened,
        "DELETE",
        &format!("/api/sessions/{producer}"),
        Value::Null,
    )
    .await?;
    assert_eq!(call(&reopened, "GET", &history, Value::Null).await?, all);
    let (backup, _) = create_backup(
        &paths,
        BackupOptions {
            include_secrets: false,
            folder: None,
            reason: "manual",
            allow_raw: false,
        },
    )?;
    let db = rusqlite::Connection::open(backup.join("state/shadow-agent.db"))?;
    assert_eq!(
        db.query_row(
            "SELECT COUNT(*) FROM events WHERE type='bot.room.post'",
            [],
            |r| r.get::<_, i64>(0)
        )?,
        2
    );
    assert_eq!(
        db.query_row(
            "SELECT COUNT(*) FROM events WHERE type='bot.room.receipt' AND session_id=?",
            [&editor],
            |r| r.get::<_, i64>(0)
        )?,
        2
    );
    drop(reopened);
    let other_service = Service::open(paths, Some(other.canonical()?))?;
    assert!(call(&other_service, "GET", &history, Value::Null)
        .await
        .is_err());
    let other_url = format!("{route}?workspace={}", other.canonical()?.display());
    assert_eq!(
        call(&other_service, "GET", &other_url, Value::Null).await?["messages"],
        json!([])
    );
    Ok(())
}
