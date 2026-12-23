import Darwin
import Foundation

/// A verified copy of the library, made before a new version of ShadowCode changed its format.
public struct LibraryBackup: Sendable, Equatable {
    public let url: URL
    public let madeAt: Date
    /// The library format the copy holds.
    let schema: Int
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
            guard parts.count == 2, let schema = Int(parts[0]), let date = formatter.date(from: String(parts[1])) else { return nil }
            return LibraryBackup(url: url.deletingLastPathComponent().appendingPathComponent(name), madeAt: date, schema: schema)
        }.sorted { $0.madeAt > $1.madeAt }
    }

    /// Copies the open library beside itself. An older copy is only removed once the new one reads back whole.
    static func backUp(_ db: SQLiteConnection, at url: URL, freeSpace: (URL) -> Int64 = freeSpace) throws -> URL {
        let folder = url.deletingLastPathComponent(), manager = FileManager.default
        for name in try manager.contentsOfDirectory(atPath: folder.path) where name.hasPrefix(url.lastPathComponent + ".partial-") {
            try? manager.removeItem(at: folder.appendingPathComponent(name)) // Left by a launch that was stopped.
        }
        // The format change that follows needs room too.
        guard freeSpace(folder) / 2 > (try db.byteCount()) else {
            throw ShadowError.unavailable(reason: "There isn't enough free space for a copy of the library.", nextStep: "Free space on this disk.")
        }
        let schema = try db.userVersion()
        let partial = folder.appendingPathComponent("\(url.lastPathComponent).partial-\(UUID().uuidString.prefix(8))")
        defer { try? manager.removeItem(at: partial) }
        try db.copy(to: partial.path)
        try verify(partial, schema: schema)
        let copy = folder.appendingPathComponent("\(url.lastPathComponent).backup-v\(schema)-\(stamp.string(from: .now))")
        // moveItem never replaces a file.
        try manager.moveItem(at: partial, to: copy)
        for old in backups(of: url).dropFirst(backupsKept) where old.url != copy { try? manager.removeItem(at: old.url) }
        return copy
    }

    /// Whether a copy reads back whole.
    public static func isUsable(_ backup: LibraryBackup) -> Bool { (try? verify(backup.url, schema: backup.schema)) != nil }

    /// Throws unless the closed library at `url` is still damaged. The damage screen may have been
    /// open for days, and another copy of ShadowCode may have repaired the library meanwhile.
    /// `open` is what a start does: only damage that it meets too is worth a repair.
    static func checkStillDamaged(_ url: URL, open: (URL) throws -> Void = { _ = try Store(url: $0) }) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            // Without writing first, so that a damaged library is kept as it is.
            let db = try SQLiteConnection(path: url.path, readOnly: true)
            guard try db.query("PRAGMA quick_check(1)").first?.string("quick_check") == "ok" else { return }
        } catch ShadowError.databaseDamaged {
            return
        }
        do { try open(url) } catch ShadowError.databaseDamaged { return }
        throw ShadowError.conflict("This library opens again. Quit and reopen ShadowCode.")
    }

    /// Puts a copy in place of a library that can't be read. Call only when the person asks, with
    /// the library closed. The unreadable files are kept, and so is the copy. Returns where they
    /// went. Refuses a library that another copy has open or that can be read again.
    public static func restoreBackup(_ backup: LibraryBackup, to url: URL) throws -> URL {
        let manager = FileManager.default
        // Another copy may have repaired and opened the library since this one failed to.
        let lock = try LibraryLock.take(url.deletingLastPathComponent())
        defer { withExtendedLifetime(lock) {} }
        try verify(backup.url, schema: backup.schema)
        try checkStillDamaged(url)
        let partial = url.deletingLastPathComponent().appendingPathComponent("\(url.lastPathComponent).partial-\(UUID().uuidString.prefix(8))")
        defer { try? manager.removeItem(at: partial) }
        try manager.copyItem(at: backup.url, to: partial)
        try verify(partial, schema: backup.schema)
        let damaged = try quarantineDatabase(at: url, move: manager.moveItem(at:to:))
        do {
            try manager.moveItem(at: partial, to: url)
        } catch {
            for suffix in ["-shm", "-wal", ""] {
                try? manager.moveItem(atPath: damaged.path + suffix, toPath: url.path + suffix)
            }
            throw error
        }
        return damaged
    }

    private static func verify(_ copy: URL, schema: Int) throws {
        let db = try SQLiteConnection(path: copy.path, readOnly: true)
        let check = try db.query("PRAGMA integrity_check(1)").first?.string("integrity_check") ?? "unknown"
        guard check == "ok", try db.userVersion() == schema else {
            throw ShadowError.storage("The copy of the library can't be used (\(check)).")
        }
    }

    static func freeSpace(_ folder: URL) -> Int64 {
        Int64((try? folder.resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity) ?? 0)
    }
}
