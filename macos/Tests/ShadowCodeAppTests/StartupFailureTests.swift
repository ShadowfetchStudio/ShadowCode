import Foundation
import SwiftUI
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
        #expect(problem.nextStep?.contains("copy you recognize") == true)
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

    @Test func recoveryIdentifiesTheFileWithoutAssumingItsOrigin() async throws {
        let paths = try await damagedLibrary(copies: ["20990101-000000-000"])
        let foreign = try #require(Store.backups(of: paths.database).first)
        let db = try SQLiteConnection(path: ":memory:")
        try Store.migrate(db)
        try db.run("INSERT INTO settings(key, value) VALUES('fixture', 'different')")
        let saved = try Store.backUp(db, at: paths.database, freeSpace: { _ in Int64.max })
        let empty = URL(fileURLWithPath: paths.database.path + ".backup-v8-20991231-235959-999")
        try Data().write(to: empty)
        let original = try Data(contentsOf: paths.database)
        let hash = try FileHash.sha256(foreign.url)
        let failure = try failedOpen(paths)
        let recovery = LibraryRecovery(failure)
        let first = try #require(recovery.backup)
        #expect(first.url == empty)
        let managed = try #require(recovery.backups.first { $0.url == saved })
        #expect(LibraryRecovery.source(managed).contains("Backup marker present"))
        #expect(LibraryRecovery.source(managed).contains("Origin unverified"))
        #expect(LibraryRecovery.source(foreign).contains("No backup marker detected"))
        #expect(Store.isUsable(foreign))
        let app = try await InterfaceFixture(agents: [])
        let screen = HostedView(StartupFailureView(failure), model: app.model, size: CGSize(width: 480, height: 640))
        await screen.settle()
        let text = ScreenText.text(in: screen)
        #expect(text.contains(empty.lastPathComponent))
        #expect(text.contains("Origin unverified"))
        #expect(text.contains("filename"))
        #expect(await screen.press("Restore Copy from \(LibraryRecovery.date(first))…"))
        await screen.settle()
        let sheet = await screen.elements().filter(\.sheet).map { $0.label + " " + $0.value }.joined(separator: " ")
        #expect(sheet.contains(empty.lastPathComponent))
        #expect(sheet.contains("another library"))
        #expect(await screen.press("Cancel"))
        #expect(await eventually { screen.window.attachedSheet == nil })
        screen.close()
        await app.close()
        #expect(try Data(contentsOf: paths.database) == original)
        recovery.restore(first)
        #expect(recovery.backup == foreign)
        #expect(try Data(contentsOf: paths.database) == original)
        recovery.restore(managed)
        guard case .restored(let kept) = recovery.result else { Issue.record("No restoration"); return }
        #expect(try Data(contentsOf: paths.root.appendingPathComponent(kept)) == original)
        #expect(try FileHash.sha256(foreign.url) == hash)
        #expect(try await Store(url: paths.database).setting("fixture") == "different")
    }

    @Test func missedBackupNoticeCanBeAcknowledgedFromTheWorkspace() async throws {
        let app = try await InterfaceFixture(agents: [])
        try await app.coordinator.store.setSetting(Store.missingBackupKey, "1")
        let screen = HostedView(RootView(), model: app.model, size: Layout.minWindow)
        await screen.settle()
        let text = ScreenText.text(in: screen)
        #expect(text.contains("without an automatic backup"))
        #expect(text.contains("whole data folder"))
        #expect(text.contains("Reveal Data Folder"))
        #expect(await screen.press("Dismiss Warning"))
        #expect(try await eventually { try await !app.coordinator.store.needsBackupWarning() })
        screen.close()
        await app.close()
    }

    /// SC-109: what a repair did is spoken once, whichever way it ends.
    @Test func theResultOfARepairIsSpoken() async throws {
        var spoken: [String] = []
        func heard(_ words: String, _ act: () -> Void) async throws {
            spoken = []
            act()
            #expect(await eventually(.seconds(3)) { !spoken.isEmpty }, "nothing was said")
            try await Task.sleep(for: .milliseconds(400))
            #expect(spoken.count == 1 && spoken.first?.contains(words) == true, "\(spoken)")
        }
        func screen(_ paths: AppPaths) throws -> LibraryRecovery {
            let recovery = LibraryRecovery(try failedOpen(paths))
            recovery.announcer.isFront = { true }
            recovery.announcer.speak = { spoken.append($0.text) }
            return recovery
        }
        let paths = try await damagedLibrary(copies: ["20261201-080000-000", "20261220-080000-000"])
        let recovery = try screen(paths)
        let newest = try #require(recovery.backup)
        try Data(repeating: 0x42, count: 8192).write(to: newest.url)
        try await heard("couldn’t be restored") { recovery.restore(newest) }
        let older = try #require(recovery.backup)
        try await heard("Copy restored. Quit and reopen") { recovery.restore(older) }
        let aside = try screen(try await damagedLibrary(copies: []))
        try await heard("Backup saved. Quit and reopen") { aside.moveAside() }
    }

    @Test func withoutACopyTheScreenDoesNotPromiseOne() async throws {
        let problem = try failedOpen(try await damagedLibrary(copies: []))
        #expect(problem.backups.isEmpty)
        #expect(problem.nextStep?.contains("no copy") == true)
        #expect(LibraryRecovery(problem).backup == nil)
        #expect(LibraryRecovery(problem).canMoveAside)
    }

    /// SC-115: the Help menu needs an open library, so this screen has its own way to get help.
    @Test func theFailureScreenOffersAWayToReportAProblem() async throws {
        let app = try await InterfaceFixture(agents: [])
        var opened: [URL] = []
        let screen = HostedView(StartupFailureView(try failedOpen(try await damagedLibrary(copies: [])))
            .environment(\.openURL, OpenURLAction { opened.append($0); return .handled }), model: app.model, size: CGSize(width: 480, height: 420))
        await screen.settle()
        #expect(await screen.press("Report a Problem"))
        #expect(opened == [HelpLink.problem.url])
        screen.close()
        await app.close()
    }

    /// SC-092: one open copy per library. The app's own way of opening is used twice.
    @Test func aSecondCopyIsToldTheLibraryIsOpenAndOffersNoRepair() async throws {
        let paths = try paths()
        guard case .success(let first) = AppBootstrap.open(paths: paths, secrets: MemorySecretStore(), home: paths.root) else {
            Issue.record("The first copy did not open a new library")
            return
        }
        try await first.coordinator.store.setSetting("fixture", "kept")
        let link = paths.root.deletingLastPathComponent().appending(path: "link-\(UUID())")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: paths.root)

        // The same folder by its own name and through a link.
        for again in [paths, AppPaths(root: link)] {
            switch AppBootstrap.open(paths: again, secrets: MemorySecretStore(), home: paths.root) {
            case .success(let second):
                Issue.record("A second copy opened the library that the first copy has open")
                await second.coordinator.shutdown()
            case .failure(let problem):
                #expect(problem.reason == "ShadowCode is already open with this library.")
                #expect(problem.nextStep?.contains("quit") == true)
                #expect(problem.folder == again.root)
                // Nothing is wrong with the library, so nothing is offered to move or restore.
                #expect(problem.damagedDatabase == nil && problem.backups.isEmpty)
                #expect(!LibraryRecovery(problem).canMoveAside && LibraryRecovery(problem).backup == nil)
            }
        }
        #expect(try await first.coordinator.store.setting("fixture") == "kept")

        // Once the first copy has quit, the library opens again.
        await first.coordinator.shutdown()
        guard case .success(let next) = AppBootstrap.open(paths: paths, secrets: MemorySecretStore(), home: paths.root) else {
            Issue.record("The library did not open after the first copy quit")
            return
        }
        #expect(try await next.coordinator.store.setting("fixture") == "kept")
        await next.coordinator.shutdown()
    }

    /// SC-092: two copies show the damage screen, one restores the library and is opened again.
    /// The other must not move the library it has open.
    @Test func theDamageScreenLeavesALibraryAloneThatAnotherCopyHasOpen() async throws {
        let paths = try await damagedLibrary(copies: ["20261201-080000-000", "20261220-080000-000"])
        let one = LibraryRecovery(try failedOpen(paths)), other = LibraryRecovery(try failedOpen(paths))
        one.restore(try #require(one.backup))
        guard case .success(let reopened) = AppBootstrap.open(paths: paths, secrets: MemorySecretStore(), home: paths.root) else {
            Issue.record("The restored library did not open")
            return
        }
        let files = try FileManager.default.contentsOfDirectory(atPath: paths.root.path).sorted()

        other.restore(try #require(other.backup))
        #expect(other.result == nil)
        #expect(other.note?.contains("already open with this library") == true)
        #expect(other.backup == one.backups.first, "nothing is wrong with the newest copy")
        other.moveAside()
        guard case .failed(let reason) = other.result else {
            Issue.record("The open library was moved: \(String(describing: other.result))")
            await reopened.coordinator.shutdown()
            return
        }
        #expect(reason.contains("already open with this library"))
        #expect(try FileManager.default.contentsOfDirectory(atPath: paths.root.path).sorted() == files)
        #expect(try await reopened.coordinator.store.setting("fixture") == "kept")
        await reopened.coordinator.shutdown()
    }

    /// SC-092: the first copy has quit again. The library is whole and has new work in it.
    @Test func aDamageScreenLeftOpenDoesNotReplaceARepairedLibrary() async throws {
        let paths = try await damagedLibrary(copies: ["20261201-080000-000", "20261220-080000-000"])
        let one = LibraryRecovery(try failedOpen(paths))
        let restoring = LibraryRecovery(try failedOpen(paths)), moving = LibraryRecovery(try failedOpen(paths))
        one.restore(try #require(one.backup))
        guard case .success(let reopened) = AppBootstrap.open(paths: paths, secrets: MemorySecretStore(), home: paths.root) else {
            Issue.record("The restored library did not open")
            return
        }
        try await reopened.coordinator.store.setSetting("fixture", "new work")
        await reopened.coordinator.shutdown()

        let newest = try #require(restoring.backup)
        restoring.restore(newest)
        #expect(restoring.result == nil)
        #expect(restoring.note?.contains("opens again") == true)
        #expect(restoring.backup == newest)
        moving.moveAside()
        guard case .failed(let reason) = moving.result else {
            Issue.record("The repaired library was moved: \(String(describing: moving.result))")
            return
        }
        #expect(reason.contains("opens again"))
        let store = try Store(url: paths.database)
        #expect(try await store.setting("fixture") == "new work")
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
