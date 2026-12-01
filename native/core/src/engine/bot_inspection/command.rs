//! Exact user-authored controls can use the normal approved bot_app executor.
use anyhow::{ensure, Context, Result};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::collections::HashSet;

const PREFIX: &str = "call bot_app";

pub(crate) fn is_command(task: &str) -> bool {
    let Some(rest) = task.trim().strip_prefix(PREFIX) else {
        return false;
    };
    rest.is_empty() || rest.starts_with(' ')
}

#[derive(Deserialize, Serialize)]
#[serde(deny_unknown_fields)]
struct Arguments {
    app: String,
    action: String,
    window: String,
    path: Vec<u8>,
    role: String,
    label: String,
    #[serde(
        default,
        deserialize_with = "provided_string",
        skip_serializing_if = "Option::is_none"
    )]
    text: Option<String>,
    #[serde(
        default,
        deserialize_with = "provided_string",
        skip_serializing_if = "Option::is_none"
    )]
    identifier: Option<String>,
}

// An explicitly supplied value must be a string, including when empty.
fn provided_string<'de, D: serde::Deserializer<'de>>(input: D) -> Result<Option<String>, D::Error> {
    String::deserialize(input).map(Some)
}

pub(crate) fn parse(task: &str, apps: &[String], recent_events: &[Value]) -> Result<Option<Value>> {
    if !is_command(task) {
        return Ok(None);
    }
    let body = task.trim()[PREFIX.len()..].trim();
    ensure!(body.len() <= 8192, "App action is too large");
    ensure!(
        body.starts_with('{'),
        "After call bot_app, supply a JSON object"
    );
    let args: Arguments = serde_json::from_str(body)
        .context("After call bot_app, supply one JSON object containing the inspected control")?;
    Ok(Some(validated_arguments(args, apps, recent_events)?))
}

/// Resolve only the name supplied in a single imperative. The latest approved
/// inspection supplies every locator field. An identifier and another control's
/// label can collide, so count matches before considering role or availability.
pub(crate) fn resolve_named(
    expected: &Value,
    apps: &[String],
    recent_events: &[Value],
) -> Result<Value> {
    let named = expected
        .as_object()
        .context("Choose one named app control")?;
    ensure!(
        named
            .keys()
            .all(|k| matches!(k.as_str(), "app" | "action" | "label" | "text")),
        "A named control request cannot include other target fields"
    );
    let name = expected["label"]
        .as_str()
        .filter(|s| !s.trim().is_empty())
        .context("Supply a control label or identifier")?;
    let receipt = connected_inspection(&expected["app"], apps, recent_events)?;
    let age = receipt["ts"].as_f64().map(|ts| crate::now() - ts);
    ensure!(
        age.is_some_and(|seconds| (0.0..=600.0).contains(&seconds)),
        "Inspect the app again. Named actions require a control observed within the last ten minutes."
    );
    let output = &receipt["payload"]["output"];
    let controls = output["controls"]
        .as_array()
        .context("No accessible controls were inspected")?;
    let mut matches = controls
        .iter()
        .filter(|c| c["label"].as_str() == Some(name) || c["identifier"].as_str() == Some(name));
    let control = matches
        .next()
        .context("No inspected control has that label or identifier")?;
    ensure!(
        matches.next().is_none(),
        "More than one inspected control matches that name. Choose a unique identifier."
    );
    // AXPress is defined on several kinds of controls. A role that only
    // presents content must never become an action by name alone.
    if expected["action"] == "press" {
        ensure!(
            matches!(
                control["role"].as_str(),
                Some(
                    "AXButton"
                        | "AXCheckBox"
                        | "AXRadioButton"
                        | "AXMenuButton"
                        | "AXPopUpButton"
                        | "AXMenuItem"
                        | "AXLink"
                        | "AXDisclosureTriangle"
                        | "AXSwitch"
                        | "AXTabButton"
                )
            ),
            "Choose a known pressable control"
        );
    }
    let mut arguments = expected.clone();
    arguments["window"] = output["window"].clone();
    for key in ["path", "role", "label"] {
        arguments[key] = control[key].clone();
    }
    if let Some(identifier) = control.get("identifier") {
        arguments["identifier"] = identifier.clone();
    }
    validated_arguments(serde_json::from_value(arguments)?, apps, recent_events)
}

