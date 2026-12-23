import Foundation

/// goose (Agentic AI Foundation, Apache-2.0) through `goose-acp`, its dedicated Agent Client
/// Protocol server (verified against goose v1.63.0: crates/goose/src/acp/server.rs and
/// tool_calls/conversion.rs; docs guides/environment-variables.md, getting-started/providers.md,
/// managing-tools/goose-permissions.md).
///
/// goose defaults to Autonomous mode (no approvals). ShadowCode runs it with:
/// * `GOOSE_MODE=approve`: goose asks before every tool; each ask carries the tool's
///   arguments (`rawInput`: `path` + `content` for write, `path` + `before`/`after` for edit,
///   `command` for shell), which ShadowCode turns into the approval card and diff.
/// * `GOOSE_PATH_ROOT=<profile>/goose`: goose's config, data and state live in the profile,
///   never `~/.config/goose`. `GOOSE_DISABLE_KEYRING=1`: goose never touches the Keychain.
/// * The OpenAI provider pointed at the local gateway (`OPENAI_HOST`, `OPENAI_BASE_PATH`),
///   the gateway token as `OPENAI_API_KEY` (environment only). With a minimal environment
///   goose has no other provider's keys.
/// * No telemetry, no AI session naming (an extra model call).
/// * HTTP and HTTPS go to a closed loopback port (`proxyNames`), loopback excluded (`NO_PROXY`):
///   its `read_image` tool also loads web addresses, and
///   goose downloads the models.dev catalog at every start-up with no setting to stop it
///   (v1.63.0 `crates/goose/src/model_catalog.rs`). It falls back to its bundled catalog;
///   the gateway is plain HTTP on loopback and unaffected.
public struct GooseAdapter: AgentAdapter {
    public let kind = AgentKind.goose
    public let role = ConnectionRole.agent
    public let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .localModel]
    public let profile = AdapterProfile(transport: .acpStdio, sessionFeatures: [.load, .list, .fork],
                                        cancellation: .acpCancelNotification, auth: .none, locality: .local)
    public let runtimes: URL?
    let sharedFolders: [String]

    public init(runtimes: URL? = nil, sharedFolders: [String] = ExecutableSearch.sharedFolders) {
        self.runtimes = runtimes; self.sharedFolders = sharedFolders
    }

    public func detect(home: URL) async -> Detection {
        var extra: [String] = []
        if let runtimes, let release = RuntimeInstall.release(for: .goose) {
            extra.append(RuntimeInstall.root(.goose, runtimes: runtimes).appendingPathComponent(release.installedProgram)
                .deletingLastPathComponent().path)
        }
        guard let found = ExecutableSearch.find("goose-acp", home: home, extra: extra, sharedFolders: sharedFolders) else {
            return Detection(state: .notInstalled, installSteps: [
                "Choose Install: ShadowCode downloads goose's official ACP release, checks its published checksum and keeps it in its own folder. ShadowCode needs the `goose-acp` program; the goose desktop app alone isn't enough.",
            ])
        }
        return Detection(state: .ready, executable: found,
                         notes: ["ShadowCode runs goose with its own private settings in Manual Approval mode, so your goose configuration, extensions and keys are never used."])
    }

    public func explanation() -> AdapterExplanation {
        AdapterExplanation(
            whatItIs: "goose is an open-source agent from the Agentic AI Foundation. It reads code, edits files and runs commands.",
            whatShadowCodeDoes: [
                "Starts goose when a room needs it, with private settings separate from any goose you use yourself.",
                "Lets it think only with the local model on this Mac, through ShadowCode's private gateway.",
                "Runs it in Manual Approval mode: it asks before every tool it uses.",
            ],
            whatItCanDo: [
                "Read and search files after you allow it.",
                "Propose file changes. Each change shows you the diff and waits for your approval.",
            ],
            whatItCannotDo: [
                "Use a tool, change a file or run a command without asking you first.",
                "Use any cloud model, or your own goose extensions and keys.",
            ],
            costNote: "Free. goose runs on this Mac and uses the local model.")
    }

    /// Nothing listens on the discard port, so every web request that leaves this Mac fails at once.
    static let closedProxy = "http://127.0.0.1:9"

    static let proxyNames = ["HTTPS_PROXY", "https_proxy", "HTTP_PROXY", "http_proxy", "ALL_PROXY", "all_proxy"]

    func environment(_ config: ConnectionConfig) throws -> [String: String] {
        guard let base = config.gatewayBaseURL, let token = config.gatewayToken,
              var host = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            throw ShadowError.unavailable(reason: "The local model gateway isn't running.", nextStep: "Quit and reopen ShadowCode.")
        }
        let basePath = host.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        host.path = ""
        let root = config.profileDirectory.appendingPathComponent("goose", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        var environment = LaunchSpec.baseEnvironment(home: config.home.path, extraPath: [config.executable.deletingLastPathComponent().path])
        environment["GOOSE_PATH_ROOT"] = root.path
        environment["GOOSE_DISABLE_KEYRING"] = "1"
        environment["GOOSE_MODE"] = "approve"
        environment["GOOSE_PROVIDER"] = "openai"
        environment["GOOSE_MODEL"] = config.modelID ?? "local"
        environment["GOOSE_CONTEXT_LIMIT"] = String(config.contextLength)
        environment["GOOSE_TELEMETRY_ENABLED"] = "false"
        environment["GOOSE_DISABLE_SESSION_NAMING"] = "1"
        environment["OPENAI_HOST"] = host.string ?? "http://127.0.0.1"
        environment["OPENAI_BASE_PATH"] = (basePath.isEmpty ? "" : basePath + "/") + "chat/completions"
        environment["OPENAI_API_KEY"] = token
        environment["NO_COLOR"] = "1"
        for name in Self.proxyNames { environment[name] = Self.closedProxy }
        for name in ["NO_PROXY", "no_proxy"] { environment[name] = "127.0.0.1,localhost,::1" }
        return environment
    }

    public func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        let spec = LaunchSpec(executable: config.executable, arguments: ["--with-builtin", "developer"],
                              environment: try environment(config), workingDirectory: workingDirectory, grace: 5)
        return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory,
                                          stderrLog: config.profileDirectory.appendingPathComponent("shadowcode-acp.log"),
                                          knownSecrets: [config.gatewayToken ?? ""], changeNames: .goose)
    }

    public func check(_ config: ConnectionConfig) async -> HealthCheck {
        await ConnectionCheck.run(adapter: self, config: config)
    }
}
