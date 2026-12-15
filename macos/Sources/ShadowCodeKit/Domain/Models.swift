import Foundation

public func newID() -> String { UUID().uuidString.lowercased().replacingOccurrences(of: "-", with: "") }

// MARK: - Agents

/// The agents ShadowCode knows how to look for. Each keeps its own runtime, tools and
/// identity; ShadowCode connects to it through whatever interface it actually documents.
public enum AgentKind: String, Sendable, Codable, CaseIterable, Identifiable {
    case muse, hermes, dot, grok, openclaw
    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .muse: "Muse Code"
        case .hermes: "Hermes"
        case .dot: "Dot"
        case .grok: "Grok Build"
        case .openclaw: "OpenClaw"
        }
    }

    public var publisher: String {
        switch self {
        case .muse: "Meta"
        case .hermes: "Nous Research"
        case .dot: "Not identified yet"
        case .grok: "xAI"
        case .openclaw: "OpenClaw project"
        }
    }

    public var summary: String {
        switch self {
        case .muse: "Meta's Muse Code coding agent, run through its `muse` command-line tool."
        case .hermes: "An open-source agent that plans, uses tools and remembers what it learns. It can think with a model on this Mac."
        case .dot: "DotBot."
        case .grok: "xAI's Grok Build coding agent (built on Cursor's agent SDK), run through its `grok` command-line tool."
        case .openclaw: "An open-source personal agent that runs its own gateway and can use local models."
        }
    }
}

public enum AgentConnectionState: String, Sendable, Codable {
    case connected
    case needsAttention = "needs_attention"
    case disconnected
}

public struct AgentRecord: Sendable, Codable, Identifiable, Equatable {
    public var id: String
    public var kind: AgentKind
    public var name: String
    public var executablePath: String
    public var modelID: String?
    public var state: AgentConnectionState
    public var lastCheckAt: Date?
    public var lastCheckSummary: String
    public var createdAt: Date
    /// Set when the user removed the agent. The record stays as a tombstone so the room
    /// history it wrote keeps its name and picture; it is never listed as an agent again.
    public var removedAt: Date?
    /// A private, normalized copy of a custom picture, relative to the agent's folder.
    public var avatarRef: String?

    public init(id: String = newID(), kind: AgentKind, name: String, executablePath: String, modelID: String?,
                state: AgentConnectionState, lastCheckAt: Date?, lastCheckSummary: String, createdAt: Date = .now,
                removedAt: Date? = nil, avatarRef: String? = nil) {
        self.id = id; self.kind = kind; self.name = name; self.executablePath = executablePath; self.modelID = modelID
        self.state = state; self.lastCheckAt = lastCheckAt; self.lastCheckSummary = lastCheckSummary; self.createdAt = createdAt
        self.removedAt = removedAt; self.avatarRef = avatarRef
    }

    public var isRemoved: Bool { removedAt != nil }
}

// MARK: - Workspaces and rooms

public struct Workspace: Sendable, Codable, Identifiable, Equatable {
    public var id: String
    public var name: String
    /// The folder agents work in. Files outside it are never approved automatically.
    public var rootPath: String
    public var createdAt: Date
    public init(id: String = newID(), name: String, rootPath: String, createdAt: Date = .now) {
        self.id = id; self.name = name; self.rootPath = rootPath; self.createdAt = createdAt
    }
}

public struct Room: Sendable, Codable, Identifiable, Equatable {
    public var id: String
    public var workspaceID: String
    public var title: String
    public var agentIDs: [String]
    /// A paused room starts no new work; running replies finish or can be stopped.
    public var paused: Bool
    public var createdAt: Date
    public init(id: String = newID(), workspaceID: String, title: String, agentIDs: [String] = [], paused: Bool = false, createdAt: Date = .now) {
        self.id = id; self.workspaceID = workspaceID; self.title = title; self.agentIDs = agentIDs; self.paused = paused; self.createdAt = createdAt
    }
}

// MARK: - Messages

public enum Party: Sendable, Equatable, Hashable, Codable {
    case user
    case agent(String)
    case system
    case room(String)

    public var encoded: String {
        switch self {
        case .user: "user"
        case .agent(let id): "agent:\(id)"
        case .system: "system"
        case .room(let id): "room:\(id)"
        }
    }

    public init?(encoded: String) {
        if encoded == "user" { self = .user }
        else if encoded == "system" { self = .system }
        else if encoded.hasPrefix("agent:") { self = .agent(String(encoded.dropFirst(6))) }
        else if encoded.hasPrefix("room:") { self = .room(String(encoded.dropFirst(5))) }
        else { return nil }
    }
}

