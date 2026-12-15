import Foundation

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
    /// Environment connections (an external workspace host): lists projects and threads.
    public static let listsProjects = AdapterCapabilities(rawValue: 1 << 7)
    /// Environment connections: accepts a task delegated by a ShadowCode agent.
    public static let acceptsDelegation = AdapterCapabilities(rawValue: 1 << 8)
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

    public init(agentID: String, executable: URL, modelID: String?, profileDirectory: URL, gatewayBaseURL: URL?,
                gatewayToken: String?, contextLength: Int, allowCommands: Bool = false,
                home: URL = URL(fileURLWithPath: NSHomeDirectory())) {
        self.agentID = agentID; self.executable = executable; self.modelID = modelID; self.profileDirectory = profileDirectory
        self.gatewayBaseURL = gatewayBaseURL; self.gatewayToken = gatewayToken; self.contextLength = contextLength
        self.allowCommands = allowCommands; self.home = home
    }
}

/// Something an agent did or said during a turn.
public enum AgentEvent: Sendable, Equatable {
    case text(String)
    case thought(String)
    case toolCall(id: String, title: String, kind: String, status: String)
    case toolUpdate(id: String, status: String, text: String?)
    case plan([PlanStep])
    case usage(used: Int, size: Int)
    case permission(PermissionAsk)
    case finished(stopReason: String, inputTokens: Int, outputTokens: Int)
}

/// A request from the agent to do something consequential. The coordinator stores it,
/// shows the approval card and answers with one of `options`.
public struct PermissionAsk: Sendable, Equatable {
    public var requestID: String
    public var kind: ApprovalKind
    public var title: String
    public var detail: String
    public var diffs: [FileDiff]
    public var options: [ApprovalOption]
}

/// A live conversation with one agent.
public protocol AgentSession: Actor {
    /// Sends one prompt. Events stream until `.finished`, an error, or cancellation.
    func prompt(_ text: String) -> AsyncThrowingStream<AgentEvent, Error>
    /// Answers a `.permission` event. `optionID` nil means the request was withdrawn (deny).
    func answer(permission requestID: String, optionID: String?) async
    /// Stops the current turn. The agent decides how quickly it stops.
    func cancel() async
    /// Ends the session and stops the agent's process.
    func close() async
    var isAlive: Bool { get }
}

/// One kind of connection (Hermes, OpenClaw, …). Adapters never touch the database or
/// UI; the coordinator drives them.
public protocol AgentAdapter: Sendable {
    var kind: AgentKind { get }
    var role: ConnectionRole { get }
    var capabilities: AdapterCapabilities { get }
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
    public static func find(_ name: String, home: URL, extra: [String] = []) -> URL? {
        let directories = extra + [
            home.appendingPathComponent(".local/bin").path, "/opt/homebrew/bin", "/usr/local/bin",
            home.appendingPathComponent("bin").path,
        ]
        return directories.lazy.map { URL(fileURLWithPath: $0).appendingPathComponent(name) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    /// Runs `executable arguments` with a timeout and returns trimmed stdout, or nil.
    public static func output(_ executable: URL, _ arguments: [String], environment: [String: String],
                              timeout: Duration = .seconds(20)) async -> String? {
        guard let child = try? ManagedProcess(spec: LaunchSpec(executable: executable, arguments: arguments,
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
        let code = await child.waitForExit()
        timer.cancel()
        let text = await collector.value.trimmingCharacters(in: .whitespacesAndNewlines)
        return code == 0 ? text : nil
    }
}
