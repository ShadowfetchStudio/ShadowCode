import Foundation

// ShadowBridge read model: what T3 Code's MCP tools return, decoded tolerantly. T3 Code is
// actively developed, so unknown fields are ignored and unknown status values are kept as
// text instead of failing the whole page (field names checked against T3 Code 0.1.16,
// packages/contracts/src/orchestratorMcp.ts, and recorded in Tests/Fixtures/t3).

/// A run's status as T3 Code reports it (`OrchestratorMcpThreadStatus`).
public enum T3RunStatus: Sendable, Equatable, Hashable, Codable {
    case idle, preparing, queued, starting, running, waiting, completed, interrupted, failed, cancelled, rolledBack
    case unknown(String)

    public init(_ raw: String) {
        switch raw {
        case "idle": self = .idle
        case "preparing": self = .preparing
        case "queued": self = .queued
        case "starting": self = .starting
        case "running": self = .running
        case "waiting": self = .waiting
        case "completed": self = .completed
        case "interrupted": self = .interrupted
        case "failed": self = .failed
        case "cancelled": self = .cancelled
        case "rolled_back": self = .rolledBack
        default: self = .unknown(raw)
        }
    }

    public var raw: String {
        switch self {
        case .idle: "idle"
        case .preparing: "preparing"
        case .queued: "queued"
        case .starting: "starting"
        case .running: "running"
        case .waiting: "waiting"
        case .completed: "completed"
        case .interrupted: "interrupted"
        case .failed: "failed"
        case .cancelled: "cancelled"
        case .rolledBack: "rolled_back"
        case .unknown(let raw): raw
        }
    }

    public init(from decoder: Decoder) throws { self.init(try decoder.singleValueContainer().decode(String.self)) }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(raw)
    }
}

/// How Mission Control groups a thread. Never colour alone: each phase has a word and a symbol.
public enum T3ThreadPhase: String, Sendable, Codable, CaseIterable {
    case needsInput, working, failed, done, stopped, idle

    public var label: String {
        switch self {
        case .needsInput: "Needs input"
        case .working: "Working"
        case .failed: "Failed"
        case .done: "Done"
        case .stopped: "Stopped"
        case .idle: "Idle"
        }
    }

    public var symbol: String {
        switch self {
        case .needsInput: "hand.raised.fill"
        case .working: "circle.dotted"
        case .failed: "exclamationmark.triangle.fill"
        case .done: "checkmark.circle.fill"
        case .stopped: "stop.circle"
        case .idle: "moon.zzz"
        }
    }

    /// Sort order in lists: what needs the person first.
    public var rank: Int {
        switch self {
        case .needsInput: 0
        case .working: 1
        case .failed: 2
        case .done: 3
        case .stopped: 4
        case .idle: 5
        }
    }

    public static func of(status: T3RunStatus, waitingForInput: Bool) -> T3ThreadPhase {
        if waitingForInput { return .needsInput }
        switch status {
        case .waiting: return .needsInput
        case .preparing, .queued, .starting, .running: return .working
        case .failed: return .failed
        case .completed: return .done
        case .interrupted, .cancelled, .rolledBack: return .stopped
        case .idle, .unknown: return .idle
        }
    }
}

public struct T3Project: Sendable, Equatable, Identifiable, Codable {
    public var id: String
    public var title: String
    public var workspaceRoot: String
    public var archived: Bool
    public var updatedAt: Date?

    public init(id: String, title: String, workspaceRoot: String, archived: Bool = false, updatedAt: Date? = nil) {
        self.id = id
        self.title = title
        self.workspaceRoot = workspaceRoot
        self.archived = archived
        self.updatedAt = updatedAt
    }

    init?(_ json: JSONValue) {
        guard let id = json["id"].string else { return nil }
        self.init(id: id, title: json["title"].string ?? id, workspaceRoot: json["workspaceRoot"].string ?? "",
                  archived: !(json["archivedAt"].isNull) || !(json["deletedAt"].isNull),
                  updatedAt: T3Date.parse(json["updatedAt"].string))
    }
}

public struct T3PullRequest: Sendable, Equatable, Codable, Hashable {
    public var url: String
    public var state: String?
    public var watching: Bool
}

