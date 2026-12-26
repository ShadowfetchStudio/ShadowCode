import Darwin
import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct RecoveryBoundaryTests {
    private let root = temporaryDirectory()
    private let manager = FileManager.default
    private let damage = Data(repeating: 0x41, count: 8192)
    private var live: URL { root.appendingPathComponent("db.sqlite") }
    private func file(_ suffix: String, at base: URL? = nil) -> URL {
        URL(fileURLWithPath: (base ?? live).path + suffix)
    }

    private func fixture(_ value: String = "chosen-a") throws -> SQLiteConnection {
        let db = try SQLiteConnection(path: ":memory:")
        try Store.migrate(db)
        try db.run("INSERT INTO settings(key,value) VALUES('proof',?)", [value])
        return db
    }

    // Change only bytes. A name, inode, creation date, mtime and length all survive.
    private func edit(_ url: URL, from old: String = "chosen-a", to new: String = "edited-b") throws {
        let before = try #require(try LibraryFile.at(url))
        let bytes = try Data(contentsOf: url)
        let range = try #require(bytes.range(of: Data(old.utf8)))
        let replacement = Array(new.utf8)
        try #require(range.count == replacement.count)
        let fd = open(url.path, O_WRONLY | O_CLOEXEC | O_NOFOLLOW)
        try #require(fd >= 0)
        defer { close(fd) }
        var info = stat()
        try #require(fstat(fd, &info) == 0)
        try #require(pwrite(fd, replacement, replacement.count, off_t(range.lowerBound)) == replacement.count)
        try #require(futimens(fd, [info.st_atimespec, info.st_mtimespec]) == 0)
        try #require(try LibraryFile.at(url)?.identity == before.identity)
        try #require(try Data(contentsOf: url) != bytes)
    }

    @Test(arguments: ["edit", "-wal", "-shm", "-journal"])
    func rotationKeepsAChangedCopyAndEveryCompanion(_ fault: String) async throws {
        let db = try fixture()
        let first = try Store.backUp(db, at: live)
        if fault == "edit" { try edit(first) }
        else { try Data("paired".utf8).write(to: file(fault, at: first)) }
        let expected = try FileHash.sha256(first)
        for _ in 0..<4 {
            try await Task.sleep(for: .milliseconds(5))
            _ = try Store.backUp(db, at: live)
        }
        #expect((try? FileHash.sha256(first)) == expected)
        #expect(Store.backups(of: live).count == 4)
        if fault != "edit" {
            #expect(try Data(contentsOf: file(fault, at: first)) == Data("paired".utf8))
        }
    }

    @Test(arguments: ["edit", "-wal"])
    func abandonedCopyCleanupRequiresUnchangedBytesAndNoCompanions(_ fault: String) throws {
        let db = try fixture()
        let partial = file(".partial-\(UUID())")
        try db.copy(to: partial.path, onCreate: Store.markPartial)
        if fault == "edit" { try edit(partial) }
        else { try Data("paired".utf8).write(to: file(fault, at: partial)) }
        let expected = try FileHash.sha256(partial)
        #expect(throws: ShadowError.self) { try Store.backUp(db, at: live, freeSpace: { _ in 0 }) }
        #expect((try? FileHash.sha256(partial)) == expected)
    }

    /// Capture an actual committed WAL, including its matching main and shared memory.
    private func donor() throws -> (main: Data, wal: Data, shm: Data, page: Int) {
        let source = root.appendingPathComponent("donor")
        try fixture("before-b").copy(to: source.path)
        let db = try SQLiteConnection(path: source.path)
        let size = try #require(try db.query("PRAGMA page_size").first?.int("page_size"))
        let page = try #require(try db.query("SELECT rootpage FROM sqlite_master WHERE name='messages'").first?.int("rootpage"))
        try db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        try db.execute("UPDATE settings SET value='late-row' WHERE key='proof'")
        let wal = try Data(contentsOf: file("-wal", at: source))
        let shm = try Data(contentsOf: file("-shm", at: source))
        try #require(wal.count >= size + 56 && !shm.isEmpty)
        try #require(try db.query("SELECT value FROM settings WHERE key='proof'").first?.string("value") == "late-row")
        return (try Data(contentsOf: source), wal, shm, (page - 1) * size)
    }

    @Test(arguments: ["wal-before", "wal-after", "held-edit", "held-missing", "stage-edit",
                      "stage-journal", "published-edit", "published-missing", "rollback-edit"])
    func divergenceHoldsTheRepairRecordAndAllSurvivingFiles(_ fault: String) throws {
        let late = try donor().wal
        let archive = file(".backup-v8-20261210-101010-010")
        try fixture().copy(to: archive.path)
        let expected = try FileHash.sha256(archive)
        let selected = try #require(Store.backups(of: live).first)
        try damage.write(to: live)
        let saved = root.appendingPathComponent("displaced")
        var held: URL?
        var stage: URL?
        var publicationAttempted = false
        do {
            _ = try Store.restoreBackup(selected, to: live) { source, destination in
                if destination == live && source.lastPathComponent.contains(".partial-") {
                    publicationAttempted = true
                    if fault == "rollback-edit" { throw CocoaError(.fileWriteOutOfSpace) }
                }
                try manager.moveItem(at: source, to: destination)
                if source == live {
                    held = destination
                    let names = try manager.contentsOfDirectory(atPath: root.path)
                    let name = try #require(names.first { $0.contains(".partial-") && !$0.hasSuffix("-shm") && !$0.hasSuffix("-wal") })
                    let partial = root.appendingPathComponent(name)
                    stage = partial
                    switch fault {
                    case "wal-before": try late.write(to: file("-wal"), options: .withoutOverwriting)
                    case "held-edit": try edit(destination, from: "AAAA", to: "BBBB")
                    case "held-missing": try manager.moveItem(at: destination, to: saved)
                    case "stage-edit": try edit(partial)
                    case "stage-journal": try late.write(to: file("-journal", at: partial), options: .withoutOverwriting)
                    default: break
                    }
                } else if destination == live {
                    switch fault {
                    case "wal-after": try late.write(to: file("-wal"), options: .withoutOverwriting)
                    case "published-edit": try edit(live)
                    case "published-missing": try manager.moveItem(at: live, to: saved)
                    case "rollback-edit": try edit(live, from: "AAAA", to: "BBBB")
                    default: break
                    }
                }
            }
            Issue.record("A divergent repair was reported as complete.")
        } catch ShadowError.incompleteRepair(let message) {
            #expect(message.contains("repair"))
        }
        let kept = try #require(held)
        let partial = try #require(stage)
        #expect(try FileHash.sha256(archive) == expected)
        #expect(manager.fileExists(atPath: file(".repair-pending").path))
        if ["wal-before", "held-edit", "held-missing", "stage-edit", "stage-journal"].contains(fault) {
            #expect(!publicationAttempted)
            #expect(manager.fileExists(atPath: partial.path))
        }
        if fault.hasPrefix("wal-") { #expect(try Data(contentsOf: file("-wal")) == late) }
        if fault == "stage-journal" { #expect(try Data(contentsOf: file("-journal", at: partial)) == late) }
        if fault.hasSuffix("-missing") { #expect(manager.fileExists(atPath: saved.path)) }
        if !["held-edit", "held-missing", "rollback-edit"].contains(fault) {
            #expect(try Data(contentsOf: kept) == damage)
        }
        let before = try contents()
        #expect { _ = try Store(url: live) } throws: { $0.localizedDescription.contains("repair") }
        #expect(try contents() == before)
    }

    private func contents() throws -> [String: String] {
        try Dictionary(uniqueKeysWithValues: manager.contentsOfDirectory(atPath: root.path).map {
            ($0, try FileHash.sha256(root.appendingPathComponent($0)))
        })
    }

    @Test(arguments: ["missing", "zero", "damaged"])
    func startupLeavesARecoverySetIntactWhenTheMainFileIsUnusable(_ fault: String) throws {
        var image = try donor()
        if fault == "damaged" { image.main[image.page] = 0xff }
        if fault != "missing" { try (fault == "zero" ? Data() : image.main).write(to: live) }
        try image.wal.write(to: file("-wal"))
        try image.shm.write(to: file("-shm"))
        let before = try contents()
        #expect(throws: ShadowError.self) { _ = try Store(url: live) }
        #expect(try contents() == before)
    }

    @Test func healthyStartupStillReadsAWalOnlyCommitAcrossTwoOpens() async throws {
        let image = try donor()
        try image.main.write(to: live)
        try image.wal.write(to: file("-wal"))
        try image.shm.write(to: file("-shm"))
        for _ in 0..<2 {
            let store = try Store(url: live)
            #expect(try await store.setting("proof") == "late-row")
        }
    }

    @Test func inspectingAnArchiveWithAWalHeaderNeverCreatesCompanions() throws {
        let copy = file(".backup-v8-20261210-101010-010")
        let image = try donor()
        try image.main.write(to: copy)
        let before = try contents()
        let backup = try #require(Store.backups(of: live).first)
        #expect(Store.isUsable(backup))
        #expect(try contents() == before)
    }

    @Test(arguments: ["missing-unique", "missing-foreign-key", "required-column", "partial-upgrade"])
    func theCopyMustSupportRealWritesAndMigrations(_ fault: String) throws {
        let version = fault == "partial-upgrade" ? 7 : 8
        let db = try SQLiteConnection(path: ":memory:")
        for var sql in Store.migrations.prefix(version) {
            if fault == "missing-unique" { sql = sql.replacingOccurrences(of: ", UNIQUE(task_id, call_id)", with: "") }
            if fault == "missing-foreign-key" {
                sql = sql.replacingOccurrences(of: "room_id TEXT PRIMARY KEY REFERENCES rooms(id) ON DELETE CASCADE, body",
                                                with: "room_id TEXT PRIMARY KEY, body")
            }
            try db.execute(sql)
        }
        try db.execute("PRAGMA user_version = \(version)")
        if fault == "required-column" { try db.execute("ALTER TABLE settings ADD COLUMN required_extra TEXT NOT NULL") }
        if fault == "missing-foreign-key" { try db.execute("INSERT INTO drafts(room_id,body,updated_at) VALUES('missing','lost',1)") }
        if fault == "partial-upgrade" { try db.execute("CREATE TABLE conflict_resolutions(x)") }
        try #require(try db.query("PRAGMA integrity_check").first?.string("integrity_check") == "ok")
        let copy = file(".backup-v\(version)-20261210-101010-010")
        try db.copy(to: copy.path)
        try damage.write(to: live)
        let before = try FileHash.sha256(copy)
        let selected = try #require(Store.backups(of: live).first)
        #expect(!Store.isUsable(selected))
        do {
            _ = try Store.restoreBackup(selected, to: live)
            Issue.record("An unusable copy replaced the damaged library.")
        } catch ShadowError.rejectedBackup { }
        #expect(try Data(contentsOf: live) == damage)
        #expect(try FileHash.sha256(copy) == before)
    }
}