fn validated_arguments(args: Arguments, apps: &[String], recent_events: &[Value]) -> Result<Value> {
    ensure!(
        !args.path.is_empty() && args.path.len() <= 12 && args.path.iter().all(|i| *i < 200),
        "Invalid control path"
    );
    ensure!(
        !args.role.is_empty(),
        "Provide the control role from inspection"
    );
    ensure!(
        (args.action == "press" && args.text.is_none())
            || (args.action == "fill"
                && args.text.is_some()
                && matches!(args.role.as_str(), "AXTextField" | "AXTextArea")),
        "Use press for a control or fill with text for an editable field"
    );

    let mut arguments = serde_json::to_value(args)?;
    let control = matched_control(&arguments, apps, recent_events)?;
    if let Some(identifier) = control.get("identifier") {
        let id = identifier
            .as_str()
            .context("Invalid inspected control identifier")?;
        ensure!(
            !id.is_empty()
                && id.len() <= 160
                && id
                    .bytes()
                    .all(|b| b.is_ascii_alphanumeric() || matches!(b, b'_' | b'.' | b':' | b'-')),
            "Invalid inspected control identifier"
        );
        arguments["identifier"] = identifier.clone();
    }
    ensure!(
        arguments.to_string().len() <= 8192,
        "App action is too large"
    );
    Ok(arguments)
}

/// Recheck an already parsed command against the current connections and event tape.
pub(crate) fn validate_target(
    arguments: &Value,
    apps: &[String],
    recent_events: &[Value],
) -> Result<()> {
    let control = matched_control(arguments, apps, recent_events)?;
    ensure!(
        control.get("identifier") == arguments.get("identifier"),
        "The control identifier changed. Inspect the app again."
    );
    Ok(())
}

fn matched_control<'a>(
    arguments: &Value,
    apps: &[String],
    recent_events: &'a [Value],
) -> Result<&'a Value> {
    let receipt = connected_inspection(&arguments["app"], apps, recent_events)?;
    let output = &receipt["payload"]["output"];
    ensure!(
        output["window"] == arguments["window"],
        "The inspected window changed. Inspect the app again."
    );
    output["controls"]
        .as_array()
        .and_then(|controls| {
            controls.iter().find(|c| {
                c["actionable"] != false
                    && c["enabled"] != false
                    && c["disabled"] != true
                    && c["secure"] != true
                    && c["role"] != "AXSecureTextField"
                    && c["subrole"] != "AXSecureTextField"
                    && (c["label"].as_str().is_some_and(|v| !v.trim().is_empty())
                        || c["identifier"].as_str().is_some_and(|v| !v.is_empty()))
                    && ["path", "role", "label"]
                        .iter()
                        .all(|k| c[*k] == arguments[*k])
                    && arguments
                        .get("identifier")
                        .is_none_or(|id| c.get("identifier") == Some(id))
            })
        })
        .context("The control does not match the latest inspection. Inspect the app again.")
}

fn connected_inspection<'a>(
    app: &Value,
    apps: &[String],
    recent_events: &'a [Value],
) -> Result<&'a Value> {
    ensure!(
        apps.iter()
            .any(|bundle| app.as_str() == Some(bundle.as_str())),
        "Choose an app connected to this bot"
    );
    latest_inspection(app, recent_events)
        .context("Inspect this connected app again before using this command")
}

