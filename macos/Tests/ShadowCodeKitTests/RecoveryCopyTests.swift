import Darwin
import Foundation
import Testing
@testable import ShadowCodeKit

extension EditConflictTests {
    /// Both files change in the exchange window. Exercise the real coordinator,
    /// activity transaction and lookup, without launching Finder.
    private func twoSaves(_ fixture: PersistenceFixture) async throws -> Int64 {
        let url = fixture.file
        do {
            _ = try await fixture.coordinator.replaceInRoom(fixture.roomID, url, expected: Data(fixture.base.utf8),
                                                          with: Data("proposed".utf8)) { phase, staged in
                if phase == .exchanged {
                    try? Data("other writer".utf8).write(to: staged)
                    try? Data("latest writer".utf8).write(to: url)
                }
            }
        } catch let edit as RecoveredEdit {
            return edit.activityID
        }
        throw ShadowError.conflict("Expected a saved copy.")
    }

    @Test func concurrentSavesDuringRestorationKeepBothRevealActionsAfterRelaunch() async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let url = fixture.file
        let first = Data("first writer".utf8)
        let second = Data("second writer".utf8)
        let third = Data("third writer".utf8)
        var activity: Int64?
        do {
            _ = try await fixture.coordinator.replaceInRoom(fixture.roomID, url, expected: Data(fixture.base.utf8),
                                                          with: Data("proposal".utf8)) { phase, displaced in
                if phase == .displacedVerified { try? first.write(to: displaced) }
                if phase == .restorationVerified {
                    try? second.write(to: displaced)
                    try? third.write(to: url)
                }
            }
        } catch let recovered as RecoveredEdit {
            activity = recovered.activityID
        }
        await fixture.coordinator.shutdown()
        let reopened = try Coordinator(paths: fixture.coordinator.paths, secrets: MemorySecretStore(),
                                       home: fixture.dir, llamaServer: nil, adapters: [:])
        _ = try await reopened.bootstrap()
        let events = try await reopened.activityLog().filter(\.hasRecoveryCopy)
        #expect(events.count == 2)
        #expect(events.contains { $0.id == activity })
        var copies = Set<Data>()
        for event in events {
            #expect(event.roomID == fixture.roomID)
            #expect(!event.text.contains(fixture.dir.path))
            let saved = try await reopened.recoveryURL(for: event.id)
            copies.insert(try Data(contentsOf: saved))
        }
        #expect(copies == Set([first, second]))
        #expect(try Data(contentsOf: url) == third)
        await reopened.shutdown()
    }

    @Test func revealAnotherEditorsCopyAfterRelaunch() async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let id = try await twoSaves(fixture)
        let coordinator = try Coordinator(paths: fixture.coordinator.paths, secrets: MemorySecretStore(),
                                          home: fixture.dir, llamaServer: nil, adapters: [:])
        _ = try await coordinator.bootstrap()
        let events = try await coordinator.activityLog().filter(\.hasRecoveryCopy)
        #expect(events.map(\.id) == [id])
        let event = try #require(events.first)
        #expect(event.roomID == fixture.roomID)
        #expect(!event.text.contains(fixture.dir.path))
        #expect(!event.text.contains("other writer"))
        let recovered = try await coordinator.recoveryURL(for: id)
        #expect(try Data(contentsOf: recovered) == Data("other writer".utf8))
        #expect(try Data(contentsOf: fixture.file) == Data("latest writer".utf8))
        #expect(try await coordinator.undoableConflictResolutions().isEmpty)
        await coordinator.shutdown()
        await fixture.coordinator.shutdown()
    }

    @Test func revealRefusesRemovedReplacedAndLinkedFiles() async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let id = try await twoSaves(fixture)
        let c = fixture.coordinator
        let kept = try await c.recoveryURL(for: id)
        let fm = FileManager.default
        try fm.removeItem(at: kept)
        await #expect(throws: ShadowError.self) { try await c.recoveryURL(for: id) }
        try Data("replacement".utf8).write(to: kept)
        await #expect(throws: ShadowError.self) { try await c.recoveryURL(for: id) }
        try fm.removeItem(at: kept)
        try fm.createSymbolicLink(at: kept, withDestinationURL: fixture.file)
        await #expect(throws: ShadowError.self) { try await c.recoveryURL(for: id) }
        await #expect(throws: ShadowError.self) { try await c.recoveryURL(for: -1) }
        #expect(try Data(contentsOf: fixture.file) == Data("latest writer".utf8))
        await c.shutdown()
    }

    @Test func aliasedParentResolvesInsideTheProjectButTheCopyItselfCannotBeALink() async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let fm = FileManager.default
        let alias = fixture.dir.appendingPathComponent("alias")
        try fm.createSymbolicLink(at: alias, withDestinationURL: fixture.file.deletingLastPathComponent())
        let copy = alias.appendingPathComponent(".config.txt.shadowcode-kept-123")
        let original = alias.appendingPathComponent(fixture.file.lastPathComponent)
        let bytes = Data("saved by a concurrent editor".utf8)
        try bytes.write(to: copy)
        let store = try Store(url: fixture.coordinator.paths.database)
        let id = try await store.recordRecovery(copy, original: original, roomID: fixture.roomID)
        try fm.removeItem(at: alias)
        try fm.createSymbolicLink(at: alias, withDestinationURL: fixture.dir)
        let kept = try await store.recoveryURL(id)
        #expect(try Data(contentsOf: kept) == bytes)
        let link = kept.deletingLastPathComponent().appendingPathComponent(".config.txt.shadowcode-kept-456")
        try fm.createSymbolicLink(at: link, withDestinationURL: kept)
        await #expect(throws: ShadowError.self) {
            try await store.recordRecovery(link, original: fixture.file, roomID: fixture.roomID)
        }
        let other = alias.appendingPathComponent(".outside.shadowcode-kept-789")
        try bytes.write(to: other)
        await #expect(throws: ShadowError.self) {
            try await store.recordRecovery(other, original: original, roomID: fixture.roomID)
        }
        await fixture.coordinator.shutdown()
    }

    @Test func sameNameOutsideRoomCannotCreateARecoveryLink() async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let store = try Store(url: fixture.coordinator.paths.database)
        let external = fixture.dir.appendingPathComponent(".outside.shadowcode-kept-abcdef")
        try Data("external".utf8).write(to: external)
        await #expect(throws: ShadowError.self) {
            try await store.recordRecovery(external, original: fixture.dir.appendingPathComponent("outside"), roomID: fixture.roomID)
        }
        #expect(try await store.activity().filter(\.hasRecoveryCopy).isEmpty)
        await fixture.coordinator.shutdown()
    }
}

