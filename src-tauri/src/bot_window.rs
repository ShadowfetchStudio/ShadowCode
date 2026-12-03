use crate::Backend;

#[cfg(any(target_os = "macos", test))]
fn connected(roster: &serde_json::Value, bot_id: &str, bundle_id: &str) -> bool {
    roster["bots"].as_array().is_some_and(|bots| {
        bots.iter().any(|bot| {
            bot["id"].as_str() == Some(bot_id)
                && bot["profile"]["apps"]
                    .as_array()
                    .is_some_and(|apps| apps.iter().any(|id| id.as_str() == Some(bundle_id)))
        })
    })
}

#[cfg(target_os = "macos")]
fn activate(bundle_id: &str) -> Result<(), String> {
    use objc2::MainThreadMarker;
    use objc2_app_kit::{NSApplication, NSApplicationActivationOptions, NSRunningApplication};
    use objc2_foundation::NSString;

    let main = MainThreadMarker::new().ok_or("Cannot show this app off the main thread.")?;
    let matches = NSRunningApplication::runningApplicationsWithBundleIdentifier(
        &NSString::from_str(bundle_id),
    );
    let running = matches
        .firstObject()
        .ok_or("Open this app on your Mac, then try again.")?;
    let options = NSApplicationActivationOptions::empty();
    let accepted = if objc2::available!(macos = 14.0) {
        NSApplication::sharedApplication(main).yieldActivationToApplication(&running);
        running
            .activateFromApplication_options(&NSRunningApplication::currentApplication(), options)
    } else {
        running.activateWithOptions(options)
    };
    if accepted {
        Ok(())
    } else {
        Err("macOS could not bring this app forward.".into())
    }
}

// A desktop UI action only. Resolve the allowed connections against the current
// backend view, including when another ShadowCode process owns the project.
#[tauri::command]
pub async fn show_bot_app(
    app: tauri::AppHandle,
    service: tauri::State<'_, Backend>,
    bot_id: String,
    bundle_id: String,
) -> Result<(), String> {
    #[cfg(target_os = "macos")]
    {
        let roster = service
            .dispatch(shadowcode_core::service::Request {
                method: "GET".into(),
                path: "/api/sessions/bots".into(),
                body: serde_json::Value::Null,
            })
            .await
            .map_err(|e| e.to_string())?;
        if !connected(&roster, &bot_id, &bundle_id) {
            return Err(
                "This app is no longer connected to this bot in the current project.".into(),
            );
        }
        let (send, receive) = tokio::sync::oneshot::channel();
        app.run_on_main_thread(move || {
            let _ = send.send(activate(&bundle_id));
        })
        .map_err(|e| e.to_string())?;
        receive.await.map_err(|e| e.to_string())?
    }
    #[cfg(not(target_os = "macos"))]
    {
        let _ = (app, service, bot_id, bundle_id);
        Err("Showing a connected app requires the Mac desktop app.".into())
    }
}

#[cfg(test)]
mod tests {
    use super::connected;
    use serde_json::json;

    #[test]
    fn window_activation_requires_the_exact_project_bot_and_saved_connection() {
        let roster = json!({"bots": [
            {"id":"cedar","profile":{"apps":["com.apple.calculator"]}},
            {"id":"juniper","profile":{"apps":["com.apple.TextEdit"]}}
        ]});
        assert!(connected(&roster, "cedar", "com.apple.calculator"));
        assert!(!connected(&roster, "cedar", "com.apple.TextEdit"));
        assert!(!connected(&roster, "other", "com.apple.calculator"));
        assert!(!connected(&roster, "cedar", "/Applications/Calculator.app"));
        assert!(!connected(&json!({}), "cedar", "com.apple.calculator"));
    }
}
