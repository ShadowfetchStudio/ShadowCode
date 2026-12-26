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
