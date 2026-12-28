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

private struct RefusingBridgeDeletion: SecretStore {
    let memory: MemorySecretStore
    func read(_ account: String) throws -> String? { try memory.read(account) }
    func write(_ value: String, for account: String) throws { try memory.write(value, for: account) }
    func delete(_ account: String) throws { throw ShadowError.denied("private fixture detail") }
}

private struct LockedBridgeSecrets: SecretStore {
    let memory: MemorySecretStore
    func read(_ account: String) throws -> String? {
        if try memory.read("locked") != nil { throw ShadowError.denied("private Keychain detail") }
        return try memory.read(account)
    }
    func write(_ value: String, for account: String) throws { try memory.write(value, for: account) }
    func delete(_ account: String) throws { try memory.delete(account) }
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
        #expect(try await waitFor { bridge.disconnectResult != nil })
        #expect(bridge.disconnectResult?.revocation == .acknowledged)
        #expect(bridge.disconnectResult?.needsRetry == false)
        await model.shutdown()
    }

    @Test func localFailureIsVisibleAndRetrySurvivesReopening() async throws {
        let fake = try FakeT3Server()
        let root = try appTestScratch.get().appendingPathComponent(UUID().uuidString)
        let url = root.appendingPathComponent("bridge.sqlite")
        let store = try Store(url: url)
        let memory = MemorySecretStore()
        let first = ShadowBridge(store: store, secrets: RefusingBridgeDeletion(memory: memory))
        let page = try await first.beginSignIn(address: fake.base.absoluteString)
        _ = try await URLSession.shared.data(from: page)
        try #require(try await first.finishSignIn(timeout: .seconds(10)).passed)
        let closing = BridgeModel(bridge: first, store: store)
        await closing.start()
        try #require(try await waitFor { closing.isConnected })
        var spoken: [String] = []
        closing.announce = { spoken.append($0) }
        closing.disconnect()
        try #require(try await waitFor { !closing.disconnecting })
        let result = try #require(closing.disconnectResult)
        #expect(result.needsRetry)
        #expect(result.cacheRemoved && !result.credentialRemoved)
        #expect(result.revocation == .acknowledged)
        #expect(!result.message.contains("private fixture detail"))
        #expect(spoken == [result.message])

        let reopened = try Store(url: url)
        let second = ShadowBridge(store: reopened, secrets: memory)
        await second.start()
        let retry = BridgeModel(bridge: second, store: reopened)
        await retry.start()
        try #require(try await waitFor { retry.disconnectResult == result })
        #expect(!retry.isConnected)
        retry.disconnect()
        try #require(try await waitFor { !retry.disconnecting })
        #expect(retry.disconnectResult?.needsRetry == false)
        #expect(retry.disconnectResult?.revocation == .acknowledged)
        #expect(!retry.isConnected)
    }

    @Test func keychainReadFailureRetriesTheSameGrantWithoutSigningInAgain() async throws {
        let fake = try FakeT3Server()
        let root = try appTestScratch.get().appendingPathComponent(UUID().uuidString)
        let store = try Store(url: root.appendingPathComponent("bridge.sqlite"))
        let memory = MemorySecretStore()
        let first = ShadowBridge(store: store, secrets: memory)
        let page = try await first.beginSignIn(address: fake.base.absoluteString)
        _ = try await URLSession.shared.data(from: page)
        try #require(try await first.finishSignIn(timeout: .seconds(10)).passed)
        let account = try #require(await first.current().connection?.credentialAccount)
        await first.stop()
        try memory.write("yes", for: "locked")
        let restored = ShadowBridge(store: store, secrets: LockedBridgeSecrets(memory: memory))
        await restored.start()
        let model = BridgeModel(bridge: restored, store: store)
        await model.start()
        try #require(try await waitFor { model.snapshot.link == .keychainUnavailable })
        #expect(BridgeText.status(model.snapshot).contains("Keychain"))
        #expect(!BridgeText.status(model.snapshot).contains("ended"))
        #expect(model.snapshot.lastError?.contains("private") == false)
        #expect(try memory.read(account) != nil)
        try memory.delete("locked")
        model.reloadSavedConnection()
        try #require(try await waitFor { model.snapshot.link == .choosingProjects })
        #expect(model.snapshot.lastError == nil)
        #expect(model.snapshot.connection?.credentialAccount == account)
        await restored.stop()
    }

    @Test(arguments: [false, true])
    func reconnectCleanupSurvivesRestartAndOnlyRemovesOldGrants(disconnectFirst: Bool) async throws {
        let fake = try FakeT3Server()
        let root = try appTestScratch.get().appendingPathComponent(UUID().uuidString)
        let url = root.appendingPathComponent("bridge.sqlite")
        let store = try Store(url: url)
        let memory = MemorySecretStore()
        let bridge = ShadowBridge(store: store, secrets: RefusingBridgeDeletion(memory: memory))
        var accounts: [String] = []
        for _ in 0..<3 {
            let page = try await bridge.beginSignIn(address: fake.base.absoluteString)
            _ = try await URLSession.shared.data(from: page)
            try #require(try await bridge.finishSignIn(timeout: .seconds(10)).passed)
            let connection = try #require(await bridge.current().connection)
            #expect(connection.needsPreviousCleanup == !accounts.isEmpty)
            accounts.append(connection.credentialAccount)
        }
        let active = try #require(accounts.last)
        let token = try #require(try memory.read(active))
        let saved = try #require(try await store.setting(ShadowBridge.connectionKey))
        #expect(!saved.contains(token))
        #expect(!saved.contains("private fixture detail"))
        if disconnectFirst {
            let result = try #require(await bridge.disconnect())
            #expect(result.needsRetry)
            #expect(result.message.contains("previous sign-in"))
        }
        await bridge.stop()
        let reopened = try Store(url: url)
        let next = ShadowBridge(store: reopened, secrets: memory)
        await next.start()
        let model = BridgeModel(bridge: next, store: reopened)
        await model.start()
        if disconnectFirst {
            try #require(try await waitFor { model.disconnectResult?.needsRetry == true })
            model.disconnect()
            try #require(try await waitFor { !model.disconnecting })
            #expect(model.disconnectResult?.needsRetry == false)
            #expect(try memory.read(active) == nil)
        } else {
            try #require(try await waitFor { model.snapshot.connection?.needsPreviousCleanup == true })
            let projects = try await reopened.bridgeProjects()
            let cursor = ShadowBridge.cursorKey("test")
            try await reopened.setSetting(cursor, "preserved")
            model.retryPreviousCleanup()
            try #require(try await waitFor { model.snapshot.connection?.needsPreviousCleanup == false })
            #expect(model.snapshot.connection?.credentialAccount == active)
            #expect(try memory.read(active) == token)
            #expect(try await reopened.bridgeProjects() == projects)
            #expect(try await reopened.setting(cursor) == "preserved")
            let check = ShadowBridge(store: reopened, secrets: memory)
            await check.start()
            #expect(await check.current().connection?.needsPreviousCleanup == false)
            await check.stop()
        }
        for account in accounts.dropLast() { #expect(try memory.read(account) == nil) }
        await next.stop()
    }

    @Test func agentListWarnsAboutAnUnreadableReceiptAlongsideValidRetries() async throws {
        let model = try await makeModel()
        let store = model.coordinator.store
        let pending = AgentCleanup(id: newID(), abandonedSetup: true, items: [.routine])
        try await store.rememberCleanup(pending)
        try await store.setSetting(AgentCleanup.key(for: newID()), "{")
        try await model.reloadAgents()
        #expect(model.pendingAgentCleanups == [pending])
        #expect(model.agentCleanupWarning?.contains("couldn't be read") == true)
        await model.shutdown()
    }

    @Test func disconnectOnlyPromisesToClearTheActiveLibrary() {
        let note = BridgeSettings.disconnectNote(hasCopies: false)
        #expect(note.contains("active library"))
        #expect(note.contains("ask T3 Code"))
        #expect(!note.contains(LibraryCopyText.note))
        #expect(BridgeSettings.disconnectNote(hasCopies: true) == note + LibraryCopyText.note)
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
        #expect(!BridgeText.reconnect.contains("Settings"))
        #expect(!BridgeText.reconnect.contains("30 days"))
        #expect(!BridgeText.signInStorage.contains("30 days"))
        #expect(BridgeText.signInStorage.contains("T3 Code sets"))
        #expect(BridgeText.expiry(connection, now: now).hasPrefix("Sign-in ends in 29 days"))
        let short = BridgeText.expiry(connection, now: connection.expiresAt.addingTimeInterval(-3600))
        #expect(short.contains(connection.expiresAt.formatted(date: .abbreviated, time: .shortened)))
        snapshot.link = .choosingProjects
        #expect(BridgeText.status(snapshot, now: connection.expiresAt).contains("Sign-in ended"))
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
