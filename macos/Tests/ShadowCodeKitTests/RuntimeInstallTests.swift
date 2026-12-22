import Foundation
import Testing
@testable import ShadowCodeKit

/// Serves a folder on loopback (the download half of Install, without the network).
final class StaticFiles: @unchecked Sendable {
    let process = Process()
    let base: URL

    init(root: URL) throws {
        let portFile = temporaryDirectory("staticfiles").appendingPathComponent("port")
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-I", Fixtures.directory.appendingPathComponent("static_files.py").path,
                             "--root", root.path, "--port-file", portFile.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        let deadline = Date.now.addingTimeInterval(10)
        var port: String?
        while Date.now < deadline {
            if let text = try? String(contentsOf: portFile, encoding: .utf8), !text.isEmpty { port = text; break }
            Thread.sleep(forTimeInterval: 0.02)
        }
        guard let port else { process.terminate(); throw ShadowError.timeout("the file server didn't start") }
        base = URL(string: "http://127.0.0.1:\(port)")!
    }

    deinit {
        if process.isRunning { process.terminate() }
        var status: Int32 = 0
        _ = waitpid(process.processIdentifier, &status, 0)
    }
}

/// A tiny release: a zip holding a script that answers `--version`.
struct FakeRelease {
    let folder: URL
    let archive: URL
    let release: RuntimeRelease

    init(version: String = "9.8.7", reports: String? = nil, url: URL? = nil) throws {
        folder = temporaryDirectory("fake-release")
        let content = folder.appendingPathComponent("content")
        try FileManager.default.createDirectory(at: content, withIntermediateDirectories: true)
        let program = content.appendingPathComponent("opencode")
        try Data("#!/bin/sh\necho \"opencode v\(reports ?? version)\"\n".utf8).write(to: program)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
        archive = folder.appendingPathComponent("opencode-darwin-arm64.zip")
        let zip = Process()
        zip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        zip.arguments = ["-c", "-k", content.path, archive.path]
        try zip.run()
        var status: Int32 = 0
        _ = waitpid(zip.processIdentifier, &status, 0)  // not waitUntilExit (no run loop here)
        let size = try #require((try FileManager.default.attributesOfItem(atPath: archive.path)[.size] as? NSNumber)?.int64Value)
        release = RuntimeRelease(kind: .opencode, name: "OpenCode", version: version,
                                 url: url ?? URL(string: "http://127.0.0.1:9/opencode-darwin-arm64.zip")!,
                                 fileName: "opencode-darwin-arm64.zip", sizeBytes: size, sha256: try FileHash.sha256(archive),
                                 packaging: .zip, member: "opencode", source: "test")
    }
}

