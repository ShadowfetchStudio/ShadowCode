import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct ParticipantTests {
    @Test func twoParticipantChangesBeforeTheViewReloadsBothPersist() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: "participants-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let coordinator = try Coordinator(paths: AppPaths(root: root.appending(path: "data")),
                                          secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let w = try await coordinator.addWorkspace(name: "Local", folder: project)
        let room = try await coordinator.createRoom(workspaceID: w.id, title: "Unassigned", agentIDs: [])
        let model = AppModel(coordinator: coordinator)
        await model.start()
        let agents = ["A", "B"].map {
            AgentRecord(kind: .hermes, name: $0, executablePath: "/bin/true", modelID: nil, state: .connected,
                        lastCheckAt: nil, lastCheckSummary: "")
        }
        for agent in agents { try await coordinator.store.save(agent) }
        await model.reloadAll()
        model.selection = .room(room.id)
        for agent in agents { model.setParticipant(true, agentID: agent.id, roomID: room.id) }
        for _ in 0..<100 where model.currentRoom?.agentIDs.count != 2 && model.error == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(model.error == nil)
        let saved = try #require(try await coordinator.room(room.id))
        #expect(Set(saved.agentIDs) == Set(agents.map(\.id)))
        #expect(saved.revision == room.revision + 2)
        try await coordinator.setParticipant(true, agentID: agents[0].id, roomID: room.id)
        #expect(try await coordinator.room(room.id)?.revision == saved.revision)
        var renamed = saved
        renamed.title = "Keep this title"
        try await coordinator.updateRoom(renamed)
        try await coordinator.setParticipant(false, agentID: agents[1].id, roomID: room.id)
        let final = try #require(try await coordinator.room(room.id))
        #expect(final.title == renamed.title && final.agentIDs == [agents[0].id])
        await #expect(throws: ShadowError.self) { try await coordinator.updateRoom(saved) }
        await #expect(throws: ShadowError.self) {
            try await coordinator.setParticipant(true, agentID: "missing", roomID: room.id)
        }
        await model.shutdown()
    }
}