public enum ContentType: String, Sendable, Codable {
    case markdown
    case notice
    case error
}

/// Blueprint p8 message contract: workspace, sender, recipient or room, correlation ID,
/// timestamp, content type and optional artifact links.
public struct Message: Sendable, Codable, Identifiable, Equatable {
    public var id: String
    public var workspaceID: String
    public var roomID: String
    public var sender: Party
    public var recipient: Party
    public var correlationID: String
    public var createdAt: Date
    public var contentType: ContentType
    public var body: String
    public var artifactLinks: [String]
    public var taskID: String?
    /// False while an agent is still streaming this reply.
    public var complete: Bool

    public init(id: String = newID(), workspaceID: String, roomID: String, sender: Party, recipient: Party, correlationID: String,
                createdAt: Date = .now, contentType: ContentType = .markdown, body: String, artifactLinks: [String] = [],
                taskID: String? = nil, complete: Bool = true) {
        self.id = id; self.workspaceID = workspaceID; self.roomID = roomID; self.sender = sender; self.recipient = recipient
        self.correlationID = correlationID; self.createdAt = createdAt; self.contentType = contentType; self.body = body
        self.artifactLinks = artifactLinks; self.taskID = taskID; self.complete = complete
    }
}

// MARK: - Tasks

public enum TaskState: String, Sendable, Codable, CaseIterable {
    case queued
    case running
    case awaitingApproval = "awaiting_approval"
    case paused
    case succeeded
    case failed
    case cancelled

    public var isTerminal: Bool { [.succeeded, .failed, .cancelled].contains(self) }
    public var isActive: Bool { self == .running || self == .awaitingApproval }

    /// The only transitions the coordinator may make. Anything else is a bug and is refused.
    public func canMove(to next: TaskState) -> Bool {
        switch (self, next) {
        case (.queued, .running), (.queued, .paused), (.queued, .cancelled), (.queued, .failed): true
        case (.running, .awaitingApproval), (.running, .succeeded), (.running, .failed), (.running, .cancelled): true
        case (.awaitingApproval, .running), (.awaitingApproval, .failed), (.awaitingApproval, .cancelled): true
        case (.paused, .queued), (.paused, .cancelled), (.paused, .failed): true
        default: false
        }
    }

    public var label: String {
        switch self {
        case .queued: "Queued"
        case .running: "Running"
        case .awaitingApproval: "Waiting for approval"
        case .paused: "Paused"
        case .succeeded: "Done"
        case .failed: "Failed"
        case .cancelled: "Stopped"
        }
    }
}

public struct Budget: Sendable, Codable, Equatable {
    /// Agent turns: each prompt and each tool call counts as one.
    public var maxTurns: Int
    /// Model tokens (prompt + completion) as the agent reports them.
    public var maxTokens: Int
    /// Wall-clock limit in seconds.
    public var deadlineSeconds: Int
    public init(maxTurns: Int = 12, maxTokens: Int = 400_000, deadlineSeconds: Int = 900) {
        self.maxTurns = maxTurns; self.maxTokens = maxTokens; self.deadlineSeconds = deadlineSeconds
    }
    public static let standard = Budget()
}

/// Blueprint p8 task contract: owner, objective, constraints, expected output,
/// dependencies, budget and completion condition, with an observable state.
public struct TaskRecord: Sendable, Codable, Identifiable, Equatable {
    public var id: String
    public var workspaceID: String
    public var roomID: String
    public var ownerAgentID: String
    public var correlationID: String
    public var objective: String
    public var constraints: String
    public var expectedOutput: String
    public var dependencies: [String]
    public var budget: Budget
    public var completionCondition: String
    public var state: TaskState
    public var createdAt: Date
    public var updatedAt: Date
    /// Set, in the same transaction as the move to `running`, before the prompt is sent.
    public var dispatchedAt: Date?
    public var finishedAt: Date?
    public var turnsUsed: Int
    public var tokensUsed: Int
    public var resultSummary: String?
    public var failureReason: String?

    public init(id: String = newID(), workspaceID: String, roomID: String, ownerAgentID: String, correlationID: String,
                objective: String, constraints: String = "", expectedOutput: String = "A reply in the room.",
                dependencies: [String] = [], budget: Budget = .standard,
                completionCondition: String = "The agent ends its turn.", state: TaskState = .queued,
                createdAt: Date = .now) {
        self.id = id; self.workspaceID = workspaceID; self.roomID = roomID; self.ownerAgentID = ownerAgentID
        self.correlationID = correlationID; self.objective = objective; self.constraints = constraints
        self.expectedOutput = expectedOutput; self.dependencies = dependencies; self.budget = budget
        self.completionCondition = completionCondition; self.state = state; self.createdAt = createdAt
        self.updatedAt = createdAt; self.dispatchedAt = nil; self.finishedAt = nil; self.turnsUsed = 0; self.tokensUsed = 0
    }
}

