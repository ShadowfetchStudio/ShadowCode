import Foundation
import Testing
@testable import ShadowCodeKit

/// A single endurance cycle uses only new libraries and an isolated scratch folder.
/// The marker follows the last readback, so an early exit cannot claim a recovery.
@Suite struct RecoveryContinuityTests {
    private struct Contents: Encodable {
        let workspaces: [Workspace]
        let rooms: [Room]
        let messages: [Message]
        let draft: Draft
        let preference: String
    }

    private func digest(_ store: Store) async throws -> String {
        let rooms = try await store.rooms()
        let room = try #require(rooms.first)
        let messages = try await store.messages(roomID: room.id)
        let draft = try #require(try await store.draft(roomID: room.id))
        let preference = try #require(try await store.setting("cycle"))
        try #require(rooms.count == 1 && room.title == "Recovery 🌲")
        try #require(messages.map(\.body) == (0..<32).map { "Message \($0) · 安全" })
        try #require(draft.body == "Unsent\né" && preference == "kept")
        let contents = try await Contents(workspaces: store.workspaces(), rooms: rooms, messages: messages,
                                          draft: draft, preference: preference)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return FileHash.sha256(data: try encoder.encode(contents))
    }

    private func seed(_ source: URL) async throws -> String {
        let store = try Store(url: source)
        let workspace = Workspace(name: "Synthetic", rootPath: source.deletingLastPathComponent().path)
        try await store.insert(workspace)
        let room = Room(workspaceID: workspace.id, title: "Recovery 🌲", objective: "Keep the entire room")
        try await store.save(room)
        for index in 0..<32 {
            try await store.insert(Message(workspaceID: workspace.id, roomID: room.id, sender: .user, recipient: .user,
                                           correlationID: "row-\(index)", body: "Message \(index) · 安全"))
        }
        try await store.saveDraft(Draft(roomID: room.id, body: "Unsent\né", attachments: ["notes.txt"]))
        try await store.setSetting("cycle", "kept")
        return try await digest(store)
    }

    /// A real SQLite FULL with a bounded page count, never by filling the drive.
    private func runOutOfPages(_ source: URL) throws {
        let db = try SQLiteConnection(path: source.path)
        let pages = try #require(try db.query("PRAGMA page_count").first?.int("page_count"))
        let applied = try #require(try db.query("PRAGMA max_page_count = \(pages)").first?.int("max_page_count"))
        try #require(applied == pages)
        do {
            try db.transaction {
                try db.run("UPDATE settings SET value = 'lost' WHERE key = 'cycle'")
                try db.run("INSERT INTO settings(key, value) VALUES('overflow', zeroblob(1048576))")
            }
            throw ShadowError.conflict("The test did not reach the SQLite page limit.")
        } catch ShadowError.unavailable(let reason, _) {
            try #require(reason.contains("full"))
        }
        try #require(!db.hasOpenTransaction)
        try #require(try db.query("SELECT 1 FROM settings WHERE key = 'overflow'").isEmpty)
    }

    private func fingerprints(_ source: URL) throws -> [String: String] {
        try Dictionary(uniqueKeysWithValues: Store.backups(of: source).map {
            ($0.url.lastPathComponent, try FileHash.sha256($0.url))
        })
    }

    private func retryMigration(_ source: URL) async throws -> String {
        let db = try SQLiteConnection(path: source.path)
        try db.execute("DROP TABLE conflict_resolutions; PRAGMA user_version = 7")
        for _ in 0..<Store.backupsKept {
            _ = try Store.backUp(db, at: source)
            try await Task.sleep(for: .milliseconds(5))
        }
        let before = try fingerprints(source)
        try #require(before.count == Store.backupsKept)
        try db.execute("CREATE TABLE conflict_resolutions(x)")
        for _ in 0..<4 {
            do {
                _ = try Store(url: source)
                throw ShadowError.conflict("The duplicate table should prevent migration.")
            } catch ShadowError.storage(let reason) {
                try #require(reason.contains("conflict_resolutions"))
            }
            try #require(try db.userVersion() == 7)
            try #require(try fingerprints(source) == before)
        }
        try db.execute("DROP TABLE conflict_resolutions")
        try await Task.sleep(for: .milliseconds(5))
        let upgraded = try Store(url: source)
        try #require(try await upgraded.schemaVersion() == 8)
        let after = try fingerprints(source)
        try #require(after.count == Store.backupsKept)
        try #require(Set(before.keys).intersection(after.keys).count == Store.backupsKept - 1)
        for (name, digest) in after where before[name] != nil {
            try #require(before[name] == digest)
        }
        return try await digest(upgraded)
    }

    private func copyWithPendingWAL(_ source: URL, to destination: URL) throws -> LibraryBackup {
        let db = try SQLiteConnection(path: source.path)
        try db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        try db.run("INSERT OR REPLACE INTO settings(key,value) VALUES('wal-only','last committed row')")
        try #require(db.walPages > 0)
        let saved = try Store.backUp(db, at: destination)
        try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: saved.path)
        return try #require(Store.backups(of: destination).first)
    }

    private func reopen(_ destination: URL) async throws -> String {
        let restored = try Store(url: destination)
        try #require(try await restored.setting("wal-only") == "last committed row")
        let contents = try await digest(restored)
        try await restored.setSetting("retry", "writable")
        return contents
    }

    @Test func restoresCommittedWorkAcrossExhaustionAndMigrationRetry() async throws {
        let started = DispatchTime.now().uptimeNanoseconds
        let folder = temporaryDirectory()
        let source = folder.appendingPathComponent("source.sqlite")
        let destination = folder.appendingPathComponent("restored.sqlite")
        let original = try await seed(source)
        try runOutOfPages(source)
        try #require(try await digest(Store(url: source)) == original)
        try #require(try await retryMigration(source) == original)
        let backup = try copyWithPendingWAL(source, to: destination)
        let backupHash = try FileHash.sha256(backup.url)
        try Data(repeating: 0x41, count: 8192).write(to: destination, options: .withoutOverwriting)
        let damagedHash = try FileHash.sha256(destination)
        let quarantined = try Store.restoreBackup(backup, to: destination)
        let published = try FileHash.sha256(destination)
        try #require(published == backupHash)
        let restored = try await reopen(destination)
        try #require(restored == original)
        let restarted = try Store(url: destination)
        try #require(try await restarted.setting("retry") == "writable")
        try #require(try await digest(restarted) == original)
        let retained = try FileHash.sha256(backup.url)
        let savedDamage = try FileHash.sha256(quarantined)
        try #require(retained == backupHash && savedDamage == damagedHash)
        try #require(try FileManager.default.attributesOfItem(atPath: backup.url.path)[.posixPermissions] as? Int == 0o400)
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        try #require(!files.contains { $0.contains(".partial-") || $0.hasSuffix(".repair-pending") })
        let report: [String: Any] = [
            "source_sha256": original, "restored_sha256": restored, "backup_sha256": backupHash,
            "published_sha256": published, "retained_sha256": retained, "damaged_sha256": damagedHash,
            "quarantined_sha256": savedDamage, "messages": 32, "disk_full": 1, "failed_migrations": 4,
            "retained": Store.backups(of: source).count, "backup": 1, "restore": 1, "reopen": 1,
            "latency_ms": Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
        ]
        let bytes = try JSONSerialization.data(withJSONObject: report, options: .sortedKeys)
        print("RECOVERY-CYCLE " + String(decoding: bytes, as: UTF8.self))
    }
}