struct RuntimeInstallTests {
    func leftovers(_ runtimes: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: runtimes.path)) ?? []).filter { $0.contains(".partial") || $0.contains(".old") }
    }

    @Test func pinnedReleasesAreOfficialHTTPSAssetsWithChecksums() throws {
        let opencode = try #require(RuntimeInstall.release(for: .opencode))
        #expect(opencode.url.scheme == "https")
        #expect(opencode.url.host == "github.com")
        #expect(opencode.url.path.hasPrefix("/anomalyco/opencode/releases/download/v2.5.1/"))
        for release in RuntimeInstall.pinned.values {
            #expect(release.sha256.count == 64 && release.sha256.allSatisfy(\.isHexDigit), "\(release.name)")
            #expect(release.sizeBytes > 0)
        }
    }

    @Test func installsAMatchingArchiveIntoItsOwnFolder() async throws {
        let fake = try FakeRelease()
        let runtimes = temporaryDirectory("runtimes")
        let program = try await RuntimeInstall.install(fake.release, fromArchive: fake.archive, runtimes: runtimes) { _ in }
        #expect(program == runtimes.appendingPathComponent("opencode/bin/opencode"))
        #expect(FileManager.default.isExecutableFile(atPath: program.path))
        let manifest = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: runtimes.appendingPathComponent("opencode/install.json")))
        #expect(manifest["sha256"].string == fake.release.sha256)
        #expect(leftovers(runtimes).isEmpty)
        #expect(FileManager.default.fileExists(atPath: fake.archive.path), "the person's archive is only read")
        // The adapter finds it there.
        let found = await OpenCodeAdapter(runtimes: runtimes).detect(home: temporaryDirectory("home"))
        #expect(found.executable == program)
    }

    @Test func refusesAnArchiveThatDoesntMatchItsChecksum() async throws {
        let fake = try FakeRelease()
        let runtimes = temporaryDirectory("runtimes")
        var wrong = fake.release
        wrong.sha256 = String(repeating: "0", count: 64)
        await #expect(throws: ShadowError.self) {
            _ = try await RuntimeInstall.install(wrong, fromArchive: fake.archive, runtimes: runtimes) { _ in }
        }
        #expect(!FileManager.default.fileExists(atPath: runtimes.appendingPathComponent("opencode").path))
        #expect(leftovers(runtimes).isEmpty)
    }

    @Test func keepsTheOldInstallWhenTheNewOneDoesntRun() async throws {
        let runtimes = temporaryDirectory("runtimes")
        let good = try FakeRelease()
        let program = try await RuntimeInstall.install(good.release, fromArchive: good.archive, runtimes: runtimes) { _ in }
        let before = try Data(contentsOf: program)
        let lying = try FakeRelease(version: "9.9.9", reports: "1.0.0")
        await #expect(throws: ShadowError.self) {
            _ = try await RuntimeInstall.install(lying.release, fromArchive: lying.archive, runtimes: runtimes) { _ in }
        }
        #expect(try Data(contentsOf: program) == before)
        #expect(leftovers(runtimes).isEmpty)
    }

    private func seed(_ name: String, _ marker: String, in runtimes: URL) throws {
        let folder = runtimes.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(marker.utf8).write(to: folder.appendingPathComponent("marker"))
    }

    private func marker(_ name: String, in runtimes: URL) -> String? {
        try? String(contentsOf: runtimes.appendingPathComponent(name + "/marker"), encoding: .utf8)
    }

    /// SC-058. OpenClaw installs through the same folders.
    @Test(arguments: ["opencode", "openclaw"]) func anInterruptedInstallIsPutRight(kind: String) throws {
        let runtimes = temporaryDirectory("runtimes")
        try seed("\(kind).old-0A1B2C3D", "working", in: runtimes)
        try seed("\(kind).partial-0A1B2C3D", "half", in: runtimes)
        RuntimeInstall.restoreInterrupted(runtimes)
        #expect(marker(kind, in: runtimes) == "working")
        RuntimeInstall.removeLeftovers(runtimes)
        #expect(leftovers(runtimes) == [])

        // A runtime that is present is never replaced.
        try seed("\(kind).old-0A1B2C3D", "older", in: runtimes)
        RuntimeInstall.restoreInterrupted(runtimes)
        RuntimeInstall.removeLeftovers(runtimes)
        #expect(marker(kind, in: runtimes) == "working")
        #expect(leftovers(runtimes) == [])
    }

    @Test func onlyInstallLeftoversAreRemoved() throws {
        let runtimes = temporaryDirectory("runtimes"), elsewhere = temporaryDirectory("elsewhere")
        try seed("kept", "mine", in: elsewhere)
        for name in ["opencode.partial-mine", "notes.partial-0A1B2C3D", "opencode.partial-0A1B2C3D-copy", ".downloads"] { try seed(name, "x", in: runtimes) }
        let link = runtimes.appendingPathComponent("opencode.old-0A1B2C3D")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: elsewhere.appendingPathComponent("kept"))
        RuntimeInstall.restoreInterrupted(runtimes)
        RuntimeInstall.removeLeftovers(runtimes)
        #expect(Set(try FileManager.default.contentsOfDirectory(atPath: runtimes.path)) == ["opencode.partial-mine", "notes.partial-0A1B2C3D", "opencode.partial-0A1B2C3D-copy", ".downloads", "opencode.old-0A1B2C3D"])
        #expect(marker("kept", in: elsewhere) == "mine")
    }

    @Test func aRunningInstallKeepsItsFolderAndTheNextOneCleansUp() async throws {
        let fake = try FakeRelease()
        let runtimes = temporaryDirectory("runtimes")
        try seed("opencode.partial-0A1B2C3D", "half", in: runtimes)
        let program = try await RuntimeInstall.install(fake.release, fromArchive: fake.archive, runtimes: runtimes) { step in
            guard step == .checking else { return }
            RuntimeInstall.restoreInterrupted(runtimes)
            RuntimeInstall.removeLeftovers(runtimes)
        }
        #expect(FileManager.default.isExecutableFile(atPath: program.path))
        #expect(leftovers(runtimes) == [])
    }

    @Test func launchRestoresAnInterruptedInstall() async throws {
        let paths = AppPaths(root: temporaryDirectory("data"))
        try paths.prepare()
        try seed("openclaw.old-0A1B2C3D", "working", in: paths.runtimes)
        try seed("pi.partial-0A1B2C3D", "half", in: paths.runtimes)
        let coordinator = try Coordinator(paths: paths, secrets: MemorySecretStore(), home: temporaryDirectory("home"), llamaServer: nil, adapters: [:])
        _ = try await coordinator.bootstrap()
        #expect(marker("openclaw", in: paths.runtimes) == "working")
        #expect(try await eventually(.seconds(10)) { leftovers(paths.runtimes).isEmpty })
        await coordinator.shutdown()
    }

    @Test func downloadsVerifiesAndInstalls() async throws {
        let staged = try FakeRelease()
        let server = try StaticFiles(root: staged.folder)
        var release = staged.release
        release.url = server.base.appendingPathComponent("opencode-darwin-arm64.zip")
        let runtimes = temporaryDirectory("runtimes")
        let steps = StepLog()
        let program = try await RuntimeInstall.install(release, runtimes: runtimes, downloader: ModelDownloader()) { steps.append($0) }
        #expect(FileManager.default.isExecutableFile(atPath: program.path))
        let seen = steps.values
        #expect(seen.contains(.verifying) && seen.contains(.unpacking) && seen.contains(.checking))
        #expect(((try? FileManager.default.contentsOfDirectory(atPath: runtimes.appendingPathComponent(".downloads").path)) ?? []).isEmpty,
                "the downloaded archive is removed after install")

        // A download that isn't the pinned size installs nothing.
        var wrongSize = release
        wrongSize.sizeBytes += 1
        let other = temporaryDirectory("runtimes")
        await #expect(throws: ShadowError.self) {
            _ = try await RuntimeInstall.install(wrongSize, runtimes: other, downloader: ModelDownloader()) { _ in }
        }
        #expect(!FileManager.default.fileExists(atPath: other.appendingPathComponent("opencode").path))
        _ = server
    }

    @Test func refusesPlainHTTPToAnotherHost() async throws {
        let fake = try FakeRelease(url: URL(string: "http://example.com/opencode-darwin-arm64.zip")!)
        let runtimes = temporaryDirectory("runtimes")
        await #expect(throws: ShadowError.self) {
            _ = try await RuntimeInstall.install(fake.release, runtimes: runtimes, downloader: ModelDownloader()) { _ in }
        }
        #expect(!FileManager.default.fileExists(atPath: runtimes.appendingPathComponent("opencode").path))
    }

    @Test func keepsTheWholeFolderForProgramsThatNeedTheirFiles() async throws {
        // Like Pi's release: a tarball with one folder holding the program and its files.
        let folder = temporaryDirectory("fake-pi-release")
        let content = folder.appendingPathComponent("content/pi")
        try FileManager.default.createDirectory(at: content.appendingPathComponent("assets"), withIntermediateDirectories: true)
        try Data("asset".utf8).write(to: content.appendingPathComponent("assets/data.txt"))
        let program = content.appendingPathComponent("pi")
        try Data("#!/bin/sh\n[ -f \"$(dirname \"$0\")/assets/data.txt\" ] && echo 4.5.6\n".utf8).write(to: program)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
        let archive = folder.appendingPathComponent("pi-darwin-arm64.tar.gz")
        let tar = Process()
        tar.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
        tar.arguments = ["-czf", archive.path, "-C", folder.appendingPathComponent("content").path, "pi"]
        try tar.run()
        var status: Int32 = 0
        _ = waitpid(tar.processIdentifier, &status, 0)
        let size = try #require((try FileManager.default.attributesOfItem(atPath: archive.path)[.size] as? NSNumber)?.int64Value)
        let release = RuntimeRelease(kind: .pi, name: "Pi", version: "4.5.6", url: URL(string: "http://127.0.0.1:9/pi.tar.gz")!,
                                     fileName: "pi-darwin-arm64.tar.gz", sizeBytes: size, sha256: try FileHash.sha256(archive),
                                     packaging: .tarball, member: "pi/pi", keepFolder: "pi", source: "test")
        let runtimes = temporaryDirectory("runtimes")
        let installed = try await RuntimeInstall.install(release, fromArchive: archive, runtimes: runtimes) { _ in }
        #expect(installed == runtimes.appendingPathComponent("pi/pi/pi"))
        #expect(FileManager.default.fileExists(atPath: runtimes.appendingPathComponent("pi/pi/assets/data.txt").path))
        #expect(leftovers(runtimes).isEmpty)
    }

    /// Opt-in: SHADOWCODE_LIVE_GOOSE_TARBALL names a downloaded copy of the pinned goose release.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_GOOSE_TARBALL"] != nil))
    func installsTheRealGooseRelease() async throws {
        let tarball = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_GOOSE_TARBALL"]))
        let release = try #require(RuntimeInstall.release(for: .goose))
        let runtimes = temporaryDirectory("runtimes")
        let program = try await RuntimeInstall.install(release, fromArchive: tarball, runtimes: runtimes) { _ in }
        print("LIVE-RI goose installed=\(program.path)")
        let found = await GooseAdapter(runtimes: runtimes).detect(home: temporaryDirectory("home"))
        #expect(found.state == .ready && found.executable == program)
    }

    /// Opt-in: SHADOWCODE_LIVE_OPENINTERPRETER_TARBALL names a downloaded copy of the pinned
    /// Open Interpreter release. Checks the real archive installs, runs and is found (no network).
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_OPENINTERPRETER_TARBALL"] != nil))
    func installsTheRealOpenInterpreterRelease() async throws {
        let tarball = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_OPENINTERPRETER_TARBALL"]))
        let release = try #require(RuntimeInstall.release(for: .openinterpreter))
        let runtimes = temporaryDirectory("runtimes")
        let started = ContinuousClock.now
        let program = try await RuntimeInstall.install(release, fromArchive: tarball, runtimes: runtimes) { _ in }
        print("LIVE-RI openinterpreter installed=\(program.path) duration=\(ContinuousClock.now - started)")
        let found = await OpenInterpreterAdapter(runtimes: runtimes).detect(home: temporaryDirectory("home"))
        #expect(found.state == .ready && found.executable == program && found.version == "0.0.71")
        try? FileManager.default.removeItem(at: runtimes)
    }

    /// Opt-in: SHADOWCODE_LIVE_PI_TARBALL names a downloaded copy of the pinned Pi release.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_PI_TARBALL"] != nil))
    func installsTheRealPiRelease() async throws {
        let tarball = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_PI_TARBALL"]))
        let release = try #require(RuntimeInstall.release(for: .pi))
        let runtimes = ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_DATA"].map {
            URL(fileURLWithPath: $0).appendingPathComponent("runtime-install-\(UUID().uuidString.prefix(6))")
        } ?? temporaryDirectory("runtimes")
        let started = ContinuousClock.now
        let program = try await RuntimeInstall.install(release, fromArchive: tarball, runtimes: runtimes) { _ in }
        print("LIVE-RI pi installed=\(program.path) duration=\(ContinuousClock.now - started)")
        let found = await PiAdapter(runtimes: runtimes).detect(home: temporaryDirectory("home"))
        #expect(found.state == .ready && found.executable == program && found.version == "1.10.0")
        try? FileManager.default.removeItem(at: runtimes)
    }

    /// Opt-in: SHADOWCODE_LIVE_OPENCODE_ZIP names a downloaded copy of the pinned OpenCode
    /// release. Checks the real archive installs and runs (no network).
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_OPENCODE_ZIP"] != nil))
    func installsTheRealOpenCodeRelease() async throws {
        let zip = URL(fileURLWithPath: try #require(ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_OPENCODE_ZIP"]))
        let release = try #require(RuntimeInstall.release(for: .opencode))
        let runtimes = ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_DATA"].map {
            URL(fileURLWithPath: $0).appendingPathComponent("runtime-install-\(UUID().uuidString.prefix(6))")
        } ?? temporaryDirectory("runtimes")
        let started = ContinuousClock.now
        let program = try await RuntimeInstall.install(release, fromArchive: zip, runtimes: runtimes) { _ in }
        print("LIVE-RI opencode installed=\(program.path) duration=\(ContinuousClock.now - started)")
        let found = await OpenCodeAdapter(runtimes: runtimes).detect(home: temporaryDirectory("home"))
        #expect(found.state == .ready && found.executable == program)
        try? FileManager.default.removeItem(at: runtimes)
    }
}

