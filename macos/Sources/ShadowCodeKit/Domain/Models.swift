import Foundation

public func newID() -> String { UUID().uuidString.lowercased().replacingOccurrences(of: "-", with: "") }

// MARK: - Agents

/// The agents ShadowCode knows how to look for. Each keeps its own runtime, tools and
/// identity; ShadowCode connects to it through whatever interface it actually documents.
public enum AgentKind: String, Sendable, Codable, CaseIterable, Identifiable {
    case muse, hermes, dot, grok, openclaw
    case grokBot = "grokbot"
    case opencode
    case pi
    case goose
    case openinterpreter
    case nanobot
    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .muse: "Muse Code"
        case .hermes: "Hermes"
        case .dot: "DotBot"
        case .grok: "Grok Build"
        case .openclaw: "OpenClaw"
        case .grokBot: "Grok Bot"
        case .opencode: "OpenCode"
        case .pi: "Pi"
        case .goose: "goose"
        case .openinterpreter: "Open Interpreter"
        case .nanobot: "nanobot"
        }
    }

    public var publisher: String {
        switch self {
        case .muse: "Meta"
        case .hermes: "Nous Research"
        case .dot: "Steve Derico (open source)"
        case .grok: "xAI"
        case .openclaw: "OpenClaw project"
        case .grokBot: "xAI (your Grok app)"
        case .opencode: "Anomaly (open source, MIT)"
        case .pi: "Earendil (open source, MIT)"
        case .goose: "Agentic AI Foundation (open source, Apache-2.0)"
        case .openinterpreter: "Open Interpreter (open source, Apache-2.0)"
        case .nanobot: "HKUDS (open source, MIT)"
        }
    }

    public var summary: String {
        switch self {
        case .muse: "Meta's Muse Code coding agent, run through its `muse` command-line tool."
        case .hermes: "An open-source agent that plans, uses tools and remembers what it learns. It can think with a model on this Mac."
        case .dot: "Steve Derico's open-source agent harness (MIT) that can think with a model on this Mac."
        case .grok: "xAI's Grok Build coding agent (built on Cursor's agent SDK), run through its `grok` command-line tool."
        case .openclaw: "An open-source personal agent that runs its own gateway and can use local models."
        case .grokBot: "Your Grok app. ShadowCode starts a routine you create in it, and its result comes back to a folder on this Mac."
        case .opencode: "An open-source coding agent. In ShadowCode it thinks with the local model on this Mac."
        case .pi: "A minimal, extensible coding agent. In ShadowCode it thinks with the local model on this Mac."
        case .goose: "An open-source agent for code and everyday tasks. In ShadowCode it thinks with the local model on this Mac."
        case .openinterpreter: "An open-source coding agent built for low-cost and local models. In ShadowCode it thinks with the local model on this Mac."
        case .nanobot: "A lightweight open-source personal agent. In ShadowCode it thinks with the local model on this Mac and asks before every change."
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
    /// A private, normalized copy of a custom picture, relative to the data folder.
    public var avatarRef: String?
    /// What this agent is for in the user's words (shown under its name, given to the agent).
    public var role: String = ""
    /// Standing instructions and personality; affect future requests only.
    public var instructions: String = ""
    /// Accent from the accessible palette (`AgentAccent`), identity only, never status.
    public var accent: String?
    public var autonomy: Autonomy = .supervised
    /// Per-agent command permission; nil follows Settings › Permissions.
    public var allowCommands: Bool?

    public init(id: String = newID(), kind: AgentKind, name: String, executablePath: String, modelID: String?,
                state: AgentConnectionState, lastCheckAt: Date?, lastCheckSummary: String, createdAt: Date = .now,
                removedAt: Date? = nil, avatarRef: String? = nil) {
        self.id = id; self.kind = kind; self.name = name; self.executablePath = executablePath; self.modelID = modelID
        self.state = state; self.lastCheckAt = lastCheckAt; self.lastCheckSummary = lastCheckSummary; self.createdAt = createdAt
        self.removedAt = removedAt; self.avatarRef = avatarRef
    }

    public var isRemoved: Bool { removedAt != nil }
}

extension AgentKind {
    /// How this agent's commands reach the person once they are allowed. The only source for
    /// that sentence: every consent screen shows it, so none can promise more than another.
    public var commandRule: String {
        switch self {
        case .hermes:
            "Hermes asks before commands it considers dangerous. It runs other commands without asking, and a command can change files or use the network."
        case .openinterpreter:
            "Open Interpreter asks before each command outside its sandbox. Commands inside it run without asking, and can't change files or use the network."
        case .goose:
            "goose asks before every tool it uses, including commands. This setting doesn't change that."
        case .grok:
            "Grok Build decides when to ask, and ShadowCode shows you each request. This setting doesn't change that."
        case .grokBot:
            "Grok Bot follows the permissions you set in its own app. This setting doesn't change them."
        default:
            "\(displayName) asks before each command."
        }
    }
}

/// How much an agent may do without asking. Neither level approves anything by itself:
/// "always allow" grants are not offered.
public enum Autonomy: String, Sendable, Codable, CaseIterable {
    /// Asks first, as far as the agent supports it (see `explanation`); the user decides each request.
    case supervised
    /// Every request to change something is denied automatically and recorded.
    case readOnly = "read_only"

    public var label: String {
        switch self {
        case .supervised: "Supervised"
        case .readOnly: "Read only"
        }
    }

    /// What this level means for one kind of agent. `commandsAllowed` is the setting in force
    /// for it (its own, or the default in Settings › Permissions).
    public func explanation(for kind: AgentKind?, commandsAllowed: Bool) -> String {
        switch self {
        case .supervised:
            switch kind {
            case .hermes where commandsAllowed: "Asks you before it edits a file, but not before every command."
            case .openinterpreter: "Asks you before it changes a file or runs a command outside its sandbox. You decide each request."
            case .grok: "Shows you each request Grok Build makes. You decide each one."
            case .grokBot: "Works in its own app, with the permissions you set there. ShadowCode can't review what it does."
            default: "Asks you before it changes a file, runs a command or uses the network. You decide each request."
            }
        case .readOnly where kind == .grokBot:
            "Read only cannot limit what Grok Bot does in its own app. Check the routine’s permissions in Grok Bot before sending."
        case .readOnly:
            "ShadowCode denies change requests it receives and lists them in Activity. Check the agent’s own permissions for actions it can take independently."
        }
    }
}

/// Accent colors an agent may use (identity, never status). Names map to system colors in the app.
public enum AgentAccent: String, Sendable, CaseIterable {
    case blue, purple, pink, red, orange, yellow, green, teal, graphite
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

    /// Whether this is `folder`'s project, however the path is written: through a link, or with
    /// other capitals. A folder that is missing is compared by its path.
    public func isAt(_ folder: URL) -> Bool {
        if rootPath == folder.standardizedFileURL.path { return true }
        var mine = stat(), other = stat()
        return stat(rootPath, &mine) == 0 && stat(folder.path, &other) == 0 && mine.st_dev == other.st_dev && mine.st_ino == other.st_ino
    }

    /// The projects of `folder` among `all`. One with exactly this path wins: another may have been added through a
    /// link that leads somewhere else by now. It also needs no look at a drive, which may not answer.
    public static func projects(of folder: URL, among all: [Workspace], isAt: (Workspace, URL) -> Bool = { $0.isAt($1) }) -> Set<String> {
        let path = folder.standardizedFileURL.path, exact = all.filter { $0.rootPath == path }
        return Set((exact.isEmpty ? all.filter { isAt($0, folder) } : exact).map(\.id))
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
    /// What the room is for. Agents see it at the start of each session.
    public var objective: String
    /// Standing instructions for every agent in the room (affect future requests only).
    public var instructions: String
    /// Limits for this room's tasks; nil uses the Agents settings.
    public var budget: Budget?
    /// Position among pinned rooms (user order); nil when not pinned.
    public var pinOrder: Int?
    /// Archived rooms keep everything and are hidden from the room list until restored.
    public var archivedAt: Date?
    /// The last message or task in the room (for "recent" order).
    public var lastActivityAt: Date
    /// Bumped on every saved change, so an edit made from stale data is refused.
    public var revision: Int
    /// The branch the room shows and continues.
    public var activeBranchID: String = Branch.main

    public init(id: String = newID(), workspaceID: String, title: String, agentIDs: [String] = [], paused: Bool = false,
                createdAt: Date = .now, objective: String = "", instructions: String = "", budget: Budget? = nil,
                pinOrder: Int? = nil, archivedAt: Date? = nil, lastActivityAt: Date? = nil, revision: Int = 0) {
        self.id = id; self.workspaceID = workspaceID; self.title = title; self.agentIDs = agentIDs; self.paused = paused; self.createdAt = createdAt
        self.objective = objective; self.instructions = instructions; self.budget = budget; self.pinOrder = pinOrder
        self.archivedAt = archivedAt; self.lastActivityAt = lastActivityAt ?? createdAt; self.revision = revision
    }

    public var isPinned: Bool { pinOrder != nil }
    public var isArchived: Bool { archivedAt != nil }

    /// Sidebar order: pinned rooms in the user's order, then the rest by latest activity.
    public static func sidebarOrder(_ rooms: [Room]) -> [Room] {
        rooms.sorted { a, b in
            switch (a.pinOrder, b.pinOrder) {
            case let (x?, y?): return x != y ? x < y : a.id < b.id
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return a.lastActivityAt != b.lastActivityAt ? a.lastActivityAt > b.lastActivityAt : a.id < b.id
            }
        }
    }
}

/// A starting point for a new room: purpose, instructions and limits (never messages).
public struct RoomTemplate: Sendable, Codable, Identifiable, Equatable {
    public var id: String
    public var name: String
    public var objective: String
    public var instructions: String
    public var budget: Budget?
    /// Built-in templates ship with ShadowCode and can't be deleted.
    public var builtIn: Bool
    public var createdAt: Date

    public init(id: String = newID(), name: String, objective: String, instructions: String, budget: Budget? = nil,
                builtIn: Bool = false, createdAt: Date = .now) {
        self.id = id; self.name = name; self.objective = objective; self.instructions = instructions; self.budget = budget
        self.builtIn = builtIn; self.createdAt = createdAt
    }

    public static let builtIns: [RoomTemplate] = [
        RoomTemplate(id: "builtin.review", name: "Code review",
                     objective: "Review changes in this project and point out bugs, risks and missing tests.",
                     instructions: "Read before you suggest. Quote the file and line you mean. Don't change files unless asked.",
                     builtIn: true, createdAt: .distantPast),
        RoomTemplate(id: "builtin.bugfix", name: "Bug fix",
                     objective: "Find the cause of a bug, fix it with the smallest change, and show how it was checked.",
                     instructions: "Reproduce first. Explain the cause in one paragraph. Ask before changing files.",
                     builtIn: true, createdAt: .distantPast),
        RoomTemplate(id: "builtin.research", name: "Research",
                     objective: "Answer questions about this project and collect what was learned.",
                     instructions: "Say where each answer comes from. Mark guesses as guesses.",
                     builtIn: true, createdAt: .distantPast),
    ]
}

/// Text the user was writing in a room but hasn't sent. Stays on this Mac.
public struct Draft: Sendable, Codable, Equatable {
    public var roomID: String
    public var body: String
    /// Agents picked from the mention list (structured references, by agent ID).
    public var mentions: [String]
    /// Paths of the files attached so far. A file may have been moved or deleted since.
    public var attachments: [String]
    public var updatedAt: Date
    public init(roomID: String, body: String, mentions: [String] = [], attachments: [String] = [], updatedAt: Date = .now) {
        self.roomID = roomID; self.body = body; self.mentions = mentions; self.attachments = attachments; self.updatedAt = updatedAt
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

    public var agentID: String? {
        if case .agent(let id) = self { return id }
        return nil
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
    /// The conversation branch the message belongs to (`Branch.main` unless the user edited
    /// or regenerated something).
    public var branchID: String
    /// For an edited prompt or regenerated reply: the first version's ID. Stored messages are
    /// never changed; a revision is a new message on a new branch.
    public var revisionOf: String?
    /// Pinned by the user (a marker, not a change to the message).
    public var pinnedAt: Date?
    /// Agents addressed by structured @mention (IDs, not names).
    public var mentions: [String]

    public init(id: String = newID(), workspaceID: String, roomID: String, sender: Party, recipient: Party, correlationID: String,
                createdAt: Date = .now, contentType: ContentType = .markdown, body: String, artifactLinks: [String] = [],
                taskID: String? = nil, complete: Bool = true, branchID: String = Branch.main, revisionOf: String? = nil,
                pinnedAt: Date? = nil, mentions: [String] = []) {
        self.id = id; self.workspaceID = workspaceID; self.roomID = roomID; self.sender = sender; self.recipient = recipient
        self.correlationID = correlationID; self.createdAt = createdAt; self.contentType = contentType; self.body = body
        self.artifactLinks = artifactLinks; self.taskID = taskID; self.complete = complete; self.branchID = branchID
        self.revisionOf = revisionOf; self.pinnedAt = pinnedAt; self.mentions = mentions
    }

    /// The ID shared by every version of this message.
    public var revisionRoot: String { revisionOf ?? id }
}

/// A line of conversation that splits off when the user edits a prompt or regenerates a
/// reply. It shows its parent's messages up to `forkAfterMessageID`, then its own.
public struct Branch: Sendable, Codable, Identifiable, Equatable {
    public static let main = "main"
    public var id: String
    public var roomID: String
    public var parentID: String
    /// The last parent message included; nil when the branch starts from the beginning.
    public var forkAfterMessageID: String?
    public var createdAt: Date
    public var reason: String
    public init(id: String = newID(), roomID: String, parentID: String, forkAfterMessageID: String?, createdAt: Date = .now, reason: String) {
        self.id = id; self.roomID = roomID; self.parentID = parentID; self.forkAfterMessageID = forkAfterMessageID
        self.createdAt = createdAt; self.reason = reason
    }

    /// The messages a branch shows, in order. `all` is the room's messages in stored order.
    public static func transcript(_ branchID: String, branches: [String: Branch], all: [Message]) -> [Message] {
        var chain: [(id: String, cutoff: Int?)] = []
        var current = branchID
        var cutoff: Int? = nil  // index in `all` of the last message the child includes
        var seen = Set<String>()
        let index = Dictionary(all.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { a, _ in a })
        while seen.insert(current).inserted {
            chain.append((current, cutoff))
            guard current != main, let branch = branches[current] else { break }
            let fork = branch.forkAfterMessageID.flatMap { index[$0] } ?? -1
            cutoff = min(cutoff ?? Int.max, fork)
            current = branch.parentID
        }
        let limits = Dictionary(chain.map { ($0.id, $0.cutoff) }, uniquingKeysWith: { a, _ in a })
        return all.enumerated().filter { position, message in
            guard let entry = limits[message.branchID] else { return false }
            return entry.map { position <= $0 } ?? true
        }.map(\.element)
    }
}

/// A tool an agent used during a task, as the agent reported it (ACP tool_call updates).
public struct ToolCallRecord: Sendable, Codable, Identifiable, Equatable {
    public var id: Int64
    public var taskID: String
    public var roomID: String
    public var callID: String
    public var title: String
    public var kind: String
    public var status: String
    public var startedAt: Date
    public var updatedAt: Date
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
    /// The conversation branch the reply goes to.
    public var branchID: String = Branch.main
    /// For a regenerated reply: the first version of the reply this one revises.
    public var revisionOf: String?
    /// The agent's own plan for this task, as it last reported it (ACP `plan`). Progress is
    /// shown only from this: never estimated.
    public var plan: [PlanStep] = []
    /// When the user dismissed this failure from the Inbox (or retried it).
    public var attentionClearedAt: Date?

    /// Agent-reported progress: completed plan steps of all steps. Nil when the agent
    /// reported no plan.
    public var reportedProgress: (done: Int, total: Int)? {
        guard !plan.isEmpty else { return nil }
        return (plan.filter { $0.status == "completed" }.count, plan.count)
    }

    /// A failure the user hasn't seen to yet (Inbox "Needs attention").
    public var needsAttention: Bool { state == .failed && attentionClearedAt == nil }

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
    case edit, execute, read, fetch, document, other
    public var label: String {
        switch self {
        case .document: "Make a document"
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
    /// Without `oldText`: what is already there under this name and why it isn't shown. Nil for a new file.
    public var unshown: String?
    public var isNew: Bool { oldText == nil && unshown == nil }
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
    /// After this the request is denied automatically (the agent is told no).
    public var expiresAt: Date?

    public init(id: String, taskID: String, agentID: String, roomID: String, kind: ApprovalKind, title: String, detail: String,
                diffs: [FileDiff], options: [ApprovalOption], state: ApprovalState, createdAt: Date, decidedAt: Date? = nil,
                decision: String? = nil, expiresAt: Date? = nil) {
        self.id = id; self.taskID = taskID; self.agentID = agentID; self.roomID = roomID; self.kind = kind; self.title = title
        self.detail = detail; self.diffs = diffs; self.options = options; self.state = state; self.createdAt = createdAt
        self.decidedAt = decidedAt; self.decision = decision; self.expiresAt = expiresAt
    }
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
    case needsReview = "needs_review", reviewed, rejected, expired
    public var label: String {
        switch self {
        case .needsReview: "Awaiting review"
        case .reviewed: "Approved"
        case .rejected: "Rejected"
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
    /// Where it came from, when it came from a conversation.
    public var sourceRoomID: String?
    public var sourceMessageID: String?
    public var sourceTaskID: String?
    /// Increases with every saved change; earlier versions are kept (`MemoryVersion`).
    public var version = 1
    public var reviewedAt: Date?

    /// Shared with agents: approved by the user and not expired.
    public var isTrusted: Bool { reviewState == .reviewed && (expiresAt ?? .distantFuture) > .now }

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
    public init(id: Int, text: String, status: String) { self.id = id; self.text = text; self.status = status }
}

/// An earlier saved state of a memory record.
public struct MemoryVersion: Sendable, Codable, Equatable, Identifiable {
    public var memoryID: String
    public var version: Int
    public var title: String
    public var body: String
    public var kind: MemoryKind
    public var reviewState: ReviewState
    public var savedAt: Date
    public var change: String
    public var id: Int { version }
}

// MARK: - Model benchmarks

/// One measured run of a fixed prompt through the local model, with what it ran on.
public struct ModelBenchmark: Sendable, Codable, Identifiable, Equatable {
    public var id: Int64
    public var modelID: String
    public var at: Date
    /// Seconds to load the model for this run; nil when it was already loaded.
    public var loadSeconds: Double?
    public var promptTokens: Int
    public var promptTokensPerSecond: Double
    public var generatedTokens: Int
    public var generatedTokensPerSecond: Double
    /// Wall clock from request to complete reply.
    public var totalSeconds: Double
    /// Process memory of the runtime plus the model file, measured after the run.
    public var memoryBytes: Int64?
    /// Where the timings came from: "llama-server" (its own timings) or "wall clock".
    public var timingSource: String
    public var hardware: String
    public var settings: String
}
