import Foundation
import Testing
@testable import ShadowCodeKit

/// All fixtures use disposable files. The tests deliberately include valid SQLite
/// databases whose name or declared version alone could be mistaken for a backup.
@Suite struct RecoveryProtectionTests {
    private let folder = temporaryDirectory()
    private let manager = FileManager.default
    private let damage = Data(repeating: 0x41, count: 8192)
    private var url: URL { folder.appendingPathComponent("db.sqlite") }
    private func sibling(_ suffix: String) -> URL { URL(fileURLWithPath: url.path + suffix) }
    private var marker: URL { sibling(".repair-pending") }

    private func library(_ value: String, at location: URL) throws {
        let db = try SQLiteConnection(path: ":memory:")
        try Store.migrate(db)
        try db.run("INSERT INTO settings(key,value) VALUES('proof',?)", [value])
        try db.copy(to: location.path)
    }

    private func selection() throws -> LibraryBackup {
        try library("chosen", at: sibling(".backup-v8-20261210-101010-010"))
        try damage.write(to: url)
        let selected = try #require(Store.backups(of: url).first)
        try #require(Store.isUsable(selected))
        return selected
    }

    private func requireRefusal(_ backup: LibraryBackup) throws {
        let before = try FileHash.sha256(url)
        #expect(throws: ShadowError.self) { try Store.restoreBackup(backup, to: url) }
        #expect(try FileHash.sha256(url) == before)
        let names = try manager.contentsOfDirectory(atPath: folder.path)
        #expect(!names.contains { $0.contains(".damaged-") || $0.contains(".partial-") || $0.hasSuffix(".repair-pending") })
    }

