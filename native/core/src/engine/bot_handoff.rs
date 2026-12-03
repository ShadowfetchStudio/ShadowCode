//! Bind an explicit request addressed to a project peer to that peer's ID.
use anyhow::{ensure, Result};
use regex::Regex;
use std::sync::LazyLock;

use crate::store::Store;

pub(super) fn requested_peer(store: &Store, sid: &str, task: &str) -> Result<Option<String>> {
    static DIRECTIVE: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?i)^\s*(?:(?:can|could|would) you\s+)?(?:please\s+)?(?:send|message|tell|notify|ask|reply to|forward|hand off|use (?:the )?message_bot(?: tool)? to send)\s+").unwrap()
    });
    let line = task.trim().lines().next().unwrap_or_default();
    let Some(verb) = DIRECTIVE.find(line) else {
        return Ok(None);
    };
    let rest = line[verb.end()..].to_lowercase();
    // "Send <name> a message" and "Send a message to <name>".
    static MESSAGE: LazyLock<Regex> = LazyLock::new(|| {
        Regex::new(r"(?i)^(?:(?:a|an|the|this|that|my|another|short|quick|test|unique|following|exact)\s+)*(?:messages?|handoffs?|notes?|updates?|reply|this|it)\s+to\s+").unwrap()
    });
    let indirect = MESSAGE.find(&rest).map(|prefix| &rest[prefix.end()..]);
    let targets = indirect.into_iter().chain(std::iter::once(rest.as_str()));
    let peers = store.bot_peers(sid, -1)?;
    for target in targets {
        let target = ["the project bot ", "the bot ", "project bot ", "bot "]
            .iter()
            .find_map(|prefix| target.strip_prefix(prefix))
            .map(|name| name.strip_prefix("named ").unwrap_or(name))
            .unwrap_or(target)
            .trim_start_matches(['"', '\'', '@', '`']);
        let mut matches = Vec::new();
        for peer in &peers {
            for key in ["id", "name"] {
                let Some(label) = peer[key].as_str() else {
                    continue;
                };
                if let Some(tail) = target.strip_prefix(&label.to_lowercase()) {
                    if tail.starts_with(|c: char| c.is_alphanumeric() || matches!(c, '_' | '-')) {
                        continue;
                    }
                    matches.push((label.len(), key == "id", peer["id"].as_str().unwrap()));
                    break;
                }
            }
        }
        matches.sort_unstable_by_key(|(len, is_id, _)| std::cmp::Reverse((*len, *is_id)));
        if let Some((len, is_id, id)) = matches.first() {
            ensure!(
                matches.get(1).is_none_or(|m| m.0 != *len || *is_id),
                "Several bots have that name. Choose a bot ID from this project's roster"
            );
            return Ok(Some((*id).to_owned()));
        }
    }
    Ok(None)
}
