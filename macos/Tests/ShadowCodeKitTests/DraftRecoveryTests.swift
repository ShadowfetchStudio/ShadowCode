import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct DraftRecoveryTests {
    private let folder = temporaryDirectory()
    private let damage = Data(repeating: 0x41, count: 8192)
    private var live: URL { folder.appendingPathComponent("restore.sqlite") }

    private func fixture(body: String = "Unsent e\u{0301}\0text", files: [String] = ["a/notes.txt", "b/notes.txt"]) async throws -> (Store, Draft) {
        let store = try Store(url: folder.appendingPathComponent("source.sqlite"))
        let workspace = Workspace(name: "Test", rootPath: folder.path)
        try await store.insert(workspace)
        let room = Room(workspaceID: workspace.id, title: "Draft")
        try await store.save(room)
        let draft = Draft(roomID: room.id, body: body, mentions: ["agent"], attachments: files,
                          updatedAt: Date(timeIntervalSince1970: 5))
        try #require(try await store.saveDraft(draft))
        return (store, draft)
    }

    /// Use SQLite's raw copy so an invalid fixture reaches the restore checks.
    private func select(_ store: Store, changing sql: String = "") throws -> LibraryBackup {
        let db = try SQLiteConnection(path: store.url.path)
        if !sql.isEmpty { try db.execute(sql) }
        try #require(try db.query("PRAGMA integrity_check").first?.string("integrity_check") == "ok")
        try db.copy(to: live.path + ".backup-v8-20261210-101010-010")
        try damage.write(to: live, options: .withoutOverwriting)
        return try #require(Store.backups(of: live).first)
    }

    private func requireRefusal(_ backup: LibraryBackup) throws {
        let before = try FileHash.sha256(backup.url)
        #expect(!Store.isUsable(backup))
        do {
            _ = try Store.restoreBackup(backup, to: live)
            Issue.record("A damaged draft displaced the original library.")
        } catch ShadowError.rejectedBackup { }
        #expect(try Data(contentsOf: live) == damage)
        #expect(try FileHash.sha256(backup.url) == before)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(!names.contains { $0.contains(".damaged-") || $0.contains(".partial-") || $0.hasSuffix(".repair-pending") })
    }

    @Test(arguments: ["attached", "file-only", "legacy"])
    func restoreKeepsTheDraftAndAllowsAnotherSave(_ kind: String) async throws {
        let (store, saved) = try await fixture(body: kind == "file-only" ? "" : "Unsent e\u{0301}\0text",
                                               files: kind == "legacy" ? [] : ["a/notes.txt", "b/notes.txt"])
        let backup = try select(store, changing: kind == "legacy" ? "DROP TABLE draft_attachments" : "")
        let before = try FileHash.sha256(backup.url)
        try #require(Store.isUsable(backup))
        let kept = try Store.restoreBackup(backup, to: live)
        let reopened = try Store(url: live)
        let loaded = try #require(try await reopened.draft(roomID: saved.roomID))
        #expect(loaded == saved)
        #expect(loaded.body.utf8.elementsEqual(saved.body.utf8))
        var update = saved
        update.updatedAt.addTimeInterval(1)
        update.attachments = ["later.txt"]
        #expect(try await reopened.saveDraft(update))
        #expect(try await reopened.draft(roomID: saved.roomID) == update)
        #expect(try Data(contentsOf: kept) == damage)
        #expect(try FileHash.sha256(backup.url) == before)
    }

    @Test(arguments: ["DELETE FROM drafts", "UPDATE drafts SET updated_at = 4", "UPDATE drafts SET updated_at = 6"])
    func earlierWritersCanClearOrReplaceTextWithoutReattachingOldFiles(_ sql: String) async throws {
        let (store, saved) = try await fixture()
        let backup = try select(store, changing: sql)
        _ = try Store.restoreBackup(backup, to: live)
        let reopened = try Store(url: live)
        let result = try await reopened.draft(roomID: saved.roomID)
        if sql.hasPrefix("DELETE") { #expect(result == nil) }
        else {
            #expect(result?.body == saved.body)
            #expect(result?.mentions == saved.mentions)
            #expect(result?.attachments == [])
        }
        let db = try SQLiteConnection(path: live.path, readOnly: true)
        #expect(try db.query("SELECT 1 FROM draft_attachments").count == 1)
    }

    @Test(arguments: [
        "DROP TABLE draft_attachments; CREATE TABLE draft_attachments(invalid TEXT)",
        "DROP TABLE draft_attachments; CREATE TABLE draft_attachments(room_id TEXT PRIMARY KEY, paths TEXT NOT NULL, updated_at REAL NOT NULL)",
        "DROP TABLE draft_attachments; CREATE VIEW draft_attachments AS SELECT room_id, mentions AS paths, updated_at FROM drafts",
        "CREATE TRIGGER stop_save BEFORE INSERT ON draft_attachments BEGIN SELECT RAISE(IGNORE); END",
        "DELETE FROM drafts; UPDATE draft_attachments SET paths = 'broken'",
        "UPDATE draft_attachments SET room_id = NULL"
    ])
    func unusableAttachmentStorageCannotReplaceTheLibrary(_ sql: String) async throws {
        let (store, _) = try await fixture()
        try requireRefusal(select(store, changing: sql))
    }

    @Test func invalidReferencesCannotReplaceASavedDraft() async throws {
        let (store, saved) = try await fixture()
        var edit = saved
        edit.updatedAt.addTimeInterval(1)
        edit.attachments = ["notes\0.txt"]
        let badFile = edit
        await #expect(throws: ShadowError.self) { try await store.saveDraft(badFile) }
        edit.attachments = []
        edit.mentions = [""]
        let badMention = edit
        await #expect(throws: ShadowError.self) { try await store.saveDraft(badMention) }
        #expect(try await store.draft(roomID: saved.roomID) == saved)
    }

    @Test(arguments: [
        "UPDATE draft_attachments SET paths = 'broken'",
        "UPDATE draft_attachments SET paths = '[1]'",
        "UPDATE draft_attachments SET paths = '[]'",
        "UPDATE draft_attachments SET paths = x'5b5d'",
        "UPDATE draft_attachments SET updated_at = 'later'",
        "UPDATE drafts SET mentions = '{}'",
        "UPDATE drafts SET body = x'41'",
        "UPDATE drafts SET body = CAST(x'41ff' AS TEXT)",
        "UPDATE drafts SET mentions = CAST(x'5b22ff225d' AS TEXT)",
        "UPDATE draft_attachments SET paths = CAST(x'5b22ff225d' AS TEXT)",
        "UPDATE drafts SET updated_at = 1e999",
        "DROP TABLE draft_attachments; UPDATE drafts SET mentions = 'broken'",
        "DELETE FROM draft_attachments; UPDATE drafts SET body = '', mentions = 'broken'"
    ])
    func malformedRowsFailBothLiveReadsAndRestore(_ sql: String) async throws {
        let (store, saved) = try await fixture()
        let backup = try select(store, changing: sql)
        await #expect(throws: ShadowError.self) { try await store.draft(roomID: saved.roomID) }
        try requireRefusal(backup)
    }
}