final class StepLog: @unchecked Sendable {
    private let lock = NSLock()
    private var steps: [RuntimeInstall.Step] = []
    func append(_ step: RuntimeInstall.Step) { lock.withLock { steps.append(step) } }
    var values: [RuntimeInstall.Step] { lock.withLock { steps } }
}

/// All traffic and files stay in this test. Observe the staging file while
/// bytes arrive, so this also catches a return to a system-volume download.
struct DestinationDownloadTests {
    private struct Fixture {
        let input = temporaryDirectory("downloadInput")
        let folder = temporaryDirectory("downloadTarget")
        let bytes = Data(repeating: 0x7a, count: 2_500_000)
        let server: StaticFiles
        let downloader = ModelDownloader()
        let previous = Data("Previous version".utf8)
        var file: URL { folder.appending(path: "example.bin") }

        init() throws {
            try bytes.write(to: input.appending(path: "sample"))
            server = try StaticFiles(root: input)
            try previous.write(to: folder.appending(path: "example.bin"))
        }

        func names() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }

        func run(size: Int? = nil, checksum: String? = nil, source: String = "sample",
                 report: @escaping @Sendable (DownloadProgress) -> Void = { _ in }) async throws -> URL {
            try await downloader.download(id: "test", name: "Fixture", from: server.base.appending(path: source),
                                          fileName: file.lastPathComponent, sizeBytes: Int64(size ?? bytes.count),
                                          sha256: checksum ?? FileHash.sha256(data: bytes), into: folder, progress: report)
        }
    }

    @Test func writesBesideTheDestinationAndReplacesOnlyAfterVerification() async throws {
        let f = try Fixture()
        defer { f.downloader.invalidate() }
        let steps = StepLog()
        let result = try await f.run { update in
            switch update.phase {
            case .downloading:
                let partial = (try? f.names())?.filter { $0.hasSuffix(".partial") } ?? []
                #expect(partial.count == 1)
                if let name = partial.first {
                    let info = try? FileManager.default.attributesOfItem(atPath: f.folder.appending(path: name).path)
                    #expect((info?[.size] as? NSNumber)?.int64Value == update.received)
                }
                steps.append(.downloading(received: update.received, total: update.total))
            case .verifying:
                #expect((try? Data(contentsOf: f.file)) == f.previous)
                steps.append(.verifying)
            case .installed:
                #expect((try? Data(contentsOf: f.file)) == f.bytes)
                steps.append(.checking)
            default: Issue.record("Unexpected progress phase")
            }
        }
        let size = Int64(f.bytes.count)
        #expect(steps.values.suffix(3) == [.downloading(received: size, total: size), .verifying, .checking])
        #expect(result == f.file)
        #expect(try f.names() == ["example.bin"])
        #expect(try Data(contentsOf: f.file) == f.bytes)
    }

    @Test func cancellingDuringTransferOrVerificationKeepsThePreviousVersionAndAllowsRetry() async throws {
        let f = try Fixture()
        defer { f.downloader.invalidate() }
        for phase in [DownloadProgress.Phase.downloading, .verifying] {
            await #expect(throws: ShadowError.cancelled) {
                _ = try await f.run { update in
                    if update.phase == phase { f.downloader.cancel("test") }
                }
            }
            #expect(try f.names() == ["example.bin"])
            #expect(try Data(contentsOf: f.file) == f.previous)
        }
        _ = try await f.run()
        #expect(try Data(contentsOf: f.file) == f.bytes)
    }

    @Test func retryReclaimsOnlyAnInterruptedDownloadForThisDestination() async throws {
        let f = try Fixture()
        defer { f.downloader.invalidate() }
        let unrelated = f.folder.appending(path: ".\(UUID().uuidString).partial")
        try f.previous.write(to: unrelated)
        // Simulate process exit by releasing the descriptor without running
        // finish(). A second destination must survive this retry untouched.
        func interrupted(_ destination: URL) throws -> URL {
            let staging = try DownloadStaging(destination: destination)
            let output = try FileHandle(forWritingTo: staging.file)
            try output.write(contentsOf: f.bytes)
            try output.close()
            return staging.file
        }
        let abandoned = try interrupted(f.file)
        let other = try interrupted(f.folder.appending(path: "other.bin"))
        #expect(try Data(contentsOf: abandoned) == f.bytes)
        _ = try await f.run()
        #expect(!FileManager.default.fileExists(atPath: abandoned.path))
        #expect(try Data(contentsOf: f.file) == f.bytes)
        #expect(try Data(contentsOf: other) == f.bytes)
        #expect(try Data(contentsOf: unrelated) == f.previous)
    }

    @Test func anotherDownloaderCannotReclaimAnActivePartial() async throws {
        let f = try Fixture()
        defer { f.downloader.invalidate() }
        let active = try DownloadStaging(destination: f.file)
        defer { active.finish() }
        let output = try FileHandle(forWritingTo: active.file)
        try output.write(contentsOf: f.bytes)
        try output.close()
        let original = try f.names()
        await #expect(throws: ShadowError.self) { _ = try await f.run() }
        #expect(try f.names() == original)
        #expect(try Data(contentsOf: active.file) == f.bytes)
        #expect(try Data(contentsOf: f.file) == f.previous)
    }

    @Test func retryLeavesAReplacedPartialAlone() async throws {
        let f = try Fixture()
        defer { f.downloader.invalidate() }
        let abandoned = try DownloadStaging(destination: f.file).file
        let moved = f.folder.appending(path: "renamed")
        try FileManager.default.moveItem(at: abandoned, to: moved)
        try f.previous.write(to: abandoned)
        await #expect(throws: ShadowError.self) { _ = try await f.run() }
        #expect(try Data(contentsOf: abandoned) == f.previous)
        #expect(try Data(contentsOf: f.file) == f.previous)
    }

    @Test func interruptedAndMismatchedDownloadsLeaveNoPartialFile() async throws {
        let f = try Fixture()
        defer { f.downloader.invalidate() }
        await #expect(throws: ShadowError.self) { _ = try await f.run(size: f.bytes.count - 1) }
        await #expect(throws: ShadowError.self) { _ = try await f.run(size: f.bytes.count + 1) }
        await #expect(throws: ShadowError.self) { _ = try await f.run(checksum: FileHash.sha256(data: f.previous)) }
        await #expect(throws: ShadowError.self) { _ = try await f.run(source: "missing") }
        #expect(try Data(contentsOf: f.file) == f.previous)
        #expect(try f.names() == ["example.bin"])
    }

    @Test func cancellationCannotBeLostToADuplicateRequest() async throws {
        let f = try Fixture()
        defer { f.downloader.invalidate() }
        let (ready, signal) = AsyncStream<Void>.makeStream()
        let release = DispatchSemaphore(value: 0)
        let transfer = Task {
            defer { signal.finish() }
            return try await f.run { update in
                guard update.phase == .verifying else { return }
                signal.yield()
                if release.wait(timeout: .now() + 5) != .success { Issue.record("The duplicate stalled") }
            }
        }
        var iterator = ready.makeAsyncIterator()
        guard await iterator.next() != nil else {
            _ = try await transfer.value
            Issue.record("The transfer finished without reporting verification")
            return
        }
        do {
            _ = try await f.run()
            Issue.record("The active transfer was replaced")
        } catch ShadowError.conflict { }
        catch { Issue.record("Unexpected duplicate result: \(error)") }
        transfer.cancel()
        release.signal()
        await #expect(throws: ShadowError.cancelled) { _ = try await transfer.value }
        #expect(try Data(contentsOf: f.file) == f.previous)
        #expect(try f.names() == ["example.bin"])
    }

    @Test func shutdownDuringDownloadReleasesTheFileAndRefusesLaterRequests() async throws {
        let f = try Fixture()
        await #expect(throws: ShadowError.cancelled) {
            _ = try await f.run { update in
                if update.phase == .downloading { f.downloader.invalidate() }
            }
        }
        await #expect(throws: ShadowError.cancelled) { _ = try await f.run() }
        #expect(try Data(contentsOf: f.file) == f.previous)
        #expect(try f.names() == ["example.bin"])
    }

    @Test func replacementFailureKeepsAnExistingFolderAndItsContents() async throws {
        let f = try Fixture()
        defer { f.downloader.invalidate() }
        let fm = FileManager.default
        try fm.removeItem(at: f.file)
        try fm.createDirectory(at: f.file, withIntermediateDirectories: false)
        let marker = f.file.appending(path: "keep")
        try f.previous.write(to: marker)
        await #expect(throws: POSIXError.self) { _ = try await f.run() }
        #expect(try Data(contentsOf: marker) == f.previous)
        #expect(try f.names() == ["example.bin"])
    }
}

