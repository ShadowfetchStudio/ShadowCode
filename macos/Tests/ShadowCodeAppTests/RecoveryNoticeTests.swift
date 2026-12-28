import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite struct RecoveryNoticeTests {
    /// Publication runs out of space and the selected file becomes inaccessible.
    /// A second read must never turn failed rollback into "nothing changed".
    @Test(arguments: [false, true])
    func aLostBackupDoesNotHideWhatHappenedDuringRollback(_ loseWAL: Bool) throws {
        let paths = AppPaths(root: try appTestScratch.get().appending(path: "notice-\(UUID())"))
        try paths.prepare()
        let copy = URL(fileURLWithPath: paths.database.path + ".backup-v8-20261210-100000-000")
        do {
            let db = try SQLiteConnection(path: ":memory:")
            try Store.migrate(db)
            try db.copy(to: copy.path)
        }
        let copyHash = try FileHash.sha256(copy)
        let damaged = Data(repeating: 0x41, count: 8192)
        try damaged.write(to: paths.database)
        let wal = URL(fileURLWithPath: paths.database.path + "-wal")
        let walBytes = Data("original WAL".utf8)
        try walBytes.write(to: wal)
        let failure = StartupFailure(ShadowError.databaseDamaged("fixture"), paths: paths, libraryClosed: true)
        let recovery = LibraryRecovery(failure)
        let selected = try #require(recovery.backup)
        try #require(Store.isUsable(selected))
        let manager = FileManager.default
        let displaced = paths.root.appendingPathComponent("kept")
        var blocked: URL?
        recovery.restore(selected) { backup, url in
            try Store.restoreBackup(backup, to: url) { source, destination in
                if source.lastPathComponent.contains(".partial-") {
                    try manager.moveItem(at: backup.url, to: displaced)
                    throw CocoaError(.fileWriteOutOfSpace)
                }
                if loseWAL && destination == wal {
                    blocked = source
                    throw CocoaError(.fileWriteNoPermission)
                }
                try manager.moveItem(at: source, to: destination)
            }
        }
        try #require(try FileHash.sha256(displaced) == copyHash)
        #expect(try Data(contentsOf: paths.database) == damaged)
        let marker = paths.database.path + ".repair-pending"
        #expect(manager.fileExists(atPath: marker) == loseWAL)
        #expect(recovery.note?.contains("not changed") != true)
        if loseWAL {
            let saved = try #require(blocked)
            #expect(try Data(contentsOf: saved) == walBytes)
            #expect(!recovery.canMoveAside && recovery.backup == nil)
            guard case .failed(let warning) = recovery.result else {
                Issue.record("An incomplete rollback must stop further repair attempts.")
                return
            }
            #expect(warning.contains(String(saved.lastPathComponent.dropLast(4))))
            #expect(!warning.contains("not changed"))
            #expect { _ = try Store(url: paths.database) } throws: { $0.localizedDescription.contains("repair") }
        } else {
            #expect(try Data(contentsOf: wal) == walBytes)
            #expect(recovery.result == nil && recovery.note != nil)
        }
    }
}