    @Test func unrelatedCanonicalFilesDoNotDisplaceOrRetireRealBackups() async throws {
        let early = sibling(".backup-v8-20000101-000000-000")
        let late = sibling(".backup-v8-20990101-000000-000")
        try Data("notes".utf8).write(to: early)
        try library("unmarked legacy copy", at: late)
        let legacy = try FileHash.sha256(late)
        let db = try SQLiteConnection(path: url.path)
        try Store.migrate(db)
        var made: [URL] = []
        for _ in 0..<4 {
            made.append(try Store.backUp(db, at: url))
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect((try? Data(contentsOf: early)) == Data("notes".utf8))
        #expect(try FileHash.sha256(late) == legacy)
        #expect(made.map { manager.fileExists(atPath: $0.path) } == [false, true, true, true])
        let legacyBackup = try #require(Store.backups(of: url).first { $0.url == late })
        #expect(Store.isUsable(legacyBackup))
    }

    @Test func aClockCorrectionKeepsTheChosenCopyAndTwoOthers() async throws {
        let db = try SQLiteConnection(path: url.path)
        try Store.migrate(db)
        var made: [URL] = []
        for _ in 0..<4 {
            made.append(try Store.backUp(db, at: url, prune: false))
            try await Task.sleep(for: .milliseconds(5))
        }
        // The copy to protect carries an earlier wall-clock stamp than all three others.
        Store.pruneBackups(at: url, keeping: made[0])
        #expect(made.map { manager.fileExists(atPath: $0.path) } == [true, false, true, true])
    }

    @Test(arguments: ["edited", "read-only"])
    func aProtectedManagedCopyIsNoLongerEligibleForAutomaticDeletion(_ kind: String) async throws {
        let db = try SQLiteConnection(path: url.path)
        try Store.migrate(db)
        let edited = try Store.backUp(db, at: url)
        if kind == "edited" { try Data("user notes".utf8).write(to: edited) }
        else { try manager.setAttributes([.posixPermissions: 0o400], ofItemAtPath: edited.path) }
        let notes = try Data(contentsOf: edited)
        for _ in 0..<3 {
            try await Task.sleep(for: .milliseconds(5))
            _ = try Store.backUp(db, at: url)
        }
        #expect((try? Data(contentsOf: edited)) == notes)
    }

    @Test(arguments: ["foreign", "missing-column", "wrong-type", "orphan", "newer", "partial-upgrade"])
    func sqliteIntegrityDoesNotMakeARecoverableLibrary(_ kind: String) throws {
        let schema = kind == "newer" ? 88 : kind == "partial-upgrade" ? 7 : 8
        let copy = sibling(".backup-v\(schema)-20261210-101010-010")
        do {
            let db = try SQLiteConnection(path: ":memory:")
            if ["missing-column", "wrong-type", "orphan", "partial-upgrade"].contains(kind) {
                try Store.migrate(db)
                if kind == "missing-column" { try db.execute("ALTER TABLE messages RENAME COLUMN body TO other") }
                if kind == "wrong-type" { try db.execute("DROP TABLE settings; CREATE TABLE settings(key TEXT, value INTEGER)") }
                if kind == "orphan" {
                    try db.execute("PRAGMA foreign_keys = OFF")
                    try db.run("INSERT INTO drafts(room_id,body,mentions,updated_at) VALUES('absent','lost','[]',1)")
                }
            } else {
                try db.execute("CREATE TABLE unrelated(id TEXT)")
            }
            try db.execute("PRAGMA user_version = \(schema)")
            try db.copy(to: copy.path)
            try #require(try db.query("PRAGMA integrity_check").first?.string("integrity_check") == "ok")
        }
        try damage.write(to: url)
        let selected = try #require(Store.backups(of: url).first)
        let before = try FileHash.sha256(copy)
        for suffix in ["-shm", "-wal", "-journal"] {
            try #require(!manager.fileExists(atPath: copy.path + suffix))
        }
        try requireRefusal(selected)
        #expect(try FileHash.sha256(copy) == before)
    }

    @Test(arguments: ["regular", "symbolic", "hard", "other-library", "unpublished-wal", "same-date"])
    func aChangedSelectionCannotPublishADifferentLibrary(_ kind: String) throws {
        let selected = try selection()
        let replacement = folder.appendingPathComponent("replacement")
        try library("other", at: replacement)
        let preserved = try FileHash.sha256(replacement)
        if kind == "same-date" {
            let date = Date(timeIntervalSince1970: 1_600_000_000)
            try manager.setAttributes([.modificationDate: date], ofItemAtPath: selected.url.path)
            let prior = try #require(Store.backups(of: url).first)
            let writer = try FileHandle(forWritingTo: prior.url)
            try writer.write(contentsOf: Data(contentsOf: replacement))
            try writer.close()
            try manager.setAttributes([.modificationDate: date], ofItemAtPath: prior.url.path)
            #expect(!Store.isUsable(prior))
            try requireRefusal(prior)
            return
        } else if kind == "other-library" {
            let otherDB = folder.appendingPathComponent("other.sqlite")
            try damage.write(to: otherDB)
            #expect(throws: ShadowError.self) { try Store.restoreBackup(selected, to: otherDB) }
            #expect(try Data(contentsOf: otherDB) == damage)
            return
        } else if kind == "unpublished-wal" {
            try Data("pending work".utf8).write(to: URL(fileURLWithPath: selected.url.path + "-wal"))
        } else {
            try manager.moveItem(at: selected.url, to: folder.appendingPathComponent("saved"))
            if kind == "symbolic" { try manager.createSymbolicLink(at: selected.url, withDestinationURL: replacement) }
            if kind == "hard" { try manager.linkItem(at: replacement, to: selected.url) }
            if kind == "regular" { try manager.copyItem(at: replacement, to: selected.url) }
        }
        #expect(!Store.isUsable(selected))
        try requireRefusal(selected)
        #expect(try FileHash.sha256(replacement) == preserved)
    }

    /// Copy every intermediate directory state. No defer, catch or rollback can
    /// run on the snapshots. A new Store must refuse all of them, even after
    /// the main file has moved and a writable SQLite open could create a new one.
    @Test func restartCannotSilentlyCreateOrOpenAHalfMovedLibrary() throws {
        try library("kept", at: url)
        for suffix in ["-wal", "-shm"] { try Data(suffix.utf8).write(to: sibling(suffix)) }
        var snapshots: [URL] = []
        _ = try Store.quarantineDatabase(at: url) { source, destination in
            try manager.moveItem(at: source, to: destination)
            let snapshot = temporaryDirectory().appendingPathComponent("snapshot")
            try manager.copyItem(at: folder, to: snapshot)
            snapshots.append(snapshot)
        }
        try #require(snapshots.count == 3)
        for snapshot in snapshots {
            let db = snapshot.appendingPathComponent(url.lastPathComponent)
            let before = try files(snapshot)
            #expect { _ = try Store(url: db) } throws: { $0.localizedDescription.contains("repair") }
            #expect(try files(snapshot) == before)
        }
        #expect(!manager.fileExists(atPath: marker.path))
        _ = try Store(url: url) // the requested move aside did finish in the original directory
    }

    private func files(_ directory: URL) throws -> [String: String] {
        try Dictionary(uniqueKeysWithValues: manager.contentsOfDirectory(atPath: directory.path).map {
            ($0, try FileHash.sha256(directory.appendingPathComponent($0)))
        })
    }

    @Test(arguments: ["empty", "older", "link"])
    func anUnknownRepairMarkerIsNeverReplayedOrOverwritten(_ kind: String) throws {
        let selected = try selection()
        let sentinel = folder.appendingPathComponent("untouched")
        let payload = kind == "empty" ? Data() : Data("older format\n../untouched".utf8)
        try payload.write(to: sentinel)
        if kind == "link" { try manager.createSymbolicLink(at: marker, withDestinationURL: sentinel) }
        else { try payload.write(to: marker) }
        let before = try files(folder)
        #expect { _ = try Store(url: url) } throws: { $0.localizedDescription.contains("repair") }
        #expect(throws: ShadowError.self) { try Store.restoreBackup(selected, to: url) }
        #expect(throws: ShadowError.self) { try Store.quarantineDatabase(at: url) }
        #expect(try files(folder) == before)
    }

    @Test func partialRollbackProtectsTheOriginalAndTheReplacementAcrossRestart() throws {
        try library("original", at: url)
        let wal = sibling("-wal")
        try Data("prior WAL".utf8).write(to: wal)
        var kept: URL?
        #expect(throws: ShadowError.self) {
            _ = try Store.quarantineDatabase(at: url) { source, destination in
                if source == url {
                    try Data("new WAL".utf8).write(to: wal, options: .withoutOverwriting)
                    throw CocoaError(.fileWriteOutOfSpace)
                }
                try manager.moveItem(at: source, to: destination)
                if source == wal { kept = destination }
            }
        }
        let saved = try #require(kept)
        #expect(try Data(contentsOf: saved) == Data("prior WAL".utf8))
        #expect(try Data(contentsOf: wal) == Data("new WAL".utf8))
        let before = try files(folder)
        #expect { _ = try Store(url: url) } throws: { $0.localizedDescription.contains("repair") }
        #expect(try files(folder) == before)
    }

