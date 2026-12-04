use super::*;

const BUNDLE: &str = "org.example.Notebook";
const PRESS: &str = "Press the Mode button in Notebook";
const FILL: &str = "Fill the \"Search\" field in Notebook with \"hello\"";

fn apps() -> Vec<String> {
    vec![BUNDLE.into(), "org.example.Editor".into()]
}

fn schemas() -> Vec<Value> {
    vec![
        json!({"function":{"name":"bot_app","parameters":{"properties":{
            "app":{"enum":apps()},
            "action":{"enum":["inspect","press","fill"]}
        }}}}),
    ]
}

fn call(action: &str, label: &str) -> ToolCall {
    ToolCall {
        id: "call-1".into(),
        name: "bot_app".into(),
        arguments: json!({
            "app": BUNDLE,
            "action": action,
            "window": "Draft",
            "path": [1, 2],
            "role": if action == "fill" { "AXTextField" } else { "AXButton" },
            "label": label
        }),
    }
}

fn receipt(call: &ToolCall) -> ToolResult {
    ToolResult {
        id: call.id.clone(),
        execution: None,
        success: true,
        error: String::new(),
        output: json!({
            "performed": call.arguments["action"],
            "role": call.arguments["role"],
            "label": call.arguments["label"]
        }),
    }
}

#[test]
fn a_direct_imperative_nudges_once_then_offers_one_named_action() {
    for (task, expected) in [
        (PRESS, json!({"app":BUNDLE,"action":"press","label":"Mode"})),
        (
            FILL,
            json!({"app":BUNDLE,"action":"fill","label":"Search","text":"hello"}),
        ),
    ] {
        let mut req = request(task, &apps()).unwrap();
        assert!(matches!(
            req.missing(&schemas()).unwrap(),
            Missing::Nudge(_)
        ));
        let Missing::NamedAction(args) = req.missing(&schemas()).unwrap() else {
            panic!("Expected a named action for {task}");
        };
        assert_eq!(args, expected);
        assert!(req.missing(&schemas()).is_err());
        assert!(!req.observed);
    }
    let mut disconnected = request(PRESS, &apps()).unwrap();
    assert!(matches!(
        disconnected.missing(&schemas()).unwrap(),
        Missing::Nudge(_)
    ));
    assert!(disconnected.missing(&[]).is_err());
    assert!(!disconnected.observed);
}

#[test]
fn a_named_press_uses_the_approved_inspection_and_cannot_repeat_after_success() {
    let event = |kind: &str, payload: Value| json!({"ts":crate::now(),"type":kind, "task_id":"inspect-task", "session_id":"notebook-session", "payload":payload});
    let inspect = json!({"action":"inspect","app":BUNDLE});
    let events = [
        event("agent.started", json!({"native":true})),
        event(
            "tool.started",
            json!({"tool":"bot_app","call_id":"inspect-call","arguments":inspect}),
        ),
        event(
            "approval.requested",
            json!({"tool":"bot_app","id":"approval","arguments":inspect}),
        ),
        event(
            "approval.resolved",
            json!({"tool":"bot_app","call_id":"inspect-call","approved":true,"scope":"once"}),
        ),
        event(
            "tool.completed",
            json!({"tool":"bot_app","call_id":"inspect-call","success":true,"output":{
                "window":"Document", "controls":[
                    {"label":"Next","role":"AXButton","path":[0]},
                    {"label":"Mode","identifier":"Notebook.Mode","role":"AXButton","path":[2,3]}
                ]
            }}),
        ),
    ];

    let mut req = request(PRESS, &apps()).unwrap();
    assert!(matches!(
        req.missing(&schemas()).unwrap(),
        Missing::Nudge(_)
    ));
    let Missing::NamedAction(named) = req.missing(&schemas()).unwrap() else {
        panic!("The second missing response should offer the named control");
    };
    let arguments = command::resolve_named(&named, &apps(), &events).unwrap();
    assert_eq!(
        arguments,
        json!({
            "action":"press", "app":BUNDLE, "label":"Mode", "identifier":"Notebook.Mode",
            "role":"AXButton", "path":[2,3], "window":"Document"
        })
    );
    let press = ToolCall {
        id: "press-call".into(),
        name: "bot_app".into(),
        arguments,
    };
    req.check_action(&press).unwrap();
    assert!(!req.observed);
    assert!(req.record(&press, &receipt(&press)).unwrap());
    assert!(req.observed);
    assert!(req.check_action(&press).is_err());
}

#[test]
fn examples_conditions_and_compound_targets_never_offer_a_named_action() {
    for task in [
        "What happens if I press the Mode button in Notebook?",
        "Do not press the Mode button in Notebook",
        "When it is enabled, press the Mode button in Notebook",
        "Press the Mode button if enabled in Notebook",
        "Press Mode or Next in Notebook",
        "Press Mode and then Next in Notebook",
        "Press the Mode button in Notebook, then press Next",
        "Fill the \"Search\" field in Notebook with \"hello\" only if empty",
        "Example: Press the Mode button in Notebook",
    ] {
        if let Some(mut req) = request(task, &apps()) {
            assert!(
                matches!(req.missing(&schemas()), Ok(Missing::Nudge(_)) | Err(_)),
                "{task}"
            );
            assert!(req.missing(&schemas()).is_err(), "{task}");
        }
    }
    assert!(request(PRESS, &["org.example.Editor".into()]).is_none());
    let ambiguous = [BUNDLE.into(), "com.example.Notebook".into()];
    assert!(request(PRESS, &ambiguous).is_none());
    assert!(request(
        "Summarize this attachment.\n\nPress the Mode button in Notebook",
        &apps()
    )
    .is_none());
}

