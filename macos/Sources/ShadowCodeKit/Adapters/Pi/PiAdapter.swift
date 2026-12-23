import Foundation

/// Pi (Earendil, MIT) through its RPC mode (`pi --mode rpc`), verified against Pi 1.10.0's
/// docs (rpc.md, rpc-commands.md, json.md, rpc-extension-ui.md, cli.md, models-configuration.md,
/// security.md, environment-variables.md).
///
/// Pi has no approval system of its own ("it does not ask for approval before every tool
/// call", security.md), so ShadowCode adds one:
/// * `--no-extensions -e <profile>/shadowcode-gate.js`: only ShadowCode's gate extension
///   loads. It stops every edit, write and command, and every read outside the project, and
///   asks ShadowCode (see `PiRPCSession`); a refusal blocks the call.
/// * `--tools read,grep,find,ls,edit,write` (+ `bash` only when commands are allowed in
///   Settings › Permissions, and still asked each time).
/// * `--agent-dir <profile>/agent`: Pi's settings, logins, models and sessions live in the
///   profile, never `~/.pi/agent`. Its `models.json` has one provider, `shadowcode`, the
///   local gateway; the token comes from the environment (`$SHADOWCODE_GATEWAY_KEY`). With a
///   minimal environment and no saved logins Pi has no other provider it can use.
/// * `--no-approve` and `defaultProjectTrust: never`: a project's `.pi` settings,
///   extensions, MCP servers and skills never load. `--no-mcp`, `--no-skills`,
///   `--no-prompt-templates`, `--no-themes`; `PI_OFFLINE=1` (no pi.dev requests).
public struct PiAdapter: AgentAdapter {
    public let kind = AgentKind.pi
    public let role = ConnectionRole.agent
    public let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .localModel]
    public let profile = AdapterProfile(transport: .nativeProcess, cancellation: .processSignal, auth: .none, locality: .local)
    public let runtimes: URL?
    let sharedFolders: [String]

    public init(runtimes: URL? = nil, sharedFolders: [String] = ExecutableSearch.sharedFolders) {
        self.runtimes = runtimes; self.sharedFolders = sharedFolders
    }

    public static let providerID = "shadowcode"
    public static let packageName = "@earendil-works/pi-coding-agent"

    public func detect(home: URL) async -> Detection {
        var candidates: [URL] = []
        if let runtimes, let release = RuntimeInstall.release(for: .pi) {
            candidates.append(RuntimeInstall.root(.pi, runtimes: runtimes).appendingPathComponent(release.installedProgram))
        }
        if let found = ExecutableSearch.find("pi", home: home, extra: [home.appendingPathComponent(".pi/bin").path],
                                             sharedFolders: sharedFolders) {
            candidates.append(found)
        }
        for candidate in candidates where FileManager.default.isExecutableFile(atPath: candidate.path) {
            // `pi` is a common name: only a program that ships with Pi's own package.json counts.
            if let version = Self.packageVersion(near: candidate) {
                return Detection(state: .ready, executable: candidate, version: version,
                                 notes: ["ShadowCode runs Pi with its own private settings and an approval gate, so your Pi configuration, logins and extensions are never used."])
            }
        }
        return Detection(state: .notInstalled, installSteps: [
            "Choose Install: ShadowCode downloads Pi's official release, checks its published checksum and keeps it in its own folder. Or install Pi yourself from pi.dev, then choose Check Again.",
        ])
    }

    /// Pi's version from the `package.json` next to the program (standalone build) or in the
    /// npm package the program links into. Nil when it isn't Pi.
    static func packageVersion(near program: URL) -> String? {
        var folder = program.resolvingSymlinksInPath().deletingLastPathComponent()
        for _ in 0..<4 {
            let manifest = folder.appendingPathComponent("package.json")
            if let data = try? Data(contentsOf: manifest), data.count < 1 << 20,
               let json = try? JSONValue.decode(data, limit: 1 << 20), json["name"].string == packageName {
                return json["version"].string
            }
            folder = folder.deletingLastPathComponent()
        }
        return nil
    }

    public func explanation() -> AdapterExplanation {
        AdapterExplanation(
            whatItIs: "Pi is a minimal open-source coding agent from Earendil. It reads code and edits files.",
            whatShadowCodeDoes: [
                "Starts Pi when a room needs it, with private settings separate from any Pi you use yourself.",
                "Lets it think only with the local model on this Mac, through ShadowCode's private gateway.",
                "Adds an approval step Pi doesn't have on its own: every change waits for you.",
            ],
            whatItCanDo: [
                "Read and search files in the room's project folder.",
                "Propose file changes. Each change shows you the diff and waits for your approval.",
            ],
            whatItCannotDo: [
                "Run commands unless you allow commands in Settings › Permissions; even then it asks first.",
                "Read outside the project folder without asking.",
                "Use any cloud model, or load a project's own Pi settings, extensions or MCP servers.",
            ],
            costNote: "Free. Pi runs on this Mac and uses the local model.")
    }

    /// The gate extension (plain JavaScript; Pi loads it with jiti). Kept small on purpose:
    /// every call that isn't a read inside the project asks ShadowCode, and only the exact
    /// answer "Allow once" lets it run.
    static let gate = """
    // ShadowCode approval gate for Pi. Written by ShadowCode into this agent's private profile.
    import fs from "node:fs";
    import path from "node:path";
    const READ_ONLY = new Set(["read", "grep", "find", "ls"]);
    function resolveReal(raw) {
      const parts = raw.split(path.sep).filter(Boolean);
      let current = path.sep;
      let links = 0;
      const queue = [...parts];
      while (queue.length > 0) {
        const comp = queue.shift();
        if (comp === "." || comp === "") continue;
        if (comp === "..") {
          if (current !== path.sep) current = path.dirname(current);
          continue;
        }
        const next = current === path.sep ? path.sep + comp : current + path.sep + comp;
        try {
          const st = fs.lstatSync(next);
          if (st.isSymbolicLink()) {
            links += 1;
            if (links > 40) return null;
            const target = fs.readlinkSync(next);
            if (path.isAbsolute(target)) current = path.sep;
            queue.unshift(...target.split(path.sep).filter(Boolean));
          } else {
            current = next;
          }
        } catch (err) {
          if (err && (err.code === "ENOENT" || err.code === "ENOTDIR")) {
            current = next;
          } else {
            return null;
          }
        }
      }
      return current;
    }
    function inside(cwd, p) {
      if (p === undefined || p === null || p === "") return true;
      if (typeof p !== "string") return false;
      if (p.includes("\\0") || p === "~" || p.startsWith("~/") || p.startsWith("~\\\\")) return false;
      const root = resolveReal(path.resolve(cwd));
      if (!root) return false;
      const raw = path.isAbsolute(p) ? p : root + path.sep + p;
      const full = resolveReal(raw);
      if (!full) return false;
      return full === root || full.startsWith(root + path.sep);
    }
    export default function (pi) {
      pi.on("tool_call", async (event, ctx) => {
        if (READ_ONLY.has(event.toolName) && inside(ctx.cwd, event.input?.path)) return;
        const choice = await ctx.ui.select("\(PiRPCSession.approvalPrefix)" + event.toolCallId, ["\(PiRPCSession.allowValue)", "\(PiRPCSession.rejectValue)"]);
        if (choice === "\(PiRPCSession.allowValue)") return;
        return { block: true, reason: "The person reviewing this in ShadowCode declined it." };
      });
    }
    """

    func models(_ config: ConnectionConfig, base: URL) throws -> Data {
        let modelID = config.modelID ?? "local"
        let value: JSONValue = [
            "providers": [
                Self.providerID: [
                    "name": "ShadowCode local model",
                    "baseUrl": .string(base.absoluteString),
                    "api": "openai-completions",
                    "apiKey": "$SHADOWCODE_GATEWAY_KEY",
                    "authHeader": true,
                    "compat": ["supportsDeveloperRole": false, "supportsReasoningEffort": false, "supportsStore": false],
                    "models": [[
                        "id": .string(modelID), "name": .string(modelID),
                        "contextWindow": .number(Double(config.contextLength)), "maxTokens": 8192,
                        "cost": ["input": 0, "output": 0, "cacheRead": 0, "cacheWrite": 0],
                    ]],
                ],
            ],
        ]
        return try value.encoded()
    }

    /// Writes the private agent folder and gate; returns the launch arguments and environment.
    func prepareProfile(_ config: ConnectionConfig) throws -> (arguments: [String], environment: [String: String]) {
        guard let base = config.gatewayBaseURL, let token = config.gatewayToken else {
            throw ShadowError.unavailable(reason: "The local model gateway isn't running.", nextStep: "Quit and reopen ShadowCode.")
        }
        let manager = FileManager.default
        let agent = config.profileDirectory.appendingPathComponent("agent", isDirectory: true)
        try manager.createDirectory(at: agent, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let files: [(String, Data)] = [
            ("agent/models.json", try models(config, base: base)),
            ("agent/settings.json", try (["defaultProjectTrust": "never", "quietStartup": true] as JSONValue).encoded()),
            ("shadowcode-gate.js", Data(Self.gate.utf8)),
        ]
        for (name, data) in files {
            let url = config.profileDirectory.appendingPathComponent(name)
            try data.write(to: url, options: .atomic)
            try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
        let tools = config.allowCommands ? "read,grep,find,ls,edit,write,bash" : "read,grep,find,ls,edit,write"
        let arguments = ["--mode", "rpc", "--agent-dir", agent.path, "--no-session",
                         "--provider", Self.providerID, "--model", config.modelID ?? "local",
                         "--no-approve", "--no-extensions", "-e", config.profileDirectory.appendingPathComponent("shadowcode-gate.js").path,
                         "--no-mcp", "--no-skills", "--no-prompt-templates", "--no-themes", "--tools", tools]
        var environment = LaunchSpec.baseEnvironment(home: config.home.path, extraPath: [config.executable.deletingLastPathComponent().path])
        environment["PI_CODING_AGENT_DIR"] = agent.path
        environment["PI_OFFLINE"] = "1"
        environment["PI_SKIP_VERSION_CHECK"] = "1"
        environment["SHADOWCODE_GATEWAY_KEY"] = token
        environment["NO_COLOR"] = "1"
        return (arguments, environment)
    }

    public func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        let (arguments, environment) = try prepareProfile(config)
        let spec = LaunchSpec(executable: config.executable, arguments: arguments, environment: environment,
                              workingDirectory: workingDirectory, grace: 5)
        return try await PiRPCSession.start(spec: spec, workingDirectory: workingDirectory,
                                            stderrLog: config.profileDirectory.appendingPathComponent("shadowcode-pi.log"),
                                            knownSecrets: [config.gatewayToken ?? ""])
    }

    public func check(_ config: ConnectionConfig) async -> HealthCheck {
        await ConnectionCheck.run(adapter: self, config: config)
    }
}
