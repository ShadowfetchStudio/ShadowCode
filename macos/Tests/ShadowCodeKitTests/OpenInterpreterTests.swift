import Foundation
import Testing
@testable import ShadowCodeKit

/// Open Interpreter's app-server session against `fake_app_server.py`, its private profile,
/// the diff placement behind its approval cards, and detection.
struct OpenInterpreterTests {
    func session(_ project: URL, allowCommands: Bool = false) async throws -> AppServerSession {
        let spec = LaunchSpec(executable: URL(fileURLWithPath: "/usr/bin/python3"),
                              arguments: ["-I", Fixtures.directory.appendingPathComponent("fake_app_server.py").path],
                              environment: LaunchSpec.baseEnvironment(home: project.path), workingDirectory: project, grace: 1)
        return try await AppServerSession.start(spec: spec, workingDirectory: project, stderrLog: nil, knownSecrets: [],
                                                allowCommands: allowCommands, timeout: .seconds(20))
    }

    /// Runs one prompt, answering any approval with `answer`, and returns the events.
    func run(_ session: AppServerSession, _ text: String, answer: String? = nil, cancelAfterText: Bool = false) async throws -> [AgentEvent] {
        var events: [AgentEvent] = []
        var cancelled = false
        for try await event in await session.prompt(text) {
            events.append(event)
            if case .permission(let ask) = event { await session.answer(permission: ask.requestID, optionID: answer) }
            if cancelAfterText, !cancelled, case .text = event { cancelled = true; await session.cancel() }
        }
        return events
    }

    func reply(_ events: [AgentEvent]) -> String {
        events.compactMap { if case .text(let text, _) = $0 { text } else { nil } }.joined()
    }

    func asks(_ events: [AgentEvent]) -> [PermissionAsk] {
        events.compactMap { if case .permission(let ask) = $0 { ask } else { nil } }
    }

