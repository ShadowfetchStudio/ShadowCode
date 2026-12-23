import Foundation

/// Open Interpreter (Apache-2.0), the Rust agent built on Codex, through its app-server
/// (`<program> app-server`, a third session type beside ACP and Pi's RPC; see
/// `AppServerSession`). Verified against rust-v0.0.71: the schema its binary generates, its
/// docs (config-reference.md, providers.md, harness.md, permissions.md, sandbox.md) and live
/// runs with Qwen3 4B.
///
/// Its ACP mode can't be used: its permission requests carry neither the file, the diff nor
/// the command (D36). The app-server's do, with the change's path and diff sent just before.
///
/// ShadowCode runs it with:
/// * `CODEX_HOME` and `HOME` inside the profile, so its config, logins, sessions, history,
///   skills and shell start-up files are its own, never the person's `~/.codex` or
///   `~/.openinterpreter`, and a project's `.codex` config is never trusted.
/// * One provider, `shadowcode`: Chat Completions at the gateway, the token read from
///   `SHADOWCODE_GATEWAY_KEY` (environment only). The native harness (`harness = ""`): its
///   compatibility harnesses advertise `{input}` tools that their handlers then reject.
/// * A model catalog entry for the local model, so it gets the `apply_patch` tool (unknown
///   models get no edit tool) and the real context window.
/// * Approval policy `on-request` under a permission profile that lets its commands read
///   only the project (plus the system paths tools need), write nothing and use no network.
///   Every file change asks with its diff; a command that needs more asks with the exact
///   command line (declined without asking unless commands are allowed).
/// * No update check, analytics, feedback, history, hooks, memories, apps, plugins, web
///   search or subagents, and HTTPS closed (`HTTPS_PROXY` at a closed loopback port).
public struct OpenInterpreterAdapter: AgentAdapter {
    public let kind = AgentKind.openinterpreter
    public let role = ConnectionRole.agent
    public let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .localModel]
    public let profile = AdapterProfile(transport: .nativeProcess, cancellation: .processSignal, auth: .none, locality: .local)
    public let runtimes: URL?
    let sharedFolders: [String]

    public init(runtimes: URL? = nil, sharedFolders: [String] = ExecutableSearch.sharedFolders) {
        self.runtimes = runtimes; self.sharedFolders = sharedFolders
    }

    public static let providerID = "shadowcode"

    public func detect(home: URL) async -> Detection {
        var extra = [home.appendingPathComponent(".openinterpreter/bin").path]
        if let runtimes, let release = RuntimeInstall.release(for: .openinterpreter) {
            let program = RuntimeInstall.root(.openinterpreter, runtimes: runtimes).appendingPathComponent(release.installedProgram)
            if FileManager.default.isExecutableFile(atPath: program.path) {
                return Detection(state: .ready, executable: program, version: release.version, notes: Self.notes)
            }
            extra.append(program.deletingLastPathComponent().path)
        }
        guard let found = ExecutableSearch.find("interpreter", home: home, extra: extra, sharedFolders: sharedFolders) else {
            return Detection(state: .notInstalled, installSteps: [
                "Choose Install: ShadowCode downloads Open Interpreter's official release, checks its published checksum and keeps it in its own folder.",
            ])
        }
        return Detection(state: .ready, executable: found, notes: Self.notes)
    }

    static let notes = ["ShadowCode runs Open Interpreter with its own private settings and sandbox, so your Open Interpreter and Codex configuration, logins and history are never used."]

    public func explanation() -> AdapterExplanation {
        AdapterExplanation(
            whatItIs: "Open Interpreter is an open-source coding agent built for low-cost and local models. It reads code, edits files and runs commands.",
            whatShadowCodeDoes: [
                "Starts Open Interpreter when a room needs it, with private settings separate from any copy you use yourself.",
                "Lets it think only with the local model on this Mac, through ShadowCode's private gateway.",
                "Keeps its commands in a sandbox that can read the project folder but change nothing and reach no network.",
            ],
            whatItCanDo: [
                "Read and search files in the room's project folder.",
                "Propose file changes. Each change shows you the diff and waits for your approval.",
            ],
            whatItCannotDo: [
                "Change a file without your approval, or read outside the project folder.",
                "Run a command outside its sandbox unless you allow commands in Settings › Permissions; even then it asks first.",
                "Use any cloud model, or your own Open Interpreter or Codex settings and logins.",
            ],
            costNote: "Free. Open Interpreter runs on this Mac and uses the local model.")
    }

    /// Short instructions for a small local model: how to read, and the patch format.
    static let instructions = """
    You are a coding agent working in the user's project folder, shown in <environment_context>.
    Answer plain questions directly, without tools.

    To look at files, run read-only commands with exec_command (for example `cat calc.py`, `ls`, `rg pattern`). \
    Commands can read the project but can't change anything or use the network.

    To change files, call the apply_patch tool. The person reviews every change before it is applied. \
    Its input is a patch in this exact format:

    *** Begin Patch
    *** Update File: path/to/file.py
    @@
     unchanged line before the change
    -old line
    +new line
    *** End Patch

    Lines that stay the same start with a space, removed lines with -, added lines with +. \
    Copy the unchanged and removed lines exactly from the file, with their indentation. Don't write line numbers after @@. \
    To create a file use `*** Add File: path` and start every line with +. One apply_patch call can change several files.

    If a change is declined, don't try it again; say what you would have changed. Keep replies short.
    """

    static func tomlString(_ value: String) -> String {
        var escaped = ""
        for scalar in value.unicodeScalars {
            switch scalar {
            case "\\": escaped += "\\\\"
            case "\"": escaped += "\\\""
            case "\n": escaped += "\\n"
            case "\t": escaped += "\\t"
            default:
                if scalar.value < 0x20 || scalar.value == 0x7F { escaped += String(format: "\\u%04X", scalar.value) } else { escaped.unicodeScalars.append(scalar) }
            }
        }
        return "\"" + escaped + "\""
    }

    func config(_ config: ConnectionConfig, base: URL, catalog: URL) -> String {
        let model = config.modelID ?? "local"
        return """
        # Written by ShadowCode for this agent only. Changes are replaced on the next start.
        model = \(Self.tomlString(model))
        model_provider = "\(Self.providerID)"
        model_catalog_json = \(Self.tomlString(catalog.path))
        model_context_window = \(config.contextLength)
        harness = ""
        approval_policy = "on-request"
        approvals_reviewer = "user"
        default_permissions = "shadowcode"
        check_for_update_on_startup = false
        web_search = "disabled"
        allow_login_shell = false
        cli_auth_credentials_store = "file"
        mcp_oauth_credentials_store = "file"

        [analytics]
        enabled = false

        [feedback]
        enabled = false

        [history]
        persistence = "none"

        [features]
        multi_agent = false
        hooks = false
        memories = false
        apps = false
        plugins = false

        [model_providers.\(Self.providerID)]
        name = "ShadowCode local model"
        base_url = \(Self.tomlString(base.absoluteString))
        env_key = "SHADOWCODE_GATEWAY_KEY"
        wire_api = "chat"

        [permissions.shadowcode.filesystem]
        ":minimal" = "read"

        [permissions.shadowcode.filesystem.":workspace_roots"]
        "." = "read"

        [permissions.shadowcode.network]
        enabled = false

        """
    }

    /// The model's entry: apply_patch enabled (freeform, sent as `{input}` over Chat
    /// Completions), its context window, and ShadowCode's instructions.
    func catalog(_ config: ConnectionConfig) throws -> Data {
        let model = config.modelID ?? "local"
        let window = Double(config.contextLength)
        let entry: JSONValue = [
            "slug": .string(model), "display_name": .string(model), "description": "The local model, through ShadowCode",
            "base_instructions": .string(Self.instructions), "model_messages": .null,
            "apply_patch_tool_type": "freeform", "shell_type": "default", "web_search_tool_type": "text",
            "input_modalities": ["text"], "supports_image_detail_original": false,
            "truncation_policy": ["mode": "bytes", "limit": 10_000], "supports_parallel_tool_calls": false,
            "context_window": .number(window), "max_context_window": .number(window), "auto_compact_token_limit": .null,
            "default_reasoning_level": .null, "supported_reasoning_levels": [], "supports_reasoning_summaries": false,
            "supports_reasoning_summary_parameter": false, "default_reasoning_summary": "none",
            "support_verbosity": false, "default_verbosity": .null, "prefer_websockets": false, "use_responses_lite": false,
            "tool_mode": .null, "multi_agent_version": .null, "visibility": "list", "supported_in_api": true, "priority": 1,
            "upgrade": .null, "availability_nux": .null, "minimal_client_version": .null, "comp_hash": .null,
            "include_skills_usage_instructions": false, "include_apps_usage_instructions": false, "include_plugin_usage_instructions": false,
            "node_repl_auto_review_required": false, "node_repl_disabled": false, "auto_review_model_override": .null,
            "model_specialty": .null, "available_in_plans": [], "supports_search_tool": false, "default_service_tier": .null,
            "service_tiers": [], "additional_speed_tiers": [], "experimental_supported_tools": [],
        ]
        return try (["models": [entry]] as JSONValue).encoded()
    }

    func prepareProfile(_ config: ConnectionConfig) throws -> [String: String] {
        guard let base = config.gatewayBaseURL, let token = config.gatewayToken else {
            throw ShadowError.unavailable(reason: "The local model gateway isn't running.", nextStep: "Quit and reopen ShadowCode.")
        }
        let manager = FileManager.default
        let codexHome = config.profileDirectory.appendingPathComponent("codex", isDirectory: true)
        let home = config.profileDirectory.appendingPathComponent("home", isDirectory: true)
        for folder in [codexHome, home] {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }
        let catalogURL = codexHome.appendingPathComponent("shadowcode-models.json")
        let files: [(URL, Data)] = [
            (catalogURL, try catalog(config)),
            (codexHome.appendingPathComponent("config.toml"), Data(self.config(config, base: base, catalog: catalogURL).utf8)),
        ]
        for (url, data) in files {
            try data.write(to: url, options: .atomic)
            try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
        var environment = LaunchSpec.baseEnvironment(home: home.path, extraPath: [config.executable.deletingLastPathComponent().path])
        environment["CODEX_HOME"] = codexHome.path
        environment["SHADOWCODE_GATEWAY_KEY"] = token
        for name in ["HTTPS_PROXY", "https_proxy"] { environment[name] = GooseAdapter.closedProxy }
        for name in ["NO_PROXY", "no_proxy"] { environment[name] = "127.0.0.1,localhost,::1" }
        environment["NO_COLOR"] = "1"
        return environment
    }

    public func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        let spec = LaunchSpec(executable: config.executable, arguments: ["app-server"], environment: try prepareProfile(config),
                              workingDirectory: workingDirectory, grace: 5)
        return try await AppServerSession.start(spec: spec, workingDirectory: workingDirectory,
                                                stderrLog: config.profileDirectory.appendingPathComponent("shadowcode-app-server.log"),
                                                knownSecrets: [config.gatewayToken ?? ""], allowCommands: config.allowCommands)
    }

    public func check(_ config: ConnectionConfig) async -> HealthCheck {
        await ConnectionCheck.run(adapter: self, config: config)
    }
}
