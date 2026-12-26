import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// The fake T3 Code MCP server (Tests/Fixtures/fake_t3_mcp.py).
private final class FakeT3Server: @unchecked Sendable {
    let process = Process()
    let base: URL

    init() throws {
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Fixtures")
        let portFile = try appTestScratch.get().appendingPathComponent("faket3-app-\(UUID().uuidString.prefix(8))")
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-I", fixtures.appendingPathComponent("fake_t3_mcp.py").path, "--port-file", portFile.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        let deadline = Date.now.addingTimeInterval(10)
        var port: String?
        while Date.now < deadline {
            if let text = try? String(contentsOf: portFile, encoding: .utf8), !text.isEmpty { port = text; break }
            Thread.sleep(forTimeInterval: 0.02)
        }
        guard let port else { process.terminate(); throw ShadowError.timeout("fake T3 didn't start") }
        base = URL(string: "http://127.0.0.1:\(port)")!
    }

    deinit {  // waitpid: waitUntilExit can hang on a cooperative thread (no run loop)
        if process.isRunning { process.terminate() }
        var status: Int32 = 0
        _ = waitpid(process.processIdentifier, &status, 0)
    }
}

@MainActor @Suite(.serialized) struct BridgeModelTests {
    func makeModel() async throws -> AppModel {
        let root = try appTestScratch.get()
            .appendingPathComponent("sc-app-bridge-\(UUID().uuidString.prefix(8))")
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: coordinator, settings: MemorySettings())
        await model.start()
        return model
    }

    func waitFor(_ condition: () -> Bool) async throws -> Bool {
        for _ in 0..<500 where !condition() { try await Task.sleep(for: .milliseconds(20)) }
        return condition()
    }

    @Test func theGuidedConnectionEndsInMissionControl() async throws {
        let fake = try FakeT3Server()
        let model = try await makeModel()
        let bridge = model.bridge
        #expect(!bridge.isConnected)
        // The "browser": loads T3 Code's sign-in page, which (in the fixture) approves at once.
        var opened: [URL] = []
        bridge.openURL = { url in
            opened.append(url)
            Task { _ = try? await URLSession.shared.data(from: url) }
        }
        bridge.openConnect()
        #expect(bridge.showConnect && bridge.step == .address)
        bridge.address = fake.base.absoluteString
        bridge.beginSignIn()
        #expect(try await waitFor { if case .result = bridge.step { true } else { false } })
        guard case .result(let check) = bridge.step else { return }
        #expect(check.passed)
        #expect(opened.count == 1 && opened[0].path == "/oauth/mcp/authorize")
        #expect(bridge.isConnected)
        bridge.step = .chooseProjects
        #expect(bridge.snapshot.availableProjects.count == 3)
        bridge.chosenProjects = ["a38df260-3517-4c68-85dc-27c6f7c26e3b"]
        bridge.saveScope()
        #expect(try await waitFor { model.selection == .missionControl })
        #expect(!bridge.showConnect)
        #expect(try await waitFor { bridge.snapshot.link == .live })
        #expect(bridge.groups.map(\.project.title) == ["Test gamma"])
        #expect(bridge.count(.needsInput) == 1)
        let waiting = try #require(bridge.snapshot.needsInput.first)
        bridge.select(waiting.id)
        #expect(try await waitFor { bridge.detail != nil })
        #expect(bridge.detail?.thread.id == waiting.id)
        var narrowed = bridge.snapshot
        narrowed.connection?.projectScope = []
        narrowed.threads = []
        bridge.detailLoading = true
        bridge.detailError = "Previous scope"
        bridge.apply(narrowed)
        #expect(bridge.selectedThreadID == nil)
        #expect(bridge.detail == nil)
        #expect(!bridge.detailLoading)
        #expect(bridge.detailError == nil)
        bridge.disconnect()
        #expect(try await waitFor { !bridge.isConnected })
        await model.shutdown()
    }

    /// SC-109: the result of the connection test is spoken once, passed or not.
    @Test func theConnectionTestsResultIsSpoken() async throws {
        let fake = try FakeT3Server()
        let model = try await makeModel()
        var spoken: [String] = []
        model.announcer.isFront = { true }
        model.announcer.speak = { spoken.append($0.text) }
        let bridge = model.bridge
        bridge.openURL = { url in Task { _ = try? await URLSession.shared.data(from: url) } }
        for (address, words) in [("http://192.168.1.50:3773", "https"), (fake.base.absoluteString, "Connection test passed.")] {
            spoken = []
            bridge.address = address
            bridge.beginSignIn()
            #expect(try await waitFor { bridge.step != .starting && !spoken.isEmpty }, "nothing was said")
            try await Task.sleep(for: .milliseconds(500))
            #expect(spoken.count == 1 && spoken.first?.contains(words) == true, "\(spoken)")
        }
        #expect(BridgeText.result(BridgeCheck(steps: [.init(name: "Sign in", detail: "Done", passed: true), .init(name: "Read projects", detail: "Refused", passed: false)], projects: []))
            == "Connection test failed. Read projects: Refused")
        await model.shutdown()
    }

    @Test func aBadAddressExplainsWhatToDo() async throws {
        let model = try await makeModel()
        let bridge = model.bridge
        bridge.openURL = { _ in Issue.record("no browser should open") }
        bridge.openConnect()
        bridge.address = "http://192.168.1.50:3773"
        bridge.beginSignIn()
        #expect(try await waitFor { bridge.error != nil })
        #expect(bridge.step == .address)
        #expect(bridge.error?.message.contains("https") == true)
        await model.shutdown()
    }

    @Test func statusAndEvidenceTextIsPlainAndTrue() throws {
        let server = T3OAuth.AuthorizationServer(issuer: "http://127.0.0.1:1", authorizationEndpoint: URL(string: "http://127.0.0.1:1/a")!,
                                                 tokenEndpoint: URL(string: "http://127.0.0.1:1/t")!, registrationEndpoint: URL(string: "http://127.0.0.1:1/r")!,
                                                 revocationEndpoint: nil, resource: "http://127.0.0.1:1/mcp", scopesSupported: [])
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let connection = BridgeConnection(mcpURL: URL(string: "http://127.0.0.1:3773/mcp")!, server: server, clientID: "c", access: .readOnly,
                                          grantedScope: "orchestration:read", expiresAt: now.addingTimeInterval(29.5 * 86_400), connectedAt: now,
                                          serverName: "T3 Code", serverVersion: "0.1.16", supportsEvents: true, projectScope: ["p"], scopeChosen: true)
        var snapshot = BridgeSnapshot()
        #expect(BridgeText.status(snapshot) == "Not connected")
        snapshot.connection = connection
        snapshot.link = .live
        #expect(BridgeText.status(snapshot) == "Live · T3 Code 0.1.16 at 127.0.0.1:3773")
        snapshot.link = .reconnecting(attempt: 2, retryAt: now.addingTimeInterval(4), reason: "x")
        #expect(BridgeText.status(snapshot, now: now) == "Can't reach T3 Code · trying again in 4 s")
        snapshot.link = .expired
        #expect(BridgeText.status(snapshot).contains("reconnect"))
        #expect(BridgeText.expiry(connection, now: now).hasPrefix("Sign-in ends in 29 days"))
        #expect(BridgeText.runtimeMode("approval-required") == "Supervised")
        #expect(BridgeText.runtimeMode("full-access") == "Full access")

        var thread = T3Thread(id: "t", projectID: "p", title: "Fix", status: .completed, providerInstanceID: "codex", model: "gpt-5.5")
        #expect(BridgeText.evidence(thread, runs: [], events: []).isEmpty)
        let running = T3Thread(id: "r", projectID: "p", title: "Busy", status: .running, providerInstanceID: "codex", model: "gpt-5.5")
        #expect(BridgeText.evidence(running, runs: [], events: []) == ["Not finished yet."])
        thread.pullRequests = [T3PullRequest(url: "https://github.com/o/r/pull/1", state: "open", watching: false)]
        thread.branch = "fix-1"
        let settled = T3Milestone(id: "m", eventID: "e", type: "thread.run_settled", occurredAt: now, projectID: "p", threadID: "t", outcome: "completed")
        let lines = BridgeText.evidence(thread, runs: [], events: [settled])
        #expect(lines.count == 3)
        #expect(lines[0].hasPrefix("Run completed at"))
        #expect(lines[1] == "Pull request open: https://github.com/o/r/pull/1")
        #expect(lines[2] == "Branch fix-1")
    }

    @Test func filtersGroupsAndModelAssignmentsComeFromThreads() async throws {
        let model = try await makeModel()
        let bridge = model.bridge
        var snapshot = BridgeSnapshot()
        let server = T3OAuth.AuthorizationServer(issuer: "x", authorizationEndpoint: URL(string: "http://127.0.0.1/a")!, tokenEndpoint: URL(string: "http://127.0.0.1/t")!,
                                                 registrationEndpoint: URL(string: "http://127.0.0.1/r")!, revocationEndpoint: nil, resource: "r", scopesSupported: [])
        snapshot.connection = BridgeConnection(mcpURL: URL(string: "http://127.0.0.1:1/mcp")!, server: server, clientID: "c", access: .readOnly, grantedScope: "",
                                               expiresAt: .distantFuture, connectedAt: .now, serverName: "T3 Code", serverVersion: "0.1.16",
                                               supportsEvents: true, projectScope: ["a", "b"], scopeChosen: true)
        snapshot.availableProjects = [T3Project(id: "a", title: "Alpha", workspaceRoot: "/a"), T3Project(id: "b", title: "Beta", workspaceRoot: "/b"),
                                      T3Project(id: "c", title: "Not shared", workspaceRoot: "/c")]
        snapshot.threads = [
            T3Thread(id: "1", projectID: "a", title: "Waits", status: .running, waitingForInput: true, providerInstanceID: "claudeAgent", model: "opus"),
            T3Thread(id: "2", projectID: "a", title: "Runs", status: .running, providerInstanceID: "claudeAgent", model: "opus"),
            T3Thread(id: "3", projectID: "b", title: "Broke", status: .failed, providerInstanceID: "codex", model: "gpt"),
            T3Thread(id: "4", projectID: "b", title: "Done", status: .completed, providerInstanceID: "codex", model: "gpt"),
        ]
        bridge.apply(snapshot)
        #expect(bridge.groups.map(\.project.title) == ["Alpha", "Beta"])
        // A project whose thread needs a person comes first.
        var urgent = snapshot
        urgent.threads[0].projectID = "b"
        bridge.apply(urgent)
        #expect(bridge.groups.map(\.project.title) == ["Beta", "Alpha"])
        bridge.apply(snapshot)
        let counts: [Int] = [bridge.count(.needsInput), bridge.count(.working), bridge.count(.failed), bridge.count(.done)]
        #expect(counts == [1, 1, 1, 1])
        bridge.filter = .failed
        #expect(bridge.groups.map(\.project.title) == ["Beta"])
        #expect(bridge.groups.first?.threads.map(\.title) == ["Broke"])
        #expect(bridge.modelAssignments.first?.name == "claudeAgent · opus")
        #expect(bridge.modelAssignments.first?.working == 1)
        await model.shutdown()
    }
}
