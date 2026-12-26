import Foundation

/// Hermes Agent (Nous Research) through `hermes acp`.
///
/// ShadowCode runs Hermes with a private profile (`HERMES_HOME` inside ShadowCode's data
/// folder), never the user's own `~/.hermes`. That profile points Hermes at the shared
/// local gateway with its own token (passed in the environment, not written to disk),
/// gives it file and planning tools only (no shell, web, browser or code execution unless
/// the user allows commands), and keeps Hermes asking before every file change.
public struct HermesAdapter: AgentAdapter {
    public let kind = AgentKind.hermes
    public let role = ConnectionRole.agent
    public let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .plans, .usage, .localModel, .actionTools]
    /// From hermes-agent 1.0.1 `acp_adapter/gateway_server.py`: it advertises loadSession and
    /// session fork/list/resume, and implements set_session_model. ShadowCode uses none of them
    /// yet (one session per room and agent, restarted on demand).
    public let profile = AdapterProfile(transport: .acpStdio, sessionFeatures: [.load, .list, .resume, .fork, .setModel],
                                        cancellation: .acpCancelNotification, auth: .none, locality: .both)

    public init() {}

    /// Hermes refreshes a model catalog from models.dev at start. With a local model it isn't
    /// needed (the context length is set here), so the profile points it at a closed local port
    /// and Hermes makes no request for it.
    static let offlineModelsDevURL = "http://127.0.0.1:9/models-dev-disabled.json"

    /// Hermes 1.0 starts a background "gateway" process for ACP sessions in its own session
    /// group, which outlives the session (it ends itself after `unmanaged_idle_exit_seconds`).
    /// ShadowCode stops it when it no longer needs Hermes, after checking that the recorded
    /// process really is this profile's Hermes gateway.
    public func cleanUp(profileDirectory: URL) async {
        let pidFile = profileDirectory.appendingPathComponent("gateway.pid")
        guard let data = try? Data(contentsOf: pidFile),
              let record = try? JSONValue.decode(data, limit: 64 * 1024),
              record["kind"].string == "hermes-gateway",
              let pidNumber = record["pid"].int, pidNumber > 1, pidNumber <= Int(Int32.max),
              let home = record["hermes_home"].string,
              URL(fileURLWithPath: home).standardizedFileURL.path == profileDirectory.standardizedFileURL.path
        else { return }
        let pid = pid_t(pidNumber)
        let arguments = ProcessArguments.of(pid)
        guard arguments.contains(where: { $0.hasSuffix("hermes_cli/main.py") || $0 == "hermes_cli.main" }),
              arguments.contains("gateway") else { return }
        kill(pid, SIGTERM)
        for _ in 0..<50 {
            if kill(pid, 0) != 0 { return }
            try? await Task.sleep(for: .milliseconds(100))
        }
        // A new process may have reused this PID during the grace period.
        guard ProcessArguments.of(pid) == arguments else { return }
        kill(pid, SIGKILL)
    }

    public func detect(home: URL) async -> Detection {
        let candidates = [
            ExecutableSearch.find("hermes", home: home),
            URL(fileURLWithPath: home.appendingPathComponent(".hermes/hermes-agent/.hermes/bin/hermes").path),
        ].compactMap { $0 }
        let install = [
            "Install Hermes Agent from Nous Research (hermes-agent.nousresearch.com), then come back and choose Check Again.",
            "If Hermes is installed somewhere else, choose Locate Hermes… and pick the `hermes` program.",
        ]
        guard let found = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0.path) }) else {
            return Detection(state: .notInstalled, installSteps: install)
        }
        return Detection(state: .ready, executable: found, notes: ["ShadowCode will use a separate Hermes profile, so your own Hermes settings, memories and keys are never read or changed."])
    }

    public func explanation() -> AdapterExplanation {
        AdapterExplanation(
            whatItIs: "Hermes is an open-source agent from Nous Research. It plans, uses tools and works through a task step by step.",
            whatShadowCodeDoes: [
                "Starts Hermes when a room needs it and stops it when you quit.",
                "Gives it its own profile inside ShadowCode, separate from any Hermes you use yourself.",
                "Lets it think with the local model on this Mac through ShadowCode's private gateway.",
            ],
            whatItCanDo: [
                "Read and search files, starting in the room's project folder. ShadowCode doesn't limit what it can read.",
                "Propose file changes. Each change shows you the diff and waits for your approval.",
                "Share a plan and its progress.",
                "Search Wikipedia, read a public web page or make a PDF document with ShadowCode's tools, asking you each time.",
            ],
            whatItCannotDo: [
                "Run commands or use its own web and other tools, unless you allow commands in Settings › Permissions. Even then, it asks only before commands it considers dangerous.",
                "Reach any cloud model. If the local model can't run, the task fails instead.",
            ],
            costNote: "Free. Hermes runs on this Mac and uses the local model.")
    }

    /// Writes the private profile. `tool_search` is off: with it, Hermes hid ShadowCode's tools
    /// behind a search step, and Qwen3 4B sometimes searched, missed them and said the tool
    /// didn't exist (UI run 2026-12-15); ShadowCode's tool set is small enough to show whole. The token is not stored here (it is passed as an
    /// environment variable at launch); the file has no secrets.
    func prepareProfile(_ config: ConnectionConfig) throws -> [String: String] {
        guard let base = config.gatewayBaseURL, let token = config.gatewayToken else {
            throw ShadowError.unavailable(reason: "The local model gateway isn't running.", nextStep: "Quit and reopen ShadowCode.")
        }
        let modelLine = config.modelID.map { "\n  default: \($0)" } ?? ""
        let manager = FileManager.default
        try manager.createDirectory(at: config.profileDirectory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let toolsets = config.allowCommands ? "[file, todo, terminal, no_mcp]" : "[file, todo, no_mcp]"
        let yaml = """
        # Written by ShadowCode. Changes here are replaced the next time ShadowCode starts Hermes.
        model:
          provider: custom
          base_url: \(base.absoluteString)\(modelLine)
          context_length: \(config.contextLength)
        platform_toolsets:
          acp: \(toolsets)
        tools:
          tool_search:
            enabled: "off"
        approvals:
          mode: manual
          timeout: 3600
        security:
          allow_private_urls: false
        gateway:
          unmanaged_idle_exit_seconds: 30
        plugins:
          auto_update_check_hours: 0
        updates:
          check: false
        models_dev:
          url: \(Self.offlineModelsDevURL)
        telemetry:
          shared_metrics:
            enabled: false
            send: false
        """
        let file = config.profileDirectory.appendingPathComponent("config.yaml")
        try Data(yaml.utf8).write(to: file, options: .atomic)
        try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        var environment = LaunchSpec.baseEnvironment(home: config.home.path,
                                                     extraPath: [config.executable.deletingLastPathComponent().path])
        environment["HERMES_HOME"] = config.profileDirectory.path
        // Hermes also keeps per-user state under the XDG folders (for example a cross-profile
        // gateway lock in ~/.local/state/hermes). Point them into the profile so ShadowCode's
        // Hermes never shares state with a Hermes the user runs themselves.
        for (key, folder) in [("XDG_STATE_HOME", "xdg/state"), ("XDG_CACHE_HOME", "xdg/cache"),
                              ("XDG_CONFIG_HOME", "xdg/config"), ("XDG_DATA_HOME", "xdg/data")] {
            let url = config.profileDirectory.appendingPathComponent(folder, isDirectory: true)
            try manager.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            environment[key] = url.path
        }
        environment["OPENAI_BASE_URL"] = base.absoluteString
        environment["OPENAI_API_KEY"] = token
        environment["PYTHONDONTWRITEBYTECODE"] = "1"
        environment["NO_COLOR"] = "1"
        return environment
    }

    public func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        let environment = try prepareProfile(config)
        let spec = LaunchSpec(executable: config.executable, arguments: ["acp"], environment: environment,
                              workingDirectory: workingDirectory, grace: 5)
        let log = config.profileDirectory.appendingPathComponent("shadowcode-acp.log")
        return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory, stderrLog: log,
                                          knownSecrets: [config.gatewayToken ?? "", config.actionServer?.token ?? ""],
                                          // hermes-agent 1.0.1 doesn't advertise mcpCapabilities but registers
                                          // HTTP servers from session/new (acp_adapter/server.py _attach_session_mcp).
                                          actionServer: config.actionServer, acceptsHTTPMCP: true,
                                          // It gives up on such a call after 30 s (gateway/session_local_mcp.py
                                          // `_configs`: timeout=30), so the card must be answered within that.
                                          actionCallLimit: .seconds(30))
    }

    public func check(_ config: ConnectionConfig) async -> HealthCheck {
        await ConnectionCheck.run(adapter: self, config: config)
    }
}

