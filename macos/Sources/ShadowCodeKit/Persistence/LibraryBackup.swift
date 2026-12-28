import Darwin
import Foundation

/// A possible recovery copy. The date and expected format come from its name.
/// Restore checks the selected file before moving anything.
public struct LibraryBackup: Sendable, Equatable {
    public let url: URL
    public let madeAt: Date
    /// A marker alone cannot establish whose library this is. Listing a
    /// candidate does not require reading and hashing its entire contents.
    public var hasBackupMarker: Bool {
        getxattr(url.path, Store.managedMarker, nil, 0, 0, XATTR_NOFOLLOW) == 64
    }

    /// The format named by the file.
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

    // Bind a completed copy to its actual bytes and inode. Older one-byte
    // pending marks and metadata-only ownership marks cannot authorize removal.
    private static let partialMarker = "com.shadowfetch.shadowcode.pending-backup"
    fileprivate static let managedMarker = "com.shadowfetch.shadowcode.completed-backup"

    private static func ownership(_ name: String, _ fingerprint: String) -> [UInt8] {
        Array(FileHash.sha256(data: Data((name + "\n" + fingerprint).utf8)).utf8)
    }

    static func markPartial(_ descriptor: Int32) {
        guard let file = try? LibraryFile.opened(descriptor), let value = try? file.digest(descriptor) else { return }
        _ = ownership(partialMarker, file.identity + "\n" + value).withUnsafeBytes {
            fsetxattr(descriptor, partialMarker, $0.baseAddress, $0.count, 0, 0)
        }
    }

    private static func markManaged(_ url: URL, fingerprint: String) {
        _ = ownership(url.lastPathComponent, fingerprint).withUnsafeBytes {
            setxattr(url.path, managedMarker, $0.baseAddress, $0.count, 0, XATTR_NOFOLLOW)
        }
    }

    static func managed(_ url: URL, _ file: LibraryFile, partial: Bool = false) -> Bool {
        guard file.allowsRotation else { return false }
        let marker = partial ? partialMarker : managedMarker
        var bytes = [UInt8](repeating: 0, count: 64)
        let count = bytes.withUnsafeMutableBytes {
            getxattr(url.path, marker, $0.baseAddress, $0.count, 0, XATTR_NOFOLLOW)
        }
        guard count == bytes.count, let value = try? file.fingerprint(at: url) else { return false }
        return bytes == ownership(partial ? partialMarker : url.lastPathComponent, value)
            && (try? LibraryRepair.files(url)) == ["": file]
    }

    static func pruneBackups(at url: URL, keeping copy: URL, original: String? = nil, startingSchema: Int? = nil) {
        let owned = backups(of: url).filter { managed($0.url, $0.file) }
        guard owned.contains(where: { $0.url == copy }) else { return }
        // A clock correction can put the new copy before older ones in wall time.
        // A retry after an intermediate schema commit must also retain the
        // pre-upgrade copy, even if unrelated copies have later timestamps.
        // An older app may have stopped between steps without recording a
        // name. Keep every possible original if we cannot distinguish them.
        let firstSchema = owned.first { $0.url.lastPathComponent == original }?.schema ?? startingSchema
        let remaining = owned.filter { item in
            item.url != copy && item.url.lastPathComponent != original && item.schema >= (firstSchema ?? 0)
        }
        for old in remaining.dropFirst(max(0, backupsKept - (owned.count - remaining.count))) {
            guard managed(old.url, old.file) else { continue }
            unlink(old.url.path)
        }
    }

