import Darwin
import Foundation

/// One official release of an agent ShadowCode can install into its own data folder: the
/// publisher's own download, with the size and SHA-256 the publisher lists for it.
public struct RuntimeRelease: Sendable, Equatable {
    public enum Packaging: Sendable, Equatable {
        case zip, tarball
        /// A Python wheel installed into its own venv (`venv/`) by that Python minor version,
        /// with every dependency pinned by version and SHA-256 (`requirements`, pip
        /// `--require-hashes` format, without the wheel itself).
        case pythonWheel(python: String, requirements: String)
    }

    public var kind: AgentKind
    public var name: String
    public var version: String
    /// The publisher's release asset (HTTPS; loopback HTTP only in tests).
    public var url: URL
    public var fileName: String
    public var sizeBytes: Int64
    public var sha256: String
    public var packaging: Packaging
    /// The program inside the archive, relative to its root; for a Python wheel, the
    /// distribution name whose installed version is checked.
    public var member: String
    /// A folder of the archive to keep whole (the program loads files next to it), or nil to
    /// keep only the program.
    public var keepFolder: String?
    /// Where the numbers come from, in words the person can check.
    public var source: String

    public init(kind: AgentKind, name: String, version: String, url: URL, fileName: String, sizeBytes: Int64, sha256: String,
                packaging: Packaging, member: String, keepFolder: String? = nil, source: String) {
        self.kind = kind; self.name = name; self.version = version; self.url = url; self.fileName = fileName
        self.sizeBytes = sizeBytes; self.sha256 = sha256; self.packaging = packaging; self.member = member
        self.keepFolder = keepFolder; self.source = source
    }

    /// The program's file name.
    public var program: String { (member as NSString).lastPathComponent }
    /// Where the program sits under `Runtimes/<kind>` once installed: `bin/<program>`, or its
    /// place inside the kept folder.
    public var installedProgram: String {
        if case .pythonWheel = packaging { return "venv/bin/python" }
        return keepFolder == nil ? "bin/\(program)" : member
    }
}

