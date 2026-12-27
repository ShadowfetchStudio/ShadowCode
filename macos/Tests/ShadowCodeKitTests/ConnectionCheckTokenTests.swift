import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct ConnectionCheckTokenTests {
    private actor Trace {
        private(set) var latest: String?
        func record(_ token: String?) { latest = token }
    }

    private struct LocalAdapter: AgentAdapter {
        let kind = AgentKind.hermes
        let role = ConnectionRole.agent
        let capabilities: AdapterCapabilities = [.localModel]
        let profile = FakeACPAdapter().profile
        let trace = Trace()
        let agent = ScriptedAgent()
        var reply = ConnectionCheck.phrase

        func detect(home: URL) async -> Detection { await FakeACPAdapter().detect(home: home) }
        func explanation() -> AdapterExplanation { FakeACPAdapter().explanation() }
        func check(_ config: ConnectionConfig) async -> HealthCheck { await ConnectionCheck.run(adapter: self, config: config) }
        func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
            await trace.record(config.gatewayToken)
            let session = ScriptedSession(folder: workingDirectory, obeysCancel: true) { session, _ in
                await session.say(reply)
            }
            await agent.add(session)
            return session
        }
    }

    private func fixture(_ adapter: LocalAdapter, secrets: any SecretStore = MemorySecretStore()) async throws -> Coordinator {
        let home = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: home.appending(path: "data")), secrets: secrets,
                                home: home, llamaServer: nil, adapters: [.hermes: adapter])
        try await c.store.save(InstalledModel(id: "model", name: "Fixture", fileName: "fixture.gguf", sizeBytes: 1,
                                              sha256: "x", license: "test", sourceURL: "test", contextLength: 65_536))
        return c
    }

    @Test(arguments: [false, true])
    func neitherHandshakeNorReplyLeavesAnUnsavedKey(passes: Bool) async throws {
        let adapter = LocalAdapter(reply: passes ? ConnectionCheck.phrase : "Wrong reply")
        let c = try await fixture(adapter)
        let probe = await c.probeConnection(kind: .hermes, executable: Fixtures.fakeAgent, agentID: "new")
        #expect(probe.outcome == .passed)
        let handshake = try #require(await adapter.trace.latest)
        #expect(try c.secrets.read("gateway-token.new") == nil)
        #expect(await c.gateway.agent(forAuthorization: "Bearer \(handshake)") == nil)

        let check = await c.checkConnection(kind: .hermes, executable: Fixtures.fakeAgent, modelID: "model", agentID: "new")
        #expect(check.outcome == (passes ? .passed : .failed))
        let reply = try #require(await adapter.trace.latest)
        #expect(reply != handshake)
        #expect(try c.secrets.read("gateway-token.new") == nil)
        #expect(await c.gateway.agent(forAuthorization: "Bearer \(reply)") == nil)
        #expect(try await c.agents().isEmpty)

        if passes {
            try await c.connect(kind: .hermes, name: "Local", executable: Fixtures.fakeAgent, modelID: "model", agentID: "new", check: check)
            let key = try #require(try c.secrets.read("gateway-token.new"))
            let saved = await c.checkConnection(kind: .hermes, executable: Fixtures.fakeAgent, modelID: "model", agentID: "new")
            #expect(saved.outcome == .passed)
            #expect(key != reply)
            #expect(await adapter.trace.latest == key)
            #expect(await c.gateway.agent(forAuthorization: "Bearer \(key)") == "new")
        }
        await c.shutdown()
    }

    @Test func refusingKeychainPreventsSavingAndAllowsRetry() async throws {
        let secrets = DeniableSecretStore()
        let c = try await fixture(LocalAdapter(), secrets: secrets)
        let check = await c.checkConnection(kind: .hermes, executable: Fixtures.fakeAgent, modelID: "model", agentID: "new")
        try #require(check.outcome == .passed)
        await #expect(throws: ShadowError.self) {
            try await c.connect(kind: .hermes, name: "Local", executable: Fixtures.fakeAgent, modelID: "model", agentID: "new", check: check)
        }
        #expect(try await c.agents().isEmpty)
        #expect(try secrets.read("gateway-token.new") == nil)
        secrets.denyWrites = false
        try await c.connect(kind: .hermes, name: "Local", executable: Fixtures.fakeAgent, modelID: "model", agentID: "new", check: check)
        #expect(try secrets.read("gateway-token.new") != nil)
        #expect(try await c.agents().count == 1)
        await c.shutdown()
    }

    @Test(arguments: [false, true])
    func failedAgentSaveDiscardsOnlyANewKey(preexisting: Bool) async throws {
        let c = try await fixture(LocalAdapter())
        let prior = preexisting ? "fixture-key" : nil
        if let prior { try c.secrets.write(prior, for: "gateway-token.new") }
        let check = await c.checkConnection(kind: .hermes, executable: Fixtures.fakeAgent, modelID: "model", agentID: "new")
        try #require(check.outcome == .passed)
        try await c.store.setWritesFail(true)
        await #expect(throws: ShadowError.self) {
            try await c.connect(kind: .hermes, name: "Local", executable: Fixtures.fakeAgent, modelID: "model", agentID: "new", check: check)
        }
        try await c.store.setWritesFail(false)
        #expect(try await c.agents().isEmpty)
        #expect(try c.secrets.read("gateway-token.new") == prior)
        try await c.connect(kind: .hermes, name: "Local", executable: Fixtures.fakeAgent, modelID: "model", agentID: "new", check: check)
        let saved = try #require(try c.secrets.read("gateway-token.new"))
        if let prior { #expect(saved == prior) }
        #expect(try await c.gateway.token(for: "new") == saved)
        await c.shutdown()
    }

    @Test func overlappingChecksKeepAccessUntilTheLastCheckIsCancelled() async throws {
        let adapter = LocalAdapter()
        let c = try await fixture(adapter)
        await adapter.agent.pauseNextOpen()
        let pending = Task { await c.checkConnection(kind: .hermes, executable: Fixtures.fakeAgent, modelID: "model", agentID: "new") }
        try #require(try await eventually { await !adapter.agent.sessions.isEmpty })
        let key = try #require(await adapter.trace.latest)
        #expect(try c.secrets.read("gateway-token.new") == nil)
        #expect(await c.gateway.agent(forAuthorization: "Bearer \(key)") == "new")
        let other = await c.checkConnection(kind: .hermes, executable: Fixtures.fakeAgent, modelID: "model", agentID: "new")
        #expect(other.outcome == .passed)
        await #expect(throws: ShadowError.self) {
            try await c.connect(kind: .hermes, name: "Local", executable: Fixtures.fakeAgent, modelID: "model", agentID: "new", check: other)
        }
        #expect(try await c.agents().isEmpty)
        #expect(try c.secrets.read("gateway-token.new") == nil)
        #expect(await adapter.trace.latest == key)
        #expect(await c.gateway.agent(forAuthorization: "Bearer \(key)") == "new")
        pending.cancel()
        await adapter.agent.resumeOpening()
        #expect(await pending.value.outcome == .failed)
        #expect(await c.gateway.agent(forAuthorization: "Bearer \(key)") == nil)
        #expect(try c.secrets.read("gateway-token.new") == nil)
        try await c.connect(kind: .hermes, name: "Local", executable: Fixtures.fakeAgent, modelID: "model", agentID: "new", check: other)
        let saved = try #require(try c.secrets.read("gateway-token.new"))
        #expect(saved != key)
        await c.shutdown()
    }
}
