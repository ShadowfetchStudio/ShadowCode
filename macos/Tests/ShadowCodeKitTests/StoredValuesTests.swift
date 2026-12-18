import Foundation
import Testing
@testable import ShadowCodeKit

extension StoreTests {
    @Test func commandOverridesRequireAnExplicitBoolean() async throws {
        let (store, _, _, agent, url) = try makeStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try await store.save(agent)
        let db = try SQLiteConnection(path: url.path)
        let samples: [(SQLValue, Bool?)] = [
            (.null, nil), (.int(0), false), (.int(1), true), (.int(2), false),
            (.double(1.5), false), (.text("broken"), false), (.blob(Data([1])), false)
        ]
        for (raw, expected) in samples {
            try db.run("UPDATE agents SET allow_commands = ? WHERE id = ?", [raw, agent.id])
            let settings = try #require(try await store.agents().first)
            #expect(settings.allowCommands == expected)
        }
        try db.run("UPDATE agents SET autonomy = ?, allow_commands = 1 WHERE id = ?", ["unknown", agent.id])
        let limited = try #require(try await store.agents().first)
        #expect(limited.autonomy == .readOnly)
    }

    @Test func integersMustBeExactAndDatesFinite() {
        let row = SQLRow(values: ["fraction": .double(1.5), "whole": .double(42), "bad": .double(.infinity)])
        #expect(row.int("fraction") == nil)
        #expect(!row.bool("fraction"))
        #expect(row.int("whole") == 42)
        #expect(row.date("bad") == nil)
        for number in [Double.nan, .infinity, -.infinity, .greatestFiniteMagnitude, Double(Int.max)] {
            #expect(SQLRow(values: ["raw": .double(number)]).int("raw") == nil)
        }
    }

    @Test func conflictingDraftRetriesCompareTheTypedBytes() async throws {
        let (store, workspace, initial, agent, url) = try makeStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var room = initial
        try await seed(store, workspace, &room, agent)
        let stored = Draft(roomID: room.id, body: "let sample = \"\u{00e9}\"")
        var older = stored
        older.updatedAt = stored.updatedAt.addingTimeInterval(-1)
        try await store.saveDraft(stored)
        #expect(try await store.saveDraft(older))
        older.body = "let sample = \"e\u{0301}\""
        #expect(!older.body.utf8.elementsEqual(stored.body.utf8))
        #expect(try await !store.saveDraft(older))
        let current = try #require(try await store.draft(roomID: room.id))
        #expect(current.body.utf8.elementsEqual(stored.body.utf8))
    }

    @Test func corruptedPinOrderAndClockAreContained() async throws {
        let (store, workspace, initial, agent, url) = try makeStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var room = initial
        try await seed(store, workspace, &room, agent)
        let other = Room(workspaceID: workspace.id, title: "Other")
        try await store.save(other)
        let saved = Draft(roomID: other.id, body: "Review")
        try await store.saveDraft(saved)
        try await store.saveDraft(Draft(roomID: room.id, body: "Keep"))
        let db = try SQLiteConnection(path: url.path)
        try db.run("UPDATE rooms SET pin_order = ? WHERE id = ?", [Int.max, room.id])
        await #expect(throws: ShadowError.self) { try await store.setPinned(true, roomID: other.id) }
        #expect(try await store.room(other.id)?.pinOrder == nil)
        try await store.reorderPinned([room.id])
        try await store.setPinned(true, roomID: other.id)
        #expect(try await store.room(other.id)?.pinOrder == 1)
        try db.run("UPDATE drafts SET updated_at = ? WHERE room_id = ?", [Double.infinity, room.id])
        #expect(try await store.latestDraftTime() == saved.updatedAt.timeIntervalSince1970)
        let invalid = Draft(roomID: other.id, body: "Late", updatedAt: Date(timeIntervalSince1970: .infinity))
        await #expect(throws: ShadowError.self) { try await store.saveDraft(invalid) }
        #expect(try await store.draft(roomID: other.id)?.body == "Review")
        let blobs = try db.query("SELECT ? AS emptyBytes, ? AS bytes", [Data(), Data([0,1,0])]).first
        #expect(blobs?["emptyBytes"] == .blob(Data()))
        #expect(blobs?["bytes"] == .blob(Data([0,1,0])))
    }
}
