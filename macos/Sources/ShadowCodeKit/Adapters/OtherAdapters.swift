import Foundation

/// Grok Build (xAI), a coding agent built on Cursor's agent SDK, reached through
/// `grok agent stdio` (ACP). It uses the user's own Grok account, so ShadowCode never
/// starts it on its own: the connection check runs only when the user presses Check
/// Connection after reading the cost note.
public struct GrokBuildAdapter: AgentAdapter {
    public let kind = AgentKind.grok
    public let role = ConnectionRole.agent
    /// No `.actionTools` yet: wired (it advertises HTTP MCP and openSession passes the server),
    /// but off until a live run with the tools after the owner's sign-in (KNOWN_ISSUES 49).
    public let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .plans, .usesAccount]
    /// From Grok Build 1.0.112's own `initialize` answer (observed 2026-12-15): ACP v1,
    /// loadSession plus session list/resume/close, one auth method (`grok.com`, browser sign-in
    /// started by `grok login`). Fork and model switching are not advertised. Live-verified
    /// 2026-12-15 09:36 EST after the owner's `grok login`: handshake and one synthetic reply
    /// passed (see TEST_HISTORY).
    public let profile = AdapterProfile(transport: .acpStdio, sessionFeatures: [.load, .list, .resume],
                                        cancellation: .acpCancelNotification, auth: .terminalLogin, locality: .remote)
    public init() {}

    public func detect(home: URL) async -> Detection {
        let found = ExecutableSearch.find("grok", home: home, extra: [home.appendingPathComponent(".grok/bin").path])
        guard let found else {
            return Detection(state: .notInstalled, installSteps: ["Install Grok Build from xAI and sign in with `grok login` in Terminal, then choose Check Again."])
        }
        return Detection(state: .ready, executable: found,
                         notes: ["Grok Build signs in with your own account (`grok login` in Terminal). ShadowCode doesn't see or store that sign-in."])
    }

    public func explanation() -> AdapterExplanation {
        AdapterExplanation(
            whatItIs: "Grok Build is xAI's coding agent. It runs on this Mac and thinks with Grok models in xAI's cloud.",
            whatShadowCodeDoes: ["Starts `grok agent stdio` in the room's project folder.", "Shows its replies, plans and approval requests in the room."],
            whatItCanDo: ["Read and change files and run commands, asking first where Grok Build asks."],
            whatItCannotDo: ["Use the local model. Grok Build always uses xAI's cloud models."],
            costNote: "Uses your Grok account. Each message, including the connection check, counts toward your plan's usage or is billed by xAI.")
    }

    /// What Grok Build is given each time it starts, for its sign-in as for its work. HOME is
    /// where it keeps the sign-in and looks for it. PATH has its own folder and macOS's
    /// (`open`, which command-line programs use to open the browser, is in /usr/bin). Nothing
    /// else of ShadowCode's own environment is passed on.
    static func environment(executable: URL, home: URL) -> [String: String] {
        LaunchSpec.baseEnvironment(home: home.path, extraPath: [executable.deletingLastPathComponent().path])
    }

    /// Starts Grok Build's own sign-in, which opens the browser itself. ShadowCode doesn't see
    /// the credentials. Call only when the person asks.
    public static func startSignIn(_ executable: URL, home: URL) throws {
        let process = Process()
        process.executableURL = executable
        process.arguments = ["login"]
        process.environment = environment(executable: executable, home: home)
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
    }

    public func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        let environment = Self.environment(executable: config.executable, home: config.home)
        let spec = LaunchSpec(executable: config.executable, arguments: ["agent", "stdio"], environment: environment,
                              workingDirectory: workingDirectory)
        try FileManager.default.createDirectory(at: config.profileDirectory, withIntermediateDirectories: true)
        return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory,
                                          stderrLog: config.profileDirectory.appendingPathComponent("shadowcode-acp.log"),
                                          knownSecrets: [config.actionServer?.token ?? ""], actionServer: config.actionServer, changeNames: .grokBuild)
    }

    public func check(_ config: ConnectionConfig) async -> HealthCheck {
        await ConnectionCheck.run(adapter: self, config: config)
    }
}

