import CryptoKit
import Foundation
import Testing
@testable import ShadowCodeKit

/// The fake T3 Code MCP server fixture (Tests/Fixtures/fake_t3_mcp.py), one per test.
final class FakeT3: @unchecked Sendable {
    let process = Process()
    let base: URL
    var mcpAddress: String { base.absoluteString + "/mcp" }

    init() throws {
        let folder = temporaryDirectory("faket3")
        let portFile = folder.appendingPathComponent("port")
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-I", Fixtures.directory.appendingPathComponent("fake_t3_mcp.py").path, "--port-file", portFile.path]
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

    // waitpid, not waitUntilExit: a deinit on a cooperative thread has no run loop to see the
    // exit, and the hung thread stalled the whole suite.
    deinit {
        if process.isRunning { process.terminate() }
        var status: Int32 = 0
        _ = waitpid(process.processIdentifier, &status, 0)
    }

    @discardableResult
    func control(_ path: String, _ body: JSONValue = [:]) async throws -> JSONValue {
        var request = URLRequest(url: base.appendingPathComponent("_test/\(path)"))
        request.httpMethod = "POST"
        request.httpBody = try body.encoded()
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONValue.decode(data)
    }

    func stats() async throws -> JSONValue {
        let (data, _) = try await URLSession.shared.data(from: base.appendingPathComponent("_test/stats"))
        return try JSONValue.decode(data)
    }
}

/// Plays the person in the browser: opens T3 Code's sign-in page, which (in the fixture)
/// approves at once and redirects to ShadowCode's loopback listener.
func approveInBrowser(_ url: URL) async throws {
    _ = try await URLSession.shared.data(from: url)
}

let alphaProject = "2f3543c6-1416-4d14-8901-41edd0972c87"
let betaProject = "47c687d9-8d0d-43f7-8235-95540e3b65fc"
let gammaProject = "a38df260-3517-4c68-85dc-27c6f7c26e3b"
let waitingThread = "mcp:launch:ba9957f595c4baa6686a047f1f0c7cf23c4623ab983ef8268065654fc60cb67a"
let alphaCompleted = "mcp:08389e2c-8950-4638-8fac-fd9ab33371be"

func fixtureJSON(_ name: String) throws -> JSONValue {
    try JSONValue.decode(Data(contentsOf: Fixtures.directory.appendingPathComponent("t3/\(name).json")))
}

/// A connected bridge sharing `scope`, against a fresh fake server.
func connectedBridge(scope: [String], store: Store? = nil, secrets: MemorySecretStore = MemorySecretStore(),
                     fake: FakeT3) async throws -> (ShadowBridge, Store, MemorySecretStore) {
    let store = try store ?? Store(url: temporaryDirectory().appendingPathComponent("db.sqlite"))
    let bridge = ShadowBridge(store: store, secrets: secrets)
    await bridge.configureForTests(poll: .seconds(30), backoff: .milliseconds(100))
    let url = try await bridge.beginSignIn(address: fake.base.absoluteString)
    try await approveInBrowser(url)
    let check = try await bridge.finishSignIn(timeout: .seconds(10))
    #expect(check.passed, "\(check.steps)")
    try await bridge.setScope(scope)
    return (bridge, store, secrets)
}

@Suite("ShadowBridge: T3 Code read model") struct BridgeDecodingTests {
    @Test func recordedT3ResponsesDecode() throws {
        let threads = try fixtureJSON("thread_list_all")["threads"].array!.compactMap(T3Thread.init)
        #expect(threads.count == 4)
        let byID = Dictionary(uniqueKeysWithValues: threads.map { ($0.id, $0) })
        #expect(byID[waitingThread]?.phase == .needsInput)
        #expect(byID[waitingThread]?.runtimeMode == "approval-required")
        #expect(byID[alphaCompleted]?.phase == .done)
        #expect(threads.contains { $0.phase == .failed })
        #expect(byID[alphaCompleted]?.modelAssignment == "fakeacp · default")

        let projects = try fixtureJSON("project_list")["projects"].array!.compactMap(T3Project.init)
        #expect(projects.map(\.title) == ["Test alpha", "Test beta", "Test gamma"])

        let detail = try #require(T3ThreadDetail(try fixtureJSON("thread_read_waiting")))
        #expect(detail.thread.waitingForInput)
        #expect(detail.thread.branch == "main")
        #expect(detail.runs.first?.status == .running)
        #expect(detail.items.first?.kindLabel == "Request")

        let events = try fixtureJSON("events_poll")["events"].array!.compactMap { T3Milestone(event: $0) }
        #expect(events.count >= 2)
        #expect(events.allSatisfy { $0.type == "thread.run_settled" && $0.outcome != nil && $0.threadID != nil })
        #expect(events.first?.summary == "Run completed")
    }

