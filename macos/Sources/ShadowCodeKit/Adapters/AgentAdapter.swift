import Foundation
import Synchronization

/// What a connection can do, declared by its adapter and shown to the user before they
/// connect it. The coordinator only uses a capability that is declared.
public struct AdapterCapabilities: OptionSet, Sendable, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    /// Replies arrive while they are written.
    public static let streaming = AdapterCapabilities(rawValue: 1 << 0)
    /// Asks before consequential actions and waits for the answer.
    public static let approvals = AdapterCapabilities(rawValue: 1 << 1)
    /// A running turn can be stopped.
    public static let cancellation = AdapterCapabilities(rawValue: 1 << 2)
    /// Shares a step-by-step plan.
    public static let plans = AdapterCapabilities(rawValue: 1 << 3)
    /// Reports token usage.
    public static let usage = AdapterCapabilities(rawValue: 1 << 4)
    /// Can think with the shared local model (no account, no cost).
    public static let localModel = AdapterCapabilities(rawValue: 1 << 5)
    /// Uses the user's own cloud account, which may cost money.
    public static let usesAccount = AdapterCapabilities(rawValue: 1 << 6)
    /// Takes ShadowCode's own tools (web search, web pages, documents) as an MCP server in
    /// `session/new`, when the agent says it accepts HTTP MCP servers (D31).
    public static let actionTools = AdapterCapabilities(rawValue: 1 << 7)
    /// Environment connections (an external workspace host): lists projects and threads.
    public static let listsProjects = AdapterCapabilities(rawValue: 1 << 7)
    /// Environment connections: accepts a task delegated by a ShadowCode agent.
    public static let acceptsDelegation = AdapterCapabilities(rawValue: 1 << 8)
}

/// How a connection is reached and what it advertises, as data, so a new kind of connection
/// (a registry ACP agent, an MCP or REST assistant, a structured CLI, a bridge) plugs in by
/// declaring its profile; the coordinator never switches on transport or vendor.
public struct AdapterProfile: Sendable, Equatable {
    public enum Transport: String, Sendable, Codable, CaseIterable {
        /// A program ShadowCode starts and supervises, speaking its own protocol.
        case nativeProcess = "native_process"
        /// Agent Client Protocol (JSON-RPC 2.0) over the program's stdin/stdout.
        case acpStdio = "acp_stdio"
        /// Model Context Protocol server (stdio or HTTP).
        case mcp
        /// An HTTP API (local or remote).
        case rest
        /// A command-line tool with structured (JSON lines) output, one process per turn.
        case structuredCLI = "structured_cli"
        /// An external workspace host reached through a bridge (for example ShadowBridge).
        case bridge
        /// Not researched yet.
        case unknown
    }

    /// Session operations the agent advertises (ACP agentCapabilities / sessionCapabilities).
    public struct SessionFeatures: OptionSet, Sendable, Hashable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let load = SessionFeatures(rawValue: 1 << 0)
        public static let list = SessionFeatures(rawValue: 1 << 1)
        public static let resume = SessionFeatures(rawValue: 1 << 2)
        public static let fork = SessionFeatures(rawValue: 1 << 3)
        public static let setModel = SessionFeatures(rawValue: 1 << 4)
    }

    /// How a running turn is stopped. No stop method is assumed: ACP agents get the
    /// `session/cancel` notification, and process supervision ends the turn if they don't.
    public enum Cancellation: String, Sendable, Codable {
        case acpCancelNotification = "acp_cancel_notification"
        case processSignal = "process_signal"
        case httpRequest = "http_request"
        case none
    }

    public enum Auth: String, Sendable, Codable {
        /// The agent manages its own credentials (ShadowCode never sees them).
        case agentManaged = "agent_managed"
        /// The user signs in once in Terminal with the agent's own command.
        case terminalLogin = "terminal_login"
        /// A key in an environment variable, kept in the Keychain by ShadowCode.
        case environmentVariable = "environment_variable"
        case oauth
        case none
    }

    public enum Locality: String, Sendable, Codable {
        /// Thinks only with models on this Mac.
        case local
        /// Thinks with a remote service (may cost money).
        case remote
        case both
    }

    public var transport: Transport
    public var sessionFeatures: SessionFeatures
    public var cancellation: Cancellation
    public var auth: Auth
    public var locality: Locality
    /// Why this release can't open sessions with it although its transport is known; nil
    /// when it can.
    public var notConnectableReason: String?

    public init(transport: Transport, sessionFeatures: SessionFeatures = [], cancellation: Cancellation,
                auth: Auth, locality: Locality, notConnectableReason: String? = nil) {
        self.transport = transport; self.sessionFeatures = sessionFeatures; self.cancellation = cancellation
        self.auth = auth; self.locality = locality; self.notConnectableReason = notConnectableReason
    }

    public static let unresearched = AdapterProfile(transport: .unknown, cancellation: .none, auth: .none, locality: .remote)
}

