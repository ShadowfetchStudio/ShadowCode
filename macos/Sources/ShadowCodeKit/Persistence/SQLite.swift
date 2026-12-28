import Darwin
import Foundation
import SQLite3
import Synchronization

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// A value bound to or read from a statement.
public enum SQLValue: Sendable, Equatable {
    case null
    case int(Int64)
    case double(Double)
    case text(String)
    case blob(Data)
}

public protocol SQLBindable { var sqlValue: SQLValue { get } }
extension String: SQLBindable { public var sqlValue: SQLValue { .text(self) } }
extension Int: SQLBindable { public var sqlValue: SQLValue { .int(Int64(self)) } }
extension Int64: SQLBindable { public var sqlValue: SQLValue { .int(self) } }
extension Double: SQLBindable { public var sqlValue: SQLValue { .double(self) } }
extension Bool: SQLBindable { public var sqlValue: SQLValue { .int(self ? 1 : 0) } }
extension Data: SQLBindable { public var sqlValue: SQLValue { .blob(self) } }
extension Date: SQLBindable { public var sqlValue: SQLValue { .double(timeIntervalSince1970) } }
extension SQLValue: SQLBindable { public var sqlValue: SQLValue { self } }
extension Optional: SQLBindable where Wrapped: SQLBindable {
    public var sqlValue: SQLValue { self?.sqlValue ?? .null }
}

/// One row of a result, read by column name.
public struct SQLRow: Sendable {
    // The statement owns one name table. Each result retains that immutable
    // table and its own values, including after a schema change or reset.
    fileprivate let offsets: [String: Int]
    fileprivate let fields: [SQLValue]

    fileprivate init(offsets: [String: Int], fields: [SQLValue]) {
        self.offsets = offsets
        self.fields = fields
    }

    init(values: [String: SQLValue]) {
        var offsets: [String: Int] = [:]
        var fields: [SQLValue] = []
        for (name, value) in values {
            offsets[name] = fields.count
            fields.append(value)
        }
        self.init(offsets: offsets, fields: fields)
    }

    public subscript(_ name: String) -> SQLValue {
        guard let index = offsets[name] else { return .null }
        return fields[index]
    }
    public func string(_ name: String) -> String? { if case .text(let v) = self[name] { return v }; return nil }
    public func int(_ name: String) -> Int? {
        switch self[name] {
        case .int(let value): Int(exactly: value)
        case .double(let value): Int(exactly: value)
        default: nil
        }
    }
    public func double(_ name: String) -> Double? {
        switch self[name] {
        case .int(let value): Double(value)
        case .double(let value) where value.isFinite: value
        default: nil
        }
    }
    public func bool(_ name: String) -> Bool { int(name) == 1 }
    public func date(_ name: String) -> Date? { double(name).map(Date.init(timeIntervalSince1970:)) }
}

/// A thin, synchronous SQLite connection. Not thread-safe by design: exactly one actor
/// (`Store`) owns it, which serializes every statement and transaction.
final class SQLiteConnection {
    // The last writer can outlive its coordinator if acquiring the read-only
    // replacement fails. Keep the lock until sqlite3_close_v2 has run.
    var libraryLock: LibraryLock?
    private var handle: OpaquePointer?
    private var cache: [String: OpaquePointer] = [:]
    private struct Columns {
        var count: Int32 = 0
        var offsets: [String: Int] = [:]
    }
    private var layouts: [OpaquePointer: Columns] = [:]

    // Checkpoints. SQLite's automatic checkpoint runs inside the commit that takes the
    // write-ahead log past 1,000 pages, so in a burst of sends every 75th or so waited
    // for the copy and its sync (50 ms to 2.4 s on a busy disk, R16). A commit now only
    // records the log size. The owner checkpoints once writes pause (`onWalGrowth`).
    // A log that reaches `walHardLimit` is still checkpointed inside the commit, which
    // bounds the file even if writes never pause.
    static let walSoftLimit: Int32 = 1_000
    static let walHardLimit: Int32 = 8_000
    // A pinned reader can keep the log above the hard limit. Retry after
    // another 512 KiB at the default page size, not on every single commit.
    private static let blockedRetryPages: Int32 = 128
    // Only the idle worker and the hard-limit fallback take this lock.
    // SQLite connections themselves always stay with their respective owners.
    let checkpointLock = NSLock()
    var idleCheckpoint: IdleCheckpoint?
    private var blockedAt: Int32?
    private(set) var walPages: Int32 = 0
    private(set) var lastCommit = ContinuousClock.now
    private(set) var checkpoints = 0
    private var growthReported = false
    /// Called once each time the log passes `walSoftLimit` after a checkpoint.
    var onWalGrowth: (() -> Void)?