    @Test func unknownStatusesAreKeptNotFatal() {
        #expect(T3RunStatus("rolled_back") == .rolledBack)
        #expect(T3RunStatus("something_new") == .unknown("something_new"))
        #expect(T3ThreadPhase.of(status: .unknown("x"), waitingForInput: false) == .idle)
        #expect(T3ThreadPhase.of(status: .running, waitingForInput: true) == .needsInput)
    }

    @Test func onlySafeAddressesAreAccepted() throws {
        #expect(try T3OAuth.normalize("http://127.0.0.1:3773").absoluteString == "http://127.0.0.1:3773/mcp")
        #expect(try T3OAuth.normalize(" localhost:3773/mcp ").absoluteString == "http://localhost:3773/mcp")
        #expect(try T3OAuth.normalize("https://box.example.test/").absoluteString == "https://box.example.test/mcp")
        #expect(try T3OAuth.normalize("https://box.example.test/mcp?x=1#y").absoluteString == "https://box.example.test/mcp")
        #expect(throws: ShadowError.self) { try T3OAuth.normalize("http://192.168.1.20:3773/mcp") }
        #expect(throws: ShadowError.self) { try T3OAuth.normalize("ftp://127.0.0.1/mcp") }
        #expect(throws: ShadowError.self) { try T3OAuth.normalize("https://user:pw@box.example.test/mcp") }
        #expect(throws: ShadowError.self) { try T3OAuth.normalize("") }
    }

    @Test func callbackIsCheckedForStateIssuerAndErrors() throws {
        let issuer = "http://127.0.0.1:9"
        #expect(try T3OAuth.code(fromCallbackQuery: "code=abc&state=s1&iss=http%3A%2F%2F127.0.0.1%3A9", state: "s1", issuer: issuer) == "abc")
        #expect(throws: ShadowError.self) { try T3OAuth.code(fromCallbackQuery: "code=abc&state=s2&iss=\(issuer)", state: "s1", issuer: issuer) }
        #expect(throws: ShadowError.self) { try T3OAuth.code(fromCallbackQuery: "code=abc&state=s1&iss=http://evil.invalid", state: "s1", issuer: issuer) }
        #expect(throws: ShadowError.denied("Access was declined in T3 Code.")) {
            try T3OAuth.code(fromCallbackQuery: "error=access_denied&state=s1", state: "s1", issuer: issuer)
        }
        #expect(throws: ShadowError.self) { try T3OAuth.code(fromCallbackQuery: "state=s1", state: "s1", issuer: issuer) }
    }

    @Test func pkceUsesS256() {
        let (verifier, challenge) = T3OAuth.pkce()
        #expect(verifier.count >= 43)
        #expect(challenge == T3OAuth.base64url(Data(SHA256.hash(data: Data(verifier.utf8)))))
        #expect(!challenge.contains("=") && !challenge.contains("+") && !challenge.contains("/"))
    }

