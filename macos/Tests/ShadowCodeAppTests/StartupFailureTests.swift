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
}