/// One thread in T3 Code, as `t3_thread_list` / `t3_thread_read` describe it. `id` is T3's
/// thread ID, which ShadowCode keeps as the persistent external ID.
public struct T3Thread: Sendable, Equatable, Identifiable, Codable {
    public var id: String
    public var projectID: String
    public var title: String
    public var link: String?
    public var status: T3RunStatus
    public var waitingForInput: Bool
    public var providerInstanceID: String
    public var model: String
    public var runtimeMode: String
    public var latestRunID: String?
    public var parentThreadID: String?
    public var settled: Bool
    public var pullRequests: [T3PullRequest]
    public var openPullRequestCount: Int
    public var itemCount: Int
    public var createdBy: String
    public var createdAt: Date?
    public var updatedAt: Date?
    /// The thread's branch and worktree folder (only `t3_thread_read` reports them).
    public var branch: String?
    public var worktreePath: String?

    public var phase: T3ThreadPhase { .of(status: status, waitingForInput: waitingForInput) }

    public init(id: String, projectID: String, title: String, link: String? = nil, status: T3RunStatus,
                waitingForInput: Bool = false, providerInstanceID: String, model: String, runtimeMode: String = "",
                latestRunID: String? = nil, parentThreadID: String? = nil, settled: Bool = false,
                pullRequests: [T3PullRequest] = [], openPullRequestCount: Int = 0, itemCount: Int = 0,
                createdBy: String = "user", createdAt: Date? = nil, updatedAt: Date? = nil,
                branch: String? = nil, worktreePath: String? = nil) {
        self.id = id
        self.projectID = projectID
        self.title = title
        self.link = link
        self.status = status
        self.waitingForInput = waitingForInput
        self.providerInstanceID = providerInstanceID
        self.model = model
        self.runtimeMode = runtimeMode
        self.latestRunID = latestRunID
        self.parentThreadID = parentThreadID
        self.settled = settled
        self.pullRequests = pullRequests
        self.openPullRequestCount = openPullRequestCount
        self.itemCount = itemCount
        self.createdBy = createdBy
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.branch = branch
        self.worktreePath = worktreePath
    }

    init?(_ json: JSONValue) {
        guard let id = json["threadId"].string, let project = json["projectId"].string else { return nil }
        var pulls = (json["pullRequests"].array ?? []).compactMap { item -> T3PullRequest? in
            guard let url = item["url"].string else { return nil }
            return T3PullRequest(url: url, state: item["state"].string, watching: item["watching"].bool ?? false)
        }
        if pulls.isEmpty, let linked = json["linkedPullRequest"]["url"].string {
            pulls = [T3PullRequest(url: linked, state: nil, watching: false)]
        }
        self.init(id: id, projectID: project, title: json["title"].string ?? "Untitled thread",
                  link: json["link"].string, status: T3RunStatus(json["status"].string ?? "idle"),
                  waitingForInput: json["waitingForInput"].bool ?? ((json["pendingRequestCount"].int ?? 0) > 0),
                  providerInstanceID: json["providerInstanceId"].string ?? "", model: json["model"].string ?? "",
                  runtimeMode: json["runtimeMode"].string ?? "", latestRunID: json["latestRunId"].string,
                  parentThreadID: json["parentThreadId"].string, settled: json["settled"].bool ?? false,
                  pullRequests: pulls, openPullRequestCount: json["openPullRequestCount"].int ?? 0,
                  itemCount: json["itemCount"].int ?? 0, createdBy: json["createdBy"]["type"].string ?? "user",
                  createdAt: T3Date.parse(json["createdAt"].string), updatedAt: T3Date.parse(json["updatedAt"].string),
                  branch: json["branch"].string, worktreePath: json["worktreePath"].string)
    }