    @Test func backoffGrowsThenCaps() {
        let seconds = (1...9).map { ShadowBridge.backoff(attempt: $0, jitter: 0).seconds }
        #expect(seconds == [1, 2, 4, 8, 16, 32, 60, 60, 60])
        #expect(ShadowBridge.backoff(attempt: 3, jitter: 0.2).seconds == 4.8)
    }
}

@Suite("ShadowBridge: sign-in and least privilege", .serialized) struct BridgeSignInTests {
    @Test func signInChecksTheConnectionAndKeepsTheTokenOnlyInTheKeychain() async throws {
        let fake = try FakeT3()
        let store = try Store(url: temporaryDirectory().appendingPathComponent("db.sqlite"))
        let secrets = MemorySecretStore()
        let bridge = ShadowBridge(store: store, secrets: secrets)
        let url = try await bridge.beginSignIn(address: fake.base.absoluteString)
        #expect(url.path == "/oauth/mcp/authorize")
        let redirect = try #require(await bridge.pendingRedirectURI())
        #expect(redirect.hasPrefix("http://127.0.0.1:") && redirect.hasSuffix("/callback"))
        try await approveInBrowser(url)
        let check = try await bridge.finishSignIn(timeout: .seconds(10))
        #expect(check.passed)
        #expect(check.steps.map(\.name) == ["Reach T3 Code", "Read tools", "List projects", "Live events"])
        #expect(check.projects.count == 3)
        let account = try #require(await bridge.current().connection?.credentialAccount)
        let token = try #require(try secrets.read(account))
        #expect(token.hasPrefix("fixture-access-"))
        let snapshot = await bridge.current()
        #expect(snapshot.link == .choosingProjects)
        #expect(snapshot.connection?.access == .readOnly)
        #expect(snapshot.connection?.grantedScope == "orchestration:read")
        // Nothing token-like is written to the database.
        let saved = try #require(try await store.setting("bridge.connection"))
        #expect(!saved.contains(token))
        await bridge.stop()
        let bytes = try Data(contentsOf: store.url)
        #expect(bytes.range(of: Data(token.utf8)) == nil)
    }

    @Test func aBroaderGrantIsHandedBack() async throws {
        let fake = try FakeT3()
        try await fake.control("config", ["access": "approval-required"])
        let secrets = MemorySecretStore()
        let bridge = ShadowBridge(store: try Store(url: temporaryDirectory().appendingPathComponent("db.sqlite")), secrets: secrets)
        let url = try await bridge.beginSignIn(address: fake.base.absoluteString)
        try await approveInBrowser(url)
        let check = try await bridge.finishSignIn(timeout: .seconds(10))
        #expect(!check.passed)
        #expect(check.steps.first?.name == "Access level")
        #expect(try secrets.read(ShadowBridge.tokenAccount) == nil)
        #expect(try await fake.stats()["revoked"].array?.count == 1)
        #expect(await bridge.current().connection == nil)
    }

    @Test func declinedOrForgedRepliesAreRefused() async throws {
        let fake = try FakeT3()
        let bridge = ShadowBridge(store: try Store(url: temporaryDirectory().appendingPathComponent("db.sqlite")), secrets: MemorySecretStore())
        for (setting, expected) in [("deny", "declined"), ("bad_state", "didn't match"), ("bad_iss", "different server")] {
            try await fake.control("config", ["deny": false, "bad_state": false, "bad_iss": false])
            try await fake.control("config", .object([setting: true]))
            let url = try await bridge.beginSignIn(address: fake.base.absoluteString)
            try await approveInBrowser(url)
            do {
                _ = try await bridge.finishSignIn(timeout: .seconds(10))
                Issue.record("\(setting) was accepted")
            } catch {
                #expect(error.localizedDescription.contains(expected), "\(error)")
            }
        }
        #expect(await bridge.current().connection == nil)
    }