    /// Migration callers delay rotation until the format change commits.
    static func backUp(_ db: SQLiteConnection, at url: URL, freeSpace: (URL) -> Int64 = freeSpace,
                       prune: Bool = true, now: () -> Date = { .now }) throws -> URL {
        let folder = url.deletingLastPathComponent(), manager = FileManager.default
        let prefix = url.lastPathComponent + ".partial-"
        for name in try manager.contentsOfDirectory(atPath: folder.path) where name.hasPrefix(prefix) {
            let item = folder.appendingPathComponent(name)
            guard UUID(uuidString: String(name.dropFirst(prefix.count))) != nil,
                  let file = try? LibraryFile.at(item), managed(item, file, partial: true) else { continue }
            unlink(item.path)
        }
        // The format change that follows needs room too.
        guard freeSpace(folder) / 2 > (try db.byteCount()) else {
            throw ShadowError.unavailable(reason: "There isn't enough free space for a copy of the library.", nextStep: "Free space on this disk.")
        }
        let schema = try db.userVersion()
        let partial = folder.appendingPathComponent("\(url.lastPathComponent).partial-\(UUID().uuidString)")
        try db.copy(to: partial.path, onCreate: markPartial)
        guard let created = try LibraryFile.at(partial) else { throw LibraryRepair.changed }
        defer {
            if (try? LibraryRepair.files(partial)) == ["": created] { unlink(partial.path) }
        }
        try verify(partial, schema: schema)
        let value = try created.fingerprint(at: partial)
        guard try LibraryRepair.files(partial) == ["": created] else { throw LibraryRepair.changed }
        let copy = folder.appendingPathComponent("\(url.lastPathComponent).backup-v\(schema)-\(stamp.string(from: now()))")
        // moveItem never replaces a file.
        try manager.moveItem(at: partial, to: copy)
        removexattr(copy.path, partialMarker, XATTR_NOFOLLOW)
        markManaged(copy, fingerprint: value)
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
        guard !backup.file.empty else {
            throw ShadowError.rejectedBackup("This file is empty. Choose another copy.")
        }
    }

    /// Work on a private image. SQLite can change a WAL or shared-memory file
    /// even when the initial integrity check fails or the reader is read-only.
    private static func inspect<T>(_ url: URL, files: [String: LibraryFile], _ action: (URL) throws -> T) throws -> T {
        let directory = url.deletingLastPathComponent().appendingPathComponent(".repair-check-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false,
                                                attributes: [.posixPermissions: 0o700])
        let check = directory.appendingPathComponent(url.lastPathComponent)
        defer {
            for copy in backups(of: check) where managed(copy.url, copy.file) { unlink(copy.url.path) }
            for suffix in LibraryRepair.suffixes { unlink(check.path + suffix) }
            rmdir(directory.path)
        }
        // The WAL index is transient. Have SQLite reconstruct it from the
        // staged log instead of trusting shared memory from a previous writer.
        for (suffix, file) in files where suffix != "-shm" {
            let source = URL(fileURLWithPath: url.path + suffix)
            try stage(source, recorded: file, at: URL(fileURLWithPath: check.path + suffix), clone: true)
        }
        guard try LibraryRepair.files(url) == files else { throw LibraryRepair.changed }
        return try action(check)
    }

