import Darwin
import Foundation
import Testing
@testable import ShadowCodeKit

@Suite(.serialized) struct ModelDeletionTests {
    private func openLibrary(_ root: URL) throws -> Coordinator {
        try Coordinator(paths: AppPaths(root: root), secrets: MemorySecretStore(), home: root,
                        llamaServer: nil, adapters: [:])
    }

    private func imported(inPlace: Bool = false) async throws -> (Coordinator, InstalledModel, URL, URL) {
        let root = temporaryDirectory()
        let c = try openLibrary(root)
        var entry = ModelCatalog.qwen3_4b
        let link = c.paths.models.appendingPathComponent(entry.fileName)
        let source = inPlace ? link : root.appendingPathComponent("original.gguf")
        try Data("AAAA".utf8).write(to: source)
        entry.sizeBytes = 4
        entry.sha256 = try FileHash.sha256(source)
        try await c.importModel(entry, from: source)
        let installed = try await c.installedModels()
        return (c, try #require(installed.first), source, link)
    }

    // Even a new link to the same target is not the confirmed directory entry.
    @Test(arguments: [false, true])
    func replacedLinkSurvivesConfirmationAndRelaunch(sameTarget: Bool) async throws {
        let (c, installed, source, link) = try await imported()
        let confirmation = try await c.prepareModelDeletion(installed)
        #expect(confirmation.source?.resolvingSymlinksInPath() == source.resolvingSymlinksInPath())
        let root = c.paths.root
        try FileManager.default.moveItem(at: link, to: root.appendingPathComponent("old-link"))
        if sameTarget {
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: source)
        } else {
            try Data("BBBB".utf8).write(to: link, options: .withoutOverwriting)
        }
        await #expect(throws: ShadowError.self) { try await c.deleteModel(confirmation) }
        #expect(try await c.installedModels() == [installed])
        #expect(try await c.selectedModelID() == installed.id)
        await c.shutdown()

        let reopened = try openLibrary(root)
        await #expect(throws: ShadowError.self) { try await reopened.deleteModel(installed.id) }
        #expect(try await reopened.installedModels() == [installed])
        #expect(try await reopened.selectedModelID() == installed.id)
        #expect(try Data(contentsOf: link) == Data((sameTarget ? "AAAA" : "BBBB").utf8))
        #expect(try Data(contentsOf: source) == Data("AAAA".utf8))
        await reopened.shutdown()
    }

    @Test func importingFromTheModelsFolderPreservesThatFile() async throws {
        let (c, installed, source, _) = try await imported(inPlace: true)
        let confirmation = try await c.prepareModelDeletion(installed)
        #expect(confirmation.source == source)
        try await c.deleteModel(confirmation)
        #expect(try Data(contentsOf: source) == Data("AAAA".utf8))
        #expect(try await c.installedModels().isEmpty)
        #expect(try await c.selectedModelID() == nil)
        #expect(try await c.setting(installed.fileReceiptKey) == nil)
        await c.shutdown()
    }

    @Test func anotherRegistrationOfTheSameIDRequiresFreshConsent() async throws {
        let (c, installed, _, link) = try await imported()
        let confirmation = try await c.prepareModelDeletion(installed)
        var newer = installed
        newer.installedAt = installed.installedAt.addingTimeInterval(10)
        try await c.store.save(newer)
        await #expect(throws: ShadowError.self) { try await c.deleteModel(confirmation) }
        #expect(try Data(contentsOf: link) == Data("AAAA".utf8))
        #expect(try await c.installedModels() == [newer])
        #expect(try await c.selectedModelID() == installed.id)
        await c.shutdown()
    }