    convenience init(path: String, readOnly: Bool = false, standalone: Bool = false) throws {
        try self.init(path: path, readOnly: readOnly, standalone: standalone, retired: false)
    }

    // On macOS an O_RDONLY descriptor held across the next writer’s WAL
    // transition can produce SQLITE_IOERR_LOCK (EBADF). Allow compatible
    // file locking without granting any SQL write or file creation authority.
    static func retiredReader(path: String) throws -> SQLiteConnection {
        try SQLiteConnection(path: path, readOnly: false, standalone: false, retired: true)
    }

    private init(path: String, readOnly: Bool, standalone: Bool, retired: Bool) throws {
        let access = readOnly ? SQLITE_OPEN_READONLY : SQLITE_OPEN_READWRITE | (retired ? 0 : SQLITE_OPEN_CREATE)
        // Only a closed, private, verified-standalone copy can ignore WAL
        // discovery. A read-only WAL-header open otherwise needs side files.
        let immutable = readOnly && standalone
        let name = immutable ? URL(fileURLWithPath: path).absoluteString + "?immutable=1" : path
        let flags = access | SQLITE_OPEN_NOMUTEX | (immutable ? SQLITE_OPEN_URI : 0)
        let opened = sqlite3_open_v2(name, &handle, flags, nil)
        guard opened == SQLITE_OK else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
            sqlite3_close(handle)
            handle = nil
            throw Self.failure(opened, "Could not open the ShadowCode database: \(message)")
        }
        sqlite3_busy_timeout(handle, 5_000)
        // contains_text(text, part) ignores case in every alphabet and treats both forms of an accent as one.
        sqlite3_create_function_v2(handle, "contains_text", 2, SQLITE_UTF8 | SQLITE_DETERMINISTIC | SQLITE_DIRECTONLY, nil, { context, _, values in
            func text(_ index: Int) -> String? {
                guard let value = values?[index], let bytes = sqlite3_value_text(value) else { return nil }
                return String(decoding: UnsafeBufferPointer(start: bytes, count: Int(sqlite3_value_bytes(value))), as: UTF8.self)
            }
            // This runs once for every message, so what one comparison leaves behind is released at once.
            let found = autoreleasepool {
                guard let body = text(0), let part = text(1) else { return false }
                // NSString compares many times faster than String, but does not know the capital
                // letters of alphabets beyond U+FFFF, such as Adlam.
                if part.unicodeScalars.contains(where: { $0.value > 0xFFFF && $0.properties.isAlphabetic }) {
                    return body.range(of: part, options: .caseInsensitive) != nil
                }
                // Some split Indic vowel signs compare differently in NSString.
                // Keep the fast path for scripts unaffected by these combinations.
                if part.unicodeScalars.contains(where: { (0x0C80...0x0CFF).contains($0.value) || (0x0D80...0x0DFF).contains($0.value) }) {
                    let normalized = body.precomposedStringWithCanonicalMapping as NSString
                    let needle = part.precomposedStringWithCanonicalMapping
                    if normalized.range(of: needle, options: [.caseInsensitive, .literal]).location != NSNotFound { return true }
                }
                let whole = body as NSString
                if whole.range(of: part, options: .caseInsensitive).location != NSNotFound { return true }
                // The first comparison refuses a match that ends inside a joined sign, as words in Burmese do.
                return whole.range(of: part, options: [.caseInsensitive, .literal]).location != NSNotFound
            }
            sqlite3_result_int(context, found ? 1 : 0)
        }, nil, nil, nil)
        // The writer has already configured and checked the database. A display
        // reader never migrates, creates or takes ownership of WAL maintenance.
        if readOnly { return }
        if retired {
            try execute("PRAGMA query_only = ON")
            // Do not allow callers to switch query_only off, attach databases
            // or request journal maintenance through this handle.
            guard sqlite3_set_authorizer(handle, { _, action, name, argument, _, _ in
                switch action {
                case SQLITE_PRAGMA:
                    guard argument == nil, let name else { return SQLITE_DENY }
                    switch String(cString: name) {
                    case "data_version", "user_version", "page_count", "page_size": return SQLITE_OK
                    default: return SQLITE_DENY
                    }
                case SQLITE_SELECT, SQLITE_READ, SQLITE_FUNCTION, SQLITE_TRANSACTION, SQLITE_RECURSIVE:
                    return SQLITE_OK
                default:
                    return SQLITE_DENY
                }
            }, nil) == SQLITE_OK else { throw ShadowError.storage("Cannot retire the library safely.") }
            return
        }
        try execute("PRAGMA journal_mode = WAL")
        try execute("PRAGMA synchronous = NORMAL")
        try execute("PRAGMA foreign_keys = ON")
        try execute("PRAGMA secure_delete = ON")
        // After a checkpoint, the next writer truncates a log grown by a burst back to 4 MiB.
        try execute("PRAGMA journal_size_limit = 4194304")
        // Only mutations of task rows invalidate the paused queue. In
        // particular an autosave of the composer's draft is independent.
        // SQLite also calls this for triggers and before rollback. A later
        // rollback only discards the optimization. Never query in the hook.
        sqlite3_update_hook(handle, { context, _, _, table, _ in
            guard let context, let table, strcmp(table, "tasks") == 0 else { return }
            Unmanaged<SQLiteConnection>.fromOpaque(context).takeUnretainedValue().taskChanges &+= 1
        }, Unmanaged.passUnretained(self).toOpaque())
        // Replaces the automatic checkpoint (sqlite3_wal_autocheckpoint uses the same hook).
        sqlite3_wal_hook(handle, { context, _, _, pages in
            guard let context else { return SQLITE_OK }
            Unmanaged<SQLiteConnection>.fromOpaque(context).takeUnretainedValue().committed(walPages: pages)
            return SQLITE_OK
        }, Unmanaged.passUnretained(self).toOpaque())
        let check = try query("PRAGMA quick_check(1)").first?.string("quick_check") ?? "unknown"
        guard check == "ok" else {
            throw ShadowError.databaseDamaged("The ShadowCode database is damaged (\(check)).")
        }
    }

    /// macOS can retain a shared-memory index and an empty WAL even on
    /// a clean close. A WAL-format main file alone cannot be opened by a
    /// read-only client. Let SQLite make it standalone before relinquishing
    /// the lock. A pinned reader must keep its snapshot and the entire WAL.
    func finishLogOnClose() {
        var persist: Int32 = 0
        guard sqlite3_file_control(handle, "main", SQLITE_FCNTL_PERSIST_WAL, &persist) == SQLITE_OK else { return }
        sqlite3_busy_timeout(handle, 0)
        if sqlite3_exec(handle, "PRAGMA journal_mode = DELETE", nil, nil, nil) != SQLITE_OK {
            persist = 1
            sqlite3_file_control(handle, "main", SQLITE_FCNTL_PERSIST_WAL, &persist)
        }
    }

    deinit {
        for statement in cache.values { sqlite3_finalize(statement) }
        sqlite3_close_v2(handle)
    }

    private var lastError: String { handle.map { String(cString: sqlite3_errmsg($0)) } ?? "closed" }

    private static func failure(_ code: Int32, _ detail: String) -> ShadowError {
        // Extended SQLite codes retain the primary result in their low byte.
        switch code & 0xff {
        case SQLITE_FULL:
            return .unavailable(reason: "The ShadowCode library or its disk is full.",
                                nextStep: "Free space on the disk that holds your ShadowCode library, then try again.")
        case SQLITE_CORRUPT, SQLITE_NOTADB:
            return .databaseDamaged(detail)
        default:
            return .storage(detail)
        }
    }

    func execute(_ sql: String, validatingCopy: Bool = false) throws {
        var error: UnsafeMutablePointer<CChar>?
        let result = sqlite3_exec(handle, sql, nil, nil, &error)
        guard result == SQLITE_OK else {
            let message = error.map { String(cString: $0) } ?? lastError
            sqlite3_free(error)
            // Only classify deterministic schema failures from the migration
            // statements on the disposable copy. Space, access and lock errors
            // still allow the same selection to be retried.
            if validatingCopy, [SQLITE_ERROR, SQLITE_CONSTRAINT, SQLITE_MISMATCH].contains(result & 0xff) {
                throw ShadowError.rejectedBackup("The copy could not be upgraded. Choose another copy.")
            }
            throw Self.failure(result, "Database error: \(message)")
        }
    }

    private func statement(_ sql: String) throws -> OpaquePointer {
        if let cached = cache[sql] { return cached }
        var statement: OpaquePointer?
        let result = sqlite3_prepare_v3(handle, sql, -1, UInt32(SQLITE_PREPARE_PERSISTENT), &statement, nil)
        guard result == SQLITE_OK, let statement else {
            throw Self.failure(result, "Database error: \(lastError)")
        }
        cache[sql] = statement
        return statement
    }

    /// Cached statements keep bound values across reset. Release potentially
    /// large or sensitive parameters on every exit, including a partial bind.
    private func finish(_ statement: OpaquePointer) {
        sqlite3_reset(statement)
        sqlite3_clear_bindings(statement)
    }

    private func bind(_ statement: OpaquePointer, _ values: [SQLBindable]) throws {
        guard sqlite3_bind_parameter_count(statement) == values.count else {
            throw ShadowError.storage("Database statement and values do not match.")
        }
        for (offset, value) in values.enumerated() {
            let index = Int32(offset + 1)
            let result: Int32
            switch value.sqlValue {
            case .null: result = sqlite3_bind_null(statement, index)
            case .int(let v): result = sqlite3_bind_int64(statement, index, v)
            case .double(let v): result = sqlite3_bind_double(statement, index, v)
            case .text(let v):
                // An embedded zero is part of the value. A C-string length would
                // silently discard the remaining bytes of a paste.
                result = sqlite3_bind_text64(statement, index, v, UInt64(v.utf8.count), SQLITE_TRANSIENT, UInt8(SQLITE_UTF8))
            case .blob(let v):
                result = v.isEmpty ? sqlite3_bind_zeroblob(statement, index, 0) : v.withUnsafeBytes {
                    sqlite3_bind_blob64(statement, index, $0.baseAddress, UInt64(v.count), SQLITE_TRANSIENT)
                }
            }
            guard result == SQLITE_OK else { throw Self.failure(result, "Database error: \(lastError)") }
        }
    }

    @discardableResult
    func run(_ sql: String, _ values: [SQLBindable] = []) throws -> Int {
        let statement = try statement(sql)
        defer { finish(statement) }
        try bind(statement, values)
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("bindings.ready")
        #endif
        let result = sqlite3_step(statement)
        guard result == SQLITE_DONE || result == SQLITE_ROW else { throw Self.failure(result, "Database error: \(lastError)") }
        return Int(sqlite3_changes(handle))
    }

    func query(_ sql: String, _ values: [SQLBindable] = [], strictText: Bool = false) throws -> [SQLRow] {
        var rows: [SQLRow] = []
        try forEachRow(sql, values, strictText: strictText) { rows.append($0) }
        return rows
    }

    /// Project one row at a time without retaining an entire second result set.
    /// The cursor belongs to this call and is reset even if the consumer throws.
    func forEachRow(_ sql: String, _ values: [SQLBindable] = [], strictText: Bool = false,
                    _ consume: (SQLRow) throws -> Void) throws {
        let statement = try statement(sql)
        defer { finish(statement) }
        try bind(statement, values)
        var columns = Columns()
        while true {
            let result = sqlite3_step(statement)
            if result == SQLITE_DONE { break }
            guard result == SQLITE_ROW else { throw Self.failure(result, "Database error: \(lastError)") }
            if columns.count == 0 {
                // SQLite can recompile SELECT * during the first step after a
                // schema change. Only reuse metadata for the same compiled query.
                if sqlite3_stmt_status(statement, SQLITE_STMTSTATUS_REPREPARE, 1) == 0,
                   let saved = layouts[statement] {
                    columns = saved
                } else {
                    columns.count = sqlite3_column_count(statement)
                    for index in 0..<columns.count {
                        // Queries with duplicate aliases use the last value.
                        let name = String(cString: sqlite3_column_name(statement, index))
                        columns.offsets[name] = Int(index)
                    }
                    layouts[statement] = columns
                }
            }
            var fields: [SQLValue] = []
            fields.reserveCapacity(Int(columns.count))
            for column in 0..<columns.count {
                switch sqlite3_column_type(statement, column) {
                case SQLITE_INTEGER: fields.append(.int(sqlite3_column_int64(statement, column)))
                case SQLITE_FLOAT: fields.append(.double(sqlite3_column_double(statement, column)))
                case SQLITE_TEXT:
                    guard let bytes = sqlite3_column_text(statement, column) else {
                        throw ShadowError.storage("Could not read text from the database.")
                    }
                    let count = Int(sqlite3_column_bytes(statement, column))
                    let buffer = UnsafeBufferPointer(start: bytes, count: count)
                    if strictText {
                        guard let value = String(validating: buffer, as: UTF8.self) else {
                            throw ShadowError.databaseDamaged("The saved text contains invalid characters.")
                        }
                        fields.append(.text(value))
                    } else {
                        fields.append(.text(String(decoding: buffer, as: UTF8.self)))
                    }
                case SQLITE_BLOB:
                    let count = Int(sqlite3_column_bytes(statement, column))
                    fields.append(.blob(count > 0 ? Data(bytes: sqlite3_column_blob(statement, column), count: count) : Data()))
                default: fields.append(.null)
                }
            }
            try consume(SQLRow(offsets: columns.offsets, fields: fields))
        }
    }

    /// Includes storage SQLite retains for compiled statements and their bindings.
    var statementBytes: Int? {
        var current: Int32 = 0, peak: Int32 = 0
        guard sqlite3_db_status(handle, SQLITE_DBSTATUS_STMT_USED, &current, &peak, 0) == SQLITE_OK else { return nil }
        return Int(current)
    }

    var hasOpenTransaction: Bool { sqlite3_get_autocommit(handle) == 0 }
    private(set) var taskChanges: Int64 = 0
    var lastInsertRowID: Int64 { sqlite3_last_insert_rowid(handle) }

    /// Writers reserve the write lock up front. A read snapshot must not
    /// reserve it, even if the view needs several queries for one refresh.
    func transaction<T>(readOnly: Bool = false, _ body: () throws -> T) throws -> T {
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("transaction.begin")
        #endif
        try execute(readOnly ? "BEGIN" : "BEGIN IMMEDIATE")
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("transaction.locked")
        #endif
        do {
            let value = try body()
            #if SHADOWCODE_ROOM_PROBE
            RoomTrace.mark("commit.begin")
            #endif
            try execute("COMMIT")
            #if SHADOWCODE_ROOM_PROBE
            RoomTrace.mark("commit.end")
            #endif
            return value
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    private func committed(walPages pages: Int32) {
        idleCheckpoint?.cancel()
        walPages = pages
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("wal.pages", count: Int(pages))
        #endif
        lastCommit = .now
        if let blockedAt, pages < blockedAt { self.blockedAt = nil }  // Log restarted.
        if pages >= Self.walHardLimit {
            if let blockedAt, pages - blockedAt < Self.blockedRetryPages { return }
            blockedAt = pages
            #if SHADOWCODE_ROOM_PROBE
            RoomTrace.mark("checkpoint.begin", count: Int(pages))
            defer { RoomTrace.mark("checkpoint.end") }
            #endif
            if !checkpoint() && !growthReported {
                growthReported = true
                onWalGrowth?()
            }
        } else if pages >= Self.walSoftLimit && !growthReported {
            growthReported = true
            onWalGrowth?()
        }
    }

    /// If the utility queue is busy, the original idle gap can end before the
    /// worker runs. A commit can withdraw that request without waiting for I/O.
    final class IdleCheckpoint: Sendable {
        private let cancelled = Mutex(false)
        func cancel() { cancelled.withLock { $0 = true } }
        var isCancelled: Bool { cancelled.withLock { $0 } }
    }

    struct Checkpoint: Sendable {
        let pages: Int32
        let copied: Int32
    }

    /// Record a result only for the generation that was checkpointed.
    func recordCheckpoint(_ result: Checkpoint) -> Bool {
        checkpoints += 1
        if result.copied >= result.pages {
            walPages = 0
            blockedAt = nil
            growthReported = false
            return true
        }
        walPages = result.pages
        return false
    }

    /// A passive checkpoint never waits for a reader to give up its snapshot.
    /// It can still spend considerable time copying and syncing pages.
    private static func copyLog(_ handle: OpaquePointer?) -> Checkpoint? {
        var log: Int32 = 0, copied: Int32 = 0
        // SQLite defines the frame counts only for a named database.
        guard sqlite3_wal_checkpoint_v2(handle, "main", SQLITE_CHECKPOINT_PASSIVE, &log, &copied) == SQLITE_OK,
              log >= 0, copied >= 0 else { return nil }
        return Checkpoint(pages: log, copied: copied)
    }

    @discardableResult
    func checkpoint() -> Bool {
        guard let result = checkpointLock.withLock({ Self.copyLog(handle) }) else { return false }
        return recordCheckpoint(result)
    }

    /// Leave the writer available if a message arrives just as the idle timer fires.
    /// Pass only the path and the gate to the worker, never the writer's handle.
    static func checkpointIdleLog(path: String, gate: NSLock, request: IdleCheckpoint) async -> Checkpoint? {
        await withCheckedContinuation { finished in
            DispatchQueue.global(qos: .utility).async {
                #if SHADOWCODE_ROOM_PROBE
                RoomTrace.idleCheckpoint(began: true)
                #endif
                let result = gate.withLock { copyExistingLog(path: path, request: request) }
                #if SHADOWCODE_ROOM_PROBE
                RoomTrace.idleCheckpoint(began: false, copied: Int(result?.copied ?? -1))
                #endif
                finished.resume(returning: result)
            }
        }
    }

    private static func copyExistingLog(path: String, request: IdleCheckpoint) -> Checkpoint? {
        guard !request.isCancelled else { return nil }
        var file: OpaquePointer?
        defer { if let file { sqlite3_close(file) } }
        // Never create or migrate a library. Load the existing schema so the
        // connection knows that this database uses a write-ahead log.
        guard sqlite3_open_v2(path, &file, SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOMUTEX, nil) == SQLITE_OK,
              sqlite3_db_readonly(file, "main") == 0,
              sqlite3_exec(file, "PRAGMA synchronous = NORMAL; PRAGMA schema_version", nil, nil, nil) == SQLITE_OK else {
            return nil
        }
        guard !request.isCancelled else { return nil }
        return copyLog(file)
    }

    func clearGrowthReported() {
        growthReported = false
    }

    func byteCount() throws -> Int64 {
        Int64(try query("PRAGMA page_count").first?.int("page_count") ?? 0) * Int64(try query("PRAGMA page_size").first?.int("page_size") ?? 0)
    }

    /// Copies the whole library, including changes still in the write-ahead log, to a new private file.
    func copy(to path: String, onCreate: (Int32) -> Void = { _ in }) throws {
        let file = open(path, O_CREAT | O_EXCL | O_RDWR | O_CLOEXEC, 0o600)
        guard file >= 0 else { throw ShadowError.storage("Could not create a copy of the library.") }
        defer { close(file) }
        var completed = false
        defer {
            if !completed, let owned = try? LibraryFile.opened(file),
               (try? LibraryFile.at(URL(fileURLWithPath: path))) == owned { unlink(path) }
        }
        let url = URL(fileURLWithPath: path)
        guard try LibraryRepair.files(url) == ["": LibraryFile.opened(file)] else { throw LibraryRepair.changed }
        var target: OpaquePointer?
        defer { sqlite3_close(target) }
        var result = sqlite3_open_v2(path, &target, SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOMUTEX, nil)
        if result == SQLITE_OK {
            guard let backup = sqlite3_backup_init(target, "main", handle, "main") else {
                throw Self.failure(sqlite3_errcode(target), "Could not copy the library.")
            }
            let copied = sqlite3_backup_step(backup, -1)
            result = sqlite3_backup_finish(backup)
            if result == SQLITE_OK, copied != SQLITE_DONE { result = copied }
        }
        // One file, without a write-ahead log beside it. The connection that wrote
        // the copy doesn't know yet that the copied pages ask for one.
        sqlite3_close(target)
        target = nil
        if result == SQLITE_OK { result = sqlite3_open_v2(path, &target, SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOMUTEX, nil) }
        // Enter exclusive mode before opening the WAL. This private copy needs
        // no shared-memory file. Never unlink a side file by name after closing.
        if result == SQLITE_OK {
            result = sqlite3_exec(target, "PRAGMA locking_mode = EXCLUSIVE; PRAGMA journal_mode = DELETE", nil, nil, nil)
        }
        guard result == SQLITE_OK else { throw Self.failure(result, "Could not copy the library.") }
        sqlite3_close(target)
        target = nil
        // An interrupted, still-changing file must never receive a seal.
        guard try LibraryRepair.files(url) == ["": LibraryFile.opened(file)] else { throw LibraryRepair.changed }
        onCreate(file)
        completed = true
    }

    func userVersion() throws -> Int { try query("PRAGMA user_version").first?.int("user_version") ?? 0 }
}
