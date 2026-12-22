import Foundation
import Testing
@testable import ShadowCodeKit

private extension Store {
    /// Recovery expired the card; put it back as it was, to see whether anything reserves it.
    func reopenForTest(_ approval: ApprovalRequest) throws {
        try db.run("UPDATE approvals SET state = 'pending', decided_at = NULL WHERE id = ?", [approval.id])
        try db.run("UPDATE tasks SET state = 'awaiting_approval' WHERE id = ?", [approval.taskID])
    }
}

/// SC-055, SC-056 and SC-057: files that can't be read or removed are reported as they are.
@Suite(.serialized, .timeLimit(.minutes(1))) struct CoordinatorFilesTests {
    // MARK: Interrupted conflict resolutions

    @Test func aFileThatCannotBeReadIsNotReportedAsWritten() async throws {
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in await session.finish() }])
        let store = room.coordinator.store
        let file = room.file("away.txt")
        let waiting = ApprovalRequest(id: newID(), taskID: "t", agentID: room.agents[0].id, roomID: room.room.id, kind: .edit, title: "Edit",
                                      detail: "", diffs: [FileDiff(path: file.path, oldText: "before\n", newText: "after\n", insideWorkspace: true)],
                                      options: PermissionAsk.onceOptions, state: .pending, createdAt: .now)
        let task = TaskRecord(id: "t", workspaceID: room.workspace.id, roomID: room.room.id, ownerAgentID: room.agents[0].id,
                              correlationID: "c", objective: "Edit", state: .running)
        let record = ResolvedEditConflict(conflictID: "conflict", roomID: room.room.id, path: file.path, firstAgentName: "A", secondAgentName: "B",
                                          choice: .keepFirst, beforeResolutionText: "before\n", afterResolutionText: "after\n")
        try await store.createTask(task, message: nil)
        try await store.openApproval(waiting)
        try await store.beginConflictResolution(record, approvalIDs: [waiting.id])
        await room.coordinator.shutdown()

        // The folder is unavailable at this launch.
        var c = try await room.relaunched()
        var log = try await c.activityLog().map(\.text)
        #expect(!log.contains { $0.contains("was written before") })
        #expect(log.contains { $0.contains("away.txt") && $0.contains("couldn't be checked") })
        #expect(try await c.undoableConflictResolutions().isEmpty)
        #expect(try await c.store.conflictResolutions(state: .applying).isEmpty)
        // Its request isn't held back by the unfinished record.
        try await c.store.reopenForTest(waiting)
        try await c.decide(approvalID: waiting.id, optionID: "deny")
        #expect(try await c.store.approvals(taskID: "t").map(\.state) == [.denied])
        await c.shutdown()

        // It is back at the next one, with the resolution in it.
        try Data("after\n".utf8).write(to: file)
        c = try await room.relaunched()
        log = try await c.activityLog().map(\.text)
        #expect(log.contains { $0.contains("away.txt") && $0.contains("was written before") })
        #expect(try await c.undoableConflictResolutions().map(\.id) == [record.id])
        await c.shutdown()
    }

    // MARK: Deleting a model

    private func modelRoom() async throws -> (Coordinator, InstalledModel, URL) {
        let root = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(), home: root,
                                llamaServer: Fixtures.fakeLlama, adapters: [:])
        _ = try await c.bootstrap()
        let model = InstalledModel(id: "m", name: "Model", fileName: "m.gguf", sizeBytes: 4, sha256: "", license: "", sourceURL: "", contextLength: 4096)
        try FileManager.default.createDirectory(at: c.paths.models, withIntermediateDirectories: true)
        try await c.store.save(model)
        try await c.setSetting("local_model_id", "m")
        return (c, model, c.paths.models.appendingPathComponent(model.fileName))
    }

    @Test func aModelWhoseFileCannotBeRemovedStaysListed() async throws {
        let (c, model, file) = try await modelRoom()
        try Data("gguf".utf8).write(to: file)
        let folder = c.paths.models.path
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        await #expect(throws: ShadowError.self) { try await c.deleteModel(model.id) }
        #expect(try await c.installedModels().map(\.id) == ["m"])
        #expect(try await c.selectedModelID() == "m")
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder)
        try await c.deleteModel(model.id)
        #expect(try await c.installedModels().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: file.path))
        await c.shutdown()
    }

    @Test func aModelWhoseFileIsAlreadyGoneIsStillRemoved() async throws {
        let (c, model, _) = try await modelRoom()
        try await c.deleteModel(model.id)
        #expect(try await c.installedModels().isEmpty)
        #expect(try await c.selectedModelID() == nil)
        await c.shutdown()
    }

    @Test func deletingAnImportedModelRemovesOnlyTheLink() async throws {
        let (c, model, file) = try await modelRoom()
        let mine = temporaryDirectory().appendingPathComponent("mine.gguf")
        try Data("gguf".utf8).write(to: mine)
        try FileManager.default.createSymbolicLink(at: file, withDestinationURL: mine)
        try await c.deleteModel(model.id)
        #expect((try? FileManager.default.destinationOfSymbolicLink(atPath: file.path)) == nil)
        #expect(try Data(contentsOf: mine) == Data("gguf".utf8))
        await c.shutdown()
    }

    @Test func aModelInUseIsNotDeleted() async throws {
        let (c, model, file) = try await modelRoom()
        try Data("gguf".utf8).write(to: file)
        // The fake runtime takes 3 seconds to load, and holds the model's slot meanwhile.
        try Data().write(to: c.paths.models.appendingPathComponent("slow-start"))
        let loading = Task { try await c.loadModel(model.id) }
        #expect(try await eventually { await c.gatewayStats().active == 1 })
        await #expect(throws: ShadowError.self) { try await c.deleteModel(model.id) }
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(try await c.installedModels().map(\.id) == ["m"])
        try await loading.value
        guard case .ready = await c.modelStatus() else { Issue.record("The model was stopped"); return }
        try await c.deleteModel(model.id)
        #expect(!FileManager.default.fileExists(atPath: file.path))
        await c.shutdown()
    }
}
