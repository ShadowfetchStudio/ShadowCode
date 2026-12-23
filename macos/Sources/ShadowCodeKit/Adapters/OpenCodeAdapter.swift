import Foundation

/// OpenCode (Anomaly, MIT) through `opencode acp`, its official Agent Client Protocol
/// server (docs: services/site/src/docs/content/cli/acp.mdx at v2.5.1).
///
/// ShadowCode runs OpenCode with a private profile, never the person's own OpenCode setup:
/// * `XDG_*` folders inside the profile (config, data, auth, sessions, cache), so the
///   person's `~/.config/opencode` and saved provider logins are never read.
/// * `OPENCODE_CONFIG` names ShadowCode's config: one provider, `shadowcode`, the local
///   gateway (openai-compatible, its token passed in the environment, not written to disk);
///   a policy that denies every other provider; ask-before-edit and ask-before-shell rules.
/// * `OPENCODE_DISABLE_PROJECT_CONFIG=1`: a project's own `opencode.json` loads after the
///   global one and could relax those rules, so it is not loaded (AGENTS.md is still read).
/// * No model-catalog fetch, no OpenCode free cloud models, no update checks, and none of
///   the person's Claude Code files.
public struct OpenCodeAdapter: AgentAdapter {
    public let kind = AgentKind.opencode
    public let role = ConnectionRole.agent
    public let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .localModel]
    /// From cli/acp.mdx: loadSession, session list/resume/fork/close/delete, set_config_option.
    /// ShadowCode uses new, prompt and cancel.
    public let profile = AdapterProfile(transport: .acpStdio, sessionFeatures: [.load, .list, .resume, .fork],
                                        cancellation: .acpCancelNotification, auth: .none, locality: .local)
    /// `<data>/Runtimes`, where ShadowCode's own install of OpenCode goes.
    public let runtimes: URL?
    let sharedFolders: [String]

    public init(runtimes: URL? = nil, sharedFolders: [String] = ExecutableSearch.sharedFolders) {
        self.runtimes = runtimes; self.sharedFolders = sharedFolders
    }

    public static let providerID = "shadowcode"

    public func detect(home: URL) async -> Detection {
        var extra: [String] = []
        if let runtimes { extra.append(runtimes.appendingPathComponent("opencode/bin").path) }
        extra.append(home.appendingPathComponent(".opencode/bin").path)
        guard let found = ExecutableSearch.find("opencode", home: home, extra: extra, sharedFolders: sharedFolders) else {
            return Detection(state: .notInstalled, installSteps: [
                "Choose Install: ShadowCode downloads OpenCode's official release, checks its published checksum and keeps it in its own folder. Or install OpenCode yourself from opencode.ai, then choose Check Again.",
            ])
        }
        return Detection(state: .ready, executable: found,
                         notes: ["ShadowCode runs OpenCode with its own private settings, so your OpenCode configuration and sign-ins are never read or changed."])
    }

    public func explanation() -> AdapterExplanation {
        AdapterExplanation(
            whatItIs: "OpenCode is an open-source coding agent from Anomaly. It reads code, plans and edits files.",
            whatShadowCodeDoes: [
                "Starts OpenCode when a room needs it, with private settings separate from any OpenCode you use yourself.",
                "Lets it think only with the local model on this Mac, through ShadowCode's private gateway.",
            ],
            whatItCanDo: [
                "Read and search files in the room's project folder.",
                "Propose file changes. Each change shows you the diff and waits for your approval.",
            ],
            whatItCannotDo: [
                "Run commands unless you allow commands in Settings › Permissions; even then it asks first.",
                "Use any cloud model or browse the web.",
                "Use your project's own opencode.json (it could turn approvals off).",
            ],
            costNote: "Free. OpenCode runs on this Mac and uses the local model.")
    }

    /// The private config. Last matching permission rule wins; anything unmatched asks.
    func configuration(_ config: ConnectionConfig, base: URL) throws -> Data {
        let modelID = config.modelID ?? "local"
        let permissions: [JSONValue] = [
            ["action": "*", "resource": "*", "effect": "ask"],
            ["action": "read", "resource": "*", "effect": "allow"],
            ["action": "glob", "resource": "*", "effect": "allow"],
            ["action": "grep", "resource": "*", "effect": "allow"],
            ["action": "question", "resource": "*", "effect": "allow"],
            ["action": "edit", "resource": "*", "effect": "ask"],
            ["action": "shell", "resource": "*", "effect": config.allowCommands ? "ask" : "deny"],
            ["action": "webfetch", "resource": "*", "effect": "deny"],
            ["action": "websearch", "resource": "*", "effect": "deny"],
            ["action": "generate_image", "resource": "*", "effect": "deny"],
            ["action": "external_directory", "resource": "*", "effect": "ask"],
        ]
        let value: JSONValue = [
            "update": "disable",
            "model": .string("\(Self.providerID)/\(modelID)"),
            "providers": [
                .init(stringLiteral: Self.providerID): [
                    "name": "ShadowCode (this Mac)",
                    "env": ["SHADOWCODE_GATEWAY_KEY"],
                    "package": "@opencode/ai/providers/openai-compatible",
                    "settings": ["baseURL": .string(base.absoluteString)],
                    "models": [
                        .init(stringLiteral: modelID): [
                            "name": .string(modelID),
                            "limit": ["context": .number(Double(config.contextLength)), "output": 8_192],
                        ],
                    ],
                ],
            ],
            "policies": [
                ["action": "provider.use", "resource": "*", "effect": "deny"],
                ["action": "provider.use", "resource": .string(Self.providerID), "effect": "allow"],
            ],
            "permissions": .array(permissions),
        ]
        return try value.encoded()
    }

    func prepareProfile(_ config: ConnectionConfig) throws -> [String: String] {
        guard let base = config.gatewayBaseURL, let token = config.gatewayToken else {
            throw ShadowError.unavailable(reason: "The local model gateway isn't running.", nextStep: "Quit and reopen ShadowCode.")
        }
        let manager = FileManager.default
        try manager.createDirectory(at: config.profileDirectory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let file = config.profileDirectory.appendingPathComponent("opencode.json")
        try configuration(config, base: base).write(to: file, options: .atomic)
        try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        var environment = LaunchSpec.baseEnvironment(home: config.home.path,
                                                     extraPath: [config.executable.deletingLastPathComponent().path])
        for (key, folder) in [("XDG_STATE_HOME", "xdg/state"), ("XDG_CACHE_HOME", "xdg/cache"),
                              ("XDG_CONFIG_HOME", "xdg/config"), ("XDG_DATA_HOME", "xdg/data")] {
            let url = config.profileDirectory.appendingPathComponent(folder, isDirectory: true)
            try manager.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            environment[key] = url.path
        }
        environment["OPENCODE_CONFIG"] = file.path
        environment["OPENCODE_CONFIG_DIR"] = config.profileDirectory.appendingPathComponent("xdg/config/opencode").path
        environment["OPENCODE_DISABLE_PROJECT_CONFIG"] = "1"
        environment["OPENCODE_DISABLE_MODELS_FETCH"] = "1"
        environment["OPENCODE_DISABLE_FREE_MODELS"] = "1"
        environment["OPENCODE_DISABLE_AUTOUPDATE"] = "1"
        environment["OPENCODE_DISABLE_CLAUDE_CODE"] = "1"
        environment["OPENCODE_CLIENT"] = "shadowcode"
        environment["SHADOWCODE_GATEWAY_KEY"] = token
        environment["NO_COLOR"] = "1"
        return environment
    }

    public func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        let environment = try prepareProfile(config)
        let spec = LaunchSpec(executable: config.executable, arguments: ["acp"], environment: environment,
                              workingDirectory: workingDirectory, grace: 5)
        let log = config.profileDirectory.appendingPathComponent("shadowcode-acp.log")
        return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory, stderrLog: log,
                                          knownSecrets: [config.gatewayToken ?? ""], changeNames: .openCode)
    }

    public func check(_ config: ConnectionConfig) async -> HealthCheck {
        await ConnectionCheck.run(adapter: self, config: config)
    }
}
