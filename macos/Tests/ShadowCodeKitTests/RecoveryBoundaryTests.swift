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

    // SC26-41. Damage the *only* committed frame, never a stale tail after a
    // previous WAL reset. Do not apply damaged bytes or silently erase them.
    @Test(arguments: [0, 48])
    func startupKeepsEvidenceWhenTheOnlyCommittedLogIsDamaged(_ offset: Int) throws {
        var image = try donor()
        try #require(image.wal.range(of: Data("late-row".utf8)) != nil)
        try #require(image.main.range(of: Data("late-row".utf8)) == nil)
        try #require(image.wal[36..<40] != Data([0, 0, 0, 0]))
        image.wal[offset] ^= 1
        try image.main.write(to: live)
        try image.wal.write(to: file("-wal"))
        try image.shm.write(to: file("-shm"))
        let before = try contents()
        #expect(throws: ShadowError.self) { _ = try Store(url: live) }
        #expect(try contents() == before)
    }

    // The second frame has a different generation salt. Its stale bytes are
    // harmless after the valid current commit and must not block recovery.
    @Test func aStaleTailDoesNotInvalidateTheCurrentWalCommit() async throws {
        let image = try donor()
        try #require(image.wal[16..<24] == image.wal[40..<48])
        var stale = Data(image.wal.dropFirst(32))
        stale[8] ^= 1
        try image.main.write(to: live)
        try (image.wal + stale).write(to: file("-wal"))
        try image.shm.write(to: file("-shm"))
        for _ in 0..<2 {
            let store = try Store(url: live)
            #expect(try await store.setting("proof") == "late-row")
        }
    }

    @Test(arguments: ["torn", "checksum", "salt", "marker"])
    func laterDamageDoesNotDiscardTheOnlyCopyOfUncertainEvidence(_ fault: String) async throws {
        var image = try donor()
        var tail = Data(image.wal.dropFirst(32))
        if fault == "torn" { tail.removeLast(4) }
        if fault == "checksum" { tail[16] ^= 1 }
        if fault == "salt" { tail[12] ^= 1 }
        if fault == "marker" { tail.replaceSubrange(4..<8, with: [0, 0, 0, 0]) }
        image.wal.append(tail)
        try image.main.write(to: live)
        try image.wal.write(to: file("-wal"))
        try image.shm.write(to: file("-shm"))
        let before = try contents()
        if fault == "torn" || fault == "checksum" {
            #expect(throws: ShadowError.self) { _ = try Store(url: live) }
            #expect(try contents() == before)
        } else {
            let store = try Store(url: live)
            #expect(try await store.setting("proof") == "late-row")
            let folders = try manager.contentsOfDirectory(atPath: root.path).filter { $0.hasPrefix("Recovery files ") }
            try #require(folders.count == 1)
            let kept = root.appendingPathComponent(folders[0])
            for suffix in ["", "-wal", "-shm"] {
                let name = live.lastPathComponent + suffix
                #expect(try FileHash.sha256(kept.appendingPathComponent(name)) == before[name])
            }
        }
    }

    // SC26-41. Both values were committed in this generation. One damaged
    // salt word can make the second look like a leftover from an older WAL.
    private func twoCommitImage() throws -> (main: Data, wal: Data, shm: Data, second: Int) {
        let source = root.appendingPathComponent("two-commits")
        try fixture("original").copy(to: source.path)
        let db = try SQLiteConnection(path: source.path)
        let size = try #require(try db.query("PRAGMA page_size").first?.int("page_size"))
        try db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        try db.execute("UPDATE settings SET value='first-ok' WHERE key='proof'")
        let first = try Data(contentsOf: file("-wal", at: source))
        try db.execute("UPDATE settings SET value='next-one' WHERE key='proof'")
        let wal = try Data(contentsOf: file("-wal", at: source))
        let shm = try Data(contentsOf: file("-shm", at: source))
        let main = try Data(contentsOf: source)
        try #require(try db.query("SELECT value FROM settings WHERE key='proof'").first?.string("value") == "next-one")
        let second = first.count
        try #require(second == 32 + 24 + size)
        try #require(wal.count == second + 24 + size)
        try #require(Data(wal.prefix(second)) == first)
        try #require(wal[36..<40] != Data(repeating: 0, count: 4))
        try #require(wal[(second + 4)..<(second + 8)] != Data(repeating: 0, count: 4))
        try #require(wal[16..<24] == wal[(second + 8)..<(second + 16)])
        return (main, wal, shm, second)
    }

    @Test(arguments: ["erased", "salt-one", "salt-two", "salt-cleared", "restart"])
    func anAmbiguousUndoCannotBecomeAPermanentStartupPurge(_ damage: String) throws {
        let source = root.appendingPathComponent("undo")
        let seed = try fixture()
        try seed.execute("""
            INSERT INTO workspaces(id,name,root_path,created_at) VALUES('w','Fixture','/fixture',1);
            INSERT INTO rooms(id,workspace_id,title,created_at) VALUES('r','w','Room',1);
            INSERT INTO drafts(room_id,body,updated_at) VALUES('r','preserve',1);
            """)
        try seed.copy(to: source.path)
        let db = try SQLiteConnection(path: source.path)
        try db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        if damage == "restart" {
            // A genuine reset after a longer generation leaves valid old frames.
            try db.execute("UPDATE rooms SET title='Before' WHERE id='r'")
            try db.execute("UPDATE rooms SET title='After' WHERE id='r'")
            try db.execute("PRAGMA wal_checkpoint(RESTART)")
            try db.execute("UPDATE rooms SET deleted_at=1 WHERE id='r'")
            let log = try Data(contentsOf: file("-wal", at: source))
            let page = try #require(try db.query("PRAGMA page_size").first?.int("page_size"))
            let second = 32 + 24 + page
            try #require(log.count >= second + 24 + page)
            try #require(log[16..<24] != log[(second + 8)..<(second + 16)])
            try Data(contentsOf: source).write(to: live)
            try log.write(to: file("-wal"))
            try Data(contentsOf: file("-shm", at: source)).write(to: file("-shm"))
            try Store.checkBeforeOpening(live)
            return
        }
        try db.execute("UPDATE rooms SET deleted_at=1 WHERE id='r'")
        let offset = try Data(contentsOf: file("-wal", at: source)).count
        try db.execute("UPDATE rooms SET deleted_at=NULL WHERE id='r'")
        try #require(try db.query("SELECT id FROM rooms WHERE deleted_at IS NULL").count == 1)
        var wal = try Data(contentsOf: file("-wal", at: source))
        try #require(offset > 32 && wal.count > offset + 16)
        switch damage {
        case "salt-one": wal[offset + 8] ^= 1
        case "salt-two": wal[offset + 12] ^= 1
        case "salt-cleared": wal.replaceSubrange((offset + 8)..<(offset + 16), with: Data(count: 8))
        default: wal.replaceSubrange(offset..<(offset + 16), with: Data(count: 16))
        }
        try Data(contentsOf: source).write(to: live)
        try wal.write(to: file("-wal"))
        try Data(contentsOf: file("-shm", at: source)).write(to: file("-shm"))
        let before = try contents()
        for _ in 0..<2 {
            #expect(throws: ShadowError.self) { _ = try Store(url: live) }
            #expect(try contents() == before)
        }
    }

    @Test(arguments: ["intact", "salt", "lost-header"])
    func twoCommittedUpdatesKeepTheLaterEvidenceWhenItsSaltChanges(damage: String) async throws {
        var image = try twoCommitImage()
        if damage == "salt" { image.wal[image.second + 12] ^= 1 }
        if damage == "lost-header" {
            image.wal.replaceSubrange(image.second..<(image.second + 16), with: Data(count: 16))
        }
        try image.main.write(to: live)
        try image.wal.write(to: file("-wal"))
        try image.shm.write(to: file("-shm"))
        let before = try contents()
        let expected = damage != "intact" ? "first-ok" : "next-one"
        for _ in 0..<2 {
            let store = try Store(url: live)
            #expect(try await store.setting("proof") == expected)
        }
        let folders = try manager.contentsOfDirectory(atPath: root.path).filter { $0.hasPrefix("Recovery files ") }
        if damage != "intact" {
            try #require(folders.count == 1)
            let kept = root.appendingPathComponent(folders[0])
            for suffix in ["", "-wal", "-shm"] {
                let name = live.lastPathComponent + suffix
                #expect(try FileHash.sha256(kept.appendingPathComponent(name)) == before[name])
            }
        } else {
            #expect(folders.isEmpty)
        }
    }

    private func hotJournal() throws -> (Data, Data) {
        let origin = root.appendingPathComponent("rollback-source")
        try fixture("retained").copy(to: origin.path)
        let db = try SQLiteConnection(path: origin.path)
        try db.execute("PRAGMA journal_mode = DELETE")
        try db.execute("PRAGMA synchronous = FULL")
        try db.execute("PRAGMA cache_size = 1")
        try db.execute("PRAGMA cache_spill = 1")
        try db.execute("BEGIN IMMEDIATE")
        defer { try? db.execute("ROLLBACK") }
        try db.execute("UPDATE settings SET value='unfinish' WHERE key='proof'")
        // Apple's page cache can keep a whole small transaction in memory.
        // Stop as soon as the dirty row has reached the main file and its
        // rollback record is live. At most 8 MiB of synthetic spill data.
        let magic = Data([0xd9, 0xd5, 0x05, 0xf9, 0x20, 0xa1, 0x63, 0xd7])
        let side = file("-journal", at: origin)
        for n in 0..<128 {
            try db.run("INSERT INTO settings(key,value) VALUES(?,zeroblob(65536))", ["spill-\(n)"])
            if try Data(contentsOf: side).starts(with: magic),
               try Data(contentsOf: origin).range(of: Data("unfinish".utf8)) != nil { break }
        }
        let main = try Data(contentsOf: origin)
        let journal = try Data(contentsOf: side)
        let prefix = Data(journal.prefix(8))
        try #require(prefix == magic, "Rollback fixture did not spill. Journal bytes \(journal.count), main bytes \(main.count)")
        try #require(main.range(of: Data("unfinish".utf8)) != nil)
        try #require(journal.range(of: Data("retained".utf8)) != nil)
        return (main, journal)
    }

    // A mixed manual restoration can place a valid WAL beside a hot rollback
    // journal from another recovery set. Both logs are genuine SQLite output.
    @Test(arguments: [false, true])
    func startupDistinguishesAHotJournalFromConflictingLogs(mixed: Bool) async throws {
        let (main, journal) = try hotJournal()
        try main.write(to: live)
        try journal.write(to: file("-journal"))
        if mixed {
            let image = try donor()
            try image.wal.write(to: file("-wal"))
            try image.shm.write(to: file("-shm"))
            let before = try contents()
            #expect(throws: ShadowError.self) { _ = try Store(url: live) }
            #expect(try contents() == before)
        } else {
            for _ in 0..<2 {
                let store = try Store(url: live)
                #expect(try await store.setting("proof") == "retained")
                #expect(try await store.setting("spill-0") == nil)
            }
        }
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

    @Test(arguments: ["missing-unique", "missing-foreign-key", "required-column", "null-default", "expression-default", "generated", "key-limit", "generated-limit", "partial-upgrade"])
    func theCopyMustSupportRealWritesAndMigrations(_ fault: String) throws {
        let version = fault == "partial-upgrade" ? 7 : 8
        let db = try SQLiteConnection(path: ":memory:")
        for var sql in Store.migrations.prefix(version) {
            if fault == "key-limit" {
                sql = sql.replacingOccurrences(of: "settings (key TEXT PRIMARY KEY,", with: "settings (key TEXT PRIMARY KEY CHECK(length(key)<=32),")
            }
            if fault == "missing-unique" { sql = sql.replacingOccurrences(of: ", UNIQUE(task_id, call_id)", with: "") }
            if fault == "missing-foreign-key" {
                sql = sql.replacingOccurrences(of: "room_id TEXT PRIMARY KEY REFERENCES rooms(id) ON DELETE CASCADE, body",
                                                with: "room_id TEXT PRIMARY KEY, body")
            }
            try db.execute(sql)
        }
        try db.execute("PRAGMA user_version = \(version)")
        if fault == "required-column" { try db.execute("ALTER TABLE settings ADD COLUMN required_extra TEXT NOT NULL") }
        if fault == "generated-limit" {
            try db.execute("ALTER TABLE settings ADD COLUMN chars INT AS (length(key)) CHECK(chars<=32)")
        }
        if fault.hasSuffix("-limit") {
            #expect(throws: ShadowError.self) {
                try db.run("INSERT INTO settings(key,value) VALUES(?,?)", ["local_model_file.v1.qwen3-4b-instruct-2507", "fixture"])
            }
        }
        if fault == "generated" {
            try db.execute("ALTER TABLE settings ADD COLUMN required_extra TEXT GENERATED ALWAYS AS (NULL) VIRTUAL NOT NULL")
            #expect(throws: ShadowError.self) {
                try db.run("INSERT INTO settings(key, value) VALUES(?, ?)", ["proof", "write"])
            }
        }
        if fault == "null-default" || fault == "expression-default" {
            let expression = fault == "null-default" ? "null" : "(abs(NULL))"
            try db.execute("ALTER TABLE settings ADD COLUMN required_extra TEXT NOT NULL DEFAULT \(expression)")
            // Confirm the ordinary write would fail on this intact but incompatible image.
            #expect(throws: ShadowError.self) {
                try db.run("INSERT INTO settings(key, value) VALUES(?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                           ["proof", "write"])
            }
        }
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