public struct TaskTransition: Sendable, Codable, Equatable {
    public var taskID: String
    public var from: TaskState?
    public var to: TaskState
    public var at: Date
    public var reason: String
}

// MARK: - Approvals

public enum ApprovalKind: String, Sendable, Codable {
    case edit, execute, read, fetch, other
    public var label: String {
        switch self {
        case .edit: "Change a file"
        case .execute: "Run a command"
        case .read: "Read a file"
        case .fetch: "Use the network"
        case .other: "Use a tool"
        }
    }
}

public enum ApprovalState: String, Sendable, Codable {
    case pending, approved, denied, expired
}

public struct ApprovalOption: Sendable, Codable, Equatable, Identifiable {
    public var id: String
    public var kind: String
    public var name: String
    public init(id: String, kind: String, name: String) { self.id = id; self.kind = kind; self.name = name }
    public var allows: Bool { kind.hasPrefix("allow") }
}

public struct FileDiff: Sendable, Codable, Equatable {
    public var path: String
    public var oldText: String?
    public var newText: String
    public var insideWorkspace: Bool
}

public struct ApprovalRequest: Sendable, Codable, Identifiable, Equatable {
    public var id: String
    public var taskID: String
    public var agentID: String
    public var roomID: String
    public var kind: ApprovalKind
    public var title: String
    /// Command or explanation, redacted.
    public var detail: String
    public var diffs: [FileDiff]
    public var options: [ApprovalOption]
    public var state: ApprovalState
    public var createdAt: Date
    public var decidedAt: Date?
    public var decision: String?
}

// MARK: - Memory

public enum MemoryKind: String, Sendable, Codable, CaseIterable {
    case observation, hypothesis, tested, userApproved = "user_approved"
    public var label: String {
        switch self {
        case .observation: "Observation"
        case .hypothesis: "Hypothesis"
        case .tested: "Tested result"
        case .userApproved: "Approved decision"
        }
    }
}

public enum MemoryScope: String, Sendable, Codable {
    case workspace, agent
}

public enum ReviewState: String, Sendable, Codable, CaseIterable {
    case needsReview = "needs_review", reviewed, expired
    public var label: String {
        switch self {
        case .needsReview: "Needs review"
        case .reviewed: "Reviewed"
        case .expired: "Expired"
        }
    }
}

public enum Confidence: String, Sendable, Codable, CaseIterable {
    case low, medium, high
}

/// Workspace knowledge with provenance. Records from agents start as unreviewed
/// observations; only the user can mark something an approved decision.
public struct MemoryRecord: Sendable, Codable, Identifiable, Equatable {
    public var id: String
    public var workspaceID: String
    public var scope: MemoryScope
    public var agentID: String?
    public var kind: MemoryKind
    public var title: String
    public var body: String
    public var source: String
    public var confidence: Confidence
    public var reviewState: ReviewState
    public var createdAt: Date
    public var updatedAt: Date
    public var expiresAt: Date?

    public init(id: String = newID(), workspaceID: String, scope: MemoryScope = .workspace, agentID: String? = nil,
                kind: MemoryKind, title: String, body: String, source: String, confidence: Confidence = .medium,
                reviewState: ReviewState = .needsReview, createdAt: Date = .now, expiresAt: Date? = nil) {
        self.id = id; self.workspaceID = workspaceID; self.scope = scope; self.agentID = agentID; self.kind = kind
        self.title = title; self.body = body; self.source = source; self.confidence = confidence
        self.reviewState = reviewState; self.createdAt = createdAt; self.updatedAt = createdAt; self.expiresAt = expiresAt
    }
}

// MARK: - Activity

public struct ActivityEvent: Sendable, Codable, Identifiable, Equatable {
    public var id: Int64
    public var workspaceID: String?
    public var roomID: String?
    public var taskID: String?
    public var agentID: String?
    public var kind: String
    public var text: String
    public var at: Date
}

/// A plan an agent shared (ACP `plan` update), shown above the conversation.
public struct PlanStep: Sendable, Codable, Equatable, Identifiable {
    public var id: Int
    public var text: String
    public var status: String
}
