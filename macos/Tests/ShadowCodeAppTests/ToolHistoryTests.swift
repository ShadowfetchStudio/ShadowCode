import Foundation
import Observation
import Synchronization
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

extension AppModelTests {
    @Test func toolHistoryKeepsRepliesSeparateThroughBurstsAndRoomChanges() async throws {
        let root = try appTestScratch.get().appending(path: "tools-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let folder = root.appending(path: "project")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")), secrets: MemorySecretStore(),
                                home: root, llamaServer: nil, adapters: [:])
        let agent = AgentRecord(kind: .hermes, name: "Fixture", executablePath: "/fixture", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await c.store.save(agent)
        let w = try await c.addWorkspace(name: "Tools", folder: folder)
        let room = try await c.createRoom(workspaceID: w.id, title: "Read", agentIDs: [agent.id])
        let other = try await c.createRoom(workspaceID: w.id, title: "Notes", agentIDs: [agent.id])
        try await c.setPaused(true, roomID: room.id)
        let a = try #require(try await c.send("First", roomID: room.id).first)
        let b = try #require(try await c.send("Second", roomID: room.id).first)
        let model = AppModel(coordinator: c, settings: MemorySettings())
        model.rooms = [room, other]
        model.selection = .room(room.id)
        let refreshed = Mutex(false)
        withObservationTracking {
            _ = model.roomTools.count(for: a.id)
        } onChange: { refreshed.withLock { $0 = true } }
        await model.loadRoom(room.id)
        #expect(!refreshed.withLock { $0 })

        for (task, call) in [(a, "1"), (b, "1"), (a, "2")] {
            try await c.store.recordToolCall(taskID: task.id, roomID: room.id, callID: call,
                                             title: "Review", kind: "read", status: "pending")
        }
        await model.loadRoom(room.id)
        #expect(refreshed.withLock { $0 })
        let original = model.toolCalls
        #expect(model.roomTools.calls(for: a.id).map(\.callID) == ["1", "2"])
        #expect(model.roomTools.count(for: b.id) == 1)
        #expect(model.roomTools.calls(for: "unknown").isEmpty)
        try await c.store.recordToolCall(taskID: a.id, roomID: room.id, callID: "1",
                                         title: nil, kind: nil, status: "completed")
        for _ in 0..<200 { model.refreshTools(room.id) }
        #expect(await eventually { model.roomTools.calls(for: a.id).first?.status == "completed" })
        #expect(model.roomTools.calls(for: b.id).map(\.status) == ["pending"])
        #expect(model.toolCalls.map(\.id) == original.map(\.id))
        let saved = try await c.toolCalls(roomID: room.id)
        #expect(model.toolCalls == saved)

        model.refreshTools(room.id)
        model.selection = .room(other.id)
        #expect(model.toolCalls.isEmpty)
        model.refreshTools(room.id)
        await model.loadRoom(other.id)
        #expect(model.roomTools.count(for: a.id) == 0)
        model.selection = .room(room.id)
        await model.loadRoom(room.id)
        #expect(model.roomTools.calls(for: a.id).map(\.status) == ["completed", "pending"])
        #expect(model.messages.map(\.body) == ["First", "Second"])
        #expect(model.error == nil)
        await model.shutdown()
    }
}
