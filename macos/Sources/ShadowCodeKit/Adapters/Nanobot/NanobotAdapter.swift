import Foundation

/// nanobot (MIT, HKUDS) over its ACP server, with ShadowCode's approval gate (D39).
///
/// nanobot's own ACP server (0.5.1, `nanobot/acp/agent.py`) never asks before a tool runs, so
/// ShadowCode never starts `nanobot acp` directly. It runs `NanobotGate` with nanobot's Python
/// instead: the gate starts the same ACP server after routing every tool call through itself.
/// Only read-only tools inside the project run unasked; writes and patches ask with the whole
/// file before and after, commands ask with the exact command line (refused when commands are
/// off), and every other tool, including tools a later nanobot adds and MCP tools, is refused.
/// If the gate can't attach to nanobot, nanobot doesn't start.
///
/// ShadowCode also runs it with:
/// * `HOME` and the config in the profile (`<profile>/nanobot/config.json`, data beside it),
///   never the person's `~/.nanobot`; nanobot's memory store in the profile, not the project.
/// * One provider, `custom`: the gateway, the token read from `SHADOWCODE_GATEWAY_KEY`
///   (`${…}` in the config, environment only). Web tools, CLI apps, image generation, dream,
///   transcription and tracing off; tools restricted to the project.
/// * HTTPS and HTTP proxies at a closed loopback port, loopback excepted (as goose, D36).
public struct NanobotAdapter: AgentAdapter {
    public let kind = AgentKind.nanobot
    public let role = ConnectionRole.agent
    public let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .localModel]
    public let profile = AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none, locality: .local)
    public let runtimes: URL?
    let sharedFolders: [String]

    public init(runtimes: URL? = nil, sharedFolders: [String] = ExecutableSearch.sharedFolders) {
        self.runtimes = runtimes; self.sharedFolders = sharedFolders
    }

    public func detect(home: URL) async -> Detection {
        if let runtimes, let release = RuntimeInstall.release(for: .nanobot) {
            let python = RuntimeInstall.root(.nanobot, runtimes: runtimes).appendingPathComponent(release.installedProgram)
            if FileManager.default.isExecutableFile(atPath: python.path) {
                return Detection(state: .ready, executable: python, version: release.version, notes: Self.notes)
            }
        }
        if let script = ExecutableSearch.find("nanobot", home: home, extra: [home.appendingPathComponent(".local/bin").path],
                                              sharedFolders: sharedFolders) {
            if let python = Self.interpreter(of: script) {
                return Detection(state: .ready, executable: python, notes: Self.notes)
            }
            return Detection(state: .notInstalled, installSteps: [
                "ShadowCode found \(script.path) but couldn't tell which Python runs it. Choose Install to use nanobot's official release instead.",
            ])
        }
        return Detection(state: .notInstalled, installSteps: [
            "Choose Install: ShadowCode downloads nanobot's official release, checks its published checksum and installs it with its pinned Python packages in its own folder. It needs Python 3.15 on this Mac.",
        ])
    }

    static let notes = ["ShadowCode runs nanobot with its own private settings and an approval step, so your nanobot configuration, memory and keys are never used."]

    /// The Python a `nanobot` launcher script runs with, read from its `#!` line (pip and uv
    /// write the absolute path of the environment's Python there). Nothing is run.
    static func interpreter(of script: URL) -> URL? {
        guard let handle = try? FileHandle(forReadingFrom: script) else { return nil }
        defer { try? handle.close() }
        guard let head = try? handle.read(upToCount: 512), head.starts(with: Array("#!".utf8)) else { return nil }
        let line = String(decoding: head.dropFirst(2).prefix { $0 != 0x0A }, as: UTF8.self).trimmingCharacters(in: .whitespaces)
        guard line.hasPrefix("/"), !line.contains(" ") else { return nil }
        let python = URL(fileURLWithPath: line)
        guard python.lastPathComponent.hasPrefix("python"), FileManager.default.isExecutableFile(atPath: python.path) else { return nil }
        return python
    }

    /// The Python to run. A person who locates nanobot chooses its launcher script, not the Python behind it.
    static func python(for program: URL) throws -> URL {
        if let python = interpreter(of: program) { return python }
        guard program.lastPathComponent != "nanobot" else {
            throw ShadowError.processFailed("ShadowCode couldn't tell which Python runs \(program.path). Choose the python program in the folder nanobot is installed in.")
        }
        return program
    }

    public func explanation() -> AdapterExplanation {
        AdapterExplanation(
            whatItIs: "nanobot is a lightweight open-source personal agent from HKUDS. It reads files, edits them and can run commands.",
            whatShadowCodeDoes: [
                "Starts nanobot when a room needs it, with private settings and memory separate from any nanobot you use yourself.",
                "Lets it think only with the local model on this Mac, through ShadowCode's private gateway.",
                "Adds an approval step nanobot doesn't have on its own: every change and command waits for you.",
            ],
            whatItCanDo: [
                "Read and search files in the room's project folder.",
                "Propose file changes. Each change shows you the whole file before and after and waits for your approval.",
                "Run a command, if Settings › Permissions allows commands: it shows the exact command line and waits for your approval.",
            ],
            whatItCannotDo: [
                "Change a file or run a command without your approval, or read outside the project folder.",
                "Use the web, its other tools or any cloud model, or your own nanobot settings and keys.",
            ],
            costNote: "Free. nanobot runs on this Mac and uses the local model.")
    }

    func configJSON(_ config: ConnectionConfig, base: URL, workspace: URL) throws -> Data {
        let value: JSONValue = [
            "agents": ["defaults": [
                "workspace": .string(workspace.path), "model": .string(config.modelID ?? "local"), "provider": "custom",
                "maxTokens": .number(4096), "contextWindowTokens": .number(Double(config.contextLength)), "temperature": .number(0.2),
                "maxToolIterations": .number(30), "langfuseEnabled": false, "dream": ["enabled": false],
            ]],
            "providers": ["custom": ["apiKey": "${SHADOWCODE_GATEWAY_KEY}", "apiBase": .string(base.absoluteString)]],
            "transcription": ["enabled": false],
            "tools": [
                "web": ["enable": false], "exec": ["enable": .bool(config.allowCommands)], "cliApps": ["enable": false],
                "imageGeneration": ["enabled": false], "restrictToWorkspace": true, "mcpServers": [:],
            ],
        ]
        return try value.encoded()
    }

    /// Writes the profile and returns the arguments (after the Python) and environment.
    func prepareProfile(_ config: ConnectionConfig, workingDirectory: URL) throws -> (arguments: [String], environment: [String: String]) {
        guard let base = config.gatewayBaseURL, let token = config.gatewayToken else {
            throw ShadowError.unavailable(reason: "The local model gateway isn't running.", nextStep: "Quit and reopen ShadowCode.")
        }
        let manager = FileManager.default
        let root = config.profileDirectory
        let data = root.appendingPathComponent("nanobot", isDirectory: true)
        let home = root.appendingPathComponent("home", isDirectory: true)
        let memory = data.appendingPathComponent("memory", isDirectory: true)
        for folder in [root, data, home, memory] {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }
        let workspace = workingDirectory.resolvingSymlinksInPath()
        let configFile = data.appendingPathComponent("config.json")
        let gate = root.appendingPathComponent(NanobotGate.fileName)
        for (url, contents) in [(configFile, try configJSON(config, base: base, workspace: workspace)), (gate, Data(NanobotGate.source.utf8))] {
            try contents.write(to: url, options: .atomic)
            try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
        var arguments = ["-I", gate.path, "--config", configFile.path, "--workspace", workspace.path, "--memory", memory.path]
        if config.allowCommands { arguments.append("--allow-commands") }
        var environment = LaunchSpec.baseEnvironment(home: home.path, extraPath: [config.executable.deletingLastPathComponent().path])
        environment["SHADOWCODE_GATEWAY_KEY"] = token
        for name in ["HTTPS_PROXY", "https_proxy", "HTTP_PROXY", "http_proxy", "ALL_PROXY", "all_proxy"] { environment[name] = GooseAdapter.closedProxy }
        for name in ["NO_PROXY", "no_proxy"] { environment[name] = "127.0.0.1,localhost,::1" }
        environment["NO_COLOR"] = "1"
        environment["PYTHONDONTWRITEBYTECODE"] = "1"
        return (arguments, environment)
    }

    public func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        var config = config
        config.executable = try Self.python(for: config.executable)
        let (arguments, environment) = try prepareProfile(config, workingDirectory: workingDirectory)
        let spec = LaunchSpec(executable: config.executable, arguments: arguments, environment: environment,
                              workingDirectory: workingDirectory, grace: 5)
        return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory,
                                          stderrLog: config.profileDirectory.appendingPathComponent("shadowcode-nanobot.log"),
                                          knownSecrets: [config.gatewayToken ?? ""])
    }

    public func check(_ config: ConnectionConfig) async -> HealthCheck {
        await ConnectionCheck.run(adapter: self, config: config)
    }
}
