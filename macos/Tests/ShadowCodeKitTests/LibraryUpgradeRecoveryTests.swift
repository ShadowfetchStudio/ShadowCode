import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct LibraryUpgradeRecoveryTests {
    private let url = temporaryDirectory().appendingPathComponent("library.sqlite")

    private func prepare(_ version: Int, conflict: Bool = false) throws -> Int64 {
        let db = try SQLiteConnection(path: url.path)
        for step in Store.migrations.prefix(version) { try db.execute(step) }
        try db.execute("PRAGMA user_version = \(version)")
        try db.run("INSERT INTO workspaces(id, name, root_path, created_at) VALUES('w', 'Project', '.', 1)")
        try db.run("INSERT INTO rooms(id, workspace_id, title, created_at) VALUES('r', 'w', 'Keep this room', 1)")
        if conflict { try db.execute("CREATE TABLE conflict_resolutions(x)") }
        return try db.byteCount()
    }

    @Test(arguments: [Int64(0), 1, 2])
    func noticeMatchesTheCopySpaceBoundary(_ extra: Int64) async throws {
        let size = try prepare(7)
        let available = extra == 0 ? 0 : size * 2 + extra
        let upgraded = try Store(url: url, freeSpace: { _ in available }) { _ in }
        #expect(try await upgraded.schemaVersion() == 8)
        #expect(try await upgraded.rooms().map(\.title) == ["Keep this room"])
        #expect(try await upgraded.needsBackupWarning() == (extra < 2))
        #expect(Store.backups(of: url).count == (extra < 2 ? 0 : 1))
    }

    @Test(arguments: ["RAISE(ABORT, 'Simulated refusal')", "RAISE(IGNORE)"])
    func aFailedNoticeWritePreservesThePriorFormat(_ refusal: String) async throws {
        _ = try prepare(7)
        do {
            let db = try SQLiteConnection(path: url.path)
            try db.execute("""
                CREATE TRIGGER deny_notice BEFORE INSERT ON settings
                WHEN NEW.key = '\(Store.missingBackupKey)'
                BEGIN SELECT \(refusal); END;
                """)
        }
        #expect(throws: ShadowError.self) { try Store(url: url, freeSpace: { _ in 0 }) { _ in } }
        do {
            let intact = try SQLiteConnection(path: url.path)
            #expect(try intact.userVersion() == 7)
            #expect(try intact.query("SELECT title FROM rooms").first?.string("title") == "Keep this room")
            #expect(try intact.query("SELECT 1 FROM sqlite_master WHERE name='conflict_resolutions'").isEmpty)
            try intact.execute("DROP TRIGGER deny_notice")
        }
        let upgraded = try Store(url: url, freeSpace: { _ in 0 }) { _ in }
        #expect(try await upgraded.schemaVersion() == 8)
        #expect(try await upgraded.needsBackupWarning())
        #expect(try await Store(url: url).needsBackupWarning())
    }

    @Test func olderInterruptedUpgradeWithoutAMarkerDoesNotGuessFromDates() async throws {
        _ = try prepare(6)
        var originals: [URL: String] = [:]
        do {
            let db = try SQLiteConnection(path: url.path)
            for days in [365, 730, 0] {
                let file = try Store.backUp(db, at: url, prune: false, now: { Date(timeIntervalSinceNow: Double(days * 86400)) })
                originals[file] = try FileHash.sha256(file)
            }
            try db.execute(Store.migrations[6])
            try db.execute("PRAGMA user_version = 7")
        }
        let opened = try Store(url: url)
        #expect(try await opened.schemaVersion() == 8)
        #expect(Store.backups(of: url).map(\.schema).sorted() == [6, 6, 6, 7])
        for (file, digest) in originals { #expect(try FileHash.sha256(file) == digest) }
    }

    @Test func aRetryAfterAClockCorrectionKeepsTheOriginalRollbackCopy() async throws {
        _ = try prepare(6)
        var future: [URL] = []
        do {
            let db = try SQLiteConnection(path: url.path)
            for days in [365, 730] {
                future.append(try Store.backUp(db, at: url, prune: false, now: { Date(timeIntervalSinceNow: Double(days * 86400)) }))
            }
        }
        #expect {
            try Store(url: url) { db in
                // Interrupt the last transaction without changing the backed-up schema.
                try db.execute("""
                    CREATE TEMP TRIGGER interrupt_last_step BEFORE DELETE ON main.settings
                    WHEN OLD.key = 'library.upgrade_original_backup'
                    BEGIN SELECT RAISE(ABORT, 'Interrupted final step'); END;
                    """)
            }
        } throws: { $0.localizedDescription.contains("Interrupted final step") }
        let original = try #require(Store.backups(of: url).first { !future.contains($0.url) })
        let digest = try FileHash.sha256(original.url)
        do {
            let db = try SQLiteConnection(path: url.path)
            #expect(try db.userVersion() == 7)
        }
        do {
            let opened = try Store(url: url)
            #expect(try await opened.schemaVersion() == 8)
        }
        let kept = Store.backups(of: url)
        #expect(kept.count == Store.backupsKept)
        #expect(kept.contains { $0.url == future[1] })
        #expect(kept.contains { $0.schema == 7 })
        #expect(kept.contains { $0.url == original.url && $0.schema == 6 })
        #expect(try FileHash.sha256(original.url) == digest)
        let broken = Data(repeating: 0x41, count: 8192)
        try broken.write(to: url)
        let preserved = try Store.restoreBackup(original, to: url)
        #expect(try Data(contentsOf: preserved) == broken)
        let restored = try Store(url: url)
        #expect(try await restored.rooms().map(\.title) == ["Keep this room"])
        #expect(try FileHash.sha256(original.url) == digest)
    }

    @Test(arguments: [false, true])
    func aFailedEighthStepKeepsTheSixthStepCopyOrItsWarning(_ space: Bool) async throws {
        _ = try prepare(6, conflict: true)
        let other = URL(fileURLWithPath: url.path + ".backup-v6-20000101-000000-000")
        let unrelated = Data("unrelated".utf8)
        try unrelated.write(to: other)
        do {
            _ = try Store(url: url, freeSpace: { _ in space ? Int64.max : 0 }) { _ in }
            Issue.record("The conflicting table should prevent step 8.")
            return
        } catch {
            #expect(error.localizedDescription.contains("conflict_resolutions"))
            #expect(error.localizedDescription.contains("earlier backups") == !space)
        }
        let original = Store.backups(of: url).filter { $0.url != other }
        #expect(original.count == (space ? 1 : 0))
        let digest = try original.first.map { try FileHash.sha256($0.url) }
        if let copy = original.first {
            let old = try SQLiteConnection(path: copy.url.path, readOnly: true, standalone: true)
            #expect(try old.userVersion() == 6)
            #expect(try old.query("SELECT title FROM rooms").first?.string("title") == "Keep this room")
        }
        do {
            let halfway = try SQLiteConnection(path: url.path)
            #expect(try halfway.userVersion() == 7)
            #expect(try halfway.query("SELECT title FROM rooms").first?.string("title") == "Keep this room")
            try halfway.execute("DROP TABLE conflict_resolutions")
        }
        for _ in 0..<2 {
            let retry = try Store(url: url)
            #expect(try await retry.schemaVersion() == 8)
            #expect(try await retry.rooms().map(\.title) == ["Keep this room"])
            #expect(try await retry.needsBackupWarning() == !space)
        }
        let copies = Store.backups(of: url).filter { $0.url != other }
        #expect(copies.map(\.schema).sorted() == (space ? [6, 7] : [7]))
        if let copy = original.first { #expect(try FileHash.sha256(copy.url) == digest) }
        #expect(try Data(contentsOf: other) == unrelated)
        try await Store(url: url).acknowledgeBackupWarning()
        #expect(try await Store(url: url).needsBackupWarning() == false)
    }
}
