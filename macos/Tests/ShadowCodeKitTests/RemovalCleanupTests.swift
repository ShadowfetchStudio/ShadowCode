import Foundation
import Testing
@testable import ShadowCodeKit

private struct CleanupSecrets: SecretStore {
    let memory: MemorySecretStore
    var refuseDeletion: String?
    var refuseRead = false

    func read(_ account: String) throws -> String? {
        if refuseRead { throw ShadowError.denied("private fixture error") }
        return try memory.read(account)
    }

    func write(_ value: String, for account: String) throws { try memory.write(value, for: account) }

    func delete(_ account: String) throws {
        if account == refuseDeletion { throw ShadowError.denied("private fixture error") }
        try memory.delete(account)
    }
}

private final class RevocationTimeout: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() { client?.urlProtocol(self, didFailWithError: URLError(.timedOut)) }
    override func stopLoading() {}
}

private extension Store {
    func hideSavedBridge(_ hidden: Bool) throws {
        try db.execute(hidden ? "CREATE TEMP TABLE settings(unavailable TEXT)" : "DROP TABLE temp.settings")
    }

    func denyBridgeReceipt() throws {
        try db.execute("""
            CREATE TEMP TRIGGER refuse_receipt BEFORE INSERT ON settings
            WHEN NEW.key = 'bridge.connection' BEGIN SELECT RAISE(ABORT, 'private storage detail'); END;
            """)
        try refuseCleanup("bridge_projects")
    }

    func allowBridgeReceipt() throws {
        try db.execute("DROP TRIGGER refuse_receipt; DROP TRIGGER deny_cleanup")
    }

    func refuseCleanup(_ table: String, condition: String = "1") throws {
        try db.execute("""
            CREATE TEMP TRIGGER deny_cleanup BEFORE DELETE ON \(table)
            WHEN \(condition) BEGIN SELECT RAISE(ABORT, 'private fixture error'); END;
            """)
    }
}

@Suite(.serialized) struct RemovalCleanupTests {
    @Test func unconfirmedRevocationKeepsNoTokenAndDoesNotImplySignOut() async throws {
        let fake = try FakeT3()
        let store = try Store(url: temporaryDirectory().appendingPathComponent("bridge.sqlite"))
        let memory = MemorySecretStore()
        let bridge = ShadowBridge(store: store, secrets: memory)
        try await fake.control("config", ["revoke_unavailable": true])
        try await approveInBrowser(try await bridge.beginSignIn(address: fake.mcpAddress))
        try #require(try await bridge.finishSignIn(timeout: .seconds(10)).passed)
        let connection = try #require(await bridge.current().connection)
        let result = try #require(await bridge.disconnect())
        #expect(!result.needsRetry)
        #expect(result.revocation == .unconfirmed)
        #expect(result.message.contains("revoke its access"))
        #expect(try memory.read(connection.credentialAccount) == nil)
        #expect(try await store.setting(ShadowBridge.connectionKey) == nil)
        #expect(try await store.bridgeProjects().isEmpty)

        try await fake.control("config", ["access": "approval-required"])
        try await approveInBrowser(try await bridge.beginSignIn(address: fake.mcpAddress))
        let check = try await bridge.finishSignIn(timeout: .seconds(10))
        #expect(!check.passed)
        #expect(check.steps.first?.detail.contains("didn't confirm") == true)
        #expect(await bridge.current().connection == nil)
    }

    @Test func timeoutAndMissingEndpointAreDistinctFromAcknowledgment() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [RevocationTimeout.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let url = try #require(URL(string: "http://127.0.0.1:1/test"))
        var server = T3OAuth.AuthorizationServer(issuer: url.absoluteString, authorizationEndpoint: url, tokenEndpoint: url,
                                                 registrationEndpoint: url, revocationEndpoint: url,
                                                 resource: url.absoluteString, scopesSupported: [])
        #expect(await T3OAuth.revoke(server, token: "fixture", session: session) == .unconfirmed)
        server.revocationEndpoint = nil
        #expect(await T3OAuth.revoke(server, token: "fixture", session: session) == .unavailable)
    }