/// An agent ShadowCode can find but not yet connect to. It says so plainly; nothing about
/// it is simulated.
public struct UnsupportedAdapter: AgentAdapter {
    public let kind: AgentKind
    public let role = ConnectionRole.agent
    public let capabilities: AdapterCapabilities = []
    public init(kind: AgentKind) { self.kind = kind }
    /// Muse Code: listed in the official ACP registry (muse-code 1.4.28; its ACP `initialize`
    /// answered in the 2026-12-14 compatibility check), so it will connect through the planned
    /// registry-based ACP adapter (ShadowACP); not in this release. OpenClaw: its own Gateway
    /// (M5). DotBot (github.com/stevederico/dotbot, MIT): adapter specified in
    /// output/shadowcode-plans/DOTBOT_SPEC.md, scheduled with ShadowACP.
    public var profile: AdapterProfile {
        switch kind {
        case .muse: AdapterProfile(transport: .acpStdio, cancellation: .processSignal, auth: .terminalLogin, locality: .remote,
                                   notConnectableReason: "Muse Code speaks the Agent Client Protocol; ShadowCode's general ACP connection (ShadowACP) that will connect it isn't in this release yet.")
        default: .unresearched
        }
    }

    public func detect(home: URL) async -> Detection {
        switch kind {
        case .muse:
            let found = ExecutableSearch.find("muse", home: home, extra: [home.appendingPathComponent(".muse/bin").path])
            let reason = "Muse Code is listed in the official Agent Client Protocol registry. ShadowCode will connect to it through its general ACP connection (ShadowACP), which is planned for a coming release."
            return Detection(state: found == nil ? .notInstalled : .unsupported(reason), executable: found,
                             installSteps: found == nil ? ["Meta documents this install command for Muse Code (run it yourself in Terminal if you want it): curl -fsSL https://dev.meta.ai/install.sh | bash",
                                                           "Then sign in with `muse login` and come back."] : [],
                             notes: (found == nil ? ["Even once it's installed, this version of ShadowCode can't connect to Muse Code yet. It speaks the Agent Client Protocol, and the connection that uses it (ShadowACP) comes in a later release."] : [])
                                + (FileManager.default.fileExists(atPath: "/Applications/Muse.app")
                                   ? ["The Muse app in your Applications folder is Meta's desktop app. It doesn't offer a way for other apps to connect."] : []))
        case .openclaw:
            let found = ExecutableSearch.find("openclaw", home: home, extra: [home.appendingPathComponent(".openclaw/bin").path])
            return Detection(state: found == nil ? .notInstalled : .unsupported("OpenClaw connects through its own Gateway, which ShadowCode doesn't start or manage yet. Hermes is the agent connected in this release."),
                             executable: found,
                             installSteps: found == nil ? ["Install OpenClaw (it needs Node.js 24), start its Gateway, then choose Check Again."] : [])
        case .dot:
            return Detection(state: .unsupported("DotBot arrives with ShadowACP, ShadowCode's general agent connection, in a coming release. It will think with this Mac's local model."))
        case .hermes, .grok, .grokBot, .opencode, .pi, .goose, .openinterpreter, .nanobot:
            return Detection(state: .notInstalled)
        }
    }

    public func explanation() -> AdapterExplanation {
        AdapterExplanation(whatItIs: kind.summary, whatShadowCodeDoes: [], whatItCanDo: [], whatItCannotDo: [],
                           costNote: "")
    }

    public func check(_ config: ConnectionConfig) async -> HealthCheck {
        HealthCheck(outcome: .failed, summary: "ShadowCode can't connect to \(kind.displayName) yet.", steps: [], reply: nil, duration: .zero)
    }

    public func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        throw ShadowError.unavailable(reason: "ShadowCode can't connect to \(kind.displayName) yet.", nextStep: nil)
    }
}

public enum AdapterRegistry {
    /// `runtimes` is where ShadowCode sets up agents it installs itself (OpenClaw).
    public static func adapter(for kind: AgentKind, runtimes: URL? = nil) -> any AgentAdapter {
        switch kind {
        case .hermes: HermesAdapter()
        case .grok: GrokBuildAdapter()
        case .openclaw: OpenClawAdapter(runtimes: runtimes)
        case .grokBot: GrokBotAdapter()
        case .opencode: OpenCodeAdapter(runtimes: runtimes)
        case .pi: PiAdapter(runtimes: runtimes)
        case .goose: GooseAdapter(runtimes: runtimes)
        case .openinterpreter: OpenInterpreterAdapter(runtimes: runtimes)
        case .nanobot: NanobotAdapter(runtimes: runtimes)
        case .muse, .dot: UnsupportedAdapter(kind: kind)
        }
    }
}