    @Test(arguments: [false, true])
    func laterFileIsNeverCoveredByAnEarlierDialog(initiallyMissing: Bool) async throws {
        let root = temporaryDirectory()
        let c = try openLibrary(root)
        let name = "legacy.gguf"
        let file = c.paths.models.appendingPathComponent(name)
        let data = Data("AAAA".utf8)
        if !initiallyMissing { try data.write(to: file) }
        try await c.store.save(InstalledModel(id: "legacy", name: "Legacy", fileName: name, sizeBytes: 4,
                                             sha256: FileHash.sha256(data: data), license: "", sourceURL: "", contextLength: 4096))
        let models = try await c.installedModels()
        let installed = try #require(models.first)
        let confirmation = try await c.prepareModelDeletion(installed)
        #expect(confirmation.missing == initiallyMissing)
        if !initiallyMissing { try FileManager.default.moveItem(at: file, to: root.appendingPathComponent("saved")) }
        // Identical content is insufficient, even in an installation that predates receipts.
        try data.write(to: file, options: .withoutOverwriting)
        await #expect(throws: ShadowError.self) { try await c.deleteModel(confirmation) }
        #expect(try Data(contentsOf: file) == data)
        #expect(try await c.installedModels() == models)
        await c.shutdown()
    }

    @Test func refusedReceiptWriteDoesNotPublishTheImport() async throws {
        let root = temporaryDirectory()
        let c = try openLibrary(root)
        let source = root.appendingPathComponent("original.gguf")
        try Data("AAAA".utf8).write(to: source)
        var entry = ModelCatalog.qwen3_4b
        entry.sizeBytes = 4
        entry.sha256 = try FileHash.sha256(source)
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.execute("""
            CREATE TRIGGER refuse_receipt BEFORE INSERT ON settings WHEN NEW.key GLOB 'local_model_file.*'
            BEGIN SELECT RAISE(ABORT, 'refused receipt'); END;
            """)
        do {
            try await c.importModel(entry, from: source)
            Issue.record("A model was published without its receipt.")
        } catch {
            #expect(try await c.installedModels().isEmpty)
            #expect(try await c.selectedModelID() == nil)
            #expect(try FileManager.default.contentsOfDirectory(atPath: c.paths.models.path).isEmpty)
            #expect(try Data(contentsOf: source) == Data("AAAA".utf8))
        }
        try db.execute("DROP TRIGGER refuse_receipt")
        try await c.importModel(entry, from: source)
        #expect(try await c.selectedModelID() == entry.id)
        await c.shutdown()
    }

    @Test func refusedSelectionWritePreservesTheWholeInstallation() async throws {
        let (c, installed, source, link) = try await imported()
        let confirmation = try await c.prepareModelDeletion(installed)
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.execute("""
            CREATE TRIGGER refuse_selection BEFORE DELETE ON settings WHEN OLD.key = 'local_model_id'
            BEGIN SELECT RAISE(ABORT, 'refused selection delete'); END;
            """)
        do {
            try await c.deleteModel(confirmation)
            Issue.record("A failed selection change was reported as a completed deletion.")
        } catch {
            #expect(try await c.installedModels() == [installed])
            #expect(try await c.selectedModelID() == installed.id)
            #expect(try Data(contentsOf: link) == Data("AAAA".utf8))
        }
        try db.execute("DROP TRIGGER refuse_selection")
        try await c.deleteModel(confirmation)
        #expect(try Data(contentsOf: source) == Data("AAAA".utf8))
        #expect(!FileManager.default.fileExists(atPath: link.path))
        #expect(try await c.installedModels().isEmpty)
        #expect(try await c.selectedModelID() == nil)
        await c.shutdown()
    }

    // Deterministically swap after the last public check, before the exclusive move.
    @Test func recheckInsideHoldingProtectsASubstitutionDuringTheMove() throws {
        let root = temporaryDirectory()
        let directory = open(root.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        try #require(directory >= 0)
        defer { close(directory) }
        let name = "model.gguf"
        let file = root.appendingPathComponent(name)
        try Data("AAAA".utf8).write(to: file)
        let original = try #require(try ModelEntry.read(directory, name))
        try FileManager.default.moveItem(at: file, to: root.appendingPathComponent("kept"))
        try Data("BBBB".utf8).write(to: file, options: .withoutOverwriting)
        let held = try HeldModel(directory: directory, name: name, action: .remove(original))
        defer { held.finish() }
        #expect(throws: ShadowError.self) { try held.discard() }
        try held.restore()
        #expect(try Data(contentsOf: file) == Data("BBBB".utf8))
    }
}