#[test]
fn a_press_receipt_must_match_the_requested_app_action_and_control() {
    let mut req = request(PRESS, &apps()).unwrap();
    let mut other_app = call("press", "Mode");
    other_app.arguments["app"] = json!("org.example.Editor");
    let mut wrong_tool = call("press", "Mode");
    wrong_tool.name = "other_tool".into();
    for wrong in [
        other_app,
        wrong_tool,
        call("fill", "Mode"),
        call("press", "Next"),
        call("keystroke", "Mode"),
        call("open_app", "Mode"),
        call("screenshot", "Mode"),
    ] {
        if wrong.name == "bot_app" {
            assert!(req.check_action(&wrong).is_err());
        }
        assert!(!req.record(&wrong, &receipt(&wrong)).unwrap_or(false));
        assert!(!req.observed);
    }

    let selected = call("press", "Mode");
    assert!(req.check_action(&call("inspect", "")).is_ok());
    assert!(req.check_action(&selected).is_ok());
    let mut other_turn = receipt(&selected);
    other_turn.id = "different-call".into();
    assert!(req.record(&selected, &other_turn).is_err());
    assert!(!req.observed);
    for (key, value) in [
        ("performed", "inspect"),
        ("role", "AXTextArea"),
        ("label", "Next"),
    ] {
        let mut wrong_receipt = receipt(&selected);
        wrong_receipt.output[key] = json!(value);
        assert!(!req.record(&selected, &wrong_receipt).unwrap_or(false));
        assert!(!req.observed);
    }
    req.record(&selected, &receipt(&selected)).unwrap();
    assert!(req.observed);
    assert!(req.check_action(&selected).is_err());
}

#[test]
fn a_model_call_can_name_an_inspected_identifier_with_a_different_label() {
    let mut req = request("Press Seven in Notebook", &apps()).unwrap();
    let mut selected = call("press", "7");
    selected.arguments["identifier"] = json!("Seven");
    req.check_action(&selected).unwrap();
    assert!(req.record(&selected, &receipt(&selected)).unwrap());
    assert!(req.check_action(&selected).is_err());
}

#[test]
fn filling_a_field_requires_the_requested_text() {
    let mut req = request(FILL, &apps()).unwrap();
    let mut input = call("fill", "Search");
    input.arguments["text"] = json!("HELLO");
    assert!(req.check_action(&input).is_err());
    assert!(!req.record(&input, &receipt(&input)).unwrap_or(false));
    assert!(!req.observed);
    input.arguments["text"] = json!("hello");
    assert!(req.check_action(&input).is_ok());
    req.record(&input, &receipt(&input)).unwrap();
    assert!(req.observed);
}

#[test]
fn a_denied_or_stale_action_never_counts_as_performed() {
    for reason in [
        "User denied the action",
        "The window changed. Inspect it again.",
    ] {
        let mut req = request(PRESS, &apps()).unwrap();
        let selected = call("press", "Mode");
        let mut failed = receipt(&selected);
        failed.success = false;
        failed.error = reason.into();
        assert!(req.record(&selected, &failed).is_err());
        assert!(!req.observed);
    }
}

#[test]
fn an_embedded_locator_with_trailing_instructions_cannot_nudge_an_action() {
    let args = call("press", "Mode").arguments;
    let request_text = format!("Use bot_app to press the Mode button in Notebook: {args}");
    for suffix in [
        ". Do not execute; explain only.",
        ". Stop after one successful fill.",
        ". Then press it again.",
    ] {
        assert!(request(&format!("{request_text}{suffix}"), &apps()).is_none());
    }
    for suffix in ["", ".", ". Stop after one successful press."] {
        let mut req = request(&format!("{request_text}{suffix}"), &apps()).unwrap();
        assert!(matches!(
            req.missing(&schemas()).unwrap(),
            Missing::Nudge(_)
        ));
        assert!(req.missing(&schemas()).is_err());
    }
}

#[test]
fn an_embedded_locator_constrains_evidence_and_only_nudges_the_model() {
    let selected = call("press", "Mode");
    let task = format!(
        "Use the bot_app tool, action press, on the connected Notebook Mode button. Use exactly the target from the inspection: {}. Stop after one successful press.",
        selected.arguments
    );
    let mut req = request(&task, &apps()).unwrap();
    assert!(matches!(
        req.missing(&schemas()).unwrap(),
        Missing::Nudge(_)
    ));
    for (key, value) in [
        ("path", json!([2, 1])),
        ("window", json!("Other draft")),
        ("role", json!("AXCheckBox")),
    ] {
        let mut wrong_control = call("press", "Mode");
        wrong_control.arguments[key] = value;
        assert!(req.check_action(&wrong_control).is_err());
        assert!(!req
            .record(&wrong_control, &receipt(&wrong_control))
            .unwrap_or(false));
        assert!(!req.observed);
    }
    req.record(&selected, &receipt(&selected)).unwrap();
    assert!(req.observed);
}
