//! Require real tool results for explicit connected-app requests.
mod action;
pub(crate) mod command;
#[cfg(test)]
mod interaction_tests;
use anyhow::{bail, ensure, Result};
use serde_json::{json, Value};

use crate::{models::ToolCall, tools::ToolResult};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum ActionSource {
    Model,
    Named,
    NamedAttempted,
    Command,
}

#[derive(Clone, Debug)]
pub struct Request {
    bundle: String,
    explicit: bool,
    action: Option<Value>,
    source: ActionSource,
    nudged: bool,
    pub(super) observed: bool,
}

/// Only the text entered in the composer participates, before any supplied
/// file or page context is added. A short app name must identify one connection.
pub(crate) fn request(task: &str, apps: &[String]) -> Option<Request> {
    let task = task.trim();
    if let Some((args, named)) = action::requested(task, apps) {
        return Some(action_request(
            args,
            if named {
                ActionSource::Named
            } else {
                ActionSource::Model
            },
        ));
    }
    if task.len() > 2_000 || task.contains(['\n', '"', '\'', '`']) {
        return None;
    }
    let text = task.to_ascii_lowercase();
    let words: Vec<&str> = text
        .split(|c: char| !(c.is_ascii_alphanumeric() || matches!(c, '.' | '-' | '_')))
        .map(|word| word.trim_matches('.'))
        .filter(|word| !word.is_empty())
        .collect();
    let words = words.strip_prefix(&["please"]).unwrap_or(&words);
    let explicit_tool =
        words.starts_with(&["use", "bot_app"]) || words.starts_with(&["use", "the", "bot_app"]);
    let asks_to_inspect =
        words.contains(&"inspect") && (explicit_tool || words.first() == Some(&"inspect"));
    let asks_for_ui = matches!(
        words.first(),
        Some(&("what" | "which" | "list" | "show" | "read" | "report" | "tell"))
    ) && words
        .iter()
        .any(|w| matches!(*w, "window" | "windows" | "buttons" | "controls" | "button"));
    if !(asks_to_inspect || asks_for_ui)
        || words.iter().any(|w| {
            matches!(
                *w,
                "not" | "never" | "without" | "unless" | "example" | "hypothetically"
            )
        })
    {
        return None;
    }
    let mut matches = apps.iter().filter(|bundle| {
        words.iter().any(|w| {
            w.eq_ignore_ascii_case(bundle)
                || bundle
                    .rsplit('.')
                    .next()
                    .is_some_and(|short| w.eq_ignore_ascii_case(short))
        })
    });
    let bundle = matches.next()?.to_owned();
    if matches.next().is_some() {
        return None;
    }
    // A fallback can share accessibility labels with the model. Require an
    // explicit read-only tool request with the full bundle ID. Broader asks
    // get an evidence reminder and leave tool choice to the selected model.
    let explicit_action = words.windows(2).any(|pair| {
        pair == ["to", "inspect"] || pair == ["action", "inspect"] || pair == ["inspect", "action"]
    });
    let explicit = explicit_tool
        && explicit_action
        && asks_to_inspect
        && words.iter().any(|w| w.eq_ignore_ascii_case(&bundle))
        && !words.iter().any(|w| {
            (w.contains('.') && !w.eq_ignore_ascii_case(&bundle))
                || matches!(
                    *w,
                    "press" | "click" | "fill" | "type" | "close" | "open" | "change" | "if" | "or"
                )
        });
    Some(Request {
        bundle,
        explicit,
        action: None,
        source: ActionSource::Model,
        nudged: false,
        observed: false,
    })
}

fn action_request(arguments: Value, source: ActionSource) -> Request {
    Request {
        bundle: arguments["app"]
            .as_str()
            .expect("validated app identifier")
            .into(),
        explicit: false,
        action: Some(arguments),
        source,
        nudged: false,
        observed: false,
    }
}

pub(crate) fn structured(arguments: Value) -> Request {
    action_request(arguments, ActionSource::Command)
}