    @Test func theReadOnlyClientRefusesWriteToolsBeforeSendingThem() async throws {
        let fake = try FakeT3()
        let (bridge, _, secrets) = try await connectedBridge(scope: [alphaProject], fake: fake)
        await bridge.stop()
        let account = try #require(await bridge.current().connection?.credentialAccount)
        let token = try #require(try secrets.read(account))
        let client = MCPClient(url: URL(string: fake.mcpAddress)!, token: token)
        for tool in ["t3_thread_launch", "t3_thread_send", "t3_thread_interrupt", "t3_project_delete", "t3_thread_force_stop"] {
            await #expect(throws: MCPError.refused(tool)) { _ = try await client.callTool(tool, [:]) }
        }
        let calls = try await fake.stats()["stats"]["calls"].object ?? [:]
        #expect(calls.keys.allSatisfy { T3ToolPolicy.readOnly.contains($0) }, "\(calls.keys)")
        // And the server would refuse it too, for this grant (checked with a client allowed to try).
        let unrestricted = MCPClient(url: URL(string: fake.mcpAddress)!, token: token, allowedTools: ["t3_thread_launch"])
        await #expect(throws: MCPError.forbidden("This tool changes the environment, and this MCP client was approved for read-only access.")) {
            _ = try await unrestricted.callTool("t3_thread_launch", ["title": "x", "message": "x"])
        }
    }
}

@Suite("ShadowBridge: MCP replies and pagination", .serialized) struct BridgeReplyTests {
    private func signedInClient(_ fake: FakeT3) async throws -> MCPClient {
        let secrets = MemorySecretStore()
        let bridge = ShadowBridge(store: try Store(url: temporaryDirectory().appendingPathComponent("db.sqlite")), secrets: secrets)
        try await approveInBrowser(try await bridge.beginSignIn(address: fake.base.absoluteString))
        let check = try await bridge.finishSignIn(timeout: .seconds(10))
        try #require(check.passed)
        let account = try #require(await bridge.current().connection?.credentialAccount)
        let token = try #require(try secrets.read(account))
        return MCPClient(url: URL(string: fake.mcpAddress)!, token: token)
    }

    @Test(arguments: [false, true])
    func aRejectedReplyCannotReplaceTheSession(sse: Bool) async throws {
        let fake = try FakeT3()
        try await fake.control("config", ["legacy": true])
        let client = try await signedInClient(fake)
        #expect(try await client.discover().protocolVersion == MCPClient.legacyProtocolVersion)

        let unrelated: [JSONValue] = [
            ["id": 900, "result": ["tools": []]],
            ["result": ["tools": []]],
            ["id": 900, "error": ["code": -32001, "message": "access revoked"]],
        ]
        for reply in unrelated {
            try await fake.control("config", ["tools_reply": reply, "tools_sse": .bool(sse)])
            do {
                _ = try await client.listTools()
                Issue.record("Accepted an unrelated response")
            } catch MCPError.malformed { }
            #expect(try await fake.stats()["stats"]["tools_session"].string == "fixture-session")
        }
        try await fake.control("config", ["tools_reply": .null])
        #expect(try await client.listTools().map(\.name) == ["matched"])
        #expect(try await fake.stats()["stats"]["tools_session"].string == "fixture-session")
    }

    @Test(arguments: [[10, 10], [10, 20, 10], Array(1...200)])
    func stalledPagesLeaveKnownProjectsIntact(cursors: [Int]) async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [alphaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let before = await bridge.current()
        let saved = try await store.bridgeProjects()
        let pages: [JSONValue] = cursors.map { ["projects": [], "nextCursor": .number(Double($0))] }
        try await fake.control("config", ["project_pages": .array(pages)])
        do {
            try await bridge.refreshAll()
            Issue.record("Accepted an incomplete project list")
        } catch MCPError.malformed { }
        #expect(try await fake.stats()["stats"]["project_cursors"].array?.count == cursors.count)
        #expect(await bridge.current() == before)
        #expect(try await store.bridgeProjects() == saved)
    }

