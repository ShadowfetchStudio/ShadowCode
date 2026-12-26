import Foundation

/// Removes credentials from text before it is logged, stored as activity or shown in an
/// error. Matches high-confidence shapes only (provider keys, bearer tokens, private key
/// blocks, long values assigned to secret-looking names), so ordinary text stays readable.
/// Ported in spirit from the 2.x engine's `redaction.rs`.
public enum Redactor {
    public static let placeholder = "[redacted]"

    private static let patterns: [NSRegularExpression] = {
        let sources = [
            #"-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z ]*PRIVATE KEY-----"#,
            #"\b(?:sk|pk|rk)-(?:proj-|ant-|or-v1-|live-|test-)?[A-Za-z0-9_\-]{16,}"#,
            #"\bsc-(?:local|tools)-[A-Za-z0-9_\-]{12,}"#,
            #"\bxai-[A-Za-z0-9]{20,}"#,
            #"\bgh[pousr]_[A-Za-z0-9]{30,}"#,
            #"\bgithub_pat_[A-Za-z0-9_]{40,}"#,
            #"\bAKIA[0-9A-Z]{16}\b"#,
            #"\bAIza[0-9A-Za-z_\-]{30,}"#,
            #"\bhf_[A-Za-z0-9]{30,}"#,
            #"\bxox[abposr]-[A-Za-z0-9\-]{10,}"#,
            #"(?i)\bbearer\s+[A-Za-z0-9._\-~+/]{12,}=*"#,
            // Quoted values can contain spaces, punctuation and escaped quotes. If cut
            // mid-value, stop at the line boundary. Skip an existing bare placeholder.
            #"(?i)\b([A-Z0-9_]*(?:API[_-]?KEY|TOKEN|SECRET|PASSWORD|PASSWD|CREDENTIAL)[A-Z0-9_]*)["']?\s*[=:]\s*(?:"(?:\\[^\r\n]|[^"\\\r\n])*(?:"|(?:\\)?(?=[\r\n]|\z))|'(?:\\[^\r\n]|[^'\\\r\n])*(?:'|(?:\\)?(?=[\r\n]|\z))|(?!\[redacted\](?:[\s"',}\]]|$))(?:\[redacted\])?[^\s"',}\]]{8,})"#,
        ]
        return sources.compactMap { try? NSRegularExpression(pattern: $0) }
    }()

    public static func redact(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        var result = text
        for (index, pattern) in patterns.enumerated() {
            let range = NSRange(result.startIndex..., in: result)
            if index == patterns.count - 1 {
                // Keep the variable name so the line still explains itself.
                result = pattern.stringByReplacingMatches(in: result, range: range, withTemplate: "$1=\(placeholder)")
            } else {
                result = pattern.stringByReplacingMatches(in: result, range: range, withTemplate: placeholder)
            }
        }
        return result
    }

    /// Redacts and also removes values the caller knows are secret (for example a token
    /// this process generated), even when they match no pattern.
    public static func redact(_ text: String, knownSecrets: [String]) -> String {
        hide(knownSecrets, in: redact(text))
    }

    /// Replaces only these exact values. For text a person must read in full before deciding.
    static func hide(_ knownSecrets: [String], in text: String) -> String {
        var result = text
        for secret in knownSecrets where secret.count >= 8 {
            result = result.replacingOccurrences(of: secret, with: placeholder)
        }
        return result
    }
}