// Read the chronological native event tape for this session. A pending, failed or
// subsequent action on the same app invalidates the inspection. Ordinary model text
// and vendor-reported lookalike events cannot supply the observation.
fn latest_inspection<'a>(app: &Value, events: &'a [Value]) -> Option<&'a Value> {
    let mut native_tasks = HashSet::new();
    let mut target_calls = HashSet::new();
    let mut inspection = None;
    let mut approved = false;
    let mut output = None;
    for event in events {
        let Some(task) = event["task_id"].as_str() else {
            continue;
        };
        let data = &event["payload"];
        let kind = event["type"].as_str();
        if kind == Some("agent.started") {
            if data["native"] == true {
                native_tasks.insert(task);
            } else {
                native_tasks.remove(task);
            }
            continue;
        }
        if data["tool"] != "bot_app" {
            continue;
        }
        let Some(call) = data["call_id"].as_str().filter(|s| !s.is_empty()) else {
            continue;
        };
        let key = (task, call);
        match kind {
            Some("tool.started") if data["arguments"]["app"] == *app => {
                target_calls.insert(key);
                inspection = (native_tasks.contains(task)
                    && data["arguments"]["action"] == "inspect")
                    .then_some(key);
                approved = false;
                output = None;
            }
            Some("approval.resolved") if inspection == Some(key) => {
                approved = data["approved"] == true;
            }
            Some("tool.completed") if target_calls.contains(&key) => {
                output = (inspection == Some(key) && approved && data["success"] == true)
                    .then_some(event);
                // A later completion from an overlapping action invalidates the receipt.
                inspection = None;
            }
            _ => {}
        }
    }
    output
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    const APP: &str = "org.example.Editor";

    fn args() -> Value {
        json!({"app":APP,"action":"press","window":"Document","path":[1,3],"role":"AXButton","label":"Save"})
    }

    fn event(kind: &str, payload: Value) -> Value {
        json!({"type":kind,"ts":crate::now(),"task_id":"task-1","session_id":"s","payload":payload})
    }

    fn inspection() -> Vec<Value> {
        vec![
            event("agent.started", json!({"native":true})),
            event(
                "tool.started",
                json!({"tool":"bot_app","call_id":"c1","arguments":{"app":APP,"action":"inspect"}}),
            ),
            event(
                "approval.resolved",
                json!({"tool":"bot_app","call_id":"c1","approved":true}),
            ),
            event(
                "tool.completed",
                json!({"tool":"bot_app","call_id":"c1","success":true,"output":{"window":"Document","controls":[{"path":[1,3],"role":"AXButton","label":"Save"},{"path":[2],"role":"AXTextField","label":"Search"}]}}),
            ),
        ]
    }

    fn check(arguments: &Value, events: &[Value]) -> Result<Option<Value>> {
        parse(&format!("call bot_app {arguments}"), &[APP.into()], events)
    }

    #[test]
    fn whole_command_matches_latest_approved_native_control() {
        let tape = inspection();
        assert_eq!(check(&args(), &tape).unwrap(), Some(args()));
        let fill = json!({"app":APP,"action":"fill","window":"Document","path":[2],"role":"AXTextField","label":"Search","text":""});
        assert_eq!(check(&fill, &tape).unwrap(), Some(fill));
        for prefix in [
            "In this file: ",
            "previous turn\n",
            "`",
            "Please ",
            "call bot_app_extra ",
        ] {
            assert!(parse(
                &format!("{prefix}call bot_app {}", args()),
                &[APP.into()],
                &tape
            )
            .unwrap()
            .is_none());
        }
        for task in [
            "call bot_app",
            "call bot_app []",
            "call bot_app {} trailing",
            &format!("call bot_app {} extra", args()),
            &format!(
                "call bot_app {}",
                args()
                    .to_string()
                    .replace("\"action\":", "\"action\":\"fill\",\"action\":")
            ),
        ] {
            assert!(parse(task, &[APP.into()], &tape).is_err());
        }
        assert!(validate_target(&args(), &[], &tape).is_err());
    }

    #[test]
    fn rejects_changed_controls_and_invalid_action_data() {
        let tape = inspection();
        for (key, value) in [
            ("app", json!("org.other.App")),
            ("window", json!("Other")),
            ("label", json!("Close")),
            ("role", json!("AXTextField")),
            ("path", json!([5])),
            ("path", json!([200])),
            ("path", json!([])),
            ("action", json!("fill")),
            ("text", Value::Null),
            ("text", json!("extra")),
            ("unexpected", json!(true)),
        ] {
            let mut arguments = args();
            arguments[key] = value;
            assert!(check(&arguments, &tape).is_err(), "{arguments}");
        }
        let mut newer = tape.clone();
        newer.push(event(
            "tool.started",
            json!({"tool":"bot_app","call_id":"c2","arguments":args()}),
        ));
        assert!(check(&args(), &newer).is_err());
        newer.push(event(
            "tool.completed",
            json!({"tool":"bot_app","call_id":"c2","success":true,"output":{"performed":"press"}}),
        ));
        assert!(check(&args(), &newer).is_err());
    }

    #[test]
    fn command_preserves_inspected_identifier_and_rejects_unreliable_targets() {
        let mut tape = inspection();
        tape[3]["payload"]["output"]["controls"][0]["identifier"] = json!("Doc.Save");
        let parsed = check(&args(), &tape).unwrap().unwrap();
        assert_eq!(parsed["identifier"], "Doc.Save");
        validate_target(&parsed, &[APP.into()], &tape).unwrap();
        let mut different = args();
        different["identifier"] = json!("Doc.Other");
        assert!(check(&different, &tape).is_err());
        tape[3]["payload"]["output"]["controls"][0]["actionable"] = json!(false);
        assert!(check(&args(), &tape).is_err());
        let mut blank = args();
        blank["label"] = json!("");
        let mut tape = inspection();
        tape[3]["payload"]["output"]["controls"][0]["label"] = json!("");
        assert!(check(&blank, &tape).is_err());
    }
    #[test]
    fn resolves_one_exact_label_or_identifier_from_the_latest_approved_window() {
        let apps = vec![APP.to_owned()];
        let mut events = inspection();
        events[3]["payload"]["output"]["controls"][0]["identifier"] = json!("Doc.Save");
        let mut expected = json!({"app":APP,"action":"press","label":"Save"});
        let mut canonical = args();
        canonical["identifier"] = json!("Doc.Save");
        assert_eq!(resolve_named(&expected, &apps, &events).unwrap(), canonical);
        expected["label"] = json!("Doc.Save");
        assert_eq!(resolve_named(&expected, &apps, &events).unwrap(), canonical);
        expected["label"] = json!("doc.Save");
        assert!(resolve_named(&expected, &apps, &events).is_err());

        let fill = json!({"app":APP,"action":"fill","label":"Search","text":"Mixed Case"});
        let actual = resolve_named(&fill, &apps, &events).unwrap();
        assert_eq!(actual["path"], json!([2]));
        assert_eq!(actual["text"], "Mixed Case");
        validate_target(&actual, &apps, &events).unwrap();
        assert!(resolve_named(&fill, &[], &events).is_err());
        events.push(event(
            "tool.started",
            json!({"tool":"bot_app","call_id":"next","arguments":{"app":APP,"action":"inspect"}}),
        ));
        assert!(resolve_named(&fill, &apps, &events).is_err());
    }

    #[test]
    fn named_actions_require_recent_inspection() {
        let mut events = inspection();
        events[3]["ts"] = json!(crate::now() - 601.0);
        let wanted = json!({"app":APP,"action":"press","label":"Save"});
        assert!(resolve_named(&wanted, &[APP.into()], &events).is_err());
        assert!(check(&args(), &events).is_ok());
    }

    #[test]
    fn rejects_an_identifier_colliding_with_another_controls_label() {
        let mut events = inspection();
        let controls = events[3]["payload"]["output"]["controls"]
            .as_array_mut()
            .unwrap();
        controls[0]["identifier"] = json!("Search");
        let press = json!({"app":APP,"action":"press","label":"Search"});
        assert!(resolve_named(&press, &[APP.into()], &events)
            .unwrap_err()
            .to_string()
            .contains("More than one"));
    }

    #[test]
    fn rejects_disabled_protected_unrecognized_and_malformed_named_controls() {
        let press = json!({"app":APP,"action":"press","label":"Save"});
        for (key, value) in [
            ("actionable", json!(false)),
            ("enabled", json!(false)),
            ("disabled", json!(true)),
            ("secure", json!(true)),
            ("subrole", json!("AXSecureTextField")),
            ("role", json!("AXUnknown")),
            ("role", json!("AXStaticText")),
            ("path", json!([])),
            ("path", json!([201])),
            ("identifier", json!("invalid dynamic id")),
        ] {
            let mut events = inspection();
            events[3]["payload"]["output"]["controls"][0][key] = value;
            assert!(
                resolve_named(&press, &[APP.into()], &events).is_err(),
                "{key}"
            );
        }
        let invalid_fill = json!({"app":APP,"action":"fill","label":"Save","text":"hello"});
        assert!(resolve_named(&invalid_fill, &[APP.into()], &inspection()).is_err());
        let mut excess = press;
        excess["path"] = json!([1, 3]);
        assert!(resolve_named(&excess, &[APP.into()], &inspection()).is_err());
    }

    #[test]
    fn rejects_missing_failed_or_vendor_reported_inspections() {
        for (index, key, value) in [
            (0, "native", json!(false)),
            (1, "call_id", json!("other")),
            (2, "approved", json!(false)),
            (3, "success", json!(false)),
            (3, "output", Value::Null),
        ] {
            let mut tape = inspection();
            tape[index]["payload"][key] = value;
            assert!(check(&args(), &tape).is_err());
        }
        let mut foreign_task = inspection();
        foreign_task[3]["task_id"] = json!("other");
        assert!(check(&args(), &foreign_task).is_err());
        let mut stale = inspection();
        stale.extend(inspection().into_iter().take(3).skip(1));
        assert!(check(&args(), &stale).is_err());
        assert!(check(&args(), &[]).is_err());
    }
}
