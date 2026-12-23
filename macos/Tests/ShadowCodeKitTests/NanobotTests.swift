import Foundation
import Testing
@testable import ShadowCodeKit

/// nanobot's approval gate (D39), checked with the system Python and no nanobot: `--describe`
/// is the gate's own decision for one tool call, the same function the running gate uses.
@Suite struct NanobotTests {
    static let python = URL(fileURLWithPath: "/usr/bin/python3")

    struct Gate {
        let file: URL
        let project: URL
        let outside: URL
    }

    func makeGate() throws -> Gate {
        let root = temporaryDirectory("nanobot-gate")
        let file = root.appendingPathComponent(NanobotGate.fileName)
        try Data(NanobotGate.source.utf8).write(to: file)
        let project = root.appendingPathComponent("project", isDirectory: true)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try Data("def add(a, b):\n    return a - b\n".utf8).write(to: project.appendingPathComponent("calc.py"))
        try Data("x = 1\r\n".utf8).write(to: project.appendingPathComponent("crlf.py"))
        try Data([0xFF, 0xFE, 0x00, 0x01]).write(to: project.appendingPathComponent("image.bin"))
        let outside = root.appendingPathComponent("outside.txt")
        try Data("outside\n".utf8).write(to: outside)
        try FileManager.default.createSymbolicLink(at: project.appendingPathComponent("escape"), withDestinationURL: root)
        return Gate(file: file, project: project, outside: outside)
    }