/// The directive's support levels, shown beside an agent. `verified` is set only by a real
/// end-to-end reply check and carries its date; the live state (connected, needs attention)
/// is separate.
public enum SupportLevel: Sendable, Equatable {
    /// ShadowCode doesn't know yet how to connect to this agent.
    case researchRequired
    /// Supported by this release and not set up yet (found, or installable with shown steps).
    case available
    /// Set up, but no successful end-to-end check on record.
    case configured
    /// A real reply came back through ShadowCode on this date.
    case verified(Date)
    /// Was verified; its latest check failed.
    case degraded(String)
    /// Known not to be connectable (the reason is user-facing).
    case unsupported(String)

    /// Derives the level from what ShadowCode knows: the adapter's detection and the stored
    /// connection (if any). Never returns `verified` without a passing check date.
    public static func of(detection: Detection, record: AgentRecord?, profile: AdapterProfile) -> SupportLevel {
        if let record {
            switch record.state {
            case .connected:
                if let date = record.lastCheckAt { return .verified(date) }
                return .configured
            case .needsAttention, .disconnected:
                return record.lastCheckAt == nil ? .configured : .degraded(record.lastCheckSummary)
            }
        }
        if let reason = profile.notConnectableReason { return .unsupported(reason) }
        if profile.transport == .unknown {
            if case .unsupported(let reason) = detection.state { return .unsupported(reason) }
            return .researchRequired
        }
        switch detection.state {
        // Supported by this release: found, or installable with the shown steps.
        case .ready, .notInstalled: return .available
        case .unsupported(let reason): return .unsupported(reason)
        }
    }
}

/// An agent thinks and acts; an environment hosts projects and threads that agents can
/// watch and hand approved work to (for example a coding workspace reached over MCP).
/// Both are connections with the same lifecycle: detect, explain, check, connect.
public enum ConnectionRole: String, Sendable, Codable {
    case agent
    case environment
}

public struct Detection: Sendable, Equatable {
    public enum State: Sendable, Equatable {
        /// Found and ShadowCode can connect to it.
        case ready
        /// Found, but ShadowCode can't connect yet; the reason is user-facing.
        case unsupported(String)
        case notInstalled
    }
    public var state: State
    public var executable: URL?
    public var version: String?
    /// Plain steps the user can take, shown as written (commands are shown, never run).
    public var installSteps: [String]
    public var notes: [String]

    public init(state: State, executable: URL? = nil, version: String? = nil, installSteps: [String] = [], notes: [String] = []) {
        self.state = state; self.executable = executable; self.version = version
        self.installSteps = installSteps; self.notes = notes
    }
}

/// Step 2 of the Add Agent wizard: what the agent is and what connecting it means.
public struct AdapterExplanation: Sendable, Equatable {
    public var whatItIs: String
    public var whatShadowCodeDoes: [String]
    public var whatItCanDo: [String]
    public var whatItCannotDo: [String]
    public var costNote: String
}

public struct HealthCheck: Sendable, Equatable {
    public enum Outcome: Sendable, Equatable { case passed, failed }
    public var outcome: Outcome
    public var summary: String
    public var steps: [Step]
    public var reply: String?
    public var duration: Duration
    public struct Step: Sendable, Equatable {
        public var name: String
        public var passed: Bool
        public var detail: String
    }
}