    @Test func anUnreadableCredentialStillGetsDeleted() async throws {
        let fake = try FakeT3()
        let store = try Store(url: temporaryDirectory().appendingPathComponent("bridge.sqlite"))
        let memory = MemorySecretStore()
        let bridge = ShadowBridge(store: store, secrets: CleanupSecrets(memory: memory, refuseRead: true))
        try await approveInBrowser(try await bridge.beginSignIn(address: fake.mcpAddress))
        try #require(try await bridge.finishSignIn(timeout: .seconds(10)).passed)
        let account = try #require(await bridge.current().connection?.credentialAccount)
        let result = try #require(await bridge.disconnect())
        #expect(result.revocation == .noBoundToken)
        #expect(!result.needsRetry)
        #expect(!result.message.contains("private fixture error"))
        #expect(try memory.read(account) == nil)
        #expect(try await fake.stats()["revoked"].array?.isEmpty == true)
    }

    @Test(arguments: [true, false], [true, false])
    func retryUsesOnlyTheLocalReceipt(refuseKey: Bool, refuseCache: Bool) async throws {
        let fake = try FakeT3()
        let (bridge, store, memory) = try await connectedBridge(scope: [], fake: fake)
        await bridge.stop()
        let prior = try #require(await bridge.current().connection)
        let account = prior.credentialAccount
        let value = try #require(try memory.read(account))
        if refuseCache { try await store.refuseCleanup("bridge_projects") }
        let faults = CleanupSecrets(memory: memory, refuseDeletion: refuseKey ? account : nil)
        let closing = ShadowBridge(store: store, secrets: faults)
        let result = try #require(await closing.disconnect())
        #expect(result.revocation == .acknowledged)
        #expect(result.credentialRemoved == !refuseKey)
        #expect(result.cacheRemoved == !refuseCache)
        #expect(!result.message.contains(value))
        #expect(!result.message.contains("private fixture error"))
        #expect((try memory.read(account) != nil) == refuseKey)
        #expect(try await store.bridgeProjects().isEmpty == !refuseCache)
        let saved = try await store.setting(ShadowBridge.connectionKey)
        #expect((saved != nil) == result.needsRetry)
        #expect(saved?.contains(value) != true)
        #expect(saved?.contains(fake.mcpAddress) != true)
        let reopened = try Store(url: store.url)
        let next = ShadowBridge(store: reopened, secrets: memory)
        await next.start()
        #expect(await next.current().connection == nil)
        #expect(await next.current().pendingCleanup == (result.needsRetry ? result : nil))
        if result.needsRetry {
            let retry = try #require(await next.disconnect())
            #expect(!retry.needsRetry)
            #expect(retry.revocation == .acknowledged)
        }
        #expect(try memory.read(account) == nil)
        #expect(try await reopened.setting(ShadowBridge.connectionKey) == nil)
        #expect(try await reopened.bridgeProjects().isEmpty)
        #expect(try await fake.stats()["revoked"].array?.count == 1)
        #expect(await next.current() == BridgeSnapshot())
    }