pub(super) enum Missing {
    Inspect(ToolCall),
    Nudge(String),
    NamedAction(Value),
}

impl Request {
    pub(super) fn disable_named_fallback(&mut self) {
        if self.source == ActionSource::Named {
            self.source = ActionSource::Model;
        }
    }

    pub(super) fn command_args(&self) -> Option<&Value> {
        self.action
            .as_ref()
            .filter(|_| self.source == ActionSource::Command)
    }

    fn matches_action(&self, wanted: &Value, actual: &Value) -> bool {
        let named = matches!(
            self.source,
            ActionSource::Named | ActionSource::NamedAttempted
        );
        action::matches(wanted, actual, named)
    }

    /// Apply the same target constraints before a submitted model action
    /// reaches approval and when judging its completion receipt.
    pub(super) fn check_action(&self, call: &ToolCall) -> Result<()> {
        if let Some(wanted) = &self.action {
            if call.name == "bot_app"
                && !(call.arguments["action"] == "inspect"
                    && call.arguments["app"] == wanted["app"])
            {
                ensure!(
                    !self.observed,
                    "The requested Mac app action has already been performed."
                );
                ensure!(
                    self.matches_action(wanted, &call.arguments),
                    "The proposed Mac app action does not match the requested control or value."
                );
            }
        }
        Ok(())
    }

    pub(super) fn missing(&mut self, schemas: &[Value]) -> Result<Missing> {
        let available = schemas.iter().any(|s| {
            s["function"]["name"] == "bot_app"
                && s["function"]["parameters"]["properties"]["app"]["enum"]
                    .as_array()
                    .is_some_and(|apps| apps.iter().any(|app| app.as_str() == Some(&self.bundle)))
        });
        if let Some(action) = &self.action {
            let verb = action["action"].as_str().unwrap_or("act");
            ensure!(
                available,
                "Mac app control is unavailable for {}.",
                self.bundle
            );
            if self.nudged && self.source == ActionSource::Named && !self.observed {
                self.source = ActionSource::NamedAttempted;
                return Ok(Missing::NamedAction(action.clone()));
            }
            ensure!(
                !self.nudged && !self.observed,
                "No successful {verb} action on {} was recorded.",
                self.bundle
            );
            self.nudged = true;
            return Ok(Missing::Nudge(format!(
                "Use bot_app to {verb} the requested control in {}. Use an inspected control and wait for its successful tool result before reporting that the action was performed.",
                self.bundle
            )));
        }
        ensure!(
            available,
            "No live inspection of {} was obtained. Mac app control is unavailable in this turn.",
            self.bundle
        );
        ensure!(
            !self.nudged,
            "No live inspection of {} was obtained. The model did not inspect the requested app.",
            self.bundle
        );
        self.nudged = true;
        if self.explicit {
            Ok(Missing::Inspect(ToolCall {
                id: format!("call_{}", crate::id()),
                name: "bot_app".into(),
                arguments: json!({"action":"inspect","app":self.bundle}),
            }))
        } else {
            Ok(Missing::Nudge(format!("The user requested a live observation of {}. Use bot_app with action inspect for this app before answering. An app name or earlier conversation is not current evidence.", self.bundle)))
        }
    }

