use super::*;
use crate::{models::ToolCall, tools::ToolResult};
use std::fs;
use tempfile::tempdir;

#[test]
fn pixels_require_a_leased_loopback_runtime_with_confirmed_vision() {
    for (provider, endpoint, lease, vision, expected) in [
        (
            "llamacpp",
            "http://127.0.0.1:16412/v1",
            true,
            Some(true),
            true,
        ),
        (
            "llamacpp",
            "http://127.0.0.1:16412/v1",
            true,
            Some(false),
            false,
        ),
        ("llamacpp", "http://127.0.0.1:16412/v1", true, None, false),
        (
            "llamacpp",
            "http://127.0.0.1:16412/v1",
            false,
            Some(true),
            false,
        ),
        (
            "llamacpp",
            "https://model.example/v1",
            true,
            Some(true),
            false,
        ),
        (
            "openai",
            "http://127.0.0.1:16412/v1",
            true,
            Some(true),
            false,
        ),
    ] {
        let config = ModelConfig {
            provider: provider.into(),
            endpoint: endpoint.into(),
            ..Default::default()
        };
        assert_eq!(eligible(&config, lease, vision), expected);
    }
}

#[tokio::test]
async fn one_verified_window_image_is_added_only_to_the_model_request() {
    let stage = tempdir().unwrap();
    let path = stage.path().join("frame.png");
    // Actual 1x1 PNG used only in this disposable fixture.
    let png = STANDARD.decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j7E8AAAAASUVORK5CYII=").unwrap();
    fs::write(&path, &png).unwrap();
    let args = json!({"app":"org.example.Fixture","action":"screenshot"});
    let receipt = json!({"app":"org.example.Fixture","performed":"screenshot","path":path,"bytes":png.len(),"sha256":crate::workspace::hash(&png)});
    let call = ToolCall {
        id: "call".into(),
        name: "bot_app".into(),
        arguments: args.clone(),
    };
    let mut result = ToolResult {
        id: "call".into(),
        execution: None,
        success: true,
        output: receipt.clone(),
        error: String::new(),
    };
    let mut pending = None;
    observe(&call, &mut result, false, &mut pending).await;
    assert!(pending.is_none());
    observe(&call, &mut result, true, &mut pending).await;
    let tape = vec![result.message("bot_app", 10_000)];
    let original_tape = tape.clone();
    let wire = for_request(tape.clone(), pending.take().as_ref());
    let data = wire.last().unwrap()["content"][1]["image_url"]["url"]
        .as_str()
        .unwrap();
    assert_eq!(
        STANDARD
            .decode(data.strip_prefix("data:image/png;base64,").unwrap())
            .unwrap(),
        png
    );
    assert_eq!(for_request(tape.clone(), pending.as_ref()), original_tape);
    assert!(!serde_json::to_string(&tape).unwrap().contains("base64"));

    let mut modified = receipt.clone();
    modified["bytes"] = json!(MAX_IMAGE_BYTES + 1);
    assert!(from_capture(&args, &modified).await.is_err());
    modified = receipt.clone();
    modified["app"] = json!("org.example.Other");
    assert!(from_capture(&args, &modified).await.is_err());
    modified = receipt.clone();
    modified["performed"] = json!("inspect");
    assert!(from_capture(&args, &modified).await.is_err());
    let mut changed_bytes = png.clone();
    changed_bytes[8] ^= 1;
    fs::write(&path, changed_bytes).unwrap();
    assert!(from_capture(&args, &receipt).await.is_err());
    let other = stage.path().join("replacement.png");
    fs::write(&other, &png).unwrap();
    fs::remove_file(&path).unwrap();
    std::os::unix::fs::symlink(other, &path).unwrap();
    assert!(from_capture(&args, &receipt).await.is_err());
}