/// Installs an agent's official release into `<data>/Runtimes/<kind>/bin`, only after the
/// person clicks Install (or chooses their own copy of the same archive). Nothing runs until
/// the archive matches its pinned size and checksum; the old install is replaced only after
/// the new one unpacks and answers `--version`.
public enum RuntimeInstall {
    /// Releases checked against the publisher's own checksums when they were pinned.
    public static let pinned: [AgentKind: RuntimeRelease] = [
        .opencode: RuntimeRelease(
            kind: .opencode, name: "OpenCode", version: "2.5.1",
            url: URL(string: "https://github.com/anomalyco/opencode/releases/download/v2.5.1/opencode-darwin-arm64.zip")!,
            fileName: "opencode-darwin-arm64.zip", sizeBytes: 118_286_994,
            sha256: "f24bb17c7176a9064827b5098d953583aed4df89b01432ae99abfe3e6068e5ca",
            packaging: .zip, member: "opencode",
            source: "OpenCode's v2.5.1 GitHub release (github.com/anomalyco/opencode); the checksum matches the release's SHA256SUMS and GitHub's digest."),
        .pi: RuntimeRelease(
            kind: .pi, name: "Pi", version: "1.10.0",
            url: URL(string: "https://github.com/earendil-works/pi/releases/download/v1.10.0/pi-darwin-arm64.tar.gz")!,
            fileName: "pi-darwin-arm64.tar.gz", sizeBytes: 48_220_918,
            sha256: "f62b267c3f5a47b5cf2c560f883b599f530be1729e5a33b4df4769e9b32b1f8f",
            packaging: .tarball, member: "pi/pi", keepFolder: "pi",
            source: "Pi's v1.10.0 GitHub release (github.com/earendil-works/pi); the checksum matches the release's SHA256SUMS and GitHub's digest."),
        .goose: RuntimeRelease(
            kind: .goose, name: "goose", version: "1.63.0",
            url: URL(string: "https://github.com/aaif-goose/goose/releases/download/v1.63.0/goose-acp-aarch64-apple-darwin.tar.gz")!,
            fileName: "goose-acp-aarch64-apple-darwin.tar.gz", sizeBytes: 9_167_276,
            sha256: "08586c0d50e03a02f62bd18dee885fe7cb06b21ba4d94887fccc6891986d8783",
            packaging: .tarball, member: "goose-acp",
            source: "goose's v1.63.0 GitHub release (github.com/aaif-goose/goose), the goose-acp server; the checksum matches GitHub's digest."),
        .openinterpreter: RuntimeRelease(
            kind: .openinterpreter, name: "Open Interpreter", version: "0.0.71",
            url: URL(string: "https://github.com/openinterpreter/openinterpreter/releases/download/rust-v0.0.71/codex-aarch64-apple-darwin.tar.gz")!,
            fileName: "codex-aarch64-apple-darwin.tar.gz", sizeBytes: 98_886_638,
            sha256: "1c5dcc6fc5cf5296f8629ddc3b40daa1b5c39aab5e09f5df5e6116930ad83327",
            packaging: .tarball, member: "codex-aarch64-apple-darwin",
            source: "Open Interpreter's rust-v0.0.71 GitHub release (github.com/openinterpreter/openinterpreter); the checksum matches GitHub's digest."),
        .nanobot: RuntimeRelease(
            kind: .nanobot, name: "nanobot", version: "0.5.1",
            url: URL(string: "https://github.com/HKUDS/nanobot/releases/download/v0.5.1/nanobot_ai-0.5.1-py3-none-macosx_13_0_arm64.whl")!,
            fileName: "nanobot_ai-0.5.1-py3-none-macosx_13_0_arm64.whl", sizeBytes: 42_588_952,
            sha256: "b76cfd88f9a3119a12cd25d8f45bf09092afe3a7d42ecf452a70dc278e82eee0",
            packaging: .pythonWheel(python: "3.15", requirements: NanobotLock.requirements), member: "nanobot-ai",
            source: "nanobot's v0.5.1 GitHub release (github.com/HKUDS/nanobot), the macOS arm64 wheel; the checksum matches GitHub's digest. Its 108 Python packages are pinned by version and SHA-256."),
    ]

    public static func release(for kind: AgentKind) -> RuntimeRelease? { pinned[kind] }

    public static func root(_ kind: AgentKind, runtimes: URL) -> URL { runtimes.appendingPathComponent(kind.rawValue, isDirectory: true) }

    public enum Step: Sendable, Equatable {
        case downloading(received: Int64, total: Int64)
        case verifying
        case unpacking
        case checking
    }

    /// Downloads the release, then installs it.
    public static func install(_ release: RuntimeRelease, runtimes: URL, downloader: ModelDownloader,
                               progress: @escaping @Sendable (Step) -> Void) async throws -> URL {
        let downloads = runtimes.appendingPathComponent(".downloads", isDirectory: true)
        let archive = try await downloader.download(id: "runtime-\(release.kind.rawValue)", name: release.name, from: release.url,
                                                    fileName: release.fileName, sizeBytes: release.sizeBytes, sha256: release.sha256,
                                                    into: downloads) { update in
            switch update.phase {
            case .downloading: progress(.downloading(received: update.received, total: update.total))
            case .verifying: progress(.verifying)
            default: break
            }
        }
        defer { try? FileManager.default.removeItem(at: archive) }
        return try await place(archive, release, runtimes: runtimes, progress: progress)
    }

    static func place(_ archive: URL, _ release: RuntimeRelease, runtimes: URL,
                      progress: @escaping @Sendable (Step) -> Void) async throws -> URL {
        if case .pythonWheel(let python, let requirements) = release.packaging {
            return try await installWheel(archive, release, python: python, requirements: requirements, runtimes: runtimes, progress: progress)
        }
        return try await unpack(archive, release, runtimes: runtimes, progress: progress)
    }