/// The real round trip every adapter's check uses: start, handshake, ask for a fixed
/// phrase, verify it came back, stop. Nothing is simulated; a failure says which step.
public enum ConnectionCheck {
    /// Why this isn't the agent that was asked for, when the program names itself as another one
    /// ShadowCode knows. Several agents start the same way, but each needs its own settings and limits.
    static func mistaken(_ session: any AgentSession, for kind: AgentKind) async -> String? {
        guard let name = await (session as? ACPSession)?.agentName.lowercased().filter(\.isLetter), !name.contains(kind.rawValue) else { return nil }
        let known: [AgentKind] = [.hermes, .openclaw, .opencode, .goose, .nanobot, .grok]
        guard let other = known.first(where: { name.contains($0.rawValue) }) else { return nil }
        return "That is \(other.displayName), not \(kind.displayName). Choose the \(kind.displayName) program."
    }

    public static let phrase = "ShadowCode connection check OK"

    /// Liveness and capability check without asking the model anything: start the agent,
    /// complete the protocol handshake, stop it. Costs nothing on any provider.
    public static func probe(adapter: some AgentAdapter, config: ConnectionConfig) async -> HealthCheck {
        let started = ContinuousClock.now
        let folder = config.profileDirectory.appendingPathComponent("check-workspace")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            let session = try await adapter.openSession(config, workingDirectory: folder)
            if let mistake = await mistaken(session, for: adapter.kind) {
                await session.close()
                throw ShadowError.processFailed(mistake)
            }
            var detail = "Started and completed the Agent Client Protocol handshake."
            if let acp = session as? ACPSession {
                let name = await acp.agentName, version = await acp.agentVersion
                if !name.isEmpty { detail = "\(name) \(version) answered the handshake." }
            }
            await session.close()
            return HealthCheck(outcome: .passed, summary: "\(adapter.kind.displayName) responded to ShadowCode.",
                               steps: [.init(name: "Start and handshake", passed: true, detail: detail)], reply: nil,
                               duration: ContinuousClock.now - started)
        } catch {
            return HealthCheck(outcome: .failed, summary: error.localizedDescription,
                               steps: [.init(name: "Start and handshake", passed: false, detail: error.localizedDescription)],
                               reply: nil, duration: ContinuousClock.now - started)
        }
    }

    public static func run(adapter: some AgentAdapter, config: ConnectionConfig) async -> HealthCheck {
        let started = ContinuousClock.now
        var steps: [HealthCheck.Step] = []
        let folder = config.profileDirectory.appendingPathComponent("check-workspace")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let session: any AgentSession
        do {
            session = try await adapter.openSession(config, workingDirectory: folder)
            if let mistake = await mistaken(session, for: adapter.kind) {
                await session.close()
                throw ShadowError.processFailed(mistake)
            }
            steps.append(.init(name: "Start \(adapter.kind.displayName)", passed: true, detail: "Started and opened a session."))
        } catch {
            steps.append(.init(name: "Start \(adapter.kind.displayName)", passed: false, detail: error.localizedDescription))
            return HealthCheck(outcome: .failed, summary: error.localizedDescription, steps: steps, reply: nil,
                               duration: ContinuousClock.now - started)
        }
        var reply = ""
        var assembler = ReplyAssembler()
        var failure: String?
        do {
            // An adapter may return a live session after quit cancelled the check.
            try Task.checkCancellation()
            let events = await session.prompt("Reply with exactly this sentence and nothing else, without using any tools: \(phrase)")
            for try await event in events {
                switch event {
                case .text(let text, let messageID): assembler.append(text, messageID: messageID); reply = assembler.text
                case .permission(let ask): _ = await session.answer(permission: ask.requestID, optionID: nil, gate: AnswerGate())
                default: break
                }
                if reply.count > 4_000 { break }
            }
        } catch {
            failure = error.localizedDescription
        }
        await session.close()
        let trimmed = reply.trimmingCharacters(in: .whitespacesAndNewlines)
        let matched = trimmed.localizedCaseInsensitiveContains(phrase)
        if let failure {
            steps.append(.init(name: "Get a reply", passed: false, detail: failure))
        } else {
            steps.append(.init(name: "Get a reply", passed: !trimmed.isEmpty, detail: trimmed.isEmpty ? "The agent replied with nothing." : "Received \(trimmed.count) characters."))
            steps.append(.init(name: "Check the reply", passed: matched, detail: matched ? "The reply contains the check phrase." : "The reply didn't contain the check phrase."))
        }
        let passed = failure == nil && matched
        return HealthCheck(outcome: passed ? .passed : .failed,
                           summary: passed ? (adapter.capabilities.contains(.localModel) ? "\(adapter.kind.displayName) answered through the local model."
                                                    : "\(adapter.kind.displayName) answered the check message.") : (failure ?? "The reply wasn't what ShadowCode asked for."),
                           steps: steps, reply: trimmed.isEmpty ? nil : String(trimmed.prefix(500)),
                           duration: ContinuousClock.now - started)
    }
}