    @Test func projectPagesFollowTheCursorAndExcludeArchivedProjects() async throws {
        let fake = try FakeT3()
        let client = try await signedInClient(fake)
        try await fake.control("config", ["project_pages": [
            ["projects": [["id": "first"], ["id": "old", "archivedAt": "2026-01-01"]], "nextCursor": 42],
            ["projects": [["id": "second"]], "nextCursor": .null],
        ]])
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await ShadowBridge.listProjects(client)
        }
        await #expect(throws: CancellationError.self) { _ = try await cancelled.value }
        #expect(try await ShadowBridge.listProjects(client).map(\.id) == ["first", "second"])
        #expect(try await fake.stats()["stats"]["project_cursors"] == [.null, 42])
    }
}

@Suite("ShadowBridge: monitoring", .serialized) struct BridgeMonitoringTests {
    @Test func onlySharedProjectsAreRead() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [alphaProject], fake: fake)
        defer { Task { await bridge.stop() } }
        #expect(try await eventually { await bridge.current().link == .live })
        let snapshot = await bridge.current()
        #expect(!snapshot.threads.isEmpty)
        #expect(snapshot.threads.allSatisfy { $0.projectID == alphaProject })
        #expect(try await store.bridgeThreads().allSatisfy { $0.projectID == alphaProject })
        await #expect(throws: ShadowError.self) { _ = try await bridge.threadDetail(waitingThread) }
        let detail = try await bridge.threadDetail(alphaCompleted)
        #expect(detail.thread.id == alphaCompleted)
        #expect(snapshot.scopedProjects.map(\.id) == [alphaProject])
    }

    @Test func anEventUpdatesTheThreadAndItsCursorIsKept() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [gammaProject, alphaProject], fake: fake)
        defer { Task { await bridge.stop() } }
        #expect(try await eventually { await bridge.current().link == .live })
        #expect(try await eventually { (try await fake.stats()["stats"]["streams_opened"].int ?? 0) >= 3 })
        try await fake.control("emit", ["type": "thread.run_settled", "threadId": .string(waitingThread), "status": "completed",
                                        "outcome": "completed", "runId": "run:1"])
        #expect(try await eventually { await bridge.current().threads.first { $0.id == waitingThread }?.phase == .done })
        let snapshot = await bridge.current()
        #expect(snapshot.recentEvents.first?.outcome == "completed")
        #expect(snapshot.latencies.count == 1)
        #expect(snapshot.latencies[0].appliedMs >= snapshot.latencies[0].receivedMs)
        #expect(try await store.setting("bridge.cursor.thread.run_settled") != nil)
        // Events from projects that aren't shared are not delivered (filtered by the server) or kept.
        try await fake.control("emit", ["type": "thread.run_settled", "threadId": "mcp:328740d9-11bc-4dba-97b9-5a8321634df3",
                                        "projectId": .string(betaProject), "status": "failed", "outcome": "failed"])
        try await Task.sleep(for: .milliseconds(400))
        #expect(try await store.bridgeEvents().allSatisfy { $0.projectID != betaProject })
    }

    @Test func aDroppedStreamResumesFromItsCursor() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [gammaProject], fake: fake)
        defer { Task { await bridge.stop() } }
        #expect(try await eventually { (try await fake.stats()["stats"]["streams_opened"].int ?? 0) >= 3 })
        try await fake.control("emit", ["type": "thread.needs_input", "threadId": .string(waitingThread), "status": "running",
                                        "waitingForInput": true, "kind": "approval", "requestId": "req-1"])
        #expect(try await eventually { await bridge.current().recentEvents.count == 1 })
        let cursor = try #require(try await store.setting("bridge.cursor.thread.needs_input"))
        try await fake.control("drop")
        // Reconnects (refresh, then streams again) and asks to continue from the saved cursor.
        #expect(try await eventually { (try await fake.stats()["stats"]["streams_opened"].int ?? 0) >= 6 })
        let cursors = try await fake.stats()["stats"]["stream_cursors"].array?.compactMap(\.string) ?? []
        #expect(cursors.contains(cursor))
        // Something that happened while it was away still arrives, exactly once.
        try await fake.control("emit", ["type": "thread.input_resolved", "threadId": .string(waitingThread), "status": "running"])
        #expect(try await eventually { await bridge.current().recentEvents.count == 2 })
        #expect(try await store.bridgeEvents().count == 2)
    }

    @Test func aRevokedSignInStopsAndAsksToReconnect() async throws {
        let fake = try FakeT3()
        let (bridge, _, _) = try await connectedBridge(scope: [gammaProject], fake: fake)
        defer { Task { await bridge.stop() } }
        #expect(try await eventually { await bridge.current().link == .live })
        try await fake.control("revoke-all")
        #expect(try await eventually { await bridge.current().link == .expired })
        let opened = try await fake.stats()["stats"]["streams_opened"].int ?? 0
        try await Task.sleep(for: .milliseconds(500))
        // No retry storm against a server that said no.
        #expect(try await fake.stats()["stats"]["streams_opened"].int == opened)
    }

    @Test func externalThreadIDsSurviveARestartAndShowWhileOffline() async throws {
        let fake = try FakeT3()
        let secrets = MemorySecretStore()
        let folder = temporaryDirectory()
        let (bridge, store, _) = try await connectedBridge(scope: [gammaProject, alphaProject],
                                                          store: try Store(url: folder.appendingPathComponent("db.sqlite")), secrets: secrets, fake: fake)
        #expect(try await eventually { await bridge.current().link == .live })
        let before = await bridge.current().threads.map(\.id).sorted()
        let firstSeen = try #require(try await store.bridgeThreadFirstSeen(waitingThread))
        await bridge.stop()
        fake.process.terminate()
        var status: Int32 = 0
        _ = waitpid(fake.process.processIdentifier, &status, 0)  // waitUntilExit hung here (no run loop)
        // A new launch, T3 Code not running: the last known threads are shown under the same IDs.
        let reopened = ShadowBridge(store: try Store(url: folder.appendingPathComponent("db.sqlite")), secrets: secrets)
        await reopened.configureForTests(poll: .seconds(30), backoff: .seconds(30))
        await reopened.start()
        #expect(await reopened.current().threads.map(\.id).sorted() == before)
        #expect(try await eventually { if case .reconnecting = await reopened.current().link { true } else { false } })
        #expect(try await store.bridgeThreadFirstSeen(waitingThread) == firstSeen)
        await reopened.stop()
    }

    @Test func disconnectingRevokesAndForgetsEverything() async throws {
        let fake = try FakeT3()
        let (bridge, store, secrets) = try await connectedBridge(scope: [gammaProject], fake: fake)
        #expect(try await eventually { await bridge.current().link == .live })
        let account = try #require(await bridge.current().connection?.credentialAccount)
        let token = try #require(try secrets.read(account))
        let result = try #require(await bridge.disconnect())
        #expect(result.revocation == .acknowledged)
        #expect(!result.needsRetry)
        #expect(try secrets.read(account) == nil)
        #expect(try secrets.read(ShadowBridge.tokenAccount) == nil)
        #expect(try await fake.stats()["revoked"].array?.compactMap(\.string) == [token])
        #expect(try await store.bridgeThreads().isEmpty)
        #expect(try await store.bridgeEvents().isEmpty)
        #expect(try await store.setting("bridge.connection") == nil)
        #expect(await bridge.current() == BridgeSnapshot())
    }

    @Test(arguments: [true, false])
    func aServerWithoutAllRequiredEventsIsPolled(legacy: Bool) async throws {
        let fake = try FakeT3()
        try await fake.control("config", ["legacy": .bool(legacy), "omit_event": "thread.needs_input"])
        let store = try Store(url: temporaryDirectory().appendingPathComponent("db.sqlite"))
        let secrets = MemorySecretStore()
        let bridge = ShadowBridge(store: store, secrets: secrets)
        await bridge.configureForTests(poll: .milliseconds(200), backoff: .milliseconds(100))
        try await approveInBrowser(try await bridge.beginSignIn(address: fake.base.absoluteString))
        let check = try await bridge.finishSignIn(timeout: .seconds(10))
        #expect(check.passed)
        #expect(check.steps.last?.detail.contains("timer") == true)
        #expect(await bridge.current().connection?.supportsEvents == false)
        try await bridge.setScope([gammaProject])
        defer { Task { await bridge.stop() } }
        #expect(try await eventually { await bridge.current().link == .polling })
        try await fake.control("thread", .object(try fixtureJSON("thread_list_all")["threads"].array!.first { $0["threadId"].string == waitingThread }!
            .object!.merging(["status": "completed", "waitingForInput": false]) { $1 }))
        #expect(try await eventually { await bridge.current().threads.first { $0.id == waitingThread }?.phase == .done })
        await bridge.stop()
        let reopened = ShadowBridge(store: store, secrets: secrets)
        await reopened.start()
        defer { Task { await reopened.stop() } }
        #expect(try await eventually { await reopened.current().link == .polling })
        #expect(try await fake.stats()["stats"]["streams_opened"].int == 0)
    }
}

