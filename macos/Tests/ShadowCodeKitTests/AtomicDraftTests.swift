import Foundation
import Testing
@testable import ShadowCodeKit

extension StoreTests {
    @Test(arguments: ["updated", ""])
    func attachmentFailureKeepsTheWholeDraftAndAllowsAnIdenticalRetry(body: String) async throws {
        let (store, workspace, initial, agent, url) = try makeStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var room = initial
        try await seed(store, workspace, &room, agent)
        let reader = try Store(reading: store)
        let db = try SQLiteConnection(path: url.path)
        let saved = Draft(roomID: room.id, body: "Original e\u{0301}", mentions: [agent.id],
                          attachments: ["a.txt"], updatedAt: Date(timeIntervalSince1970: 1))
        let update = Draft(roomID: room.id, body: body, attachments: ["b.txt"], updatedAt: saved.updatedAt.addingTimeInterval(1))
        #expect(try await store.saveDraft(saved))
        try db.execute("""
            CREATE TRIGGER refuse_file BEFORE INSERT ON draft_attachments
            BEGIN SELECT RAISE(ABORT, 'file list unavailable'); END
            """)
        await #expect(throws: ShadowError.self) { try await store.saveDraft(update) }
        let visible = try #require(try await reader.draft(roomID: room.id))
        #expect(visible == saved)
        #expect(visible.body.utf8.elementsEqual(saved.body.utf8))
        try db.execute("DROP TRIGGER refuse_file")
        let reopened = try Store(url: url)
        #expect(try await reopened.draft(roomID: room.id) == saved)
        #expect(try await reopened.saveDraft(update))
        #expect(try await reader.draft(roomID: room.id) == update)
        #expect(try await !store.saveDraft(saved))
    }

    @Test(arguments: ["RAISE(ABORT, 'file list busy')", "RAISE(IGNORE)", "ignoreBody"])
    func aFailedAttachmentClearCannotLeaveAnApparentlyEmptyDraft(_ failure: String) async throws {
        let (store, workspace, initial, agent, url) = try makeStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var room = initial
        try await seed(store, workspace, &room, agent)
        let db = try SQLiteConnection(path: url.path)
        let saved = Draft(roomID: room.id, body: "pending", attachments: ["file.txt"], updatedAt: Date(timeIntervalSince1970: 5))
        #expect(try await store.saveDraft(saved))
        let clear = Draft(roomID: room.id, body: "", updatedAt: saved.updatedAt)
        let operation = failure == "ignoreBody" ? "UPDATE ON drafts WHEN NEW.body = ''" : "DELETE ON draft_attachments"
        let action = failure == "ignoreBody" ? "RAISE(IGNORE)" : failure
        try db.execute("""
            CREATE TRIGGER refuse_clear BEFORE \(operation)
            BEGIN SELECT \(action); END
            """)
        await #expect(throws: ShadowError.self) { try await store.saveDraft(clear) }
        #expect(try await store.draft(roomID: room.id) == saved)
        let current = try #require(try await store.room(room.id))
        let task = TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: agent.id,
                              correlationID: "send", objective: "send")
        await #expect(throws: ShadowError.self) {
            try await store.commitTurn([task], message: nil, in: current, branch: nil, clearDraftThrough: saved.updatedAt)
        }
        let reader = try Store(reading: store)
        #expect(try await reader.task(task.id) == nil)
        #expect(try await reader.draft(roomID: current.id) == saved)
        try db.execute("DROP TRIGGER refuse_clear")
        _ = try await store.commitTurn([task], message: nil, in: current, branch: nil, clearDraftThrough: saved.updatedAt)
        #expect(try await store.draft(roomID: room.id) == nil)
        #expect(try await !store.saveDraft(saved))
    }

    @Test func deferredAttachmentSchemaSupportsTextButMalformedSchemaFailsClosed() async throws {
        let (store, workspace, initial, agent, url) = try makeStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var room = initial
        try await seed(store, workspace, &room, agent)
        let db = try SQLiteConnection(path: url.path)
        try db.execute("DROP TABLE draft_attachments")
        let plain = Draft(roomID: room.id, body: "plain", updatedAt: Date(timeIntervalSince1970: 1))
        #expect(try await store.saveDraft(plain))
        let later = Draft(roomID: room.id, body: "later", attachments: ["missing"], updatedAt: plain.updatedAt.addingTimeInterval(1))
        await #expect(throws: ShadowError.self) { try await store.saveDraft(later) }
        #expect(try await store.draft(roomID: room.id) == plain)
        try db.execute("CREATE TABLE draft_attachments (invalid TEXT)")
        let roomID = room.id
        await #expect(throws: ShadowError.self) { try await store.draft(roomID: roomID) }
        let clear = Draft(roomID: roomID, body: "", updatedAt: later.updatedAt)
        await #expect(throws: ShadowError.self) { try await store.saveDraft(clear) }
        try db.execute("DROP TABLE draft_attachments")
        #expect(try await store.draft(roomID: room.id) == plain)
    }
}
