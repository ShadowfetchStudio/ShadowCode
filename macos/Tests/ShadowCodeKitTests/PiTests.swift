import Foundation
import Testing
@testable import ShadowCodeKit

/// Pi's RPC session against `fake_pi_rpc.py`, its private profile, and detection.
struct PiTests {
    func session(_ project: URL) async throws -> PiRPCSession {
        let spec = LaunchSpec(executable: URL(fileURLWithPath: "/usr/bin/python3"),
                              arguments: ["-I", Fixtures.directory.appendingPathComponent("fake_pi_rpc.py").path],
                              environment: LaunchSpec.baseEnvironment(home: project.path), workingDirectory: project, grace: 1)
        return try await PiRPCSession.start(spec: spec, workingDirectory: project, stderrLog: nil, knownSecrets: [], timeout: .seconds(20))
    }

    /// Runs one prompt, answering any approval with `answer`, and returns the events.
    func run(_ session: PiRPCSession, _ text: String, answer: String? = nil, cancelAfterText: Bool = false) async throws -> [AgentEvent] {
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

    @Test func approvedEditShowsTheDiffAndRuns() async throws {
        let project = temporaryDirectory("pi-project")
        let calc = project.appendingPathComponent("calc.py")
        try Data("def add(a, b):\n    return a - b\n".utf8).write(to: calc)
        let pi = try await session(project)
        let events = try await run(pi, "please edit", answer: "allow_once")
        let ask = try #require(events.compactMap { if case .permission(let ask) = $0 { ask } else { nil } }.first)
        #expect(ask.kind == .edit && ask.title == "Edit calc.py")
        #expect(ask.diffs.first?.newText == "def add(a, b):\n    return a + b\n" && ask.diffs.first?.insideWorkspace == true)
        #expect(ask.options.map(\.kind) == ["allow_once", "reject_once"])
        #expect(try String(contentsOf: calc, encoding: .utf8).contains("a + b"))
        if case .finished(let reason, let input, let output) = try #require(events.last) {
            #expect(reason == "end_turn" && input == 15 && output == 3)
        } else { Issue.record("no finish") }
        await pi.close()
    }

    @Test func rejectedEditLeavesTheFileAlone() async throws {
        let project = temporaryDirectory("pi-project")
        let calc = project.appendingPathComponent("calc.py")
        try Data("def add(a, b):\n    return a - b\n".utf8).write(to: calc)
        let pi = try await session(project)
        let events = try await run(pi, "please edit", answer: "reject_once")
        #expect(reply(events).contains(#""value": "Reject""#))
        #expect(try String(contentsOf: calc, encoding: .utf8).contains("a - b"))
        // Withdrawing (nil) also refuses.
        let withdrawn = try await run(pi, "please edit", answer: nil)
        #expect(reply(withdrawn).contains(#""value": "Reject""#))
        #expect(try String(contentsOf: calc, encoding: .utf8).contains("a - b"))
        await pi.close()
    }

    @Test func otherDialogsAreCancelledAndUnannouncedCallsRefused() async throws {
        let pi = try await session(temporaryDirectory("pi-project"))
        let dialog = try await run(pi, "a dialog")
        #expect(reply(dialog).contains(#""cancelled": true"#))
        #expect(!dialog.contains { if case .permission = $0 { true } else { false } })
        let unknown = try await run(pi, "unknown call")
        #expect(unknown.contains { if case .declined(_, .unidentifiedTool) = $0 { true } else { false } })
        #expect(reply(unknown).contains(#""value": "Reject""#), "a request ShadowCode can't show is refused")
        await pi.close()
    }

    @Test func stopAbortsTheTurnAndTheSessionStillAnswers() async throws {
        let pi = try await session(temporaryDirectory("pi-project"))
        let clock = ContinuousClock()
        let started = clock.now
        let events = try await run(pi, "slow count", cancelAfterText: true)
        #expect(clock.now - started < .seconds(5))
        if case .finished(let reason, _, _) = try #require(events.last) { #expect(reason == "cancelled") } else { Issue.record("no finish") }
        #expect(reply(try await run(pi, "hello")) == "echo: hello")
        await pi.close()
        #expect(await pi.isAlive == false)
    }