    /// Installs from a copy of the same archive the person already has. It's only read, and
    /// it must match the pinned size and checksum exactly.
    public static func install(_ release: RuntimeRelease, fromArchive archive: URL, runtimes: URL,
                               progress: @escaping @Sendable (Step) -> Void) async throws -> URL {
        progress(.verifying)
        let size = (try? FileManager.default.attributesOfItem(atPath: archive.path)[.size] as? NSNumber)?.int64Value
        guard size == release.sizeBytes else {
            throw ShadowError.unavailable(reason: "That file isn't \(release.fileName) for \(release.name) \(release.version) (its size doesn't match).",
                                          nextStep: "Choose the \(release.fileName) from \(release.name)'s official release.")
        }
        let digest = try await Task.detached(priority: .userInitiated) { try FileHash.sha256(archive) }.value
        guard digest == release.sha256 else {
            throw ShadowError.unavailable(reason: "That file doesn't match \(release.name) \(release.version)'s published checksum, so ShadowCode won't use it.",
                                          nextStep: "Don't use this file; download the official release again.")
        }
        return try await place(archive, release, runtimes: runtimes, progress: progress)
    }

    static func unpack(_ archive: URL, _ release: RuntimeRelease, runtimes: URL,
                       progress: @escaping @Sendable (Step) -> Void) async throws -> URL {
        let manager = FileManager.default
        let (staging, lock) = try makeStaging(release.kind, runtimes: runtimes)
        defer { withExtendedLifetime(lock) {} }
        let unpacked = staging.appendingPathComponent("unpacked", isDirectory: true)
        try manager.createDirectory(at: unpacked, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        do {
            progress(.unpacking)
            try await run(release.packaging == .zip
                          ? ("/usr/bin/ditto", ["-x", "-k", "--noqtn", archive.path, unpacked.path])
                          : ("/usr/bin/tar", ["-x", "--no-same-owner", "-f", archive.path, "-C", unpacked.path]),
                          what: "Unpacking \(release.fileName)")
            let member = unpacked.appendingPathComponent(release.member)
            // The program must be a regular file inside the archive, not a link out of it.
            let values = try? member.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            guard values?.isRegularFile == true, values?.isSymbolicLink != true,
                  member.standardizedFileURL.path.hasPrefix(unpacked.standardizedFileURL.path + "/") else {
                throw ShadowError.processFailed("\(release.fileName) didn't contain \(release.member) as expected. Nothing was installed.")
            }
            let program = staging.appendingPathComponent(release.installedProgram)
            if let folder = release.keepFolder {
                let kept = unpacked.appendingPathComponent(folder, isDirectory: true)
                guard kept.standardizedFileURL.path.hasPrefix(unpacked.standardizedFileURL.path + "/"),
                      (try? kept.resourceValues(forKeys: [.isSymbolicLinkKey]))?.isSymbolicLink != true else {
                    throw ShadowError.processFailed("\(release.fileName) didn't unpack as expected. Nothing was installed.")
                }
                try manager.moveItem(at: kept, to: staging.appendingPathComponent(folder, isDirectory: true))
            } else {
                try manager.createDirectory(at: program.deletingLastPathComponent(), withIntermediateDirectories: true)
                try manager.moveItem(at: member, to: program)
            }
            try manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
            try? manager.removeItem(at: unpacked)

            progress(.checking)
            let home = staging.appendingPathComponent("check-home", isDirectory: true)
            try manager.createDirectory(at: home, withIntermediateDirectories: true)
            let version = await ExecutableSearch.output(program, ["--version"],
                                                        environment: ["PATH": "/usr/bin:/bin", "HOME": home.path, "NO_COLOR": "1"],
                                                        timeout: .seconds(20))
            try? manager.removeItem(at: home)
            guard let version, version.contains(release.version) else {
                throw ShadowError.processFailed("The unpacked \(release.name) didn't report version \(release.version). Nothing was installed.")
            }
            let manifest: JSONValue = ["name": .string(release.name), "version": .string(release.version), "url": .string(release.url.absoluteString),
                                       "sha256": .string(release.sha256), "installedAt": .string(ISO8601DateFormatter().string(from: .now))]
            try manifest.encoded().write(to: staging.appendingPathComponent("install.json"))

            let destination = root(release.kind, runtimes: runtimes)
            try Self.commitDirectory(staging: staging, to: destination, backupPrefix: release.kind.rawValue)
            return destination.appendingPathComponent(release.installedProgram)
        } catch {
            try? manager.removeItem(at: staging)
            throw error
        }
    }

    /// Python installs ShadowCode looks in for a given minor version (`3.15`): Homebrew, the
    /// python.org framework, then the person's PATH. Never one it would have to download.
    static func findPython(_ minor: String, path: String? = ProcessInfo.processInfo.environment["PATH"],
                           extra: [String] = []) async -> URL? {
        var candidates = extra.map { URL(fileURLWithPath: $0) }
        candidates += ["/opt/homebrew/bin", "/usr/local/bin", "/Library/Frameworks/Python.framework/Versions/\(minor)/bin"]
            .map { URL(fileURLWithPath: $0).appendingPathComponent("python\(minor)") }
        candidates += (path ?? "").split(separator: ":").map { URL(fileURLWithPath: String($0)).appendingPathComponent("python\(minor)") }
        var seen = Set<String>()
        for candidate in candidates where seen.insert(candidate.path).inserted && FileManager.default.isExecutableFile(atPath: candidate.path) {
            let version = await ExecutableSearch.output(candidate, ["-I", "-c", "import sys; print('%d.%d' % sys.version_info[:2])"],
                                                        environment: ["PATH": "/usr/bin:/bin"], timeout: .seconds(10))
            if version?.trimmingCharacters(in: .whitespacesAndNewlines) == minor { return candidate }
        }
        return nil
    }

    /// The wheel goes into `<kind>/venv`, built by the pinned Python minor version; pip
    /// installs only the locked files (`--require-hashes --no-deps --only-binary=:all:`) from
    /// PyPI, ignoring any pip configuration of the person's. Checked by importing the package's
    /// version before it replaces an old install.
    static func installWheel(_ wheel: URL, _ release: RuntimeRelease, python minor: String, requirements: String, runtimes: URL,
                             pythonOverride: URL? = nil, progress: @escaping @Sendable (Step) -> Void) async throws -> URL {
        var found = pythonOverride
        if found == nil { found = await findPython(minor) }
        guard let python = found else {
            throw ShadowError.unavailable(reason: "\(release.name) needs Python \(minor), which isn't on this Mac.",
                                          nextStep: "Install Python \(minor) (python.org or Homebrew), then choose Install again.")
        }
        let manager = FileManager.default
        let (staging, lock) = try makeStaging(release.kind, runtimes: runtimes)
        defer { withExtendedLifetime(lock) {} }
        let work = staging.appendingPathComponent("work", isDirectory: true)
        try manager.createDirectory(at: work, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        do {
            progress(.unpacking)
            let copied = work.appendingPathComponent(release.fileName)
            try manager.copyItem(at: wheel, to: copied)
            let lock = requirements.trimmingCharacters(in: .whitespacesAndNewlines)
                + "\n\(copied.path) --hash=sha256:\(release.sha256)\n"
            let lockFile = work.appendingPathComponent("requirements.lock")
            try Data(lock.utf8).write(to: lockFile)
            let venv = staging.appendingPathComponent("venv", isDirectory: true)
            let environment = ["PATH": "/usr/bin:/bin", "LANG": "en_US.UTF-8", "HOME": work.path,
                               "PIP_CONFIG_FILE": "/dev/null", "PIP_DISABLE_PIP_VERSION_CHECK": "1", "PIP_NO_INPUT": "1",
                               "PIP_CACHE_DIR": work.appendingPathComponent("cache").path]
            try await run((python.path, ["-I", "-m", "venv", venv.path]), environment: environment, what: "Creating \(release.name)'s Python environment")
            let venvPython = venv.appendingPathComponent("bin/python")
            try await run((venvPython.path, ["-I", "-m", "pip", "install", "--isolated", "--require-hashes", "--no-deps", "--only-binary=:all:",
                                             "--index-url", "https://pypi.org/simple", "-r", lockFile.path]),
                          environment: environment, what: "Installing \(release.name) and its locked packages", timeout: .seconds(1_200))
            try? manager.removeItem(at: work)

            progress(.checking)
            let version = await ExecutableSearch.output(venvPython, ["-I", "-c", "import importlib.metadata as m; print(m.version('\(release.member)'))"],
                                                        environment: ["PATH": "/usr/bin:/bin", "HOME": staging.path], timeout: .seconds(30))
            guard version?.trimmingCharacters(in: .whitespacesAndNewlines) == release.version else {
                throw ShadowError.processFailed("The installed \(release.name) didn't report version \(release.version). Nothing was installed.")
            }
            let manifest: JSONValue = ["name": .string(release.name), "version": .string(release.version), "url": .string(release.url.absoluteString),
                                       "sha256": .string(release.sha256), "python": .string(minor),
                                       "installedAt": .string(ISO8601DateFormatter().string(from: .now))]
            try manifest.encoded().write(to: staging.appendingPathComponent("install.json"))
            let destination = root(release.kind, runtimes: runtimes)
            try Self.commitDirectory(staging: staging, to: destination, backupPrefix: release.kind.rawValue)
            return destination.appendingPathComponent(release.installedProgram)
        } catch {
            try? manager.removeItem(at: staging)
            throw error
        }
    }

    /// Swaps a staged runtime directory into `destination`, keeping any prior working
    /// installation intact and rolling it back if moving `staging` into place fails.
    static func commitDirectory(staging: URL, to destination: URL, backupPrefix: String,
                                move: (URL, URL) throws -> Void = FileManager.default.moveItem(at:to:)) throws {
        let manager = FileManager.default
        // Cleanup must not see the moment between the two moves.
        let lock = FolderLock.take(destination.deletingLastPathComponent(), wait: true)
        defer { withExtendedLifetime(lock) {} }
        var backup: URL?
        if manager.fileExists(atPath: destination.path) {
            let old = destination.deletingLastPathComponent()
                .appendingPathComponent("\(backupPrefix).old-\(UUID().uuidString.prefix(8))")
            try move(destination, old)
            backup = old
        }
        do {
            try move(staging, destination)
        } catch {
            if let backup { try? move(backup, destination) }
            throw error
        }
        if let backup { try? manager.removeItem(at: backup) }
    }

    // MARK: Interrupted installs

    /// A lock on a folder. The system releases it when the process ends, even after a force quit.
    final class FolderLock: Sendable {
        private let file: Int32
        private init(file: Int32) { self.file = file }

        /// Nil if the folder is missing, or if it's in use and `wait` is false.
        static func take(_ folder: URL, wait: Bool) -> FolderLock? {
            let file = open(folder.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
            guard file >= 0 else { return nil }
            var result: Int32
            repeat { result = flock(file, wait ? LOCK_EX : LOCK_EX | LOCK_NB) } while result != 0 && errno == EINTR
            guard result == 0 else { close(file); return nil }
            return FolderLock(file: file)
        }

        deinit { close(file) }
    }

    /// A private folder to build an install in. It is in use for as long as the lock is held.
    static func makeStaging(_ kind: AgentKind, runtimes: URL) throws -> (folder: URL, lock: FolderLock?) {
        let manager = FileManager.default
        try manager.createDirectory(at: runtimes, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        restoreInterrupted(runtimes)
        removeLeftovers(runtimes)
        let changing = FolderLock.take(runtimes, wait: true)
        defer { withExtendedLifetime(changing) {} }
        let folder = runtimes.appendingPathComponent("\(kind.rawValue).partial-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try manager.createDirectory(at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        return (folder, FolderLock.take(folder, wait: false))
    }

    /// Folders an install made, by their exact names. Links and anything else are left alone.
    private static func leftovers(_ marker: String, in runtimes: URL) -> [(kind: String, folder: URL, changed: Date)] {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .attributeModificationDateKey]
        let entries = (try? FileManager.default.contentsOfDirectory(at: runtimes, includingPropertiesForKeys: Array(keys))) ?? []
        return entries.compactMap { entry in
            let parts = entry.lastPathComponent.components(separatedBy: marker)
            guard parts.count == 2, AgentKind(rawValue: parts[0]) != nil, parts[1].count == 8, parts[1].allSatisfy(\.isHexDigit),
                  let values = try? entry.resourceValues(forKeys: keys), values.isDirectory == true, values.isSymbolicLink != true
            else { return nil }
            return (parts[0], entry, values.attributeModificationDate ?? .distantPast)
        }
    }

    /// Puts back a runtime that was set aside when ShadowCode stopped before its replacement was in place.
    static func restoreInterrupted(_ runtimes: URL) {
        guard let lock = FolderLock.take(runtimes, wait: true) else { return }
        defer { withExtendedLifetime(lock) {} }
        for old in leftovers(".old-", in: runtimes).sorted(by: { $0.changed > $1.changed }) {
            let destination = runtimes.appendingPathComponent(old.kind, isDirectory: true)
            var info = stat()
            guard lstat(destination.path, &info) != 0, errno == ENOENT else { continue }
            // moveItem never replaces a folder.
            do { try FileManager.default.moveItem(at: old.folder, to: destination) } catch {
                Log("runtime").error("runtime_restore_failed", error.localizedDescription)
            }
        }
    }

    /// Removes what stopped installs left behind. A folder that another install is using stays.
    static func removeLeftovers(_ runtimes: URL) {
        var stale: [(folder: URL, lock: FolderLock)] = []
        do {
            guard let lock = FolderLock.take(runtimes, wait: true) else { return }
            defer { withExtendedLifetime(lock) {} }
            let replaced = leftovers(".old-", in: runtimes).filter {
                FileManager.default.fileExists(atPath: runtimes.appendingPathComponent($0.kind).path)
            }
            for entry in replaced + leftovers(".partial-", in: runtimes) {
                if let unused = FolderLock.take(entry.folder, wait: false) { stale.append((entry.folder, unused)) }
            }
        }
        for entry in stale { try? FileManager.default.removeItem(at: entry.folder) }
        withExtendedLifetime(stale) {}
    }

    static func run(_ command: (String, [String]), environment: [String: String], what: String, timeout: Duration) async throws {
        try Task.checkCancellation()
        let child = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: command.0), arguments: command.1,
                                                        environment: environment, grace: 2))
        child.closeInput()
        let drain = Task { for await _ in child.lines {} }
        let timer = Task {
            try await Task.sleep(for: timeout)
            await child.stop()
        }
        let code = await withTaskCancellationHandler {
            await child.waitForExit()
        } onCancel: {
            Task { await child.stop() }
        }
        timer.cancel()
        await drain.value
        try Task.checkCancellation()
        guard code == 0 else {
            throw ShadowError.processFailed("\(what) failed (exit \(code)). \(child.recentErrors.suffix(600))")
        }
    }

    static func run(_ command: (String, [String]), environment: [String: String], what: String) async throws {
        try await run(command, environment: environment, what: what, timeout: .seconds(120))
    }

    static func run(_ command: (String, [String]), what: String) async throws {
        let child = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: command.0), arguments: command.1,
                                                        environment: ["PATH": "/usr/bin:/bin", "LANG": "en_US.UTF-8"], grace: 2))
        child.closeInput()
        let drain = Task { for await _ in child.lines {} }
        let code = await child.waitForExit()
        await drain.value
        guard code == 0 else { throw ShadowError.processFailed("\(what) failed (exit \(code)). \(child.recentErrors)") }
    }
}