    @Test func approvedEditShowsTheWholeFileAndIsApplied() async throws {
        let project = temporaryDirectory("oi-project")
        let calc = project.appendingPathComponent("calc.py")
        try Data("def add(a, b):\n    return a - b\n".utf8).write(to: calc)
        let agent = try await session(project)
        let events = try await run(agent, "please edit", answer: "allow_once")
        let ask = try #require(asks(events).first)
        #expect(ask.kind == .edit && ask.title == "Edit calc.py" && ask.detail.isEmpty)
        let diff = try #require(ask.diffs.first)
        #expect(diff.path == calc.resolvingSymlinksInPath().path && diff.insideWorkspace)
        #expect(diff.oldText == "def add(a, b):\n    return a - b\n" && diff.newText == "def add(a, b):\n    return a + b\n")
        #expect(ask.options.map(\.kind) == ["allow_once", "reject_once"])
        #expect(reply(events) == "decision=accept")
        #expect(try String(contentsOf: calc, encoding: .utf8).contains("a + b"))
        #expect(events.contains { if case .toolCall(_, "Edit calc.py", _, _) = $0 { true } else { false } })
        if case .finished(let reason, let input, let output) = try #require(events.last) {
            #expect(reason == "end_turn" && input == 120 && output == 7)
        } else { Issue.record("no finish") }
        #expect(events.contains { if case .usage(127, 32_768) = $0 { true } else { false } })
        await agent.close()
    }

    @Test func rejectedOrWithdrawnEditLeavesTheFileByteIdentical() async throws {
        let project = temporaryDirectory("oi-project")
        let calc = project.appendingPathComponent("calc.py")
        let original = Data("def add(a, b):\n    return a - b\n".utf8)
        try original.write(to: calc)
        let agent = try await session(project)
        #expect(reply(try await run(agent, "please edit", answer: "reject_once")) == "decision=decline")
        #expect(try Data(contentsOf: calc) == original)
        #expect(reply(try await run(agent, "please edit", answer: nil)) == "decision=decline", "withdrawing refuses")
        #expect(try Data(contentsOf: calc) == original)
        await agent.close()
    }

    @Test func aChangeItNeverDescribedIsDeclinedWithoutACard() async throws {
        let agent = try await session(temporaryDirectory("oi-project"))
        let events = try await run(agent, "unknown change", answer: "allow_once")
        #expect(asks(events).isEmpty)
        #expect(reply(events) == "decision=decline")
        await agent.close()
    }

    @Test func commandsAreDeclinedUnlessAllowedAndThenShowTheExactCommand() async throws {
        let project = temporaryDirectory("oi-project")
        let locked = try await session(project)
        let refused = try await run(locked, "command please", answer: "allow_once")
        #expect(asks(refused).isEmpty && reply(refused) == "decision=decline")
        await locked.close()

        let open = try await session(project, allowCommands: true)
        let events = try await run(open, "command please", answer: "reject_once")
        let ask = try #require(asks(events).first)
        #expect(ask.kind == .execute && ask.title == "Run rm -rf build")
        #expect(ask.detail.hasPrefix("$ rm -rf build\nIn ") && ask.detail.hasSuffix("clean up") && ask.diffs.isEmpty)
        #expect(reply(events) == "decision=decline")
        #expect(events.contains { if case .toolCall(_, "Run rm -rf build", _, _) = $0 { true } else { false } })
        await open.close()
    }

    @Test func extraPermissionAndInputRequestsGetNothing() async throws {
        let agent = try await session(temporaryDirectory("oi-project"))
        let events = try await run(agent, "grants")
        #expect(asks(events).isEmpty)
        #expect(reply(events) == #"permissions={"permissions": {}, "scope": "turn"} input={"answers": {}}"#)
        await agent.close()
    }

    @Test func aStaleOrTwoHunkDiffIsShownHonestly() async throws {
        let project = temporaryDirectory("oi-project")
        let calc = project.appendingPathComponent("calc.py")
        try Data("a = 1\nb = 2\nc = 3\n".utf8).write(to: calc)
        let agent = try await session(project)
        let two = try #require(asks(try await run(agent, "twohunks", answer: "reject_once")).first)
        #expect(two.diffs.first?.oldText == "a = 1\nb = 2\nc = 3\n" && two.diffs.first?.newText == "a = 10\nb = 2\nc = 30\n")
        let stale = try #require(asks(try await run(agent, "stale", answer: "reject_once")).first)
        #expect(stale.detail.contains("don't match calc.py"))
        #expect(stale.diffs.first?.oldText == "def nothing():\n    pass\n" && stale.diffs.first?.newText == "def nothing():\n    return 1\n")
        await agent.close()
    }

    @Test func stopInterruptsTheTurnAndTheSessionStillAnswers() async throws {
        let agent = try await session(temporaryDirectory("oi-project"))
        let clock = ContinuousClock()
        let started = clock.now
        let events = try await run(agent, "slow count", cancelAfterText: true)
        #expect(clock.now - started < .seconds(5))
        if case .finished(let reason, _, _) = try #require(events.last) { #expect(reason == "cancelled") } else { Issue.record("no finish") }
        #expect(reply(try await run(agent, "hello")) == "echo: hello")
        await agent.close()
        #expect(await agent.isAlive == false)
    }

    @Test func aFailedTurnIsReported() async throws {
        let agent = try await session(temporaryDirectory("oi-project"))
        do {
            _ = try await run(agent, "fail please")
            Issue.record("the failure wasn't reported")
        } catch let error as ShadowError {
            #expect(error.localizedDescription.contains("stream disconnected"))
        }
        #expect(reply(try await run(agent, "again")) == "echo: again", "the session survives a failed turn")
        await agent.close()
    }

    @Test func unifiedDiffPlacesHunksAndShowsCommandsPlainly() {
        let text = "one\ntwo\nthree\nfour\n"
        #expect(UnifiedDiff.apply("@@ -2,1 +2,2 @@\n-two\n+two\n+two and a half\n@@ -4,1 +5,1 @@\n-four\n+FOUR\n", to: text)
                == "one\ntwo\ntwo and a half\nthree\nFOUR\n")
        // A wrong line number still finds the lines; lines that aren't there fail.
        #expect(UnifiedDiff.apply("@@ -9,1 +9,1 @@\n-three\n+3\n", to: text) == "one\ntwo\n3\nfour\n")
        #expect(UnifiedDiff.apply("@@\n-five\n+5\n", to: text) == nil)
        #expect(UnifiedDiff.apply("", to: text) == nil)
        #expect(AppServerSession.display("/bin/zsh -lc 'cat calc.py'") == "cat calc.py")
        #expect(AppServerSession.display("ls -la") == "ls -la")
    }

    @Test func profileIsPrivateLocalAndAsksFirst() throws {
        let root = temporaryDirectory("oi-profile")
        let config = ConnectionConfig(agentID: "o1", executable: URL(fileURLWithPath: "/opt/oi/bin/codex-aarch64-apple-darwin"),
                                      modelID: "qwen3-4b-instruct-2507", profileDirectory: root.appendingPathComponent("profile"),
                                      gatewayBaseURL: URL(string: "http://127.0.0.1:4100/v1"), gatewayToken: "sc-local-test-value",
                                      contextLength: 32_768, allowCommands: false, home: root)
        let environment = try OpenInterpreterAdapter().prepareProfile(config)
        let codex = config.profileDirectory.appendingPathComponent("codex")
        #expect(environment["CODEX_HOME"] == codex.path)
        #expect(environment["HOME"] == config.profileDirectory.appendingPathComponent("home").path, "never the person's ~/.codex")
        #expect(environment["SHADOWCODE_GATEWAY_KEY"] == "sc-local-test-value")
        #expect(environment["HTTPS_PROXY"] == GooseAdapter.closedProxy && environment["https_proxy"] == GooseAdapter.closedProxy)
        #expect(environment["NO_PROXY"]?.contains("127.0.0.1") == true)
        #expect(environment.keys.allSatisfy { !$0.hasSuffix("_API_KEY") }, "no cloud keys reach it")

        let toml = try String(contentsOf: codex.appendingPathComponent("config.toml"), encoding: .utf8)
        #expect(!toml.contains("sc-local-test-value"), "the token stays out of the file")
        for line in [#"model_provider = "shadowcode""#, #"approval_policy = "on-request""#, #"approvals_reviewer = "user""#,
                     #"default_permissions = "shadowcode""#, #"harness = """#, "check_for_update_on_startup = false",
                     #"web_search = "disabled""#, #"base_url = "http://127.0.0.1:4100/v1""#, #"env_key = "SHADOWCODE_GATEWAY_KEY""#,
                     #"wire_api = "chat""#, #"":workspace_roots"]"#, #"[permissions.shadowcode.network]"#, "enabled = false"] {
            #expect(toml.contains(line), "\(line)")
        }
        #expect(!toml.contains("danger-full-access") && !toml.contains(#""write""#), "its commands can't write")
        let attributes = try FileManager.default.attributesOfItem(atPath: codex.appendingPathComponent("config.toml").path)
        #expect((attributes[.posixPermissions] as? Int) == 0o600)

        let catalog = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: codex.appendingPathComponent("shadowcode-models.json")))
        let model = catalog["models"][0]
        #expect(model["slug"].string == "qwen3-4b-instruct-2507" && model["apply_patch_tool_type"].string == "freeform")
        #expect(model["context_window"].int == 32_768 && model["base_instructions"].string?.contains("*** Begin Patch") == true)
    }

    @Test func tomlStringsAreEscaped() {
        #expect(OpenInterpreterAdapter.tomlString(#"a "b" \c"# + "\n") == #""a \"b\" \\c\n""#)
    }

    @Test func detectionFindsShadowCodesInstallFirst() async throws {
        let home = temporaryDirectory("oi-home")
        let runtimes = temporaryDirectory("oi-runtimes")
        #expect(await OpenInterpreterAdapter(runtimes: runtimes).detect(home: home).state == .notInstalled)
        let release = try #require(RuntimeInstall.release(for: .openinterpreter))
        let program = RuntimeInstall.root(.openinterpreter, runtimes: runtimes).appendingPathComponent(release.installedProgram)
        try FileManager.default.createDirectory(at: program.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: program)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
        let found = await OpenInterpreterAdapter(runtimes: runtimes).detect(home: home)
        #expect(found.state == .ready && found.executable == program && found.version == "0.0.71")
    }
}