    @Test func theRollbackJournalTravelsWithTheDamagedDatabase() throws {
        let journal = sibling("-journal")
        try damage.write(to: url)
        let payload = Data("rollback state".utf8)
        try payload.write(to: journal)
        let kept = try Store.quarantineDatabase(at: url, move: manager.moveItem(at:to:))
        #expect(try Data(contentsOf: kept) == damage)
        #expect(!manager.fileExists(atPath: journal.path))
        #expect((try? Data(contentsOf: URL(fileURLWithPath: kept.path + "-journal"))) == payload)
    }

    @Test func aReplacedRepairRecordCannotBeClearedByItsPredecessor() throws {
        try damage.write(to: url)
        let record = Data("replacement record".utf8)
        let earlier = folder.appendingPathComponent("earlier")
        var saved: URL?
        #expect(throws: ShadowError.self) {
            _ = try Store.quarantineDatabase(at: url) { source, destination in
                try manager.moveItem(at: source, to: destination)
                saved = destination
                if manager.fileExists(atPath: marker.path) { try manager.moveItem(at: marker, to: earlier) }
                try record.write(to: marker, options: .withoutOverwriting)
            }
        }
        let kept = try #require(saved)
        #expect(try Data(contentsOf: kept) == damage)
        #expect(try Data(contentsOf: marker) == record)
        #expect { _ = try Store(url: url) } throws: { $0.localizedDescription.contains("repair") }
        #expect(!manager.fileExists(atPath: url.path))
    }

    @Test(arguments: ["", "-wal", "-shm", "-journal"])
    func repairNeverFollowsOrIgnoresASymbolicLibraryFile(_ suffix: String) throws {
        let target = folder.appendingPathComponent("target")
        try damage.write(to: target)
        if !suffix.isEmpty { try damage.write(to: url) }
        try manager.createSymbolicLink(at: sibling(suffix), withDestinationURL: target)
        let before = try files(folder)
        #expect { _ = try Store(url: url) } throws: { $0.localizedDescription.contains("without links") }
        #expect(try files(folder) == before)
        #expect(throws: ShadowError.self) { try Store.quarantineDatabase(at: url) }
        #expect(try files(folder) == before)
    }
}
