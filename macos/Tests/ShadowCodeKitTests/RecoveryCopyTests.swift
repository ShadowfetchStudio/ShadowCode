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
