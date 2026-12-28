import Foundation
import Testing
@testable import ShadowCodeKit

@Suite(.serialized) struct JourneyRegistrationTests {
    @Test(arguments: [false, true])
    func theFirstModelRemainsRetryableAfterAStorageFailure(selection: Bool) async throws {
        let root = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: root), secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let file = root.appendingPathComponent("first.gguf")
        let bytes = Data("file-only model fixture".utf8)
        try bytes.write(to: file)
        var model = ModelCatalog.museGlimmer30B
        model.sizeBytes = Int64(bytes.count)
        model.sha256 = try FileHash.sha256(file)
        let link = c.paths.models.appendingPathComponent(model.fileName)
        let db = try SQLiteConnection(path: c.paths.database.path)
        let step = selection ? "settings WHEN NEW.key = 'local_model_id'" : "local_models"
        try db.execute("CREATE TRIGGER refuse_model BEFORE INSERT ON \(step) BEGIN SELECT RAISE(ABORT, 'simulated write failure'); END;")
        do {
            try await c.importModel(model, from: file)
            Issue.record("The interrupted registration was reported as complete")
        } catch {
            // Read back both durable tables from a second connection after the error.
            let observer = try Store(reading: c.store)
            #expect(try await observer.installedModels().isEmpty)
            #expect(try await observer.setting("local_model_id") == nil)
            #expect(!FileManager.default.fileExists(atPath: link.path))
            #expect(try Data(contentsOf: file) == bytes)
        }
        try db.execute("DROP TRIGGER refuse_model")
        try await c.importModel(model, from: file)
        #expect(try await c.installedModels().map(\.id) == [model.id])
        #expect(try await c.selectedModelID() == model.id)
        #expect(try Data(contentsOf: link) == bytes)
        try await c.deleteModel(model.id)
        #expect(try Data(contentsOf: file) == bytes)
        await c.shutdown()
    }
}
