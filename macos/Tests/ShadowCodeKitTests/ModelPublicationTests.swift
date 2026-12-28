import Darwin
import Foundation
import Testing
@testable import ShadowCodeKit

@Suite(.serialized) struct ModelPublicationTests {
    private func coordinator(in root: URL) throws -> Coordinator {
        try Coordinator(paths: AppPaths(root: root), secrets: MemorySecretStore(), home: root,
                        llamaServer: nil, adapters: [:])
    }

    private func catalog(_ bytes: Data, from url: URL? = nil) -> CatalogModel {
        var model = ModelCatalog.qwen3_4b
        model.fileName = "fixture.gguf"
        model.sizeBytes = Int64(bytes.count)
        model.sha256 = FileHash.sha256(data: bytes)
        if let url { model.downloadURL = url }
        return model
    }

    private func checkUnregistered(_ c: Coordinator, _ model: CatalogModel) async throws {
        let reader = try Store(reading: c.store)
        #expect(try await reader.installedModels().isEmpty)
        #expect(try await reader.setting("local_model_id") == nil)
        #expect(try await reader.setting("local_model_file.v1." + model.id) == nil)
    }

    // A second writer holds the transaction open. The prepared link proves
    // the checksum has finished while publication is still blocked.
    @Test(arguments: ["replacement", "identical", "rewrite", "retarget"])
    func importRechecksTheHashedFileOnTheWriter(_ change: String) async throws {
        let root = temporaryDirectory()
        let c = try coordinator(in: root)
        let original = Data("AAAA".utf8)
        let other = change == "identical" ? original : Data("BBBB".utf8)
        let model = catalog(original)
        let file = root.appendingPathComponent("source")
        let kept = root.appendingPathComponent("kept")
        let selected = root.appendingPathComponent("chosen.gguf")
        let fm = FileManager.default
        try original.write(to: file)
        try fm.createSymbolicLink(at: selected, withDestinationURL: file)
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.execute("BEGIN IMMEDIATE")
        let importing = Task { try await c.importModel(model, from: selected) }
        do {
            let prepared = try await eventually(.seconds(3)) {
                try fm.contentsOfDirectory(atPath: c.paths.models.path).contains { $0.hasPrefix(".shadowcode-model-") }
            }
            try #require(prepared)
            switch change {
            case "rewrite":
                let writer = try FileHandle(forWritingTo: file)
                try writer.write(contentsOf: other)
                try writer.close()
            case "retarget":
                try other.write(to: kept)
                try fm.moveItem(at: selected, to: root.appendingPathComponent("first-link"))
                try fm.createSymbolicLink(at: selected, withDestinationURL: kept)
            default:
                try fm.moveItem(at: file, to: kept)
                try other.write(to: file, options: .withoutOverwriting)
            }
            try db.execute("ROLLBACK")
        } catch {
            try? db.execute("ROLLBACK")
            _ = await importing.result
            await c.shutdown()
            throw error
        }
        await #expect(throws: ShadowError.self) { try await importing.value }
        try await checkUnregistered(c, model)
        #expect(try fm.contentsOfDirectory(atPath: c.paths.models.path).isEmpty)
        #expect(try Data(contentsOf: selected) == other)
        if change != "rewrite" {
            #expect(try Data(contentsOf: change == "retarget" ? file : kept) == original)
        }
        // A fresh choice of the current file succeeds. Deletion removes only the link.
        try await c.importModel(catalog(other), from: selected)
        try await c.deleteModel(model.id)
        #expect(try Data(contentsOf: selected) == other)
        await c.shutdown()
    }

