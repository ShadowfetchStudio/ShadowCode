import Foundation
import Testing
@testable import ShadowCodeKit

@Suite(.serialized) struct JourneyKitTests {
    @Test func diagnosticsSkipLinkedInputsAndIncludeOrdinaryLogs() throws {
        let paths = AppPaths(root: temporaryDirectory())
        try paths.prepare()
        let ordinary = paths.logs.appendingPathComponent("health.log")
        let outside = paths.root.appendingPathComponent("private-fixture.txt")
        let bytes = Data("only in the other fixture\n".utf8)
        try bytes.write(to: outside)
        try Data("engine started\n".utf8).write(to: ordinary)
        try FileManager.default.createSymbolicLink(at: paths.logs.appendingPathComponent("alias.log"), withDestinationURL: outside)
        try FileManager.default.linkItem(at: outside, to: paths.logs.appendingPathComponent("second.log"))
        let text = DiagnosticsExport.text(paths: paths, activity: [], schema: 1, appVersion: "fixture", home: paths.root.path)
        #expect(text.contains("health.log") && text.contains("engine started"))
        #expect(!text.contains("only in the other fixture"))
        #expect(try Data(contentsOf: outside) == bytes)
    }

    @Test func diagnosticsSkipARedirectedLogDirectory() throws {
        let paths = AppPaths(root: temporaryDirectory())
        try paths.prepare()
        let other = paths.root.appendingPathComponent("other", isDirectory: true)
        try FileManager.default.moveItem(at: paths.logs, to: other)
        try Data("other fixture content\n".utf8).write(to: other.appendingPathComponent("ordinary.log"))
        try FileManager.default.createSymbolicLink(at: paths.logs, withDestinationURL: other)
        let text = DiagnosticsExport.text(paths: paths, activity: [], schema: 1, appVersion: "fixture", home: paths.root.path)
        #expect(text.contains("Version: fixture"))
        #expect(!text.contains("other fixture content"))
    }

    @Test func aTailCutInsideACredentialStartsAtTheNextRecord() throws {
        let paths = AppPaths(root: temporaryDirectory())
        try paths.prepare()
        let ordinary = "ready for next step\n"
        let suffix = "trailing fixture phrase\n" + ordinary
        let log = paths.logs.appendingPathComponent("bounded.log")
        try Data(("Earlier\nDEMO_PASSWORD=leading " + suffix).utf8).write(to: log)
        func report(_ limit: Int) -> String {
            DiagnosticsExport.text(paths: paths, activity: [], schema: 1, appVersion: "fixture",
                                   home: paths.root.path, logTailBytes: limit)
        }
        let reportWithPartialRecord = report(suffix.utf8.count)
        #expect(!reportWithPartialRecord.contains("trailing fixture"))
        #expect(reportWithPartialRecord.contains(ordinary))
        #expect(report(ordinary.utf8.count).contains(ordinary))
        #expect(!report(0).contains(ordinary))
    }

    @Test func activityAndDiagnosticsRemoveTheEntireQuotedValue() async throws {
        let root = temporaryDirectory()
        let store = try Store(url: root.appendingPathComponent("events.sqlite"))
        let examples = [
            #"DEMO_PASSWORD="tiny spaces and fixture words" summary=complete"#,
            #"{"access_token":"fixture entry with \"quotes\" and commas, inside","summary":"complete"}"#,
            #"DEMO_TOKEN='single quoted fixture entry' summary=complete"#,
        ]
        for line in examples {
            let event = try await store.log("setup", line)
            #expect(event.text.contains(Redactor.placeholder))
            #expect(!event.text.contains("fixture"))
            #expect(event.text.contains("complete"))
            #expect(Redactor.redact(event.text) == event.text)
            let report = DiagnosticsExport.sanitize(line, home: root.path)
            #expect(!report.contains("fixture") && report.contains("complete"))
        }
        let entries = try await store.activity()
        #expect(entries.count == examples.count)
        #expect(!entries.contains { $0.text.contains("fixture") })
        #expect(Redactor.redact(#"note="ordinary fixture text""#) == #"note="ordinary fixture text""#)
    }

    // SC26-26. Both adapter output paths cap text before redaction. A limit can
    // split the two characters of an escaped quote inside a credential field.
    @Test(arguments: ["\"", "'"])
    func diagnosticsKeepQuotedValuesPrivateAcrossACutEscape(_ quote: String) async throws {
        let root = temporaryDirectory()
        let store = try Store(url: root.appendingPathComponent("activity.sqlite"))
        let prefix = "DEMO_PASSWORD=" + quote + "private fixture words" + "\\"
        let line = String(repeating: " ", count: 4_000 - prefix.count) + prefix + quote + "end" + quote
        let clipped = String(line.prefix(4_000))
        try #require(clipped.last == "\\")
        #expect(!Redactor.redact(line).contains("private fixture"))
        let event = try await store.log("check", clipped)
        #expect(!event.text.contains("private fixture"))
        #expect(event.text.contains(Redactor.placeholder))
        let stored = try await store.activity()
        #expect(!stored.contains { $0.text.contains("private fixture") })
        let report = DiagnosticsExport.sanitize(clipped + "\nnext record", home: root.path)
        #expect(!report.contains("private fixture"))
        #expect(report.contains(Redactor.placeholder) && report.contains("next record"))
    }

    @Test func modelImportRefusesOccupiedStorageWithoutLosingTheExistingItem() async throws {
        let root = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: root), secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        var entry = ModelCatalog.qwen3_4b
        let mine = root.appendingPathComponent("fixture.gguf")
        let bytes = Data("local model fixture".utf8)
        try bytes.write(to: mine)
        entry.sizeBytes = Int64(bytes.count)
        entry.sha256 = try FileHash.sha256(mine)
        let model = entry
        let destination = c.paths.models.appendingPathComponent(model.fileName)
        let note = destination.appendingPathComponent("mine.txt")
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        try Data("preserve existing folder".utf8).write(to: note)
        await #expect(throws: ShadowError.self) { try await c.importModel(model, from: mine) }
        #expect(try await c.installedModels().isEmpty)
        #expect(try await c.selectedModelID() == nil)
        try #require(FileManager.default.fileExists(atPath: note.path))
        #expect(try Data(contentsOf: note) == Data("preserve existing folder".utf8))
        try FileManager.default.moveItem(at: destination, to: root.appendingPathComponent("kept"))
        try await c.importModel(model, from: mine)
        try await c.importModel(model, from: mine)
        #expect(try await c.selectedModelID() == model.id)
        #expect(try await c.installedModels().map(\.id) == [model.id])
        #expect(try Data(contentsOf: destination) == bytes)
        try await c.deleteModel(model.id)
        #expect(try Data(contentsOf: mine) == bytes)
        await c.shutdown()
    }

    @Test func deletingAModelNeverRecursivelyRemovesAReplacementFolder() async throws {
        let root = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: root), secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let model = InstalledModel(id: "m", name: "Test", fileName: "test.gguf", sizeBytes: 4, sha256: "",
                                   license: "", sourceURL: "", contextLength: 4096)
        try await c.store.save(model)
        try await c.setSetting("local_model_id", model.id)
        let folder = c.paths.models.appendingPathComponent(model.fileName)
        let note = folder.appendingPathComponent("mine.txt")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("existing folder".utf8).write(to: note)
        await #expect(throws: ShadowError.self) { try await c.deleteModel(model.id) }
        #expect(try await c.installedModels().map(\.id) == [model.id])
        #expect(try await c.selectedModelID() == model.id)
        #expect(try Data(contentsOf: note) == Data("existing folder".utf8))
        await c.shutdown()
    }
}
