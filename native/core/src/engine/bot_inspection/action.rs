//! Identify a single requested control action. These arguments constrain model
//! calls and receipts. Only a direct imperative naming one control can be
//! resolved against an approved inspection if the model supplies no call.
use regex::Regex;
use serde_json::{json, Value};
use std::sync::LazyLock;

fn connected<'a>(name: &str, apps: &'a [String]) -> Option<&'a str> {
    let mut matches = apps.iter().filter(|id| {
        id.eq_ignore_ascii_case(name)
            || id
                .rsplit('.')
                .next()
                .is_some_and(|s| s.eq_ignore_ascii_case(name))
    });
    let bundle = matches.next()?;
    matches.next().is_none().then_some(bundle)
}

pub(super) fn requested(task: &str, apps: &[String]) -> Option<(Value, bool)> {
    if task.len() > 8_192 || task.contains(['\n', '\r']) {
        return None;
    }
    // A complete locator in a tool request is evidence about the intended
    // target. Its presence in prose gives no authority to call the tool.
    if let Some((intro, content)) = task.split_once('{') {
        let intro = intro.trim().to_ascii_lowercase();
        let intro = intro.strip_prefix("please ").unwrap_or(&intro);
        if !intro.starts_with("use bot_app ") && !intro.starts_with("use the bot_app ") {
            return None;
        }
        let words: Vec<_> = intro
            .split(|c: char| !c.is_ascii_alphanumeric() && c != '_')
            .collect();
        if words.iter().any(|w| {
            matches!(
                *w,
                "not" | "never" | "unless" | "example" | "hypothetically"
            )
        }) {
            return None;
        }
        let input = format!("{{{content}");
        let mut values = serde_json::Deserializer::from_str(&input).into_iter::<Value>();
        let mut args = values.next()?.ok()?;
        let action = args["action"].as_str()?;
        let suffix = input[values.byte_offset()..].trim_matches(|c: char| {
            c.is_whitespace() || matches!(c, '.' | ',' | ';' | ':' | '!' | '?')
        });
        // Trailing instructions can change or withdraw the requested action.
        if !suffix.is_empty()
            && !suffix.eq_ignore_ascii_case(&format!("stop after one successful {action}"))
        {
            return None;
        }
        if !matches!(action, "press" | "fill")
            || !words.contains(&action)
            || !args["label"].is_string()
            || (action == "fill" && !args["text"].is_string())
        {
            return None;
        }
        let app = connected(args["app"].as_str()?, apps)?;
        args["app"] = json!(app);
        return Some((args, false));
    }
    static INTRO: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?i)^(?:please\s+)?(?:use\s+(?:the\s+)?bot_app\s+(?:tool\s+)?to\s+)?").unwrap()
    });
    static PRESS: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(
            r#"(?ix)
            ^(?:press|click)\s+(?:the\s+)?
            (?:"([^"]+)"|([^"{}.!?]+?))(?:\s+(?:button|control))?
            \s+(?:in|on)\s+(?:the\s+)?(?:connected\s+)?([\w.-]+?)(?:\s+app)?$
        "#,
        )
        .unwrap()
    });
    static FILL: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(
            r#"(?ix)
            ^fill\s+(?:the\s+)?(?:"([^"]+)"|([^"{}.!?]+?))\s+(?:field|control)
            \s+(?:in|on)\s+(?:the\s+)?(?:connected\s+)?([\w.-]+)(?:\s+app)?
            \s+with\s+"([^"]*)"$
        "#,
        )
        .unwrap()
    });
    let task = task.trim().trim_end_matches('.');
    let intro = INTRO.find(task)?;
    let direct = matches!(
        intro.as_str().trim().to_ascii_lowercase().as_str(),
        "" | "please"
    );
    let task = &task[intro.end()..];
    let (action, captures) = if let Some(c) = PRESS.captures(task) {
        ("press", c)
    } else {
        ("fill", FILL.captures(task)?)
    };
    let bundle = connected(captures.get(3)?.as_str(), apps)?;
    let label = captures.get(1).or_else(|| captures.get(2))?.as_str().trim();
    if label.is_empty() {
        return None;
    }
    let mut args = json!({"app":bundle,"action":action,"label":label});
    if let Some(value) = captures.get(4) {
        args["text"] = json!(value.as_str());
    }
    // A quoted label is literal. Bare multi-word phrases could describe an
    // alternative, a condition or several controls; leave those to the model.
    let literal_name = captures.get(1).is_some()
        || label
            .chars()
            .all(|c| c.is_alphanumeric() || matches!(c, '_' | '-' | '.' | ':'));
    Some((args, direct && literal_name))
}

pub(super) fn matches(wanted: &Value, actual: &Value, named: bool) -> bool {
    let Some(wanted) = wanted.as_object() else {
        return false;
    };
    wanted.iter().all(|(key, value)| {
        actual.get(key) == Some(value)
            || (named && key == "label" && actual.get("identifier") == Some(value))
    })
}