    @Test(arguments: ["read", "malformed", "wrong-account"])
    func unresolvedBindingNeverDeletesTheLegacyItem(failure: String) async throws {
        let fake = try FakeT3()
        let (bridge, store, memory) = try await connectedBridge(scope: [], fake: fake)
        await bridge.stop()
        let saved = try #require(try await store.setting(ShadowBridge.connectionKey))
        let account = try #require(await bridge.current().connection?.credentialAccount)
        try memory.write("unrelated fixture", for: ShadowBridge.tokenAccount)
        try memory.write("other fixture", for: "other")
        let malformed = failure == "malformed" ? "{" :
            #"{"account":"other","credentialRemoved":false,"cacheRemoved":false,"revocation":"unconfirmed"}"#
        if failure == "read" { try await store.hideSavedBridge(true) }
        else { try await store.setSetting(ShadowBridge.connectionKey, malformed) }

        let closing = ShadowBridge(store: store, secrets: memory)
        await closing.start()
        #expect(await closing.current().lastError != nil)
        let result = try #require(await closing.disconnect())
        #expect(result.needsRetry)
        #expect(result.message.contains("Couldn't read"))
        #expect(await closing.current().pendingCleanup == result)
        #expect(try memory.read(ShadowBridge.tokenAccount) == "unrelated fixture")
        #expect(try memory.read("other") == "other fixture")
        #expect(try memory.read(account) != nil)
        #expect(try await store.bridgeProjects().isEmpty == false)
        #expect(try await fake.stats()["revoked"].array?.isEmpty == true)
        if failure == "read" { try await store.hideSavedBridge(false) }
        #expect(try await store.setting(ShadowBridge.connectionKey) == (failure == "read" ? saved : malformed))
        try await store.setSetting(ShadowBridge.connectionKey, saved)
        let retried = try #require(await closing.disconnect())
        #expect(!retried.needsRetry)
        #expect(try memory.read(account) == nil)
        #expect(try memory.read(ShadowBridge.tokenAccount) == "unrelated fixture")
        #expect(try await store.setting(ShadowBridge.connectionKey) == nil)
        #expect(try await fake.stats()["revoked"].array?.isEmpty == true)
    }

    @Test func failedReceiptWarnsOfRestartRiskAndKeepsAnInMemoryRetry() async throws {
        let fake = try FakeT3()
        let (bridge, store, memory) = try await connectedBridge(scope: [], fake: fake)
        await bridge.stop()
        let saved = try #require(try await store.setting(ShadowBridge.connectionKey))
        let account = try #require(await bridge.current().connection?.credentialAccount)
        let closing = ShadowBridge(store: store, secrets: CleanupSecrets(memory: memory, refuseDeletion: account))
        try await fake.control("config", ["revoke_unavailable": true])
        try await store.denyBridgeReceipt()
        let result = try #require(await closing.disconnect())
        #expect(!result.credentialRemoved && !result.cacheRemoved)
        #expect(result.revocation == .unconfirmed)
        #expect(result.message.contains("may reconnect on restart"))
        #expect(!result.message.contains("private"))
        #expect(try await store.setting(ShadowBridge.connectionKey) == saved)
        #expect(try memory.read(account) != nil)
        await closing.start()
        #expect(await closing.current().connection == nil)
        #expect(await closing.current().pendingCleanup == result)
        await #expect(throws: ShadowError.self) { _ = try await closing.beginSignIn(address: fake.mcpAddress) }

        try await store.allowBridgeReceipt()
        try await fake.control("config", ["revoke_unavailable": false])
        let retry = try #require(await closing.disconnect())
        #expect(retry.cacheRemoved && !retry.credentialRemoved)
        #expect(!retry.message.contains("may reconnect on restart"))
        let next = ShadowBridge(store: try Store(url: store.url), secrets: memory)
        await next.start()
        #expect(await next.current().connection == nil)
        #expect(await next.current().pendingCleanup == retry)
        let final = try #require(await next.disconnect())
        #expect(!final.needsRetry)
        #expect(final.revocation == .unconfirmed)
        #expect(try memory.read(account) == nil)
        #expect(try await fake.stats()["revoked"].array?.isEmpty == true)
    }

    @Test func stopPreservesTheLocalOutcomeWhileAnIssuerReplyIsHeld() async throws {
        let fake = try FakeT3()
        let (bridge, store, memory) = try await connectedBridge(scope: [], fake: fake)
        await bridge.stop()
        let account = try #require(await bridge.current().connection?.credentialAccount)
        let closing = ShadowBridge(store: store, secrets: CleanupSecrets(memory: memory, refuseDeletion: account))
        try await fake.control("config", ["hold_revoke": true])
        let removing = Task { await closing.disconnect() }
        try #require(try await eventually { try await fake.stats()["stats"]["holding"].bool == true })
        await closing.stop()
        try await fake.control("release")
        let result = try #require(await removing.value)
        #expect(result.cacheRemoved && !result.credentialRemoved)
        #expect(await closing.current().pendingCleanup == result)
        let next = ShadowBridge(store: try Store(url: store.url), secrets: memory)
        await next.start()
        #expect(await next.current().connection == nil)
        #expect(await next.current().pendingCleanup == result)
        let final = try #require(await next.disconnect())
        #expect(!final.needsRetry)
        #expect(try memory.read(account) == nil)
    }

