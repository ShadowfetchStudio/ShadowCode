import Foundation

/// The gateway route a plugin inside an agent calls before a tool changes something (used by
/// ShadowCode's OpenClaw guard; OpenClaw's own ACP bridge only relays shell-command approvals).
///
/// Request body: `{"sessionKey": "...", "tool": "edit", "params": {...}, "toolCallId": "..."}`.
/// Reply: `{"decision": "allow" | "deny", "reason": "..."}`. The request is authenticated
/// with the agent's own gateway token, so a plugin can only ask about its own agent.
public enum ToolApprovalRequest {
    public static let path = "/shadowcode/v1/tool-approval"
}

public enum ToolApprovalDecision: Sendable, Equatable {
    case allow
    case deny(String)

    public var json: JSONValue {
        switch self {
        case .allow: ["decision": "allow"]
        case .deny(let reason): ["decision": "deny", "reason": .string(reason)]
        }
    }

    public var isAllowed: Bool { self == .allow }
}
