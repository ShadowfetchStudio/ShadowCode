import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite struct RecoveryChoiceTests {
    private func fixture() throws -> (AppPaths, LibraryRecovery) {
        let paths = AppPaths(root: try appTestScratch.get().appending(path: "choice-\(UUID())"))
        try paths.prepare()
        let db = try SQLiteConnection(path: ":memory:")
        try Store.migrate(db)
        try db.run("INSERT INTO settings(key,value) VALUES('proof','older')")
        try db.copy(to: paths.database.path + ".backup-v8-20261210-100000-000")
        let incomplete = try SQLiteConnection(path: ":memory:")
        for step in Store.migrations.prefix(7) { try incomplete.execute(step) }
        try incomplete.execute("CREATE TABLE conflict_resolutions(x); PRAGMA user_version=7")
        try incomplete.copy(to: paths.database.path + ".backup-v7-20261211-100000-000")
        try Data(repeating: 0x41, count: 8192).write(to: paths.database)
        let failure = StartupFailure(ShadowError.databaseDamaged("fixture"), paths: paths, libraryClosed: true)
        return (paths, LibraryRecovery(failure))
    }

    @Test func aMigrationConflictOffersTheOlderWorkingCopy() async throws {
        let (paths, recovery) = try fixture()
        let broken = try #require(recovery.backup)
        let hash = try FileHash.sha256(broken.url)
        recovery.restore(broken)
        #expect(recovery.note?.contains("not changed") == true)
        let older = try #require(recovery.backup)
        try #require(older.url != broken.url)
        recovery.restore(older)
        guard case .restored = recovery.result else { Issue.record("The older copy was not restored."); return }
        #expect(try FileHash.sha256(broken.url) == hash)
        let reopened = try Store(url: paths.database)
        #expect(try await reopened.setting("proof") == "older")
    }

    @Test(arguments: ["restore", "move", "finish"])
    func aPendingRecordStopsBothActionsAndExplainsHowToKeepTheFolder(_ action: String) throws {
        let (paths, recovery) = try fixture()
        let selected = try #require(recovery.backups.last)
        let marker = URL(fileURLWithPath: paths.database.path + ".repair-pending")
        let data = Data("preserve".utf8)
        if action == "finish" {
            recovery.restore(selected) { copy, url in
                try Store.restoreBackup(copy, to: url) { source, destination in
                    try FileManager.default.moveItem(at: source, to: destination)
                    if destination == url { try data.write(to: marker, options: .atomic) }
                }
            }
        } else {
            try data.write(to: marker)
            if action == "move" { recovery.moveAside() }
            else { recovery.restore(selected) }
        }
        #expect(try Data(contentsOf: marker) == data)
        #expect(FileManager.default.fileExists(atPath: paths.database.path))
        #expect(!recovery.canMoveAside && recovery.backup == nil)
        guard case .failed(let reason) = recovery.result else { Issue.record("The screen still offers repair."); return }
        #expect(reason.contains("repair record"))
        #expect(reason.contains("entire data folder"))
        #expect(reason.contains("support"))
    }
}