    @Test func disconnectLeavesThePreUpgradeMarkerIntact() async throws {
        let url = temporaryDirectory().appendingPathComponent("bridge.sqlite")
        do {
            let old = try Store(url: url)
            try await old.saveBridgeProjects([T3Project(id: "marker", title: "Original", workspaceRoot: "fixture")])
            let db = try SQLiteConnection(path: url.path)
            try db.execute("DROP TABLE conflict_resolutions; PRAGMA user_version = 7")
        }
        let active = try Store(url: url)
        let copy = try #require(Store.backups(of: url).first)
        try #require(copy.schema == 7)
        let before = try Data(contentsOf: copy.url)
        try #require(try await active.bridgeProjects().first?.id == "marker")
        let memory = MemorySecretStore()
        try memory.write("unrelated fixture", for: ShadowBridge.tokenAccount)
        let bridge = ShadowBridge(store: active, secrets: memory)
        await bridge.disconnect()
        #expect(try memory.read(ShadowBridge.tokenAccount) == "unrelated fixture")
        #expect(try await active.bridgeProjects().isEmpty)
        let saved = try SQLiteConnection(path: copy.url.path, readOnly: true, standalone: true)
        #expect(try saved.query("SELECT id FROM bridge_projects").first?.string("id") == "marker")
        #expect(try Data(contentsOf: copy.url) == before)
    }

