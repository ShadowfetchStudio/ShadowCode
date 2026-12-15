import Foundation

/// One official release of an agent ShadowCode can install into its own data folder: the
/// publisher's own download, with the size and SHA-256 the publisher lists for it.
public struct RuntimeRelease: Sendable, Equatable {
    public enum Packaging: Sendable, Equatable { case zip, tarball }

    public var kind: AgentKind
    public var name: String
    public var version: String
    /// The publisher's release asset (HTTPS; loopback HTTP only in tests).
    public var url: URL
    public var fileName: String
    public var sizeBytes: Int64
    public var sha256: String
    public var packaging: Packaging
    /// The program inside the archive, relative to its root.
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
    public var installedProgram: String { keepFolder == nil ? "bin/\(program)" : member }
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
        return try await unpack(archive, release, runtimes: runtimes, progress: progress)
    }

    static func unpack(_ archive: URL, _ release: RuntimeRelease, runtimes: URL,
                       progress: @escaping @Sendable (Step) -> Void) async throws -> URL {
        let manager = FileManager.default
        try manager.createDirectory(at: runtimes, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let staging = runtimes.appendingPathComponent("\(release.kind.rawValue).partial-\(UUID().uuidString.prefix(8))", isDirectory: true)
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
            if manager.fileExists(atPath: destination.path) {
                let old = runtimes.appendingPathComponent("\(release.kind.rawValue).old-\(UUID().uuidString.prefix(8))")
                try manager.moveItem(at: destination, to: old)
                try? manager.removeItem(at: old)
            }
            try manager.moveItem(at: staging, to: destination)
            return destination.appendingPathComponent(release.installedProgram)
        } catch {
            try? manager.removeItem(at: staging)
            throw error
        }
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
