import Foundation
import Testing
@testable import ShadowCodeKit

/// No shell, network, or agent process. Record the policy delivered to each session.
private actor PolicySession: AgentSession {
    nonisolated let commands: Bool
    private(set) var isAlive = true
    private(set) var prompts = 0
    init(commands: Bool) { self.commands = commands }
    func prompt(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        prompts += 1
        return AsyncThrowingStream { stream in
            stream.yield(.text("Ready"))
            stream.yield(.finished(stopReason: "end_turn", inputTokens: 1, outputTokens: 1))
            stream.finish()
        }
    }
    func answer(permission requestID: String, optionID: String?) {}
    func cancel() {}
    func close() { isAlive = false }
}

private actor PolicyTrace {
    private(set) var sessions: [PolicySession] = []
    var grants: [Bool] { sessions.map(\.commands) }
    private var gate: CheckedContinuation<Void, Never>?
    private var hold = false
    func pause() { hold = true }
    func resume() {
        hold = false
        gate?.resume()
        gate = nil
    }
    func open(_ config: ConnectionConfig) async -> PolicySession {
        let session = PolicySession(commands: config.allowCommands)
        sessions.append(session)
        if hold { await withCheckedContinuation { gate = $0 } }
        return session
    }
}

private struct PolicyAdapter: AgentAdapter {
    let trace = PolicyTrace()
    let kind = AgentKind.hermes
    let role = ConnectionRole.agent
    let capabilities: AdapterCapabilities = [.streaming, .cancellation]
    let profile = FakeACPAdapter().profile
    func detect(home: URL) async -> Detection { await FakeACPAdapter().detect(home: home) }
    func explanation() -> AdapterExplanation { FakeACPAdapter().explanation() }
    func check(_ config: ConnectionConfig) async -> HealthCheck { Self.check }
    static let check = HealthCheck(outcome: .passed, summary: "ok", steps: [], reply: "ok", duration: .zero)
    func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        await trace.open(config)
    }
}

@Suite(.serialized) struct SessionPermissionTests {
    private func fixture(_ root: URL, _ adapter: PolicyAdapter) async throws -> (Coordinator, Room, AgentRecord) {
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")), secrets: MemorySecretStore(),
                                home: root, llamaServer: nil, adapters: [.hermes: adapter])
        _ = try await c.bootstrap()
        let w = try await c.addWorkspace(name: "Work", folder: project)
        let a = try await c.connect(kind: .hermes, name: "Writer", executable: Fixtures.fakeAgent,
                                    modelID: nil, agentID: "writer", check: PolicyAdapter.check)
        let room = try await c.createRoom(workspaceID: w.id, title: "Review", agentIDs: [a.id])
        try await c.setSetting("agents.allow_commands", "1")
        return (c, room, a)
    }

    private func turn(_ c: Coordinator, _ room: Room) async throws {
        let work = try await c.send("Review", roomID: room.id, mentions: room.agentIDs)
        let task = try #require(work.first)
        let done = try await eventually { try await c.store.task(task.id)?.state == .succeeded }
        try #require(done)
    }

    @Test func nextTurnUsesChangedCommandPermission() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, _) = try await fixture(root, adapter)
        try await turn(c, room)
        try await turn(c, room)
        let first = try #require(await adapter.trace.sessions.first)
        #expect(await first.prompts == 2)
        try await c.setSetting("agents.allow_commands", "0")
        try await turn(c, room)
        #expect(await adapter.trace.grants == [true, false])
        #expect(await first.prompts == 2)
        #expect(await !first.isAlive)
        await c.shutdown()
    }

    @Test func lateAgentStartCannotOutliveShutdown() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, _) = try await fixture(root, adapter)
        await adapter.trace.pause()
        _ = try await c.send("Wait for start", roomID: room.id, mentions: room.agentIDs)
        let opened = try await eventually { await adapter.trace.sessions.count == 1 }
        try #require(opened)
        let session = try #require(await adapter.trace.sessions.first)
        await c.shutdown()
        await adapter.trace.resume()
        let closed = try await eventually(.seconds(2)) { await !session.isAlive }
        #expect(closed)
        #expect(await session.prompts == 0)
        await session.close()
    }

    @Test func stopDuringAgentLaunchDoesNotDeliverAPrompt() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, _) = try await fixture(root, adapter)
        await adapter.trace.pause()
        let work = try await c.send("Stop before prompt", roomID: room.id, mentions: room.agentIDs)
        let id = try #require(work.first?.id)
        let opened = try await eventually { await adapter.trace.sessions.count == 1 }
        try #require(opened)
        let session = try #require(await adapter.trace.sessions.first)
        try await c.stop(taskID: id)
        await adapter.trace.resume()
        let cancelled = try await eventually(.seconds(2)) { try await c.store.task(id)?.state == .cancelled }
        #expect(cancelled)
        #expect(await session.prompts == 0)
        await c.shutdown()
    }

    @Test(arguments: [false, true])
    func reducedAccessDuringLaunchRequiresReview(_ readOnly: Bool) async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, agent) = try await fixture(root, adapter)
        await adapter.trace.pause()
        let work = try await c.send("Wait for permission check", roomID: room.id, mentions: room.agentIDs)
        let id = try #require(work.first?.id)
        let opened = try await eventually { await adapter.trace.sessions.count == 1 }
        try #require(opened)
        let first = try #require(await adapter.trace.sessions.first)
        if readOnly {
            var revised = agent
            revised.autonomy = .readOnly
            _ = try await c.updateAgent(revised)
        } else {
            try await c.setSetting("agents.allow_commands", "0")
        }
        await adapter.trace.resume()
        let settled = try await eventually { try await c.store.task(id)?.state.isTerminal == true }
        try #require(settled)
        #expect(try await c.store.task(id)?.state == .failed)
        #expect(await first.prompts == 0)
        try await turn(c, room)
        #expect(await adapter.trace.grants == [true, false])
        #expect(await !first.isAlive)
        await c.shutdown()
    }
}
