import Foundation

/// Compare commit boundaries with SQLite's own validated recovery on a private copy.
/// See https://www.sqlite.org/fileformat2.html#walformat and the wal_checkpoint pragma.
struct RecoveryLog {
    let lastCommit: Int
    let uncertainTail: Bool
    let suspectHeader: Bool

    private static let unreadable = ShadowError.databaseDamaged(
        "ShadowCode couldn’t verify the latest library changes. Keep the entire data folder, including the database logs, before restoring a backup.")

    static func inspect(_ url: URL, files: [String: LibraryFile]) throws -> Self? {
        guard files["-wal"]?.empty == false else { return nil }
        if files["-journal"]?.empty == false {
            let journal = try FileHandle(forReadingFrom: URL(fileURLWithPath: url.path + "-journal"))
            defer { try? journal.close() }
            if try journal.seekToEnd() > 512 {
                try journal.seek(toOffset: 0)
                let header = try journal.read(upToCount: 8)
                if header == Data([0xd9, 0xd5, 0x05, 0xf9, 0x20, 0xa1, 0x63, 0xd7]) {
                    throw ShadowError.databaseDamaged("The library has two conflicting recovery logs. Keep the entire data folder before restoring a backup.")
                }
            }
        }
        // This file is a private, stable snapshot, never an active writer's mapping.
        let log = try Data(contentsOf: URL(fileURLWithPath: url.path + "-wal"), options: .mappedIfSafe)
        func field(_ offset: Int) -> Int {
            log[offset..<(offset + 4)].reduce(0) { ($0 << 8) | Int($1) }
        }
        guard log.count >= 32, [0x377f0682, 0x377f0683].contains(field(0)), field(4) == 3_007_000 else { throw unreadable }
        let page = field(8)
        guard (512...65_536).contains(page), page.nonzeroBitCount == 1 else { throw unreadable }
        let salt = log[16..<24]
        var last = 0, current = 0, offset = 32
        var uncertain = false, stale = false, suspect = false
        while offset < log.count {
            let available = log.count - offset
            guard available >= 16 else {
                if available >= 8, field(offset + 4) != 0 { throw unreadable }
                uncertain = true
                break
            }
            if log[(offset + 8)..<(offset + 16)] != salt {
                // A shorter generation can leave old frames behind. A torn
                // header can also erase both the salt and the commit marker.
                // Preserve the original set in either case.
                // A normal restart increments the first salt and randomizes
                // the second. One unchanged word can indicate a torn commit.
                let frameSalt = log[(offset + 8)..<(offset + 16)]
                if field(offset) == 0 || field(offset + 8) == field(16) || field(offset + 12) == field(20)
                    || frameSalt.allSatisfy({ $0 == 0 }) {
                    suspect = true
                }
                uncertain = true
                stale = true
            } else {
                guard !stale, field(offset) != 0 else { throw unreadable }
                current += 1
                if field(offset + 4) != 0 {
                    guard available >= 24 + page else { throw unreadable }
                    last = current
                }
            }
            offset += 24 + page
        }
        return Self(lastCommit: last, uncertainTail: uncertain || current > last, suspectHeader: suspect)
    }

    func verify(_ database: SQLiteConnection) throws {
        // SQLite verifies salts and cumulative checksums. A quick_check alone
        // can succeed on an older image when a damaged commit was discarded.
        let row = try database.query("PRAGMA main.wal_checkpoint(PASSIVE)").first
        guard row?.int("busy") == 0, row?.int("log") == lastCommit,
              row?.int("checkpointed") == lastCommit else { throw Self.unreadable }
    }
}