/// Opt in with SHADOWCODE_BENCH=1. The server, file and room are disposable.
/// Sending and installation must both complete. Timing depends on the two volumes.
struct DownloadQueueBenchmark {
    @Test(.enabled(if: QueueFillBenchmark.enabled)) func sendDuringLocalDownload() async throws {
        let source = temporaryDirectory("localTransfer")
        let input = source.appending(path: "sample")
        let block = Data(repeating: 0x57, count: 1 << 20)
        try block.write(to: input)
        let file = try FileHandle(forWritingTo: input)
        try file.seekToEnd()
        for _ in 1..<64 { try file.write(contentsOf: block) }
        try file.close()
        let checksum = try FileHash.sha256(input)
        let server = try StaticFiles(root: source)
        defer { withExtendedLifetime(server) {} }
        let setup = try await CoordinatorTests().make(paused: true)
        do {
            try await measure(setup, url: server.base.appending(path: "sample"), checksum: checksum)
        } catch {
            await setup.coordinator.shutdown()
            throw error
        }
        await setup.coordinator.shutdown()
    }

    private func measure(_ setup: CoordinatorTests.Setup, url: URL, checksum: String) async throws {
        let c = setup.coordinator
        let folder = temporaryDirectory("transferDestination")
        let downloader = ModelDownloader()
        defer { downloader.invalidate() }
        let steps = StepLog()
        let (started, first) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let start = ContinuousClock.now
        let bytes: Int64 = 64 << 20
        let transfer = Task {
            defer { first.finish() }
            let result = try await downloader.download(id: "fixture", name: "File", from: url, fileName: "sample",
                                                       sizeBytes: bytes, sha256: checksum, into: folder) { progress in
                if progress.phase == .downloading {
                    steps.append(.downloading(received: progress.received, total: progress.total))
                    first.yield()
                }
            }
            return (result, ContinuousClock.now)
        }
        defer { transfer.cancel() }
        var events = started.makeAsyncIterator()
        _ = await events.next()
        var stops: [ContinuousClock.Instant] = []
        var latencies: [Double] = []
        let bodies = (1...230).map { "Interleaved \($0)" }
        for body in bodies {
            let before = ContinuousClock.now
            _ = try await c.send(body, roomID: setup.room.id)
            let end = ContinuousClock.now
            stops.append(end)
            latencies.append(before.duration(to: end) / .milliseconds(1))
        }
        let (result, done) = try await transfer.value
        let counts = steps.values.compactMap { step -> Int64? in
            if case .downloading(let n, let total) = step, total == bytes { return n }
            return nil
        }
        #expect(counts.count == steps.values.count && counts.last == bytes)
        #expect(zip(counts, counts.dropFirst()).allSatisfy { $0 < $1 })
        #expect(try FileHash.sha256(result) == checksum)
        #expect(try await c.messages(roomID: setup.room.id).map(\.body) == bodies)
        let tasks = try await c.tasks(roomID: setup.room.id)
        #expect(tasks.count == bodies.count && tasks.allSatisfy { $0.state == .paused && $0.dispatchedAt == nil })
        let elapsed = start.duration(to: done) / .milliseconds(1)
        let sorted = latencies.sorted()
        print("DOWNLOAD-QUEUE bytes=\(bytes) callbacks=\(counts.count) ms=\(elapsed) sends=\(sorted.count) " +
              "earlier=\(stops.filter { $0 < done }.count) p95=\(sorted[218]) max=\(sorted.last ?? 0) " +
              "over50=\(sorted.filter { $0 > 50 }.count)")
    }
}
