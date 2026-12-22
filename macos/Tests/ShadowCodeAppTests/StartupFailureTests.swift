import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct StartupFailureTests {
    private func paths() throws -> AppPaths {
        AppPaths(root: try appTestScratch.get().appending(path: "opening-\(UUID())"))
    }

    private func failedOpen(_ paths: AppPaths) throws -> StartupFailure {
        let result = AppBootstrap.open(paths: paths, secrets: MemorySecretStore(), home: paths.root)
        guard case .failure(let problem) = result else {
            throw ShadowError.conflict("The app opened an unexpected replacement library")
        }
        return problem
    }

    @Test func anUnusableDataFolderNeedsNoFallbackDatabase() throws {
        let paths = try paths()
        let marker = Data("leave this file alone".utf8)
        try marker.write(to: paths.root)
        let problem = try failedOpen(paths)
        #expect(problem.folder == paths.root)
        #expect(problem.reason.contains("data folder"))
        #expect(problem.nextStep?.contains("safe place") == true)
        #expect(problem.damagedDatabase == nil)
        #expect(try Data(contentsOf: paths.root) == marker)
    }

    @Test func fullDiskOffersRecoveryWithoutMovingAValidLibrary() throws {
        let paths = try paths()
        try paths.prepare()
        let marker = Data("existing".utf8)
        try marker.write(to: paths.database)
        for error in [CocoaError(.fileWriteOutOfSpace) as Error, POSIXError(.ENOSPC)] {
            let problem = StartupFailure(error, paths: paths, libraryClosed: true)
            #expect(problem.damagedDatabase == nil)
            #expect(problem.nextStep?.contains("Free space") == true)
        }
        #expect(try Data(contentsOf: paths.database) == marker)
    }

    @Test func newerLibraryOffersUpdateWithoutMovingFiles() throws {
        let paths = try paths()
        try paths.prepare()
        do {
            let db = try SQLiteConnection(path: paths.database.path)
            try db.execute("PRAGMA user_version = 1000000")
        }
        let problem = try failedOpen(paths)
        #expect(problem.reason.contains("Update ShadowCode"))
        #expect(problem.damagedDatabase == nil)
        let db = try SQLiteConnection(path: paths.database.path, readOnly: true)
        #expect(try db.userVersion() == 1_000_000)
    }

    @Test func onlyAnUnreadableClosedDatabaseOffersTheBackupAction() throws {
        let paths = try paths()
        try paths.prepare()
        let contents = Data(repeating: 0x41, count: 8192)
        try contents.write(to: paths.database)
        let problem = try failedOpen(paths)
        #expect(problem.damagedDatabase == paths.database)
        #expect(problem.nextStep?.contains("Restore") == true)
        #expect(try Data(contentsOf: paths.database) == contents)
        let open = StartupFailure(ShadowError.databaseDamaged("example"), paths: paths, libraryClosed: false)
        #expect(open.damagedDatabase == nil)
    }

    /// An unreadable library beside good copies named the way the store names them.
    private func damagedLibrary(copies: [String]) async throws -> AppPaths {
        let paths = try paths()
        try paths.prepare()
        do {
            let store = try Store(url: paths.database)
            try await store.setSetting("fixture", "kept")
        }
        let db = try SQLiteConnection(path: paths.database.path)
        let schema = try db.userVersion()
        for time in copies {
            try db.run("VACUUM INTO ?", ["\(paths.database.path).backup-v\(schema)-\(time)"])
        }
        try Data(repeating: 0x41, count: 8192).write(to: paths.database)
        return paths
    }

    @Test func damageScreenRestoresTheNewestCopyAndKeepsTheUnreadableLibrary() async throws {
        let paths = try await damagedLibrary(copies: ["20261201-080000-000", "20261220-080000-000"])
        let unreadable = try Data(contentsOf: paths.database)
        let problem = try failedOpen(paths)
        #expect(problem.backups.count == 2)
        #expect(problem.nextStep?.contains("copy that ShadowCode made") == true)
        let recovery = LibraryRecovery(problem)
        let newest = try #require(recovery.backup)
        #expect(newest.url.lastPathComponent.hasSuffix("20261220-080000-000"))
        #expect(try Data(contentsOf: paths.database) == unreadable, "nothing is restored until the person asks")

        recovery.restore(newest)
        guard case .restored(let kept) = recovery.result else {
            Issue.record("not restored: \(recovery.note ?? "no reason")")
            return
        }
        #expect(try Data(contentsOf: paths.root.appendingPathComponent(kept)) == unreadable)
        #expect(!recovery.canMoveAside && recovery.backup == nil)
        let store = try Store(url: paths.database)
        #expect(try await store.setting("fixture") == "kept")
    }

    @Test func aCopyThatCannotBeReadChangesNothingAndOffersTheOlderOne() async throws {
        let paths = try await damagedLibrary(copies: ["20261201-080000-000", "20261220-080000-000"])
        let recovery = LibraryRecovery(try failedOpen(paths))
        let newest = try #require(recovery.backup)
        try Data(repeating: 0x42, count: 8192).write(to: newest.url)
        let library = try Data(contentsOf: paths.database)
        recovery.restore(newest)
        #expect(recovery.result == nil)
        #expect(recovery.note?.contains("not changed") == true)
        #expect(try Data(contentsOf: paths.database) == library)
        let older = try #require(recovery.backup)
        #expect(older.url.lastPathComponent.hasSuffix("20261201-080000-000"))
        recovery.restore(older)
        guard case .restored = recovery.result else { Issue.record("the older copy was not restored"); return }
    }

    @Test func withoutACopyTheScreenDoesNotPromiseOne() async throws {
        let problem = try failedOpen(try await damagedLibrary(copies: []))
        #expect(problem.backups.isEmpty)
        #expect(problem.nextStep?.contains("no copy") == true)
        #expect(LibraryRecovery(problem).backup == nil)
        #expect(LibraryRecovery(problem).canMoveAside)
    }

    /// SC-082: a copy that must not start says why in one line, with what to change.
    @Test func aRefusedStartPrintsOneLine() {
        do {
            _ = try AppPaths.standard(bundleID: "com.example.made-up.test", environment: ["SHADOWCODE_HOME": "relative/library"])
            Issue.record("A relative SHADOWCODE_HOME was accepted")
        } catch {
            let line = AppBootstrap.refusal(error)
            #expect(line == "ShadowCode: SHADOWCODE_HOME is not a full path, so ShadowCode did not start. "
                + "Set SHADOWCODE_HOME to a full path that starts with a slash, or unset it.")
            #expect(!line.contains("\n"))
        }
        #expect(AppBootstrap.refusal(ShadowError.storage("No step.")) == "ShadowCode: No step.")
    }
}
