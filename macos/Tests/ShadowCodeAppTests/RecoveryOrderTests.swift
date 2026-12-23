import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

extension CrucibleR6AppTests {
    @Test func restartResumesInSubmissionOrder() async throws {
        let root = try appTestScratch.get().appending(path: "recovery-order-\(UUID())")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")), secrets: MemorySecretStore(),
                                home: root, llamaServer: nil, adapters: [.hermes: AppFakeAdapter(kind: .hermes)])
        let model = AppModel(coordinator: c, settings: MemorySettings())
        await model.start()
        let w = try await c.addWorkspace(name: "Work", folder: project)
        let check = await c.checkConnection(kind: .hermes, executable: Self.fakeAgent, modelID: nil, agentID: "ordered")
        let agent = try await c.connect(kind: .hermes, name: "Writer", executable: Self.fakeAgent, modelID: nil,
                                        agentID: "ordered", check: check)
        let room = try await c.createRoom(workspaceID: w.id, title: "Recovery", agentIDs: [agent.id])
        var original: [String] = []
        for n in 1...12 {
            let item = TaskRecord(workspaceID: w.id, roomID: room.id, ownerAgentID: agent.id, correlationID: newID(),
                                  objective: "Order \(n)")
            try await c.store.createTask(item, message: nil)
            original.append(item.id)
        }
        #expect(try await c.inProgressCount() == original.count)
        let report = try await c.store.settleInterruptedWork(quitting: false)
        await model.reloadAll()
        try #require(Set(report.held) == Set(original))
        #expect(try await c.inProgressCount() == 0)
        model.resumeRecovered(report)
        let limit = ContinuousClock.now + .seconds(15)
        var tasks = try await c.tasks(roomID: room.id)
        while tasks.contains(where: { !$0.state.isTerminal }) && ContinuousClock.now < limit {
            try await Task.sleep(for: .milliseconds(20))
            tasks = try await c.tasks(roomID: room.id)
        }
        let sent = tasks.sorted { ($0.dispatchedAt ?? .distantFuture) < ($1.dispatchedAt ?? .distantFuture) }
        #expect(sent.allSatisfy { $0.state == .succeeded })
        #expect(try await c.inProgressCount() == 0)
        #expect(sent.map(\.id) == original)
        #expect(model.recoveryDismissed)
        #expect(model.error == nil)

        try await c.setPaused(true, roomID: room.id)
        let old = try #require(try await c.send("First version", roomID: room.id).first)
        let message = try #require(try await c.messages(roomID: room.id).first { $0.taskID == old.id })
        let edited = try #require(try await c.editMessage(message.id, newText: "Second version").first)
        await model.reloadAll()
        #expect(model.onOtherVersion(old))
        #expect(!model.onOtherVersion(edited))
        model.openVersion(old)
        let switched = ContinuousClock.now + .seconds(3)
        while model.currentRoom?.activeBranchID != old.branchID && ContinuousClock.now < switched {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(model.currentRoom?.id == room.id)
        #expect(!model.onOtherVersion(old))
        #expect(model.onOtherVersion(edited))
        for id in [old.id, edited.id] {
            let task = try #require(try await c.store.task(id))
            #expect(task.state == .paused && task.dispatchedAt == nil)
        }
        await model.shutdown()
    }
}