/// Settings a connection needs to start a session.
public struct ConnectionConfig: Sendable {
    public var agentID: String
    public var executable: URL
    public var modelID: String?
    /// Private folder for this connection's own profile/state.
    public var profileDirectory: URL
    public var gatewayBaseURL: URL?
    public var gatewayToken: String?
    public var contextLength: Int
    /// Extra tool groups the user allowed in Settings › Permissions.
    public var allowCommands: Bool
    /// The HOME the agent runs with (the user's home; an isolated folder in tests).
    public var home: URL
    /// A secret the connection needs that the agent doesn't keep itself (Grok Bot's webhook
    /// key, read from the Keychain for each session). Never logged.
    public var credential: String?
    /// A remote address the connection uses instead of a local program (Grok Bot's routine
    /// webhook). Nil for agents that are programs on this Mac.
    public var endpoint: URL?
    /// The room the session serves, set when the coordinator opens a room session.
    public var roomTitle: String?
    /// ShadowCode's tool server for this session (room sessions of `.actionTools` adapters).
    public var actionServer: ActionServerEndpoint?

    public init(agentID: String, executable: URL, modelID: String?, profileDirectory: URL, gatewayBaseURL: URL?,
                gatewayToken: String?, contextLength: Int, allowCommands: Bool = false,
                home: URL = URL(fileURLWithPath: NSHomeDirectory()), credential: String? = nil, endpoint: URL? = nil) {
        self.agentID = agentID; self.executable = executable; self.modelID = modelID; self.profileDirectory = profileDirectory
        self.gatewayBaseURL = gatewayBaseURL; self.gatewayToken = gatewayToken; self.contextLength = contextLength
        self.allowCommands = allowCommands; self.home = home; self.credential = credential; self.endpoint = endpoint
    }
}

/// A request ShadowCode refuses itself, and what Activity and the room say about it.
public enum DeclinedRequest: Sendable, Equatable {
    case unclearChange(title: String)
    case blanketWriteAccess(folder: String)
    case unidentifiedTool
    case emptyCommand
    case commandsDisabled

    var log: String {
        switch self {
        case .unidentifiedTool: "Declined an unidentified tool request"
        case .emptyCommand: "Declined an empty command"
        case .commandsDisabled: "Declined because commands are off"
        case .unclearChange(let title): "Declined, because ShadowCode couldn't show the change: \(title)"
        case .blanketWriteAccess(let folder): "Declined: asked for blanket write access to \(folder)"
        }
    }

    func notice(agent name: String) -> String {
        let start = "ShadowCode declined a request from \(name) without asking you, because it "
        return switch self {
        case .unidentifiedTool: start + "couldn't match the request to a tool. Ask the agent to explain the action and try again."
        case .emptyCommand: start + "received an empty command. No command ran. Ask the agent to show the exact command."
        case .commandsDisabled: start + "has commands turned off. No command ran. Ask the agent for a solution without commands."
        case .unclearChange(let title): start + "couldn't show exactly what would change: \(title). That change was not made. Ask the agent for the file and the exact change."
        case .blanketWriteAccess(let folder): start + "also asked for write access to a whole folder: \(folder). That change was not made. Ask the agent for the specific change only."
        }
    }
}

/// Something an agent did or said during a turn.
public enum AgentEvent: Sendable, Equatable {
    /// Reply text. `messageID` is the agent's ACP `messageId` when it groups chunks into
    /// messages (see `ReplyAssembler`).
    case text(String, messageID: String? = nil)
    case thought(String)
    case toolCall(id: String, title: String, kind: String, status: String)
    case toolUpdate(id: String, status: String, text: String?)
    case plan([PlanStep])
    case usage(used: Int, size: Int)
    case permission(PermissionAsk)
    /// ShadowCode refused a request without a card.
    case declined(id: String, DeclinedRequest)
    case finished(stopReason: String, inputTokens: Int, outputTokens: Int)
}

/// A request from the agent to do something consequential. The coordinator stores it,
/// shows the approval card and answers with one of `options`.
public struct PermissionAsk: Sendable, Equatable {
    public var requestID: String
    public var kind: ApprovalKind
    /// Unredacted, for the waiting card only. `Store.openApproval` redacts the copy it keeps.
    public var title: String
    /// The text to store: credentials are replaced.
    public var detail: String
    public var diffs: [FileDiff]
    public var options: [ApprovalOption]
    /// The agent stops waiting after this long; the card expires sooner than the usual limit.
    public var expiresIn: Duration? = nil
    /// What the person decides on, beside the redacted `detail` that is stored. Kept in memory
    /// only while the card waits: never write it to the library, Activity, notifications or logs.
    public var liveDetail: LiveDetail? = nil
    /// Files the change touches without a diff of their own, such as where a file is moved to.
    var alsoNames: [String] = []
    /// When the agent asked. Its card can open later: a turn shows one card at a time.
    var made = Date.now
}