    @Test(arguments: ["arrival", "replacement", "identical", "rewrite", "removed", "link"])
    func downloadBindsTheOriginalDestination(_ change: String) async throws {
        let root = temporaryDirectory()
        let folder = temporaryDirectory()
        let bytes = Data("GGUF".utf8), previous = Data("AAAA".utf8)
        let other = change == "identical" ? previous : Data("BBBB".utf8)
        try bytes.write(to: root.appendingPathComponent("sample"))
        let server = try StaticFiles(root: root)
        let downloader = ModelDownloader()
        defer { downloader.invalidate(); withExtendedLifetime(server) {} }
        let model = catalog(bytes, from: server.base.appending(path: "sample"))
        let target = folder.appendingPathComponent(model.fileName)
        let kept = root.appendingPathComponent("kept")
        let document = root.appendingPathComponent("document")
        let fm = FileManager.default
        if change != "arrival" { try previous.write(to: target) }
        try other.write(to: document)
        let log = StepLog()
        await #expect(throws: ShadowError.self) {
            _ = try await downloader.download(id: model.id, name: model.name, from: model.downloadURL,
                                              fileName: model.fileName, sizeBytes: model.sizeBytes,
                                              sha256: model.sha256, into: folder) { update in
                if update.phase == .installed { Issue.record("A conflicting download reported installation") }
                guard update.phase == .verifying else { return }
                do {
                    if change == "rewrite" {
                        let writer = try FileHandle(forWritingTo: target)
                        try writer.write(contentsOf: other)
                        try writer.close()
                    } else {
                        if change != "arrival" { try FileManager.default.moveItem(at: target, to: kept) }
                        if change == "link" {
                            try FileManager.default.createSymbolicLink(at: target, withDestinationURL: document)
                        } else if change != "removed" {
                            try other.write(to: target, options: .withoutOverwriting)
                        }
                    }
                    log.append(.verifying)
                } catch { Issue.record("Couldn’t stage a competing save. \(error)") }
            }
        }
        #expect(log.values == [.verifying])
        #expect(try fm.contentsOfDirectory(atPath: folder.path) == (change == "removed" ? [] : [model.fileName]))
        if change != "removed" { #expect(try Data(contentsOf: target) == other) }
        if change != "arrival", change != "rewrite" { #expect(try Data(contentsOf: kept) == previous) }
        if change == "link" { #expect(try fm.destinationOfSymbolicLink(atPath: target.path) == document.path) }
        #expect(try Data(contentsOf: document) == other)
    }

    @Test(arguments: [DownloadProgress.Phase.verifying, .installed])
    func aLateDocumentCannotBecomeARegisteredDownloadOrBeLostOnRetry(_ phase: DownloadProgress.Phase) async throws {
        let root = temporaryDirectory()
        let c = try coordinator(in: root)
        let bytes = Data("GGUF".utf8), document = Data("mine".utf8)
        try bytes.write(to: root.appendingPathComponent("sample"))
        let server = try StaticFiles(root: root)
        defer { withExtendedLifetime(server) {} }
        let model = catalog(bytes, from: server.base.appending(path: "sample"))
        let target = c.paths.models.appendingPathComponent(model.fileName)
        let kept = root.appendingPathComponent("kept")
        let log = StepLog()
        await #expect(throws: ShadowError.self) {
            try await c.download(model, consented: true) { update in
                guard update.phase == phase else { return }
                do {
                    if phase == .installed { try FileManager.default.moveItem(at: target, to: kept) }
                    try document.write(to: target, options: .withoutOverwriting)
                    log.append(.checking)
                } catch { Issue.record("Couldn’t stage a competing save. \(error)") }
            }
        }
        #expect(log.values == [.checking])
        #expect(try Data(contentsOf: target) == document)
        if phase == .installed { #expect(try Data(contentsOf: kept) == bytes) }
        try await checkUnregistered(c, model)
        await #expect(throws: ShadowError.self) { try await c.download(model, consented: true) }
        #expect(try Data(contentsOf: target) == document)
        try await checkUnregistered(c, model)
        try FileManager.default.moveItem(at: target, to: root.appendingPathComponent("recovered"))
        try await c.download(model, consented: true)
        #expect(try await c.selectedModelID() == model.id)
        #expect(try Data(contentsOf: target) == bytes)
        await c.shutdown()
    }

    @Test func reuseNeverConvertsAnImportedFileIntoADeletableDownload() async throws {
        let root = temporaryDirectory()
        let c = try coordinator(in: root)
        let bytes = Data("GGUF".utf8)
        try bytes.write(to: root.appendingPathComponent("sample"))
        let server = try StaticFiles(root: root)
        defer { withExtendedLifetime(server) {} }
        let model = catalog(bytes, from: server.base.appending(path: "sample"))
        let target = c.paths.models.appendingPathComponent(model.fileName)
        try bytes.write(to: target)
        try await c.importModel(model, from: target)
        let before = try ModelEntry.read(AT_FDCWD, target.path)
        try await c.download(model, consented: true)
        #expect(try ModelEntry.read(AT_FDCWD, target.path) == before)
        try await c.deleteModel(model.id)
        #expect(try Data(contentsOf: target) == bytes)
        await c.shutdown()
    }

    @Test(arguments: ["delete", "update"])
    func aSameSizeEditWithRestoredTimestampSurvivesRelaunch(_ operation: String) async throws {
        let root = temporaryDirectory()
        let c = try coordinator(in: root)
        let sample = root.appendingPathComponent("sample")
        let bytes = Data("GGUF".utf8)
        try bytes.write(to: sample)
        let server = try StaticFiles(root: root)
        defer { withExtendedLifetime(server) {} }
        let model = catalog(bytes, from: server.base.appending(path: "sample"))
        let target = c.paths.models.appendingPathComponent(model.fileName)
        try await c.download(model, consented: true)
        await c.shutdown()

        let before = try #require(try ModelEntry.read(AT_FDCWD, target.path))
        let document = Array("mine".utf8)
        do {
            let fd = open(target.path, O_WRONLY | O_CLOEXEC | O_NOFOLLOW)
            try #require(fd >= 0)
            defer { close(fd) }
            var info = stat()
            try #require(fstat(fd, &info) == 0)
            try #require(pwrite(fd, document, document.count, 0) == document.count)
            try #require(futimens(fd, [info.st_atimespec, info.st_mtimespec]) == 0)
        }
        let after = try #require(try ModelEntry.read(AT_FDCWD, target.path))
        try #require(before.identity == after.identity)
        try #require(before != after)
        let reopened = try coordinator(in: root)
        if operation == "delete" {
            await #expect(throws: ShadowError.self) { try await reopened.deleteModel(model.id) }
        } else {
            await #expect(throws: ShadowError.self) { try await reopened.download(model, consented: true) }
        }
        #expect(try await reopened.selectedModelID() == model.id)
        #expect(try Data(contentsOf: target) == Data(document))
        await reopened.shutdown()
    }

    @Test func aVerifiedDownloadCanStillBeUpdated() async throws {
        let root = temporaryDirectory()
        let c = try coordinator(in: root)
        let first = Data("AAAA".utf8), next = Data("BBBB".utf8)
        let sample = root.appendingPathComponent("sample")
        try first.write(to: sample)
        let server = try StaticFiles(root: root)
        defer { withExtendedLifetime(server) {} }
        let url = server.base.appending(path: "sample")
        let original = catalog(first, from: url)
        let target = c.paths.models.appendingPathComponent(original.fileName)
        try await c.download(original, consented: true)
        try next.write(to: sample)
        try await c.download(catalog(next, from: url), consented: true)
        #expect(try Data(contentsOf: target) == next)
        #expect(try await c.installedModels().first?.sha256 == FileHash.sha256(data: next))
        try await c.deleteModel(original.id)
        #expect(!FileManager.default.fileExists(atPath: target.path))
        await c.shutdown()
    }
}
