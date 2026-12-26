import Foundation
import Testing
@testable import ShadowCodeKit

@Suite(.serialized) struct OwnershipBoundaryTests {
    // SC26-33. The callback runs after sqlite3_close. A path created here is a
    // new file, not SQLite's earlier shared memory or log.
    @Test(arguments: ["-wal", "-shm", "-journal"])
    func aLateCompanionSurvivesBackupCleanup(_ suffix: String) throws {
        let folder = temporaryDirectory()
        let copy = folder.appendingPathComponent("db.partial-\(UUID())")
        let side = URL(fileURLWithPath: copy.path + suffix)
        let database = try SQLiteConnection(path: ":memory:")
        try Store.migrate(database)
        let sentinel = Data("later fixture".utf8)
        var injected = false
        var thrown: Error?
        do {
            try database.copy(to: copy.path) { _ in
                do {
                    if FileManager.default.fileExists(atPath: side.path) {
                        try FileManager.default.moveItem(at: side, to: folder.appendingPathComponent("earlier"))
                    }
                    try sentinel.write(to: side, options: .withoutOverwriting)
                    injected = true
                } catch { thrown = error }
            }
        } catch {
            // Refusing publication is safe provided the late arrival survives.
            if !injected { throw error }
        }
        if let thrown { throw thrown }
        try #require(injected)
        #expect((try? Data(contentsOf: side)) == sentinel)
    }

    // SC26-34. The confirmation promised to unlink an import. An unrelated
    // same-size regular file now occupies the link's name.
    @Test func aConfirmedUnlinkCannotRemoveAReplacementFile() async throws {
        let root = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: root), secrets: MemorySecretStore(),
                                home: root, llamaServer: nil, adapters: [:])
        let source = root.appendingPathComponent("my-source.gguf")
        let original = Data("AAAA".utf8), replacement = Data("BBBB".utf8)
        try original.write(to: source)
        var model = ModelCatalog.qwen3_4b
        model.sizeBytes = Int64(original.count)
        model.sha256 = try FileHash.sha256(source)
        try await c.importModel(model, from: source)
        let link = c.paths.models.appendingPathComponent(model.fileName)
        let confirmed = try #require(c.importedModelSource(model.fileName))
        try #require(confirmed.resolvingSymlinksInPath() == source.resolvingSymlinksInPath())
        try FileManager.default.moveItem(at: link, to: root.appendingPathComponent("kept-link"))
        try replacement.write(to: link, options: .withoutOverwriting)
        do { try await c.deleteModel(model.id) } catch is ShadowError { }
        #expect((try? Data(contentsOf: link)) == replacement)
        #expect((try? Data(contentsOf: source)) == original)
        await c.shutdown()
    }

    @Test func wallClockAdvanceCannotPurgeAnotherActiveUndo() async throws {
        let (c, workspace, _, _) = try await RoomLifecycleTests().make()
        let recent = try await c.createRoom(workspaceID: workspace.id, title: "New", agentIDs: [])
        _ = try await c.saveDraft(Draft(roomID: recent.id, body: "preserve"))
        try await c.deleteRoom(recent.id)
        await c.purgeDeletedRooms(everything: false, now: Date.now.addingTimeInterval(60))
        #expect(try await c.undoDeleteRoom(recent.id))
        #expect(try await c.draft(roomID: recent.id)?.body == "preserve")
        await c.shutdown()
    }

    // SC26-36. Use a fixed clock so scheduling delays cannot change which deadline has passed.
    @Test func oneRoomsExpiryMustNotShortenAnotherRoomsUndo() async throws {
        let (c, workspace, _, _) = try await RoomLifecycleTests().make()
        let expired = try await c.createRoom(workspaceID: workspace.id, title: "Older", agentIDs: [])
        let recent = try await c.createRoom(workspaceID: workspace.id, title: "Newer", agentIDs: [])
        _ = try await c.saveDraft(Draft(roomID: recent.id, body: "keep this draft"))
        let db = try SQLiteConnection(path: c.paths.database.path)
        let window = Double(Coordinator.deleteUndoWindow.components.seconds)
        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let later = reference.addingTimeInterval(-window + 0.45)
        try db.run("UPDATE rooms SET deleted_at = ? WHERE id = ?", [reference.addingTimeInterval(-window), expired.id])
        try db.run("UPDATE rooms SET deleted_at = ? WHERE id = ?", [later, recent.id])
        await c.purgeDeletedRooms(everything: false, now: reference)
        #expect(try await !c.undoDeleteRoom(expired.id))
        #expect(try await c.undoDeleteRoom(recent.id))
        #expect(try await c.draft(roomID: recent.id)?.body == "keep this draft")
        await c.shutdown()
    }
}