    @Test func aModelFailureIsReported() async throws {
        let pi = try await session(temporaryDirectory("pi-project"))
        await #expect(throws: ShadowError.self) { _ = try await run(pi, "fail please") }
        await pi.close()
    }

    @Test func profileIsPrivateLocalAndGated() throws {
        let root = temporaryDirectory("pi-profile")
        let config = ConnectionConfig(agentID: "p1", executable: URL(fileURLWithPath: "/opt/pi/pi"), modelID: "qwen3-4b-instruct-2507",
                                      profileDirectory: root.appendingPathComponent("profile"), gatewayBaseURL: URL(string: "http://127.0.0.1:4100/v1"),
                                      gatewayToken: "sc-local-test-value", contextLength: 32_768, allowCommands: false, home: root)
        let (arguments, environment) = try PiAdapter().prepareProfile(config)
        let agent = config.profileDirectory.appendingPathComponent("agent")
        let models = try Data(contentsOf: agent.appendingPathComponent("models.json"))
        #expect(String(decoding: models, as: UTF8.self).contains("sc-local-test-value") == false, "the token stays out of the file")
        let json = try JSONDecoder().decode(JSONValue.self, from: models)
        #expect(json["providers"].object?.keys.sorted() == ["shadowcode"])
        #expect(json["providers"]["shadowcode"]["baseUrl"].string == "http://127.0.0.1:4100/v1")
        #expect(json["providers"]["shadowcode"]["apiKey"].string == "$SHADOWCODE_GATEWAY_KEY")
        let settings = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: agent.appendingPathComponent("settings.json")))
        #expect(settings["defaultProjectTrust"].string == "never")
        for flag in ["--no-approve", "--no-extensions", "--no-mcp", "--no-skills", "--no-session"] { #expect(arguments.contains(flag), "\(flag)") }
        #expect(arguments.firstIndex(of: "--agent-dir").map { arguments[$0 + 1] } == agent.path)
        #expect(arguments.firstIndex(of: "-e").map { arguments[$0 + 1] }?.hasSuffix("/shadowcode-gate.js") == true)
        #expect(arguments.firstIndex(of: "--tools").map { arguments[$0 + 1] } == "read,grep,find,ls,edit,write", "no bash without permission")
        #expect(environment["PI_OFFLINE"] == "1" && environment["SHADOWCODE_GATEWAY_KEY"] == "sc-local-test-value")
        #expect(environment.keys.allSatisfy { !$0.hasSuffix("_API_KEY") }, "no cloud keys reach Pi")
        let gate = try String(contentsOf: config.profileDirectory.appendingPathComponent("shadowcode-gate.js"), encoding: .utf8)
        #expect(gate.contains("shadowcode-approval:") && gate.contains("block: true"))

        var withCommands = config
        withCommands.allowCommands = true
        let (more, _) = try PiAdapter().prepareProfile(withCommands)
        #expect(more.firstIndex(of: "--tools").map { more[$0 + 1] }?.hasSuffix(",bash") == true)
    }

    @Test func detectionAcceptsOnlyPi() async throws {
        let home = temporaryDirectory("pi-home")
        let runtimes = temporaryDirectory("pi-runtimes")
        #expect(await PiAdapter(runtimes: runtimes, sharedFolders: []).detect(home: home).state == .notInstalled)
        // Another program called `pi` is not Pi.
        let bin = home.appendingPathComponent(".local/bin")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        let impostor = bin.appendingPathComponent("pi")
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: impostor)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: impostor.path)
        #expect(await PiAdapter(runtimes: runtimes, sharedFolders: []).detect(home: home).state == .notInstalled)
        // ShadowCode's own install (the release folder with its package.json) is found first.
        let folder = runtimes.appendingPathComponent("pi/pi")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(#"{"name":"@earendil-works/pi-coding-agent","version":"1.10.0"}"#.utf8).write(to: folder.appendingPathComponent("package.json"))
        let program = folder.appendingPathComponent("pi")
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: program)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
        let found = await PiAdapter(runtimes: runtimes, sharedFolders: []).detect(home: home)
        #expect(found.state == .ready && found.executable == program && found.version == "1.10.0")
    }
}
