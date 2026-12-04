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

#[cfg(target_os = "macos")]
#[link(name = "ApplicationServices", kind = "framework")]
extern "C" {
    fn AXIsProcessTrusted() -> bool;
}

#[cfg(target_os = "macos")]
#[link(name = "CoreGraphics", kind = "framework")]
extern "C" {
    fn CGPreflightScreenCaptureAccess() -> bool;
}

#[derive(serde::Serialize)]
pub struct ComputerUsePermissions {
    pub platform: &'static str,
    #[cfg(all(target_os = "macos", target_arch = "aarch64"))]
    pub apple_silicon: bool,
    pub accessibility: bool,
    pub screen_recording: bool,
}

#[tauri::command]
pub fn computer_use_permissions() -> ComputerUsePermissions {
    #[cfg(target_os = "macos")]
    {
        let accessibility = unsafe { AXIsProcessTrusted() };
        let screen_recording = unsafe { CGPreflightScreenCaptureAccess() };
        ComputerUsePermissions {
            platform: "macos",
            #[cfg(target_arch = "aarch64")]
            apple_silicon: true,
            accessibility,
            screen_recording,
        }
    }
    #[cfg(not(target_os = "macos"))]
    {
        ComputerUsePermissions {
            platform: std::env::consts::OS,
            accessibility: false,
            screen_recording: false,
        }
    }
}

#[cfg(any(target_os = "macos", test))]
fn privacy_settings_url(pane: &str) -> Option<&'static str> {
    match pane {
        "accessibility" => {
            Some("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
        }
        "screen_recording" => {
            Some("x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
        }
        _ => None,
    }
}

#[tauri::command]
pub fn open_mac_privacy_settings(pane: String) -> Result<(), String> {
    #[cfg(target_os = "macos")]
    {
        let url = privacy_settings_url(&pane)
            .ok_or_else(|| "Unsupported macOS privacy settings pane.".to_string())?;
        let status = std::process::Command::new("/usr/bin/open")
            .arg(url)
            .status()
            .map_err(|e| e.to_string())?;
        if status.success() {
            Ok(())
        } else {
            Err("Could not open macOS System Settings.".into())
        }
    }
    #[cfg(not(target_os = "macos"))]
    {
        let _ = pane;
        Err("macOS privacy settings are only available on macOS.".into())
    }
}

#[tauri::command]
pub async fn launch_bot_app(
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
        if bundle_id.is_empty()
            || bundle_id.starts_with('-')
            || !connected(&roster, &bot_id, &bundle_id)
        {
            return Err(
                "This app is no longer connected to this bot in the current project.".into(),
            );
        }
        let status = tokio::process::Command::new("/usr/bin/open")
            .args(["-b", &bundle_id])
            .status()
            .await
            .map_err(|e| e.to_string())?;
        if status.success() {
            Ok(())
        } else {
            Err("macOS could not launch this connected app.".into())
        }
    }
    #[cfg(not(target_os = "macos"))]
    {
        let _ = (service, bot_id, bundle_id);
        Err("Launching a connected app requires the Mac desktop app.".into())
    }
}

#[cfg(test)]
mod tests {
    use super::{connected, privacy_settings_url};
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

    #[test]
    fn privacy_settings_only_allows_known_panes() {
        assert!(privacy_settings_url("accessibility").is_some());
        assert!(privacy_settings_url("screen_recording").is_some());
        assert!(privacy_settings_url("files").is_none());
        assert!(privacy_settings_url("https://example.com").is_none());
    }
}
