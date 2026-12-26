import Darwin
import Foundation

/// A verified copy of the library, made before a new version of ShadowCode changed its format.
public struct LibraryBackup: Sendable, Equatable {
    public let url: URL
    public let madeAt: Date
    /// The library format the copy holds.
    let schema: Int
    let file: LibraryFile
}

extension Store {
    static let backupsKept = 3

    private static var stamp: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return formatter
    }

    /// The copies beside the library at `url`, newest first.
    public static func backups(of url: URL) -> [LibraryBackup] {
        let prefix = url.lastPathComponent + ".backup-v", formatter = stamp
        let names = (try? FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)) ?? []
        return names.compactMap { name -> LibraryBackup? in
            guard name.hasPrefix(prefix) else { return nil }
            let parts = name.dropFirst(prefix.count).split(separator: "-", maxSplits: 1)
            guard parts.count == 2, let schema = Int(parts[0]), let date = formatter.date(from: String(parts[1])),
                  name == prefix + String(schema) + "-" + formatter.string(from: date),
                  let file = try? LibraryFile.at(url.deletingLastPathComponent().appendingPathComponent(name)) else { return nil }
            return LibraryBackup(url: url.deletingLastPathComponent().appendingPathComponent(name), madeAt: date, schema: schema, file: file)
        }.sorted { $0.madeAt > $1.madeAt }
    }

    // A prefix alone does not prove ownership. Leave unmarked interrupted copies for recovery.
    private static let partialMarker = "com.shadowfetch.shadowcode.pending-backup"

    static func markPartial(_ descriptor: Int32) {
        var marker: UInt8 = 1
        _ = fsetxattr(descriptor, partialMarker, &marker, 1, 0, 0)
    }

    // A legacy, edited or copied file stays available for manual recovery. Only
    // exact copies made by this installation count toward automatic rotation.
    private static let managedMarker = "com.shadowfetch.shadowcode.completed-backup"

    private static func ownership(_ url: URL, _ file: LibraryFile) -> [UInt8] {
        Array(FileHash.sha256(data: Data((url.lastPathComponent + "\n" + file.identity).utf8)).utf8)
    }

    private static func markManaged(_ url: URL) {
        guard let file = try? LibraryFile.at(url) else { return }
        _ = ownership(url, file).withUnsafeBytes {
            setxattr(url.path, managedMarker, $0.baseAddress, $0.count, 0, XATTR_NOFOLLOW)
        }
    }

    private static func managed(_ url: URL, _ file: LibraryFile) -> Bool {
        guard file.allowsRotation else { return false }
        let expected = ownership(url, file)
        var bytes = [UInt8](repeating: 0, count: expected.count)
        let count = bytes.withUnsafeMutableBytes {
            getxattr(url.path, managedMarker, $0.baseAddress, $0.count, 0, XATTR_NOFOLLOW)
        }
        return count == expected.count && bytes == expected && (try? LibraryFile.at(url)) == file
    }

    static func pruneBackups(at url: URL, keeping copy: URL) {
        let owned = backups(of: url).filter { managed($0.url, $0.file) }
        guard owned.contains(where: { $0.url == copy }) else { return }
        // A clock correction can put the new copy before older ones in wall time.
        for old in owned.filter({ $0.url != copy }).dropFirst(backupsKept - 1) {
            guard managed(old.url, old.file) else { continue }
            unlink(old.url.path)
        }
    }

    /// Migration callers delay rotation until the format change commits.
    static func backUp(_ db: SQLiteConnection, at url: URL, freeSpace: (URL) -> Int64 = freeSpace,
                       prune: Bool = true) throws -> URL {
        let folder = url.deletingLastPathComponent(), manager = FileManager.default
        let prefix = url.lastPathComponent + ".partial-"
        for name in try manager.contentsOfDirectory(atPath: folder.path) where name.hasPrefix(prefix) {
            let item = folder.appendingPathComponent(name)
            var marker: UInt8 = 0
            guard UUID(uuidString: String(name.dropFirst(prefix.count))) != nil, (try? LibraryFile.at(item)) != nil,
                  getxattr(item.path, partialMarker, &marker, 1, 0, XATTR_NOFOLLOW) == 1, marker == 1 else { continue }
            unlink(item.path)
        }
        // The format change that follows needs room too.
        guard freeSpace(folder) / 2 > (try db.byteCount()) else {
            throw ShadowError.unavailable(reason: "There isn't enough free space for a copy of the library.", nextStep: "Free space on this disk.")
        }
        let schema = try db.userVersion()
        let partial = folder.appendingPathComponent("\(url.lastPathComponent).partial-\(UUID().uuidString)")
        try db.copy(to: partial.path, onCreate: markPartial)
        defer { unlink(partial.path) }
        try verify(partial, schema: schema)
        let copy = folder.appendingPathComponent("\(url.lastPathComponent).backup-v\(schema)-\(stamp.string(from: .now))")
        // moveItem never replaces a file.
        try manager.moveItem(at: partial, to: copy)
        removexattr(copy.path, partialMarker, XATTR_NOFOLLOW)
        markManaged(copy)
        if prune { pruneBackups(at: url, keeping: copy) }
        return copy
    }

    private static func checkSelection(_ backup: LibraryBackup) throws {
        guard (try? LibraryFile.at(backup.url)) == backup.file else {
            throw ShadowError.rejectedBackup("This copy moved or changed. Choose another copy.")
        }
        for suffix in ["-wal", "-shm", "-journal"] {
            let sidecar = URL(fileURLWithPath: backup.url.path + suffix)
            guard try LibraryFile.at(sidecar) == nil else {
                throw ShadowError.rejectedBackup("This copy has separate database files. Keep them together and choose another copy.")
            }
        }
    }

    /// Whether the selected file still reads back as a library.
    public static func isUsable(_ backup: LibraryBackup) -> Bool {
        do {
            try checkSelection(backup)
            try verify(backup.url, schema: backup.schema)
            return true
        } catch { return false }
    }

    /// Throws unless the closed library at `url` is still damaged. The damage screen may have been
    /// open for days, and another copy of ShadowCode may have repaired the library meanwhile.
    /// `open` is what a start does: only damage that it meets too is worth a repair.
    static func checkStillDamaged(_ url: URL, open: (URL) throws -> Void = { _ = try Store(url: $0) }) throws {
        try LibraryRepair.check(url)
        let before = try LibraryRepair.originals(url)
        // Even SQLITE_OPEN_READONLY can rewrite the shared-memory file while
        // reading a WAL. Test the complete set in isolation, including the
        // normal startup path, before touching any of the originals.
        let directory = url.deletingLastPathComponent().appendingPathComponent(".repair-check-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false,
                                                attributes: [.posixPermissions: 0o700])
        let check = directory.appendingPathComponent(url.lastPathComponent)
        defer {
            for copy in backups(of: check) where managed(copy.url, copy.file) { unlink(copy.url.path) }
            for suffix in LibraryRepair.suffixes { unlink(check.path + suffix) }
            rmdir(directory.path)
        }
        for suffix in LibraryRepair.suffixes where before[suffix] != nil {
            let source = URL(fileURLWithPath: url.path + suffix)
            guard let file = try LibraryFile.at(source), file.identity == before[suffix] else {
                throw ShadowError.conflict("The library changed during repair. Quit and reopen ShadowCode.")
            }
            try stage(source, recorded: file, at: URL(fileURLWithPath: check.path + suffix))
        }
        guard try isDamaged(check, open: open) else {
            throw ShadowError.conflict("This library opens again. Quit and reopen ShadowCode.")
        }
        guard try LibraryRepair.originals(url) == before else {
            throw ShadowError.conflict("The library changed during repair. Quit and reopen ShadowCode.")
        }
    }

    private static func isDamaged(_ url: URL, open: (URL) throws -> Void) throws -> Bool {
        do {
            let db = try SQLiteConnection(path: url.path, readOnly: true)
            guard try db.query("PRAGMA quick_check(1)").first?.string("quick_check") == "ok" else { return true }
        } catch ShadowError.databaseDamaged {
            return true
        }
        do { try open(url) } catch ShadowError.databaseDamaged { return true }
        return false
    }

    /// Puts a copy in place of a library that can't be read. Call only when the person asks, with
    /// the library closed. The unreadable files are kept, and so is the copy. Returns where they
    /// went. Refuses a library that another copy has open or that can be read again.
    public static func restoreBackup(_ backup: LibraryBackup, to url: URL) throws -> URL {
        try restoreBackup(backup, to: url, move: FileManager.default.moveItem(at:to:))
    }

    static func restoreBackup(_ backup: LibraryBackup, to url: URL, move: (URL, URL) throws -> Void) throws -> URL {
        // Another copy may have repaired and opened the library since this one failed to.
        let lock = try LibraryLock.take(url.deletingLastPathComponent())
        defer { withExtendedLifetime(lock) {} }
        try LibraryRepair.check(url)
        guard backups(of: url).contains(backup) else {
            throw ShadowError.rejectedBackup("This copy moved or changed. Choose another copy.")
        }
        try checkSelection(backup)
        let partial = url.deletingLastPathComponent().appendingPathComponent("\(url.lastPathComponent).partial-\(UUID().uuidString)")
        try stage(backup.url, recorded: backup.file, at: partial)
        defer {
            for suffix in LibraryRepair.suffixes { unlink(partial.path + suffix) }
        }
        try checkSelection(backup)
        do {
            try verify(partial, schema: backup.schema)
            if backup.schema < migrations.count {
                try upgradeCopy(partial)
                try verify(partial, schema: migrations.count)
            }
        } catch ShadowError.databaseDamaged(let reason) {
            throw ShadowError.rejectedBackup(reason)
        }
        try checkStillDamaged(url)
        return try quarantineDatabase(at: url, restoring: partial, move: move)
    }

    /// Copy data only. A read-only archive can be used without importing its
    /// owner, ACL, backup markers or immutable flags into the live library.
    private static func stage(_ original: URL, recorded: LibraryFile, at path: URL) throws {
        let source = open(original.path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
        guard source >= 0 else { throw ShadowError.storage("Couldn’t read the copy. Check data folder access.") }
        defer { close(source) }
        guard try LibraryFile.opened(source) == recorded else {
            throw ShadowError.conflict("A library file changed during repair. Quit and reopen ShadowCode.")
        }
        let target = open(path.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard target >= 0 else { throw ShadowError.storage("Couldn’t prepare the copy. Check data folder access.") }
        defer { close(target) }
        guard fcopyfile(source, target, nil, copyfile_flags_t(COPYFILE_DATA)) == 0, fsync(target) == 0 else {
            unlink(path.path)
            throw ShadowError.storage("Couldn’t save the copy. Check disk space and data folder access.")
        }
    }

    /// Try the actual migration on a disposable copy before setting the damaged
    /// files aside. The original backup must remain usable by its older build.
    private static func upgradeCopy(_ url: URL) throws {
        let db = try SQLiteConnection(path: url.path)
        try migrate(db)
        try db.execute("PRAGMA journal_mode = DELETE")
    }

    static func publishRestoredCopy(_ copy: URL, at url: URL, damaged: URL,
                                    move: (URL, URL) throws -> Void) throws {
        do {
            try move(copy, url)
        } catch {
            var restored = true
            for suffix in LibraryRepair.suffixes {
                let from = URL(fileURLWithPath: damaged.path + suffix)
                if !suffix.isEmpty && !FileManager.default.fileExists(atPath: from.path) { continue }
                do { try move(from, URL(fileURLWithPath: url.path + suffix)) } catch { restored = false }
            }
            guard restored else {
                throw ShadowError.storage("Some library files could not be restored. Keep the files beginning with \(damaged.lastPathComponent) together with the library. Check them before reopening ShadowCode.")
            }
            throw error
        }
    }

    private static func verify(_ copy: URL, schema: Int) throws {
        let db = try SQLiteConnection(path: copy.path, readOnly: true)
        let check = try db.query("PRAGMA integrity_check(1)").first?.string("integrity_check") ?? "unknown"
        guard check == "ok", (1...migrations.count).contains(schema), try db.userVersion() == schema else {
            throw ShadowError.rejectedBackup("The copy is damaged or uses an unsupported library format.")
        }
        // SQLite can report integrity_check = ok for an unrelated database.
        // Require the shipped tables and columns, allowing later optional additions.
        let expected = try SQLiteConnection(path: ":memory:")
        for sql in migrations.prefix(schema) { try expected.execute(sql) }
        let tables = "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'"
        let present = Set(try db.query(tables).compactMap { $0.string("name") })
        func columns(_ connection: SQLiteConnection, _ table: String) throws -> [String: [SQLValue]] {
            var result: [String: [SQLValue]] = [:]
            for row in try connection.query("PRAGMA table_info(\(table))") {
                if let name = row.string("name") { result[name] = [row["type"], row["notnull"], row["pk"]] }
            }
            return result
        }
        for table in try expected.query(tables).compactMap({ $0.string("name") }) {
            let found = try columns(db, table)
            guard present.contains(table), try columns(expected, table).allSatisfy({ found[$0.key] == $0.value }) else {
                throw ShadowError.rejectedBackup("The copy is missing part of the ShadowCode library. Choose another copy.")
            }
        }
        guard try db.query("SELECT 1 FROM pragma_foreign_key_check LIMIT 1").isEmpty else {
            throw ShadowError.rejectedBackup("The copy contains disconnected records. Choose another copy.")
        }
    }

    static func freeSpace(_ folder: URL) -> Int64 {
        Int64((try? folder.resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity) ?? 0)
    }
}