    /// "Claude · claude-opus-5-5": who works on the thread, as T3 names it.
    public var modelAssignment: String {
        [providerInstanceID, model].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// One entry of a thread's conversation or activity (`t3_thread_read` items).
public struct T3ThreadItem: Sendable, Equatable, Identifiable, Codable {
    public var id: String
    public var position: Int
    public var type: String
    public var status: String
    public var title: String?
    public var text: String
    public var truncated: Bool
    public var updatedAt: Date?

    init?(_ json: JSONValue) {
        guard let type = json["type"].string else { return nil }
        id = json["itemId"].string ?? "\(type)-\(json["position"].int ?? 0)"
        position = json["position"].int ?? 0
        self.type = type
        status = json["status"].string ?? ""
        title = json["title"].string
        text = json["text"].string ?? json["detail"].string ?? ""
        truncated = json["textTruncated"].bool ?? false
        updatedAt = T3Date.parse(json["updatedAt"].string)
    }

    /// A readable name for the item's kind.
    public var kindLabel: String {
        switch type {
        case "user_message": "Request"
        case "assistant_message": "Agent reply"
        case "command_execution": "Command"
        case "file_change": "File changes"
        case "approval_request": "Approval request"
        case "user_input_request": "Question"
        case "checkpoint": "Checkpoint"
        case "error": "Error"
        case "reasoning": "Reasoning"
        case "web_search": "Web search"
        case "file_search": "File search"
        case "todo_list": "Plan"
        case "subagent": "Subagent"
        default: type.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }
}

public struct T3Run: Sendable, Equatable, Codable, Identifiable {
    public var id: String
    public var ordinal: Int
    public var status: T3RunStatus
    public var providerInstanceID: String
    public var model: String
    public var requestedAt: Date?
    public var startedAt: Date?
    public var completedAt: Date?

    init?(_ json: JSONValue) {
        guard let id = json["runId"].string else { return nil }
        self.id = id
        ordinal = json["ordinal"].int ?? 0
        status = T3RunStatus(json["status"].string ?? "idle")
        providerInstanceID = json["providerInstanceId"].string ?? ""
        model = json["model"].string ?? ""
        requestedAt = T3Date.parse(json["requestedAt"].string)
        startedAt = T3Date.parse(json["startedAt"].string)
        completedAt = T3Date.parse(json["completedAt"].string)
    }
}

/// A thread opened in Mission Control: its header, recent runs and latest items.
public struct T3ThreadDetail: Sendable, Equatable {
    public var thread: T3Thread
    public var runs: [T3Run]
    public var items: [T3ThreadItem]
    public var hasMore: Bool

    init?(_ json: JSONValue) {
        guard let thread = T3Thread(json["thread"]) else { return nil }
        self.thread = thread
        runs = (json["recentRuns"].array ?? []).compactMap(T3Run.init)
        items = (json["items"].array ?? []).compactMap(T3ThreadItem.init).sorted { $0.position < $1.position }
        hasMore = json["hasMore"].bool ?? false
    }
}

/// A milestone from T3 Code's MCP Events extension (`io.modelcontextprotocol/events`).
public struct T3Milestone: Sendable, Equatable, Codable, Identifiable {
    /// T3's own milestone ID (stable across poll, stream and webhook delivery).
    public var id: String
    public var eventID: String
    public var type: String
    public var occurredAt: Date
    public var projectID: String?
    public var threadID: String?
    public var runID: String?
    /// run_settled: completed / failed / interrupted / cancelled.
    public var outcome: String?
    /// needs_input: user_input or approval.
    public var kind: String?
    public var requestID: String?
    public var actor: String?

    public init(id: String, eventID: String, type: String, occurredAt: Date, projectID: String?, threadID: String?,
                runID: String? = nil, outcome: String? = nil, kind: String? = nil, requestID: String? = nil, actor: String? = nil) {
        self.id = id
        self.eventID = eventID
        self.type = type
        self.occurredAt = occurredAt
        self.projectID = projectID
        self.threadID = threadID
        self.runID = runID
        self.outcome = outcome
        self.kind = kind
        self.requestID = requestID
        self.actor = actor
    }

    /// An event as `events/poll` or `notifications/events/event` carries it.
    init?(event: JSONValue) {
        let data = event["data"]
        guard let id = data["id"].string, let type = data["type"].string ?? event["name"].string else { return nil }
        self.init(id: id, eventID: event["eventId"].string ?? id, type: type,
                  occurredAt: T3Date.parse(data["occurredAt"].string ?? event["timestamp"].string) ?? .now,
                  projectID: data["projectId"].string, threadID: data["threadId"].string, runID: data["runId"].string,
                  outcome: data["outcome"].string, kind: data["kind"].string, requestID: data["requestId"].string,
                  actor: data["actor"]["label"].string ?? data["actor"]["id"].string ?? data["actor"]["type"].string)
    }

    public var summary: String {
        switch type {
        case "thread.run_settled": "Run \(outcome ?? "ended")"
        case "thread.needs_input": kind == "approval" ? "Waiting for an approval" : "Waiting for an answer"
        case "thread.input_resolved": "Input answered"
        default: type
        }
    }
}

enum T3Date {
    nonisolated(unsafe) private static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    nonisolated(unsafe) private static let plain: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
    private static let lock = NSLock()

    static func parse(_ text: String?) -> Date? {
        guard let text, !text.isEmpty else { return nil }
        return lock.withLock { fractional.date(from: text) ?? plain.date(from: text) }
    }
}