@Suite struct GuardedNameTests {
    @Test func longFileNameDoesNotPreventSafeSave() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: dir, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: dir) }
        let file = dir.appendingPathComponent(String(repeating: "w", count: 245))
        try Data([1]).write(to: file)
        #expect(try GuardedFileReplace.replace(file, expected: Data([1]), with: Data([2])))
        #expect(try Data(contentsOf: file) == Data([2]))
        #expect(try fm.contentsOfDirectory(atPath: dir.path) == [file.lastPathComponent])
    }
}

extension EditConflictTests {
    /// A descriptor opened before an atomic replacement still accepts writes once
    /// its inode has disappeared from the directory. Do not overwrite the resolution.
    @Test(arguments: [false, true])
    func lateWriterIsKeptOnInspectionOrQuit(quit: Bool) async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let fd = open(fixture.file.path, O_WRONLY | O_CLOEXEC)
        try #require(fd >= 0)
        defer { close(fd) }
        let c = fixture.coordinator
        let record = try await c.resolveEditConflict(fixture.conflict, choice: .keepFirst)
        let bytes = Array("written after the save returned".utf8)
        try #require(ftruncate(fd, 0) == 0)
        try #require(pwrite(fd, bytes, bytes.count, 0) == bytes.count)
        if quit {
            await c.shutdown()
        } else {
            for _ in 0..<30 {
                if try await c.activityLog().contains(where: \.hasRecoveryCopy) { break }
                try await Task.sleep(for: .milliseconds(100))
            }
            await c.checkRetiredFiles()
        }
        let events = try await c.activityLog().filter(\.hasRecoveryCopy)
        #expect(events.count == 1)
        let event = try #require(events.first)
        let url = try await c.recoveryURL(for: event.id)
        #expect(try Data(contentsOf: url) == Data(bytes))
        #expect(try Data(contentsOf: fixture.file) == Data(record.afterResolutionText.utf8))
        var info = stat()
        #expect(lstat(url.path, &info) == 0)
        #expect(info.st_mode & 0o777 == 0o600)
        if !quit { await c.shutdown() }
    }

    @Test(arguments: [false, true])
    func pollingAnUnfinishedSaveDoesNotOfferThePartialCopy(close: Bool) async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let fd = open(fixture.file.path, O_WRONLY | O_CLOEXEC)
        try #require(fd >= 0)
        defer { Darwin.close(fd) }
        let coordinator = fixture.coordinator
        let record = try await coordinator.resolveEditConflict(fixture.conflict, choice: .keepFirst)
        try #require(ftruncate(fd, 0) == 0)
        await coordinator.checkRetiredFiles(periodic: true)
        let content = Array("complete version".utf8)
        for byte in content {
            try #require(write(fd, [byte], 1) == 1)
            await coordinator.checkRetiredFiles(periodic: true)
        }
        #expect(try await coordinator.activityLog().filter(\.hasRecoveryCopy).isEmpty)
        if !close { await coordinator.checkRetiredFiles(periodic: true) }
        await coordinator.shutdown()
        let events = try await coordinator.activityLog().filter(\.hasRecoveryCopy)
        #expect(events.count == 1)
        let event = try #require(events.first)
        let file = try await coordinator.recoveryURL(for: event.id)
        #expect(try Data(contentsOf: file) == Data(content))
        #expect(try Data(contentsOf: fixture.file) == Data(record.afterResolutionText.utf8))
    }

    @Test func largeDelayedWriteIsRecoveredInFullOnce() throws {
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        let original = folder.appendingPathComponent("delayed.txt")
        let fd = open(original.path, O_RDWR | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
        try #require(fd >= 0)
        defer { close(fd) }
        try #require(unlink(original.path) == 0)
        var stamp = stat()
        try #require(fstat(fd, &stamp) == 0)
        let file = try #require(RetiredFile(fd, stamp: stamp, baseline: Data(), original: original, roomID: "room"))
        let blocks = ProcessInfo.processInfo.environment["SHADOWCODE_RECOVERY_STRESS"] == "1" ? 1024 : 20
        let block = [UInt8](repeating: 0x59, count: 65_537)
        for _ in 0..<blocks { try #require(write(fd, block, block.count) == block.count) }
        var before = rusage(), after = rusage()
        getrusage(RUSAGE_SELF, &before)
        let start = ContinuousClock.now
        let copy = try #require(try file.rescue())
        let elapsed = (ContinuousClock.now - start) / .milliseconds(1)
        getrusage(RUSAGE_SELF, &after)
        print("DELAYED_SAVE bytes=\(block.count * blocks) peak_growth=\(after.ru_maxrss - before.ru_maxrss) ms=\(elapsed)")
        try #require(futimes(fd, nil) == 0)
        #expect(try file.rescue() == nil)
        let reader = try FileHandle(forReadingFrom: copy)
        defer { try? reader.close() }
        for _ in 0..<blocks { try #require(try reader.read(upToCount: block.count) == Data(block)) }
        #expect(try reader.read(upToCount: 1) == nil)
        #expect(try fm.contentsOfDirectory(atPath: folder.path) == [copy.lastPathComponent])
    }

    @Test func noSpuriousCopiesWhenEditorsOnlyRead() async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let c = fixture.coordinator
        let record = try await c.resolveEditConflict(fixture.conflict, choice: .keepFirst)
        _ = try await c.undoEditConflictResolution(record.id)
        await c.shutdown()
        #expect(try await c.activityLog().filter(\.hasRecoveryCopy).isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: fixture.file.deletingLastPathComponent().path) == [fixture.file.lastPathComponent])
    }
}

extension EditConflictTests {
    @Test func equalLengthLateWriteWithRestoredModifiedTime() async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let c = fixture.coordinator
        let fd = open(fixture.file.path, O_RDWR | O_CLOEXEC)
        try #require(fd >= 0)
        defer { close(fd) }
        var original = stat()
        try #require(fstat(fd, &original) == 0)
        let reviewed = Data("reviewed".utf8)
        let bytes = [UInt8](repeating: 65, count: Int(original.st_size))
        let saved = try await c.replaceInRoom(fixture.roomID, fixture.file, expected: Data(fixture.base.utf8), with: reviewed)
        try #require(saved)
        try #require(pwrite(fd, bytes, bytes.count, 0) == bytes.count)
        let times = [original.st_atimespec, original.st_mtimespec]
        try #require(futimens(fd, times) == 0)
        var changed = stat()
        try #require(fstat(fd, &changed) == 0)
        #expect(changed.st_mtimespec.tv_nsec == original.st_mtimespec.tv_nsec)
        #expect(changed.st_size == original.st_size)
        await c.shutdown()
        let events = try await c.activityLog().filter(\.hasRecoveryCopy)
        let event = try #require(events.first)
        #expect(events.count == 1)
        let kept = try await c.recoveryURL(for: event.id)
        #expect(try Data(contentsOf: kept) == Data(bytes))
        #expect(try Data(contentsOf: fixture.file) == reviewed)
    }

    @Test func quitDuringResolutionFinishesTheAdmittedEditAndRejectsLaterUndo() async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let c = fixture.coordinator
        let (done, signal) = AsyncStream<Void>.makeStream()
        await c.setBeforeConflictFileReplace { _ in
            Task { await c.shutdown(); signal.finish() }
        }
        let resolution = try await c.resolveEditConflict(fixture.conflict, choice: .keepSecond)
        for await _ in done {}
        await c.setBeforeConflictFileReplace(nil)
        await #expect(throws: CancellationError.self) {
            try await c.undoEditConflictResolution(resolution.id)
        }
        #expect(try Data(contentsOf: fixture.file) == Data(resolution.afterResolutionText.utf8))
        let next = try Coordinator(paths: c.paths, secrets: MemorySecretStore(), home: fixture.dir, llamaServer: nil, adapters: [:])
        _ = try await next.bootstrap()
        #expect(try await next.undoableConflictResolutions().first?.id == resolution.id)
        #expect(try await next.detectEditConflicts(roomID: fixture.roomID).isEmpty)
        _ = try await next.undoEditConflictResolution(resolution.id)
        #expect(try Data(contentsOf: fixture.file) == Data(resolution.beforeResolutionText.utf8))
        await next.shutdown()
    }

    @Test func restoredHandoffWriteIsNotCopiedAgainButALaterWriteSurvivesQuit() async throws {
        let fixture = try await persistenceFixture()
        let c = fixture.coordinator
        let fd = open(fixture.file.path, O_WRONLY | O_CLOEXEC)
        try #require(fd >= 0)
        defer { close(fd) }
        let first = Array("handoff".utf8)
        let saved = try await c.replaceInRoom(fixture.roomID, fixture.file, expected: Data(fixture.base.utf8),
                                              with: Data("proposal".utf8)) { phase, _ in
            guard phase == .released else { return }
            precondition(ftruncate(fd, 0) == 0)
            precondition(pwrite(fd, first, first.count, 0) == first.count)
        }
        #expect(!saved)
        #expect(try Data(contentsOf: fixture.file) == Data(first))
        await c.checkRetiredFiles()
        #expect(try await c.activityLog().filter(\.hasRecoveryCopy).isEmpty)
        let late = Array("revised".utf8)
        try #require(pwrite(fd, late, late.count, 0) == late.count)
        await c.shutdown()
        let recoveries = try await c.activityLog().filter(\.hasRecoveryCopy)
        try #require(recoveries.count == 1)
        let copy = try await c.recoveryURL(for: recoveries[0].id)
        #expect(try Data(contentsOf: copy) == Data(late))
        #expect(try Data(contentsOf: fixture.file) == Data(first))
    }

    @Test func restorationKeepsWritersOfBothDisplacedVersions() async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let url = fixture.file
        let c = fixture.coordinator
        let first = open(url.path, O_RDWR | O_CLOEXEC)
        try #require(first >= 0)
        defer { close(first) }
        let second = dup(first)
        try #require(second >= 0)
        defer { close(second) }
        let concurrent = Array("concurrent change".utf8)
        let saved = try await c.replaceInRoom(fixture.roomID, url, expected: Data(fixture.base.utf8),
                                              with: Data("proposal".utf8)) { phase, _ in
            guard phase == .proposalVerified else { return }
            let proposed = open(url.path, O_RDWR | O_CLOEXEC)
            precondition(proposed >= 0 && dup2(proposed, second) == second)
            close(proposed)
            precondition(ftruncate(first, 0) == 0)
            precondition(pwrite(first, concurrent, concurrent.count, 0) == concurrent.count)
        }
        try #require(!saved)
        let versions = ["late original", "late proposal"]
        for (fd, text) in zip([first, second], versions) {
            let bytes = Array(text.utf8)
            try #require(ftruncate(fd, 0) == 0)
            try #require(pwrite(fd, bytes, bytes.count, 0) == bytes.count)
        }
        await c.shutdown()
        var found = Set<String>()
        for event in try await c.activityLog().filter(\.hasRecoveryCopy) {
            let copy = try await c.recoveryURL(for: event.id)
            found.insert(try String(contentsOf: copy, encoding: .utf8))
        }
        #expect(found == Set(versions))
        #expect(try Data(contentsOf: url) == Data(concurrent))
    }

    @Test func burstDrainsEachDisplacedFileOnceAndReleasesDirectoryHandles() async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let c = fixture.coordinator
        var directory = stat()
        try #require(lstat(fixture.file.deletingLastPathComponent().path, &directory) == 0)
        func folderHandles() -> Int {
            var file = stat()
            return (0..<min(getdtablesize(), 4096)).reduce(0) { total, fd in
                total + (fstat(fd, &file) == 0 && file.st_ino == directory.st_ino && file.st_dev == directory.st_dev ? 1 : 0)
            }
        }
        let baseline = folderHandles()
        var current = Data(fixture.base.utf8)
        var expected = Set<Data>()
        var peak = 0
        for index in 0..<96 {
            let fd = open(fixture.file.path, O_RDWR | O_CLOEXEC)
            try #require(fd >= 0)
            defer { close(fd) }
            let next = Data("Review \(index)".utf8)
            let saved = try await c.replaceInRoom(fixture.roomID, fixture.file, expected: current, with: next)
            try #require(saved)
            current = next
            let bytes = Array("Other editor save \(index)".utf8)
            try #require(ftruncate(fd, 0) == 0)
            try #require(pwrite(fd, bytes, bytes.count, 0) == bytes.count)
            expected.insert(Data(bytes))
            if index % 8 == 7 { peak = max(peak, folderHandles() - baseline) }
        }
        await c.shutdown()
        let remaining = folderHandles() - baseline
        let events = try await c.activityLog().filter(\.hasRecoveryCopy)
        var observed = Set<Data>()
        for event in events {
            let copy = try await c.recoveryURL(for: event.id)
            observed.insert(try Data(contentsOf: copy))
        }
        print("RECOVERY-BURST events=\(events.count) unique=\(observed.count) peakFolders=\(peak) remaining=\(remaining)")
        #expect(peak > 0 && peak <= 32)
        #expect(remaining == 0)
        #expect(events.count == expected.count)
        #expect(observed == expected)
        #expect(try Data(contentsOf: fixture.file) == current)
    }
}

extension EditConflictTests {
    @Test func metadataOrIdenticalRewritesDoNotAddRecoveryCopies() async throws {
        let fixture = try await persistenceFixture()
        defer { try? FileManager.default.removeItem(at: fixture.dir) }
        let c = fixture.coordinator
        let fd = open(fixture.file.path, O_RDWR | O_CLOEXEC)
        try #require(fd >= 0)
        defer { close(fd) }
        let bytes = Array(fixture.base.utf8)
        _ = try await c.replaceInRoom(fixture.roomID, fixture.file, expected: Data(bytes), with: Data("reviewed".utf8))
        try #require(fchmod(fd, 0o600) == 0)
        await c.checkRetiredFiles()
        try #require(pwrite(fd, bytes, bytes.count, 0) == bytes.count)
        await c.shutdown()
        #expect(try await c.activityLog().filter(\.hasRecoveryCopy).isEmpty)
    }
}