    func run(_ gate: Gate, _ arguments: [String], input: Data = Data()) throws -> (code: Int32, out: String, err: String) {
        let process = Process()
        process.executableURL = Self.python
        process.arguments = ["-I", gate.file.path] + arguments
        process.environment = ["PATH": "/usr/bin:/bin", "HOME": gate.project.deletingLastPathComponent().path]
        process.currentDirectoryURL = gate.project
        let stdin = Pipe(), stdout = Pipe(), stderr = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stderr
        let exited = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exited.signal() }
        try process.run()
        stdin.fileHandleForWriting.write(input)
        try stdin.fileHandleForWriting.close()
        let out = stdout.fileHandleForReading.readDataToEndOfFile()
        let err = stderr.fileHandleForReading.readDataToEndOfFile()
        exited.wait()  // not waitUntilExit, which needs a run loop this thread doesn't have
        return (process.terminationStatus, String(decoding: out, as: UTF8.self), String(decoding: err, as: UTF8.self))
    }

    func describe(_ gate: Gate, _ name: JSONValue, _ arguments: JSONValue, allowCommands: Bool = false) throws -> JSONValue {
        let request: JSONValue = ["name": name, "arguments": arguments, "workspace": .string(gate.project.path), "allowCommands": .bool(allowCommands)]
        let result = try run(gate, ["--describe"], input: try request.encoded())
        #expect(result.code == 0, "\(result.err)")
        return try JSONValue.decode(Data(result.out.utf8))
    }

    /// temporaryDirectory() is already a real path (`/private/var/...`), as Python's realpath
    /// gives; `resolvingSymlinksInPath` and `standardizedFileURL` turn it back into `/var/...`.
    func resolved(_ url: URL) -> String { url.path }

    /// CX-R3-1: people locate nanobot by its launcher script. The Python named in it is what runs.
    @Test func aLocatedLauncherRunsThroughItsPython() async throws {
        let root = temporaryDirectory("nanobot-locate")
        let launcher = root.appendingPathComponent("nanobot"), python = root.appendingPathComponent("python3")
        // Records its arguments, then answers as an agent does.
        try Data("""
        #!/bin/sh
        printf '%s\\n' "$@" > '\(root.path)/arguments'
        exec /usr/bin/python3 '\(Fixtures.fakeAgent.path)'
        """.utf8).write(to: python)
        func write(_ head: String) throws {
            try Data("#!\(head)\nprint('the launcher itself')\n".utf8).write(to: launcher)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: launcher.path)
        }
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: python.path)
        try write(python.path)
        let config = ConnectionConfig(agentID: "a", executable: launcher, modelID: nil, profileDirectory: root.appendingPathComponent("profile"),
                                      gatewayBaseURL: URL(string: "http://127.0.0.1:5555/v1"), gatewayToken: "sc-local-test", contextLength: 4096, home: root)
        let result = await ConnectionCheck.run(adapter: NanobotAdapter(), config: config)
        #expect(result.outcome == .passed, "\(result.summary)")
        let arguments = try? String(contentsOf: root.appendingPathComponent("arguments"), encoding: .utf8)
        #expect(arguments?.hasPrefix("-I\n") == true && arguments?.contains(NanobotGate.fileName) == true, "the approval step must run")

        // A launcher that doesn't say which Python it uses is refused, never run.
        try write("/usr/bin/env python3")
        let refused = await ConnectionCheck.run(adapter: NanobotAdapter(), config: config)
        #expect(refused.outcome == .failed && refused.summary.contains("Choose the python program"), "\(refused.summary)")
    }

    @Test func readsInsideTheProjectRunUnaskedAndOthersAreRefused() throws {
        let gate = try makeGate()
        for (name, arguments) in [("read_file", ["path": "calc.py"]), ("list_dir", [:]), ("grep", ["pattern": "add", "path": "."]),
                                  ("find_files", ["query": "calc"])] as [(String, JSONValue)] {
            #expect(try describe(gate, .string(name), arguments)["action"] == "allow", "\(name)")
        }
        for path in ["../outside.txt", gate.outside.path, "escape/outside.txt", "~/outside.txt", "/etc/hosts"] {
            let decision = try describe(gate, "read_file", ["path": .string(path)])
            #expect(decision["action"] == "deny" && decision["reason"].string?.contains("outside the project") == true, "\(path)")
        }
        #expect(try describe(gate, "list_dir", ["directory": ".."])["action"] == "deny")
    }

    @Test func writesAndPatchesAskWithTheWholeFileBeforeAndAfter() throws {
        let gate = try makeGate()
        let calc = resolved(gate.project.appendingPathComponent("calc.py"))
        let write = try describe(gate, "write_file", ["path": "calc.py", "content": "print(1)\n"])
        #expect(write["action"] == "ask" && write["kind"] == "edit" && write["title"] == "Write calc.py")
        #expect(write["diffs"][0]["path"].string == calc)
        #expect(write["diffs"][0]["old"] == "def add(a, b):\n    return a - b\n" && write["diffs"][0]["new"] == "print(1)\n")
        #expect(try describe(gate, "write_file", ["path": "new.txt", "content": "hi"])["diffs"][0]["old"] == .null)

        let replace = try describe(gate, "apply_patch", ["edits": [["path": "calc.py", "action": "replace", "old_text": "a - b", "new_text": "a + b"]]])
        #expect(replace["action"] == "ask" && replace["title"] == "Edit calc.py")
        #expect(replace["diffs"][0]["old"] == "def add(a, b):\n    return a - b\n")
        #expect(replace["diffs"][0]["new"] == "def add(a, b):\n    return a + b\n")

        // Several edits to one file apply in turn; a second file is named in the title.
        let several = try describe(gate, "apply_patch", ["edits": [
            ["path": "calc.py", "action": "replace", "old_text": "a - b", "new_text": "a + b"],
            ["path": "calc.py", "action": "add", "new_text": "def sub(a, b):\n    return a - b"],
            ["path": "crlf.py", "action": "replace", "old_text": "x = 1", "new_text": "x = 2"],
            ["path": "made.py", "action": "add", "new_text": "y = 3"],
        ]])
        #expect(several["title"] == "Edit calc.py and 2 more")
        #expect(several["diffs"][0]["new"] == "def add(a, b):\n    return a + b\ndef sub(a, b):\n    return a - b\n")
        #expect(several["diffs"][1]["new"] == "x = 2\r\n", "CRLF kept, as nanobot does")
        #expect(several["diffs"][2]["old"] == .null && several["diffs"][2]["new"] == "y = 3\n")
        #expect(try describe(gate, "apply_patch", ["dry_run": true, "edits": []])["action"] == "allow", "a dry run changes nothing")
    }

    @Test func patchesThatCantApplyOrLeaveTheProjectAreRefused() throws {
        let gate = try makeGate()
        let cases: [(JSONValue, String)] = [
            (["edits": [["path": "calc.py", "action": "replace", "old_text": "nope", "new_text": "x"]]], "old_text not found"),
            (["edits": [["path": "calc.py", "action": "replace", "old_text": "a", "new_text": "x"]]], "appears multiple times"),
            (["edits": [["path": "gone.py", "action": "replace", "old_text": "a", "new_text": "x"]]], "does not exist"),
            (["edits": [["path": "calc.py", "action": "delete"]]], "unknown action"),
            (["edits": [["path": "calc.py", "action": "replace", "old_text": "a - b"]]], "new_text required"),
            (["edits": [["path": "image.bin", "action": "add", "new_text": "x"]]], "not UTF-8 text"),
            (["edits": [["path": "../outside.txt", "action": "add", "new_text": "x"]]], "outside the project"),
            (["edits": [["path": "escape/outside.txt", "action": "add", "new_text": "x"]]], "outside the project"),
            (["edits": []], "must provide edits"),
            (["edits": "calc.py"], "must provide edits"),
        ]
        for (arguments, reason) in cases {
            let decision = try describe(gate, "apply_patch", arguments)
            #expect(decision["action"] == "deny" && decision["reason"].string?.hasPrefix("Error applying patch: ") == true, "\(arguments)")
            #expect(decision["reason"].string?.contains(reason) == true, "\(decision)")
        }
        #expect(try describe(gate, "write_file", ["path": .string(gate.outside.path), "content": "x"])["action"] == "deny")
        #expect(try describe(gate, "write_file", ["path": "image.bin", "content": "x"])["action"] == "deny")
        #expect(try describe(gate, "write_file", ["path": "calc.py"])["action"] == "deny")
        #expect(try String(contentsOf: gate.outside, encoding: .utf8) == "outside\n", "describing never writes")
    }

    @Test func commandsAskWithTheExactCommandOrAreRefusedWhenOff() throws {
        let gate = try makeGate()
        let off = try describe(gate, "exec", ["command": "touch ran.txt"])
        #expect(off["action"] == "deny" && off["reason"].string?.contains("turned off") == true)
        let on = try describe(gate, "exec", ["command": "touch ran.txt"], allowCommands: true)
        #expect(on["action"] == "ask" && on["kind"] == "execute" && on["title"] == "Run touch ran.txt")
        #expect(on["command"] == "touch ran.txt" && on["cwd"].string == resolved(gate.project))
        let list = try describe(gate, "exec", ["cmd": ["echo", "a b"], "working_dir": "escape"], allowCommands: true)
        #expect(list["command"] == "echo 'a b'", "a list is shown as the shell would read it")
        #expect(list["cwd"].string == resolved(gate.project.deletingLastPathComponent()), "the real folder, links resolved")
        #expect(try describe(gate, "exec", ["command": "  "], allowCommands: true)["action"] == "deny")
        #expect(!FileManager.default.fileExists(atPath: gate.project.appendingPathComponent("ran.txt").path))
    }

    @Test func everyOtherToolIsRefusedIncludingFutureAndMCPTools() throws {
        let gate = try makeGate()
        for name in ["web_fetch", "web_search", "call_tool", "tool_search", "mcp_github_create_issue", "subagent", "cron", "message",
                     "exec_session", "send_session_message", "run_cli_app", "generate_image", "rg", "a_tool_from_nanobot_0_6"] {
            let decision = try describe(gate, .string(name), ["path": "calc.py"], allowCommands: true)
            #expect(decision["action"] == "deny" && decision["reason"].string?.contains("nanobot's \(name) tool") == true, "\(name)")
        }
        #expect(try describe(gate, .null, [:])["action"] == "deny")
        #expect(try describe(gate, "read_file", "calc.py")["action"] == "deny", "arguments that aren't an object")
    }

    @Test func theNetworkGuardAllowsOnlyThisMacAndNeverTheProxyPort() throws {
        let gate = try makeGate()
        let far = try run(gate, ["--check-network", "203.0.113.1", "443"])
        #expect(far.out.trimmingCharacters(in: .whitespacesAndNewlines) == "blocked")
        #expect(far.err.contains("shadowcode-gate: blocked a ") && far.err.contains("203.0.113.1"), "\(far.err)")
        let lookup = try run(gate, ["--check-network", "example.invalid", "443"])
        #expect(lookup.out.trimmingCharacters(in: .whitespacesAndNewlines) == "blocked")
        #expect(lookup.err.contains("shadowcode-gate: blocked a name lookup for example.invalid"))
        #expect(try run(gate, ["--check-network", "127.0.0.1", "9"]).out.hasPrefix("blocked"), "the closed proxy port")
        #expect(try run(gate, ["--check-network", "127.0.0.1", "1"]).out.hasPrefix("refused"), "loopback is allowed through")
    }

    @Test func withoutNanobotTheGateRefusesToStart() throws {
        let gate = try makeGate()
        let memory = gate.project.deletingLastPathComponent().appendingPathComponent("memory")
        let result = try run(gate, ["--config", "/nonexistent/config.json", "--workspace", gate.project.path, "--memory", memory.path])
        #expect(result.code == 3)
        #expect(result.err.contains("ShadowCode's approval gate couldn't load, so nanobot wasn't started"))
        #expect(!result.err.contains("shadowcode-gate: installed"))
        #expect(try run(gate, []).code == 2, "never starts without its settings")
    }

    @Test func profileIsPrivateLocalAndHoldsNoToken() throws {
        let root = temporaryDirectory("nanobot-profile")
        let project = root.appendingPathComponent("project", isDirectory: true)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let token = "sc-local-test-value"
        var config = ConnectionConfig(agentID: "n1", executable: URL(fileURLWithPath: "/opt/nanobot/venv/bin/python"), modelID: "qwen3-4b-instruct-2507",
                                      profileDirectory: root.appendingPathComponent("profile"), gatewayBaseURL: URL(string: "http://127.0.0.1:4100/v1"),
                                      gatewayToken: token, contextLength: 32_768, home: root)
        let (arguments, environment) = try NanobotAdapter().prepareProfile(config, workingDirectory: project)
        let profile = config.profileDirectory
        let gate = profile.appendingPathComponent(NanobotGate.fileName)
        let configFile = profile.appendingPathComponent("nanobot/config.json")
        let memory = profile.appendingPathComponent("nanobot/memory")
        #expect(arguments == ["-I", gate.path, "--config", configFile.path, "--workspace", project.resolvingSymlinksInPath().path, "--memory", memory.path])
        #expect(try String(contentsOf: gate, encoding: .utf8) == NanobotGate.source)
        for file in [gate, configFile] {
            #expect((try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int) == 0o600)
            #expect(try !String(contentsOf: file, encoding: .utf8).contains(token), "the token stays in the environment")
        }
        for folder in [profile, memory, profile.appendingPathComponent("home")] {
            #expect((try FileManager.default.attributesOfItem(atPath: folder.path)[.posixPermissions] as? Int) == 0o700)
        }
        let saved = try JSONValue.decode(Data(contentsOf: configFile))
        let defaults = saved["agents"]["defaults"]
        #expect(defaults["provider"] == "custom" && defaults["model"] == "qwen3-4b-instruct-2507" && defaults["workspace"].string == project.resolvingSymlinksInPath().path)
        #expect(defaults["dream"]["enabled"] == false && defaults["langfuseEnabled"] == false)
        #expect(saved["providers"].object?.keys.sorted() == ["custom"])
        #expect(saved["providers"]["custom"]["apiKey"] == "${SHADOWCODE_GATEWAY_KEY}" && saved["providers"]["custom"]["apiBase"] == "http://127.0.0.1:4100/v1")
        let tools = saved["tools"]
        #expect(tools["web"]["enable"] == false && tools["exec"]["enable"] == false && tools["cliApps"]["enable"] == false)
        #expect(tools["imageGeneration"]["enabled"] == false && tools["restrictToWorkspace"] == true && tools["mcpServers"] == [:])
        #expect(saved["transcription"]["enabled"] == false)

        #expect(environment["HOME"] == profile.appendingPathComponent("home").path, "never the person's ~/.nanobot")
        #expect(environment["SHADOWCODE_GATEWAY_KEY"] == token)
        for name in ["HTTPS_PROXY", "https_proxy", "HTTP_PROXY", "http_proxy", "ALL_PROXY", "all_proxy"] {
            #expect(environment[name] == GooseAdapter.closedProxy, "\(name)")
        }
        #expect(environment["NO_PROXY"] == "127.0.0.1,localhost,::1")
        #expect(environment.keys.filter { $0.hasSuffix("_API_KEY") || $0.hasSuffix("_TOKEN") }.isEmpty)

        config.allowCommands = true
        let (allowed, _) = try NanobotAdapter().prepareProfile(config, workingDirectory: project)
        #expect(allowed.last == "--allow-commands")
        #expect(try JSONValue.decode(Data(contentsOf: configFile))["tools"]["exec"]["enable"] == true)
    }

    @Test func detectionFindsTheInstalledRuntimeOrTheLaunchersPython() async throws {
        let home = temporaryDirectory("nanobot-home")
        let runtimes = temporaryDirectory("nanobot-runtimes")
        let missing = await NanobotAdapter(runtimes: runtimes, sharedFolders: []).detect(home: home)
        #expect(missing.state == .notInstalled && missing.installSteps.first?.contains("Python 3.15") == true)

        // A launcher pip wrote: its #! line names the environment's Python.
        let bin = home.appendingPathComponent(".local/bin")
        let env = home.appendingPathComponent("env/bin")
        for folder in [bin, env] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let python = env.appendingPathComponent("python3.15")
        let launcher = bin.appendingPathComponent("nanobot")
        for (file, text) in [(python, "#!/bin/sh\nexit 0\n"), (launcher, "#!\(python.path)\nimport sys\n")] {
            try Data(text.utf8).write(to: file)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        }
        let found = await NanobotAdapter(runtimes: runtimes, sharedFolders: []).detect(home: home)
        #expect(found.state == .ready && found.executable == python)

        try Data("#!/usr/bin/env python3\n".utf8).write(to: launcher)
        let unknown = await NanobotAdapter(runtimes: runtimes, sharedFolders: []).detect(home: home)
        #expect(unknown.state == .notInstalled && unknown.installSteps.first?.contains(launcher.path) == true)

        // ShadowCode's own install wins.
        let venv = RuntimeInstall.root(.nanobot, runtimes: runtimes).appendingPathComponent("venv/bin")
        try FileManager.default.createDirectory(at: venv, withIntermediateDirectories: true)
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: venv.appendingPathComponent("python"))
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: venv.appendingPathComponent("python").path)
        let installed = await NanobotAdapter(runtimes: runtimes, sharedFolders: []).detect(home: home)
        #expect(installed.state == .ready && installed.executable == venv.appendingPathComponent("python") && installed.version == "0.5.1")
    }

    @Test func theReleaseIsPinnedAndEveryPackageIsLockedByHash() throws {
        let release = try #require(RuntimeInstall.release(for: .nanobot))
        #expect(release.version == "0.5.1" && release.member == "nanobot-ai" && release.installedProgram == "venv/bin/python")
        #expect(release.url.absoluteString == "https://github.com/HKUDS/nanobot/releases/download/v0.5.1/nanobot_ai-0.5.1-py3-none-macosx_13_0_arm64.whl")
        #expect(release.sha256 == "b76cfd88f9a3119a12cd25d8f45bf09092afe3a7d42ecf452a70dc278e82eee0" && release.sizeBytes == 42_588_952)
        guard case .pythonWheel(let python, let requirements) = release.packaging else {
            Issue.record("not a wheel")
            return
        }
        #expect(python == "3.15")
        let lines = requirements.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
        #expect(lines.count == 108)
        let pattern = /^[A-Za-z0-9_.\-]+==[A-Za-z0-9_.+\-]+ --hash=sha256:[0-9a-f]{64}$/
        for line in lines { #expect(line.wholeMatch(of: pattern) != nil, "\(line)") }
        #expect(!lines.contains { $0.lowercased().hasPrefix("nanobot") }, "the wheel itself is added from the checked download")
    }

    @Test func findPythonUsesOnlyTheRequestedVersion() async throws {
        let folder = temporaryDirectory("nanobot-python")
        let wrong = folder.appendingPathComponent("a")
        let right = folder.appendingPathComponent("b")
        for (dir, version) in [(wrong, "3.14"), (right, "3.15")] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let file = dir.appendingPathComponent("python3.15")
            try Data("#!/bin/sh\necho \(version)\n".utf8).write(to: file)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        }
        let candidates = [wrong, right].map { $0.appendingPathComponent("python3.15").path }
        #expect(await RuntimeInstall.findPython("3.15", path: "", extra: candidates) == right.appendingPathComponent("python3.15"),
                "a python3.15 that reports another version is skipped")
        #expect(await RuntimeInstall.findPython("3.99", path: "", extra: [candidates[0]]) == nil)
    }
}