    @Test(arguments: [AgentCleanup.Item.gateway, .routine, .webhook, .budget], [true, false])
    func retryDoesNotReopenAnAgentOrChangeItsFolder(item: AgentCleanup.Item, deleting: Bool) async throws {
        let home = temporaryDirectory()
        let paths = AppPaths(root: home.appendingPathComponent("data"))
        let agent = AgentRecord(kind: .grokBot, name: "Fixture", executablePath: "/fixture", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        let id = agent.id
        let memory = MemorySecretStore()
        let routine = GrokBotAdapter.keyAccount(id)
        let gateway = "gateway-token." + id
        let webhook = GrokBotAdapter.webhookSetting(id)
        let budget = Coordinator.contextBudgetKey(id)
        let refused: String? = item == .gateway ? gateway : item == .routine ? routine : nil
        let secrets = CleanupSecrets(memory: memory, refuseDeletion: refused)
        let c = try Coordinator(paths: paths, secrets: secrets, home: home, llamaServer: nil, adapters: [:])
        try await c.store.save(agent)
        let folder = paths.agentProfile(id)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try memory.write("local fixture", for: gateway)
        try memory.write("routine fixture", for: routine)
        try await c.store.setSetting(webhook, "private fixture address")
        try await c.store.setSetting(budget, "4096")
        try await c.bootstrap()
        if item == .webhook || item == .budget {
            try await c.store.refuseCleanup("settings", condition: "OLD.key = '\(item == .webhook ? webhook : budget)'")
        }
        do {
            try await c.removeAgent(id, deletingFolder: deleting)
            Issue.record("Expected a partial removal warning")
        } catch ShadowError.unavailable(let reason, _) {
            #expect(reason.contains(item.rawValue))
            #expect(!reason.contains("fixture"))
        }
        #expect(try await c.agents().isEmpty)
        #expect(try await c.pendingAgentCleanups().first?.items == [item])
        #expect(FileManager.default.fileExists(atPath: folder.path) == !deleting)
        #expect((try memory.read(routine) != nil) == (item == .routine))
        #expect((try memory.read(gateway) != nil) == (item == .gateway))
        #expect((try await c.store.setting(webhook) != nil) == (item == .webhook))
        #expect((try await c.store.setting(budget) != nil) == (item == .budget))
        await c.shutdown()

        let next = try Coordinator(paths: paths, secrets: memory, home: home, llamaServer: nil, adapters: [:])
        try await next.bootstrap()
        #expect(try await next.agents().isEmpty)
        #expect(try await next.pendingAgentCleanups().first?.items == [item])
        try await next.retryAgentCleanup(id)
        try await next.retryAgentCleanup(id)
        #expect(try await next.pendingAgentCleanups().isEmpty)
        #expect(try await next.agents().isEmpty)
        #expect(try await next.agentDirectory().first?.isRemoved == true)
        #expect(try memory.read(routine) == nil)
        #expect(try memory.read(gateway) == nil)
        #expect(try await next.store.setting(webhook) == nil)
        #expect(try await next.store.setting(budget) == nil)
        #expect(FileManager.default.fileExists(atPath: folder.path) == !deleting)
        await next.shutdown()
    }

    @Test func damagedReceiptsCannotBlockOrRedirectAValidAgentRetry() async throws {
        let home = temporaryDirectory()
        let memory = MemorySecretStore()
        let c = try Coordinator(paths: AppPaths(root: home.appendingPathComponent("data")), secrets: memory,
                                home: home, llamaServer: nil, adapters: [:])
        let pending = AgentCleanup(id: newID(), abandonedSetup: true, items: [.routine])
        let wrongID = newID()
        let brokenID = newID()
        let key = GrokBotAdapter.keyAccount(pending.id)
        try memory.write("fixture", for: key)
        try await c.store.rememberCleanup(pending)
        let wrong = String(decoding: try JSONEncoder().encode(pending), as: UTF8.self)
        try await c.store.setSetting(AgentCleanup.key(for: wrongID), wrong)
        try await c.store.setSetting(AgentCleanup.key(for: brokenID), "{")
        let status = try await c.agentCleanupStatus()
        #expect(status.hasUnreadable)
        #expect(status.pending == [pending])
        for id in [brokenID, wrongID] {
            await #expect(throws: ShadowError.self) { try await c.retryAgentCleanup(id) }
        }
        #expect(try memory.read(key) == "fixture")
        try await c.retryAgentCleanup(pending.id)
        #expect(try memory.read(key) == nil)
        #expect(try await c.agentCleanupStatus().hasUnreadable)
        #expect(try await c.pendingAgentCleanups().isEmpty)
        #expect(try await c.store.setting(AgentCleanup.key(for: brokenID)) == "{")
        #expect(try await c.store.setting(AgentCleanup.key(for: wrongID)) == wrong)
    }

    @Test func abandonedSetupHasItsOwnRetryAndNeverTargetsAnExistingAgent() async throws {
        let home = temporaryDirectory()
        let paths = AppPaths(root: home.appendingPathComponent("data"))
        let id = newID()
        let memory = MemorySecretStore()
        let account = GrokBotAdapter.keyAccount(id)
        let faults = CleanupSecrets(memory: memory, refuseDeletion: account)
        let c = try Coordinator(paths: paths, secrets: faults, home: home, llamaServer: nil, adapters: [:])
        try memory.write("private fixture", for: account)
        let warning = try #require(await c.discardGrokBotRoutine(agentID: id))
        #expect(warning.contains("routine key"))
        #expect(!warning.contains("fixture"))
        let next = try Coordinator(paths: paths, secrets: memory, home: home, llamaServer: nil, adapters: [:])
        let pending = try #require(try await next.pendingAgentCleanups().first)
        #expect(pending.abandonedSetup)
        try await next.retryAgentCleanup(id)
        #expect(try memory.read(account) == nil)
        try await next.store.save(AgentRecord(id: id, kind: .grokBot, name: "Fixture", executablePath: "/fixture", modelID: nil,
                                              state: .connected, lastCheckAt: nil, lastCheckSummary: ""))
        try memory.write("preserve", for: account)
        try await next.store.rememberCleanup(pending)
        try await next.retryAgentCleanup(id)
        #expect(try memory.read(account) == "preserve")
    }
}