@Suite("ShadowBridge stage 2 design (not wired)") struct DelegationDesignTests {
    func request(_ mode: T3PermissionMode = .supervised, parent: String? = nil, worktree: String? = "main") -> DelegationRequest {
        DelegationRequest(idempotencyKey: "k1", roomID: "r", requestedByAgentID: "a", t3ProjectID: "p", providerInstanceID: "claudeAgent",
                          model: "m", permissionMode: mode, worktreeBase: worktree, title: "t", brief: "b", budget: DelegationBudget(),
                          parentDelegationKey: parent)
    }

    @Test func policyRefusesRecursionBroadModesAndSecondWriters() {
        #expect(DelegationPolicy.refusal(request(), activeInRoom: 0, activeWriters: [], repositoryBranch: "repo@main") == nil)
        #expect(DelegationPolicy.refusal(request(parent: "k0"), activeInRoom: 0, activeWriters: [], repositoryBranch: "repo@main") != nil)
        #expect(DelegationPolicy.refusal(request(.fullAccess), activeInRoom: 0, activeWriters: [], repositoryBranch: "repo@main") != nil)
        #expect(DelegationPolicy.refusal(request(.autoAcceptEdits), activeInRoom: 0, activeWriters: [], repositoryBranch: "repo@main") != nil)
        #expect(DelegationPolicy.refusal(request(), activeInRoom: 3, activeWriters: [], repositoryBranch: "repo@main") != nil)
        #expect(DelegationPolicy.refusal(request(worktree: nil), activeInRoom: 0, activeWriters: ["repo@main"], repositoryBranch: "repo@main") != nil)
    }

    @Test func statesMoveOnlyForward() {
        #expect(DelegationState.proposed.canMove(to: .launching))
        #expect(!DelegationState.proposed.canMove(to: .running))
        #expect(DelegationState.launching.canMove(to: .running))
        #expect(!DelegationState.verified.canMove(to: .running))
        #expect(!DelegationState.cancelled.canMove(to: .running))
    }

    @Test func evidenceNeedsAnIndependentReview() {
        var evidence = CompletionEvidence(finalMessage: nil, changedFiles: [], build: .init(command: "swift build", exitCode: 0, summary: ""),
                                          tests: .init(command: "swift test", exitCode: 0, summary: ""), reviewThreadID: "t2",
                                          reviewProvider: "claudeAgent", pullRequestURL: nil)
        #expect(!evidence.isComplete(implementingProvider: "claudeAgent"))
        evidence.reviewProvider = "codex"
        #expect(evidence.isComplete(implementingProvider: "claudeAgent"))
        evidence.tests?.exitCode = 1
        #expect(!evidence.isComplete(implementingProvider: "claudeAgent"))
    }
}