    /// Ordinary clean launches have just the main file. After an interruption,
    /// check the complete set before allowing a writer to checkpoint it.
    static func checkBeforeOpening(_ url: URL) throws {
        let files = try LibraryRepair.check(url)
        guard files.count > 1 else { return }
        let uncertain = try inspect(url, files: files) { copy in
            let log = try RecoveryLog.inspect(copy, files: files)
            let database = try SQLiteConnection(path: copy.path)
            try log?.verify(database)
            // A lost Undo can expose a stale deletion. Opening the real writer
            // would checkpoint that state and let startup purge the room.
            if log?.suspectHeader == true,
               try !database.query("SELECT 1 FROM pragma_table_info('rooms') WHERE name='deleted_at'").isEmpty,
               try !database.query("SELECT 1 FROM rooms WHERE deleted_at IS NOT NULL LIMIT 1").isEmpty {
                throw ShadowError.databaseDamaged("A damaged library log may hide an Undo. Keep the entire data folder, including the logs, before restoring a verified backup.")
            }
            return log?.uncertainTail == true
        }
        if uncertain {
            // An interrupted transaction can be safe to discard, but damage to
            // a commit marker can look identical. Preserve the exact input set.
            let kept = url.deletingLastPathComponent().appendingPathComponent("Recovery files \(UUID())")
            try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: false,
                                                    attributes: [.posixPermissions: 0o700])
            for (suffix, file) in files {
                let source = URL(fileURLWithPath: url.path + suffix)
                try stage(source, recorded: file, at: kept.appendingPathComponent(source.lastPathComponent), clone: true)
            }
        }
        guard try LibraryRepair.check(url) == files else { throw LibraryRepair.changed }
    }

    /// Whether the selected file still reads back and can reach the current schema.
    public static func isUsable(_ backup: LibraryBackup) -> Bool {
        do {
            try preparedCopy(backup) { _ in }
            return true
        } catch { return false }
    }

    /// Throws unless the closed library at 'url' is still damaged. Return the
    /// exact inspected set so the subsequent repair cannot adopt a new baseline.
    @discardableResult
    static func checkStillDamaged(_ url: URL, open: (URL) throws -> Void = { _ = try Store(url: $0) }) throws -> [String: LibraryFile] {
        let before = try LibraryRepair.check(url)
        guard before[""] != nil else { throw ShadowError.conflict("The library moved. Quit and reopen ShadowCode.") }
        guard try inspect(url, files: before, { try isDamaged($0, open: open) }) else {
            throw ShadowError.conflict("This library opens again. Quit and reopen ShadowCode.")
        }
        guard try LibraryRepair.check(url) == before else { throw LibraryRepair.changed }
        return before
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

    static func restoreBackup(_ backup: LibraryBackup, to url: URL,
                              acquire: (URL) throws -> LibraryLock? = { try LibraryLock.take($0) },
                              move: (URL, URL) throws -> Void) throws -> URL {
        // Another copy may have repaired and opened the library since this one failed to.
        let lock = try LibraryLock.forWriting(url.deletingLastPathComponent(), acquire: acquire)
        defer { withExtendedLifetime(lock) {} }
        try LibraryRepair.check(url)
        guard backups(of: url).contains(backup) else {
            throw ShadowError.rejectedBackup("This copy moved or changed. Choose another copy.")
        }
        return try preparedCopy(backup) { checked in
            let original = try checkStillDamaged(url)
            try checkSelection(backup)
            let partial = url.deletingLastPathComponent().appendingPathComponent("\(url.lastPathComponent).partial-\(UUID().uuidString)")
            guard let recorded = try LibraryFile.at(checked) else { throw LibraryRepair.changed }
            // Publish a data-only, private file. Never inherit an archive's
            // read-only mode, ACL, ownership attributes or immutable flags.
            try stage(checked, recorded: recorded, at: partial)
            guard let validated = try LibraryFile.at(partial) else { throw LibraryRepair.changed }
            var preserve = false
            defer {
                if !preserve, (try? LibraryRepair.files(partial)) == ["": validated] { unlink(partial.path) }
            }
            guard try recorded.digest(at: checked) == validated.digest(at: partial) else {
                throw LibraryRepair.changed
            }
            do {
                return try quarantineDatabase(at: url, restoring: partial, inspected: original, validated: validated, move: move)
            } catch ShadowError.incompleteRepair(let message) {
                preserve = true
                throw ShadowError.incompleteRepair(message)
            }
        }
    }

    private static func preparedCopy<T>(_ backup: LibraryBackup, _ action: (URL) throws -> T) throws -> T {
        try checkSelection(backup)
        return try inspect(backup.url, files: ["": backup.file]) { copy in
            do {
                try verify(copy, schema: backup.schema)
                if backup.schema < migrations.count {
                    try upgradeCopy(copy)
                    try verify(copy, schema: migrations.count)
                }
            } catch ShadowError.databaseDamaged(let reason) {
                throw ShadowError.rejectedBackup(reason)
            }
            try checkSelection(backup)
            return try action(copy)
        }
    }

    /// Inspection can use a copy-on-write clone. The final stage always
    /// copies only data into a newly created private file.
    private static func stage(_ original: URL, recorded: LibraryFile, at path: URL, clone: Bool = false) throws {
        let source = open(original.path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK)
        guard source >= 0 else { throw ShadowError.storage("Couldn’t read the copy. Check data folder access.") }
        defer { close(source) }
        guard try LibraryFile.opened(source) == recorded else {
            throw ShadowError.conflict("A library file changed during repair. Quit and reopen ShadowCode.")
        }
        if clone, recorded.allowsRotation, fclonefileat(source, AT_FDCWD, path.path, 0) == 0 { return }
        let target = open(path.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard target >= 0 else { throw ShadowError.storage("Couldn’t prepare the copy. Check data folder access.") }
        defer { close(target) }
        guard fcopyfile(source, target, nil, copyfile_flags_t(COPYFILE_DATA)) == 0, fsync(target) == 0 else {
            if let file = try? LibraryFile.opened(target), (try? LibraryFile.at(path)) == file { unlink(path.path) }
            throw ShadowError.storage("Couldn’t save the copy. Check disk space and data folder access.")
        }
    }

    /// Try the actual migration on a disposable copy before setting the damaged
    /// files aside. The original backup must remain usable by its older build.
    private static func upgradeCopy(_ url: URL) throws {
        let db = try SQLiteConnection(path: url.path)
        try migrate(db, validatingCopy: true)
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
        let db = try SQLiteConnection(path: copy.path, readOnly: true, standalone: true)
        let check = try db.query("PRAGMA integrity_check(1)").first?.string("integrity_check") ?? "unknown"
        guard check == "ok", (1...migrations.count).contains(schema), try db.userVersion() == schema else {
            throw ShadowError.rejectedBackup("The copy is damaged or uses an unsupported library format.")
        }
        // Compare the declarations SQLite actually enforces. foreign_key_check
        // alone would report success if a required reference was dropped.
        let expected = try SQLiteConnection(path: ":memory:")
        for sql in migrations.prefix(schema) { try expected.execute(sql) }
        // Version 8 can legitimately lack this table. If its name is taken,
        // require the same table, keys and references as the current writer.
        let withAttachments = try !draftAttachmentsDeferred(db)
        if withAttachments { try expected.execute(draftAttachmentsTable) }
        let tables = "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'"
        let present = Set(try db.query(tables).compactMap { $0.string("name") })
        func columns(_ connection: SQLiteConnection, _ table: String) throws -> [String: [SQLValue]] {
            var result: [String: [SQLValue]] = [:]
            for row in try connection.query("PRAGMA table_xinfo(\(table))") {
                if let name = row.string("name") { result[name] = [row["type"], row["notnull"], row["pk"], row["dflt_value"], row["hidden"]] }
            }
            return result
        }
        func references(_ connection: SQLiteConnection, _ table: String) throws -> [[SQLValue]] {
            try connection.query("""
                SELECT * FROM pragma_foreign_key_list(?) ORDER BY "table", "from", "to", seq
                """, [table]).map { row in
                ["table", "from", "to", "seq", "on_update", "on_delete", "match"].map { row[$0] }
            }
        }
        func uniqueKeys(_ connection: SQLiteConnection, _ table: String) throws -> [[SQLValue]] {
            try connection.query("""
                SELECT i.partial, x.seqno, x.name, x.coll, x."desc"
                FROM pragma_index_list(?) AS i JOIN pragma_index_xinfo(i.name) AS x
                WHERE i."unique"=1 AND x."key"=1 ORDER BY i.name, x.seqno
                """, [table]).map { row in
                ["partial", "seqno", "name", "coll", "desc"].map { row[$0] }
            }
        }
        let requiredTables = try expected.query(tables).compactMap { $0.string("name") }
        for table in requiredTables {
            // Unexpected triggers or CHECK constraints can block ordinary saves.
            if table == "settings" || table == "drafts" || table == "draft_attachments" {
                let rules = try db.query("SELECT type, sql FROM sqlite_master WHERE tbl_name=? COLLATE NOCASE AND type IN ('trigger','table')", [table])
                if rules.contains(where: {
                    $0.string("type") == "trigger" ||
                        $0.string("sql")?.range(of: #"(?i)\bCHECK\b"#, options: .regularExpression) != nil
                }) {
                    let records = table == "settings" ? "settings" : "drafts"
                    throw ShadowError.rejectedBackup("The copy has unsupported restrictions on saved \(records). Choose another copy.")
                }
            }
            let found = try columns(db, table), required = try columns(expected, table)
            // Unknown mandatory columns can turn an ordinary insert into a
            // constraint violation. A default expression may itself produce NULL.
            let mandatoryAddition = found.contains { name, fields in
                required[name] == nil && fields[1] == .int(1)
            }
            guard present.contains(table), required.allSatisfy({ found[$0.key] == $0.value }), !mandatoryAddition,
                  try references(db, table) == references(expected, table),
                  try uniqueKeys(db, table) == uniqueKeys(expected, table) else {
                throw ShadowError.rejectedBackup("The copy has an incompatible ShadowCode library format. Choose another copy.")
            }
        }
        guard try db.query("SELECT 1 FROM pragma_foreign_key_check LIMIT 1").isEmpty else {
            throw ShadowError.rejectedBackup("The copy contains disconnected records. Choose another copy.")
        }
        if requiredTables.contains("drafts") { try verifyDrafts(db, withAttachments: withAttachments) }
    }

    static func freeSpace(_ folder: URL) -> Int64 {
        Int64((try? folder.resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity) ?? 0)
    }
}
