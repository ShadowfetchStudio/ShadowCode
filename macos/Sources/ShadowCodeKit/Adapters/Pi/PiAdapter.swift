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
    // Pi rewrites a path before it opens it: it drops a leading "@", expands "~", reads file URLs
    // and turns unusual spaces into plain ones. When there is no such file, it tries similar names.
    // So every way to read the path must stay inside.
    // The same rule as PathGuard.containsEveryReading in ShadowCode.
    const OPENING = new Set("@\\"'`([{\\u2018\\u201C");
    const CLOSING = new Set("\\"'`)]}>\\u2019\\u201D");
    function decoded(text) {
      return text.replace(/(%[0-9a-f]{2})+/gi, (run) => Buffer.from(run.replaceAll("%", ""), "hex").toString("utf8"));
    }
    function exists(file) {
      try { fs.lstatSync(file); return true; } catch { return false; }
    }
    // Not the Ogham space mark, which agents leave as it is; inside() refuses it.
    const plainSpaces = (text) => text.replace(/[\\u00A0\\u2000-\\u200A\\u202F\\u205F\\u3000]/g, " ");
    // PathGuard.similar: the names agents try when there is no file by the name they were given.
    function similar(text) {
      let names = [text];
      const also = (...changes) => { names = [...new Set([...names, ...names.flatMap((name) => changes.map((change) => change(name)))])]; };
      also(plainSpaces);
      also((name) => name.replace(/ (AM|PM)\\./gi, "\\u202F$1."), (name) => name.replace(/ (?=(?:AM|PM)\\b)/gi, "\\u202F"));
      also((name) => name.replace(/[\\u2018\\u2019]/g, "'"), (name) => name.replace(/['\\u2018]/g, "\\u2019"), (name) => name.replaceAll("'", "\\u2019"));
      also((name) => name.normalize("NFC"), (name) => name.normalize("NFD"));
      return names;
    }
    function inside(cwd, p) {
      if (p === undefined || p === null || p === "") return true;
      if (typeof p !== "string") return false;
      const root = resolveReal(path.resolve(cwd));
      if (!root) return false;
      const full = (file) => (path.isAbsolute(file) ? file : root + path.sep + file);
      const contains = (file) => {
        // To macOS, composed and decomposed accents are the same name.
        const real = resolveReal(full(file))?.normalize("NFC"), home = root.normalize("NFC");
        return real !== undefined && (real === home || root === path.sep || real.startsWith(home + path.sep));
      };
      const seen = new Set([p]);
      const open = [p];
      while (open.length > 0) {
        const reading = open.pop();
        // The project's own folder is not the agent's spelling.
        const own = [root, path.resolve(cwd)].filter((name) => name !== path.sep);
        const folder = own.find((name) => reading === name) ?? own.map((name) => name + path.sep).find((name) => reading.startsWith(name)) ?? "";
        const rest = reading.slice(folder.length);
        if (/[\\p{Cc}\\p{Cs}\\p{Zl}\\p{Zp}]/u.test(rest) || /^[\\p{Zs}\\p{Cf}]|[\\p{Zs}\\p{Cf}]$|<|\\u1680/u.test(rest)) return false;
        if (/^\\/*\\.\\.(\\/|$)/.test(path.normalize(rest))) return false;
        if (folder === "" && (rest === "" || /^(~|file:|(media\\s*:\\s*)?[a-z][a-z0-9+.-]*:\\/)/i.test(rest))) return false;
        if (!contains(reading)) return false;
        const last = rest.lastIndexOf("/") + 1;
        if ([...similar(rest), ...similar(rest.slice(last)).map((name) => rest.slice(0, last) + name)].some((name) => !contains(folder + name))) return false;
        // OpenClaw can open another name than one that ends in "/" when there is no such folder.
        if (reading.endsWith("/") && !fs.existsSync(full(reading))) return false;
        // Pi changes the project folder's own name too, which can name a folder beside it.
        const places = path.isAbsolute(reading) ? [reading] : own.map((name) => name + path.sep + reading);
        if (places.some((place) => !fs.existsSync(place) && similar(place).some((name) => exists(name) && !contains(name)))) return false;
        const others = [rest.normalize("NFKC"), rest.replace(/\\p{Cf}/gu, ""), decoded(rest), rest.replaceAll("\\\\", "/"), rest.replaceAll("\\\\", "")];
        // OpenClaw corrects these endings: "x.docodex" becomes "x.docx".
        others.push(rest.replace(/\\.(doc|ppt|xls)x?c?odex$/i, (_, kind) => "." + kind.toLowerCase() + "x"));
        if (CLOSING.has(rest.slice(-1))) others.push(rest.slice(0, -1));
        if (folder === "" && OPENING.has(rest[0])) others.push(rest.slice(1));
        // Pi also tidies "..", from the text alone: another place when the folder before it is a link.
        const tidied = path.normalize(reading);
        // Unusual spaces, such as the narrow one in the names of screenshots, become plain in the whole path.
        const next = [...others.map((other) => folder + other), plainSpaces(reading), tidied === "/" ? tidied : tidied.replace(/\\/$/, "")];
        for (const other of next) {
          if (seen.has(other)) continue;
          seen.add(other);
          if (seen.size > 128) return false;
          open.push(other);
        }
      }
      return true;
    }
    export default function (pi) {
      pi.on("tool_call", async (event, ctx) => {
        const named = ["path", "file_path", "filePath", "file"].map((key) => event.input?.[key]);
        if (READ_ONLY.has(event.toolName) && named.every((value) => inside(ctx.cwd, value))) return;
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
