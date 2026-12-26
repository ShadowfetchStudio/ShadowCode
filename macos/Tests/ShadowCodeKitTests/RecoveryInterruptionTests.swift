import Darwin
import Foundation
import Testing
@testable import ShadowCodeKit

/// Swift Testing owns the subprocess. _exit only runs inside the isolated
/// exit-test closure. Its synthetic fixture lives under the test scratch root.
@Suite struct RecoveryInterruptionTests {
    private static func prepareChild() throws -> URL {
        let root = temporaryDirectory("repairExit")
        let output = "REPAIR-CHILD " + root.lastPathComponent + "\n"
        try FileHandle.standardOutput.write(contentsOf: Data(output.utf8))
        return root.appendingPathComponent("test.sqlite")
    }

    // An unexpected setup error must fail the exit assertion without a runtime trap.
    private static func inChild(_ body: () throws -> Void) {
        do {
            try body()
        } catch {
            try? FileHandle.standardError.write(contentsOf: Data(("Recovery child failed. " + error.localizedDescription + "\n").utf8))
            Darwin._exit(75)
        }
    }

    private func childFolder(_ output: [UInt8]) throws -> URL {
        let text = String(decoding: output, as: UTF8.self)
        let lines = text.split(separator: "\n").filter { $0.hasPrefix("REPAIR-CHILD ") }
        try #require(lines.count == 1)
        let line = try #require(lines.first)
        let name = String(line.dropFirst("REPAIR-CHILD ".count))
        try #require(name.range(of: #"^sc-tests-repairExit-[A-F0-9]{8}$"#, options: .regularExpression) != nil)
        let root = kitTestScratch.resolvingSymlinksInPath()
        let child = root.appendingPathComponent(name, isDirectory: true)
        try #require(child.resolvingSymlinksInPath().path == child.path)
        return child
    }

    @Test func abruptExitAfterMovingTheMainFileDoesNotCreateAnEmptyLibrary() async throws {
        let result = try await #require(processExitsWith: .exitCode(73), observing: [\.standardOutputContent]) {
            Self.inChild {
                let db = try Self.prepareChild()
                let copy = URL(fileURLWithPath: db.path + ".backup-v8-20261210-100000-000")
                do {
                    let content = try SQLiteConnection(path: ":memory:")
                    try Store.migrate(content)
                    try content.copy(to: copy.path)
                }
                guard let backup = Store.backups(of: db).first else { throw ShadowError.notFound("Missing synthetic library.") }
                for suffix in ["", "-wal", "-shm"] {
                    let original = suffix.isEmpty ? Data(repeating: 0x41, count: 8192) : Data(("original" + suffix).utf8)
                    try original.write(to: URL(fileURLWithPath: db.path + suffix), options: .withoutOverwriting)
                }
                _ = try Store.restoreBackup(backup, to: db) { source, destination in
                    try FileManager.default.moveItem(at: source, to: destination)
                    if source == db { Darwin._exit(73) }
                }
            }
        }
        let folder = try childFolder(result.standardOutputContent)
        let db = folder.appendingPathComponent("test.sqlite")
        let manager = FileManager.default
        let names = try manager.contentsOfDirectory(atPath: folder.path)
        let stem = try #require(names.first { $0.contains(".damaged-") && !$0.hasSuffix("-wal") && !$0.hasSuffix("-shm") })
        let backup = try #require(Store.backups(of: db).first)
        let staged = try #require(names.first { $0.contains(".partial-") })
        let expected = try FileHash.sha256(backup.url)
        try #require(!manager.fileExists(atPath: db.path))
        for _ in 0..<2 {
            try #require { _ = try Store(url: db) } throws: { $0.localizedDescription.contains("repair") }
            try #require(!manager.fileExists(atPath: db.path))
            try #require(try FileHash.sha256(backup.url) == expected)
            try #require(try FileHash.sha256(folder.appendingPathComponent(staged)) == expected)
            for suffix in ["", "-wal", "-shm"] {
                let restored = folder.appendingPathComponent(stem + suffix)
                let original = suffix.isEmpty ? Data(repeating: 0x41, count: 8192) : Data(("original" + suffix).utf8)
                try #require(try Data(contentsOf: restored) == original)
            }
        }
        print("RECOVERY-INTERRUPT repair exit=73 restart_refusals=2 originals=3")
        try manager.removeItem(at: folder)
    }

    @Test func abruptExitInsideMigrationRollsBackAndAllowsARealRetry() async throws {
        let result = try await #require(processExitsWith: .exitCode(74), observing: [\.standardOutputContent]) {
            Self.inChild {
                let file = try Self.prepareChild()
                let db = try SQLiteConnection(path: file.path)
                for step in Store.migrations.prefix(7) { try db.execute(step) }
                try db.execute("PRAGMA user_version = 7")
                try db.run("INSERT INTO settings(key, value) VALUES('proof','durable')")
                let backup = try Store.backUp(db, at: file)
                let hash = try FileHash.sha256(backup)
                try Data(hash.utf8).write(to: file.appendingPathExtension("digest"), options: .withoutOverwriting)
                try db.execute("PRAGMA cache_size = 4; BEGIN IMMEDIATE")
                try db.execute(Store.migrations[7])
                try db.execute("PRAGMA user_version = 8")
                try db.run("UPDATE settings SET value = zeroblob(262144) WHERE key = 'proof'")
                Darwin._exit(74)
            }
        }
        let folder = try childFolder(result.standardOutputContent)
        let file = folder.appendingPathComponent("test.sqlite")
        let backup = try #require(Store.backups(of: file).first)
        let expected = try String(contentsOf: file.appendingPathExtension("digest"), encoding: .utf8)
        try #require(try FileHash.sha256(backup.url) == expected)
        do {
            let db = try SQLiteConnection(path: file.path)
            try #require(try db.userVersion() == 7)
            try #require(try db.query("SELECT name FROM sqlite_master WHERE name = 'conflict_resolutions'").isEmpty)
            try #require(try db.query("SELECT value FROM settings WHERE key = 'proof'").first?.string("value") == "durable")
        }
        do {
            let reopened = try Store(url: file)
            try #require(try await reopened.schemaVersion() == 8)
            try #require(try await reopened.setting("proof") == "durable")
        }
        try #require(try FileHash.sha256(backup.url) == expected)
        print("RECOVERY-INTERRUPT migration exit=74 from=7 to=8 backup_sha256=\(expected)")
        try FileManager.default.removeItem(at: folder)
    }
}