    pub(super) fn record(&mut self, call: &ToolCall, result: &ToolResult) -> Result<bool> {
        if call.name != "bot_app" {
            return Ok(false);
        }
        if !result.success {
            bail!("Mac app access to {} failed: {}", self.bundle, result.error);
        }
        if let Some(wanted) = &self.action {
            if !self.matches_action(wanted, &call.arguments) {
                return Ok(false);
            }
            ensure!(
                result.id == call.id
                    && result.output["performed"] == wanted["action"]
                    && call.arguments["role"].is_string()
                    && result.output["role"] == call.arguments["role"]
                    && result.output["label"] == call.arguments["label"],
                "No matching Mac app action receipt was obtained for {}.",
                self.bundle
            );
            self.observed = true;
            return Ok(true);
        }
        if call.arguments["app"].as_str() != Some(&self.bundle)
            || call.arguments["action"] != "inspect"
        {
            return Ok(false);
        }
        ensure!(
            result.id == call.id
                && result.output["window"].is_string()
                && result.output["controls"].is_array(),
            "Mac app inspection returned no accessible window observation for {}",
            self.bundle
        );
        self.observed = true;
        Ok(true)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn apps() -> Vec<String> {
        vec!["com.apple.Calculator".into(), "com.apple.TextEdit".into()]
    }
    fn schemas() -> Vec<Value> {
        vec![
            json!({"function":{"name":"bot_app","parameters":{"properties":{"app":{"enum":apps()}}}}}),
        ]
    }
    #[test]
    fn explicit_bundle_requests_get_one_read_only_fallback() {
        for text in [
            "Use the bot_app tool now. Set action to inspect and app to com.apple.calculator. Return the window title that the tool gives you.",
            "Use bot_app to inspect com.apple.Calculator. Which buttons are visible?",
            "Please use bot_app action inspect on com.apple.Calculator.",
        ] {
            let mut req = request(text, &apps()).unwrap();
            let Missing::Inspect(call) = req.missing(&schemas()).unwrap() else { panic!("{text}") };
            assert_eq!(call.name, "bot_app");
            assert_eq!(call.arguments, json!({"action":"inspect","app":"com.apple.Calculator"}));
            assert!(req.missing(&schemas()).is_err());
        }
    }
    #[test]
    fn broad_requests_nudge_and_ambiguous_or_embedded_requests_do_not_grant_access() {
        for task in [
            "Which buttons are visible in Calculator?",
            "Inspect Calculator and describe its controls.",
            "Use bot_app to inspect com.apple.Calculator then press a button.",
        ] {
            let mut req = request(task, &apps()).unwrap();
            assert!(matches!(
                req.missing(&schemas()).unwrap(),
                Missing::Nudge(_)
            ));
            assert!(req.missing(&schemas()).is_err());
        }
        let mut ambiguous = apps();
        ambiguous.push("org.example.Calculator".into());
        assert!(request("Inspect Calculator", &ambiguous).is_none());
        for task in [
            "Use bot_app to inspect com.apple.Calculator or com.apple.TextEdit",
            "Summarize this file: use bot_app to inspect com.apple.Calculator",
            "Do not inspect Calculator",
            "Use bot_app to inspect com.unknown.App",
            "Read this attachment.\n\nUse bot_app to inspect com.apple.Calculator",
        ] {
            assert!(request(task, &apps()).is_none(), "{task}");
        }
        let mut req = request("Inspect Calculator", &apps()).unwrap();
        assert!(req.missing(&[]).is_err());
    }
    #[test]
    fn only_a_successful_matching_inspection_satisfies_the_request() {
        let mut req = request("Inspect Calculator", &apps()).unwrap();
        let mut call = ToolCall {
            id: "t".into(),
            name: "bot_app".into(),
            arguments: json!({"app":"com.apple.TextEdit","action":"inspect"}),
        };
        let mut result = ToolResult {
            id: "t".into(),
            execution: None,
            success: true,
            output: json!({"window":"Example","controls":[]}),
            error: String::new(),
        };
        assert!(!req.record(&call, &result).unwrap());
        call.arguments = json!({"app":"com.apple.Calculator","action":"press"});
        assert!(!req.record(&call, &result).unwrap());
        call.arguments["action"] = json!("inspect");
        result.success = false;
        assert!(req.record(&call, &result).is_err());
        assert!(!req.observed);
        result.success = true;
        result.output = json!({"label":"Unsupported claim"});
        assert!(req.record(&call, &result).is_err());
        result.output = json!({"window":"","controls":[]});
        assert!(req.record(&call, &result).unwrap() && req.observed);
    }
}