extension PermissionAsk {
    static let detailLimit = 20_000

    /// Builds a card from its full text. If that text can't be shown in full, only refusals are
    /// offered and the card says why. A change is judged by its diffs, so `text` may then be cut.
    /// `mustShow`: the text holds something that will run. `missing`: why there is nothing to read.
    /// `notes`: what ShadowCode itself says about the files, shown first. None of it may be cut.
    static func card(requestID: String, kind: ApprovalKind, title: String, notes: String = "", text: String, diffs: [FileDiff] = [],
                     options: [ApprovalOption], knownSecrets: [String] = [], mustShow: Bool? = nil, missing: String? = nil, alsoNames: [String] = []) -> PermissionAsk {
        let text = [notes, text].filter { !$0.isEmpty }.joined(separator: "\n")
        let shown = Redactor.hide(knownSecrets, in: text)
        var refusal = missing
        let tooLong = "This request is too long to show in full, so it can only be denied."
        if refusal == nil, Redactor.hide(knownSecrets, in: notes).count > detailLimit { refusal = tooLong }
        if refusal == nil, mustShow ?? diffs.isEmpty {
            if shown != text { refusal = "Part of this request holds one of ShadowCode's private keys, so it can only be denied." }
            if text.count > detailLimit { refusal = tooLong }
        }
        func fitted(_ text: String) -> String {
            let body = text.count > detailLimit ? text.prefix(detailLimit) + "\n…" : text
            return [refusal, body].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
        }
        let stored = Redactor.redact(shown)
        return PermissionAsk(requestID: requestID, kind: kind, title: Redactor.hide(knownSecrets, in: title), detail: fitted(stored), diffs: diffs,
                             options: refusal == nil ? options : options.filter { !$0.allows },
                             liveDetail: stored == shown && refusal == nil ? nil : LiveDetail(text: fitted(shown), isComplete: refusal == nil, denyReason: missing),
                             alsoNames: alsoNames)
    }
}

/// The full text of a request for its open card. Deliberately not `Codable`.
public struct LiveDetail: Sendable, Equatable {
    /// Values ShadowCode knows are secret are still replaced here.
    public var text: String
    /// False when part of the request can't be shown; such a request can only be denied.
    public var isComplete: Bool
    /// Why it can only be denied, when that is something else than text that can't be shown.
    var denyReason: String?
    public init(text: String, isComplete: Bool = true, denyReason: String? = nil) {
        self.text = text; self.isComplete = isComplete; self.denyReason = denyReason
    }
}

/// A live conversation with one agent.
public protocol AgentSession: Actor {
    /// Sends one prompt. Events stream until `.finished`, an error, or cancellation.
    func prompt(_ text: String) -> AsyncThrowingStream<AgentEvent, Error>
    /// Answers a `.permission` event. `optionID` nil means the request was withdrawn (deny).
    /// Write the answer through `gate`. True when the agent was given `optionID`; false when the
    /// gate had closed or the question was gone.
    func answer(permission requestID: String, optionID: String?, gate: AnswerGate) async -> Bool
    /// Given before the first prompt. Call it with the `requestID` of a question the agent stopped
    /// waiting for, so its card is taken down. Safe to call after the question was answered.
    func setWithdrawHandler(_ handler: @escaping @Sendable (String) async -> Void) async
    /// Stops the current turn. The agent decides how quickly it stops.
    func cancel() async
    /// Ends the session and stops the agent's process.
    func close() async
    var isAlive: Bool { get }
    /// The process ShadowCode started for this session (its tree is measured for memory).
    var rootProcessID: Int32? { get }
}

/// One turn's last word on approvals. Stop closes it at once, however busy the session is, and a
/// session writes its answer through it. So the agent was told yes before Stop, or never is.
public final class AnswerGate: Sendable {
    private let open = Mutex(true)

    public init() {}

    public var isOpen: Bool { open.withLock { $0 } }

    public func close() { open.withLock { $0 = false } }

    /// Calls `write` with the answer, or with nil once the gate is closed. Closing waits for it,
    /// so it must only hand the answer over. Returns whether `optionID` itself was handed over.
    func pass(_ optionID: String?, _ write: (String?) -> Bool) -> Bool {
        open.withLock { open in
            let allowed = open ? optionID : nil
            return write(allowed) && allowed != nil
        }
    }
}

extension AgentSession {
    public var rootProcessID: Int32? { nil }
    /// Sessions whose agent never withdraws a question need no handler. Not `async`: inside async
    /// code Swift would prefer an async default to a session's own plain method.
    public func setWithdrawHandler(_ handler: @escaping @Sendable (String) async -> Void) {}
}

/// One kind of connection (Hermes, OpenClaw, …). Adapters never touch the database or
/// UI; the coordinator drives them.
public protocol AgentAdapter: Sendable {
    var kind: AgentKind { get }
    var role: ConnectionRole { get }
    var capabilities: AdapterCapabilities { get }
    /// Transport, advertised session operations, cancellation style, auth and locality.
    var profile: AdapterProfile { get }
    /// Looks for the agent without running it (file checks only).
    func detect(home: URL) async -> Detection
    func explanation() -> AdapterExplanation
    /// A real round trip: start the agent, ask for a short reply, check it, stop it.
    func check(_ config: ConnectionConfig) async -> HealthCheck
    func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession
    /// Called after the last session of a connection closes (and at quit), to stop anything
    /// the agent started in the background on its own.
    func cleanUp(profileDirectory: URL) async
}

extension AgentAdapter {
    public func cleanUp(profileDirectory: URL) async {}
}

/// Environment connections add project and thread access on top of `AgentAdapter`.
/// None ships in this release; the type exists so one can be added without changing the
/// coordinator or the stored task contract (a delegated task is an ordinary task whose
/// owner is the environment connection).
public protocol EnvironmentConnection: AgentAdapter {
    func projects(_ config: ConnectionConfig) async throws -> [ExternalProject]
    func threads(_ config: ConnectionConfig, projectID: String) async throws -> [ExternalThread]
}

public struct ExternalProject: Sendable, Equatable, Identifiable {
    public var id: String
    public var name: String
}

public struct ExternalThread: Sendable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var state: String
}

/// Finds executables by name in the usual places, without a login shell.
public enum ExecutableSearch {
    /// Folders every account on this Mac shares: Homebrew's, and the usual one for programs
    /// installed by hand. A test leaves them out, so what is installed on the Mac that runs
    /// it doesn't change its result.
    public static let sharedFolders = ["/opt/homebrew/bin", "/usr/local/bin"]

    public static func find(_ name: String, home: URL, extra: [String] = [],
                            sharedFolders: [String] = ExecutableSearch.sharedFolders) -> URL? {
        let directories = extra + [home.appendingPathComponent(".local/bin").path] + sharedFolders
            + [home.appendingPathComponent("bin").path]
        return directories.lazy.map { URL(fileURLWithPath: $0).appendingPathComponent(name) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    /// Runs `executable arguments` with a timeout and returns trimmed stdout, or nil.
    public static func output(_ executable: URL, _ arguments: [String], environment: [String: String],
                              timeout: Duration = .seconds(20)) async -> String? {
        guard !Task.isCancelled, let child = try? ManagedProcess(spec: LaunchSpec(executable: executable, arguments: arguments,
                                                                 environment: environment, grace: 1)) else { return nil }
        child.closeInput()
        let collector = Task { () -> String in
            var lines: [String] = []
            for await line in child.lines { lines.append(String(decoding: line, as: UTF8.self)) }
            return lines.joined(separator: "\n")
        }
        let timer = Task {
            try? await Task.sleep(for: timeout)
            await child.stop()
        }
        return await withTaskCancellationHandler {
            let code = await child.waitForExit()
            timer.cancel()
            await timer.value
            let text = await collector.value.trimmingCharacters(in: .whitespacesAndNewlines)
            return code == 0 && !Task.isCancelled ? text : nil
        } onCancel: {
            // Wake the stop task immediately, even while the helper ignores EOF.
            timer.cancel()
            collector.cancel()
        }
    }
}
