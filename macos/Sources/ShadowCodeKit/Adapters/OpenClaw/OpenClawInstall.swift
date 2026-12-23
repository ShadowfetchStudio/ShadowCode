import Foundation

/// An OpenClaw ShadowCode can run: its launcher script and a Node.js it supports.
public struct OpenClawInstallation: Sendable, Equatable {
    /// `openclaw.mjs` (the npm package's launcher), symlinks resolved.
    public var launcher: URL
    public var node: URL
    public var nodeVersion: String
    /// OpenClaw's version from its package.json, when readable.
    public var version: String?
    /// Set up by ShadowCode from an archive (inside ShadowCode's data folder).
    public var managed: Bool
}

/// Finds OpenClaw and sets it up from a local archive (no network).
///
/// OpenClaw is an npm package (`openclaw.mjs` plus `node_modules`) that needs Node.js
/// `>=24.16 <25` or `>=26.1` (its package.json `engines`). ShadowCode looks for, in order:
/// the copy it set up itself in `<data>/Runtimes/openclaw`, then an `openclaw` program on
/// the usual paths (Homebrew, npm global, `~/.local/bin`). It never installs anything from
/// the network in this release: the guided setup extracts the owner's verified offline
/// archive after checking every file against pinned SHA-256 checksums.
public enum OpenClawInstall {
    public static func managedRoot(_ runtimes: URL) -> URL { runtimes.appendingPathComponent("openclaw", isDirectory: true) }

    /// Looks without running anything except `node --version`.
    public static func find(home: URL, runtimes: URL?, sharedFolders: [String] = ExecutableSearch.sharedFolders) async -> Result<OpenClawInstallation, Problem> {
        if let runtimes, let managed = await managedInstallation(managedRoot(runtimes)) { return .success(managed) }
        guard let program = ExecutableSearch.find("openclaw", home: home, extra: [home.appendingPathComponent(".npm-global/bin").path],
                                                  sharedFolders: sharedFolders) else {
            return .failure(.notInstalled)
        }
        return await installation(program, home: home, sharedFolders: sharedFolders)
    }

    /// The copy a person pointed at, wherever it is. Its package must say that it is OpenClaw.
    static func located(_ program: URL, home: URL, sharedFolders: [String]) async -> Result<OpenClawInstallation, Problem> {
        guard packageVersion(near: program.resolvingSymlinksInPath()) != nil else { return .failure(.unrecognized(program)) }
        return await installation(program, home: home, sharedFolders: sharedFolders)
    }

    private static func installation(_ program: URL, home: URL, sharedFolders: [String]) async -> Result<OpenClawInstallation, Problem> {
        let launcher = program.resolvingSymlinksInPath()
        guard launcher.lastPathComponent.hasSuffix(".mjs") || launcher.lastPathComponent == "openclaw" else {
            return .failure(.unrecognized(program))
        }
        // Prefer the Node next to the program (npm global installs put both in one bin folder), then
        // the one it was installed with (<prefix>/lib/node_modules/openclaw and <prefix>/bin/node).
        let prefix = (0..<4).reduce(launcher) { url, _ in url.deletingLastPathComponent() }
        let candidates = [program.deletingLastPathComponent().appendingPathComponent("node"), prefix.appendingPathComponent("bin/node"),
                          ExecutableSearch.find("node", home: home, sharedFolders: sharedFolders)].compactMap { $0 }
        var tried: [String] = []
        for node in candidates where FileManager.default.isExecutableFile(atPath: node.path) {
            guard let version = await nodeVersion(node) else { continue }
            if supportsNode(version) {
                return .success(OpenClawInstallation(launcher: launcher, node: node, nodeVersion: version,
                                                     version: packageVersion(near: launcher), managed: false))
            }
            tried.append(version)
        }
        return .failure(.nodeUnsupported(found: tried.first))
    }

    public enum Problem: Error, Equatable, Sendable {
        case notInstalled
        case unrecognized(URL)
        case nodeUnsupported(found: String?)
    }

    static func managedInstallation(_ root: URL) async -> OpenClawInstallation? {
        let launcher = root.appendingPathComponent("openclaw/node_modules/openclaw/openclaw.mjs")
        let node = root.appendingPathComponent("node/bin/node")
        guard FileManager.default.fileExists(atPath: launcher.path), FileManager.default.isExecutableFile(atPath: node.path),
              let version = await nodeVersion(node), supportsNode(version) else { return nil }
        return OpenClawInstallation(launcher: launcher, node: node, nodeVersion: version, version: packageVersion(near: launcher), managed: true)
    }

    static func nodeVersion(_ node: URL) async -> String? {
        await ExecutableSearch.output(node, ["--version"], environment: ["PATH": "/usr/bin:/bin"], timeout: .seconds(10))
    }

    /// OpenClaw 2026.12.8 `engines.node`: `>=24.16.0 <25 || >=26.1.0`.
    public static func supportsNode(_ version: String) -> Bool {
        let parts = version.trimmingCharacters(in: .whitespacesAndNewlines).drop { $0 == "v" }
            .split(separator: ".").prefix(3).map { Int($0) ?? 0 }
        guard parts.count == 3 else { return false }
        let (major, minor) = (parts[0], parts[1])
        return (major == 24 && minor >= 16) || (major == 26 && minor >= 1) || major > 26
    }

    /// The version in the package.json next to `openclaw.mjs`.
    static func packageVersion(near launcher: URL) -> String? {
        let manifest = launcher.deletingLastPathComponent().appendingPathComponent("package.json")
        guard let data = try? Data(contentsOf: manifest), data.count < 4 << 20,
              let json = try? JSONValue.decode(data, limit: 4 << 20), json["name"].string == "openclaw" else { return nil }
        return json["version"].string
    }

    // MARK: Guided setup from the offline archive

    /// One file of the archive ShadowCode knows how to set up, with the checksum it must have.
    public struct PinnedFile: Sendable, Equatable {
        public var relativePath: String
        public var sha256: String
        /// The single top-level folder the tarball contains.
        public var topFolder: String
        /// Where it goes under the managed root.
        public var destination: String
        public var label: String
    }

    /// The archive layout and checksums of OpenClaw 2026.12.8 for Apple silicon. The OpenClaw
    /// checksum is also in the archive's `offline-npm/SHA256SUMS.txt` (and must match there);
    /// Node's is the Node.js publisher's checksum, recorded in the owner's archive manifest.
    public static let pinned: [PinnedFile] = [
        PinnedFile(relativePath: "runtimes/node/node-v24.24.0-darwin-arm64.tar.gz",
                   sha256: "a729e07b7a04780eaf657544ab0a6d6c25a64a06f835cbc4caf50d9fe4126e14",
                   topFolder: "node-v24.24.0-darwin-arm64", destination: "node", label: "Node.js 24.24.0"),
        PinnedFile(relativePath: "offline-npm/openclaw-2026.12.8-darwin-arm64.tar.gz",
                   sha256: "50f9a099df2fb11a25a7c12fbfd28cde70e53d18a8697fdf0d3ce3d11ab4e600",
                   topFolder: "openclaw-2026.12.8-darwin-arm64", destination: "openclaw", label: "OpenClaw 2026.12.8"),
    ]
    public static let checksumList = "offline-npm/SHA256SUMS.txt"

    public enum SetupStep: Sendable, Equatable {
        case verifying(String, fraction: Double)
        case extracting(String)
        case checking
    }

    /// The archive folder the user chose, or the folder inside it that holds `offline-npm`.
    public static func archiveRoot(_ chosen: URL) -> URL? {
        let manager = FileManager.default
        for candidate in [chosen, chosen.appendingPathComponent("OpenClaw v2026.12.8")]
        where manager.fileExists(atPath: candidate.appendingPathComponent(checksumList).path) {
            return candidate
        }
        return nil
    }

    /// Verifies every file, extracts into a staging folder and swaps it in, then checks that
    /// the result runs. The archive itself is only read. Reports each step; throws with a
    /// next step when anything doesn't match.
    public static func setUp(from chosen: URL, runtimes: URL,
                             progress: @escaping @Sendable (SetupStep) -> Void) async throws -> OpenClawInstallation {
        guard let archive = archiveRoot(chosen) else {
            throw ShadowError.unavailable(reason: "That folder isn't the OpenClaw 2026.12.8 offline archive (it has no offline-npm/SHA256SUMS.txt).",
                                          nextStep: "Choose the folder named “OpenClaw v2026.12.8”.")
        }
        let listed = try listedChecksums(archive.appendingPathComponent(checksumList))
        for file in pinned {
            let url = archive.appendingPathComponent(file.relativePath)
            guard FileManager.default.fileExists(atPath: url.path) else {
                throw ShadowError.unavailable(reason: "The archive is missing \(file.relativePath).", nextStep: "Check that the archive is complete.")
            }
            if let fromList = listed[url.lastPathComponent], fromList != file.sha256 {
                throw ShadowError.unavailable(reason: "The archive's checksum list doesn't match the checksum ShadowCode expects for \(file.label).",
                                              nextStep: "Don't use this archive; get a fresh copy.")
            }
            let label = file.label
            let digest = try await Task.detached(priority: .userInitiated) {
                try FileHash.sha256(url) { fraction in progress(.verifying(label, fraction: fraction)) }
            }.value
            guard digest == file.sha256 else {
                throw ShadowError.unavailable(reason: "\(file.label) in the archive doesn't match its published checksum, so ShadowCode won't use it.",
                                              nextStep: "Don't use this archive; get a fresh copy.")
            }
        }
        guard listed[(pinned.last?.relativePath as NSString?)?.lastPathComponent ?? ""] != nil else {
            throw ShadowError.unavailable(reason: "The archive's checksum list doesn't include OpenClaw for Apple silicon.",
                                          nextStep: "Check that the archive is complete.")
        }
        let manager = FileManager.default
        let (staging, lock) = try RuntimeInstall.makeStaging(.openclaw, runtimes: runtimes)
        defer { withExtendedLifetime(lock) {} }
        do {
            for file in pinned {
                progress(.extracting(file.label))
                try await extract(archive.appendingPathComponent(file.relativePath), into: staging)
                let top = staging.appendingPathComponent(file.topFolder)
                guard manager.fileExists(atPath: top.path) else {
                    throw ShadowError.processFailed("\(file.label) didn't unpack as expected.")
                }
                try manager.moveItem(at: top, to: staging.appendingPathComponent(file.destination))
            }
            progress(.checking)
            guard let installed = await managedInstallation(staging), installed.version == "2026.12.8" else {
                throw ShadowError.processFailed("The unpacked OpenClaw didn't run with the unpacked Node.js.")
            }
            let manifest: JSONValue = ["openclaw": "2026.12.8", "node": .string(installed.nodeVersion), "source": .string(archive.path),
                                       "sha256": .object(Dictionary(uniqueKeysWithValues: pinned.map { ($0.label, JSONValue.string($0.sha256)) })),
                                       "installedAt": .string(ISO8601DateFormatter().string(from: .now))]
            try manifest.encoded().write(to: staging.appendingPathComponent("install.json"))
            let destination = managedRoot(runtimes)
            try RuntimeInstall.commitDirectory(staging: staging, to: destination, backupPrefix: "openclaw")
        } catch {
            try? manager.removeItem(at: staging)
            throw error
        }
        guard let result = await managedInstallation(managedRoot(runtimes)) else {
            throw ShadowError.processFailed("OpenClaw was set up but couldn't be found afterwards.")
        }
        return result
    }

    /// Lines of `<sha256>  <file name>`.
    static func listedChecksums(_ url: URL) throws -> [String: String] {
        let data = try Data(contentsOf: url)
        guard data.count < 64 * 1024 else { throw ShadowError.processFailed("The archive's checksum list is unexpectedly large.") }
        var result: [String: String] = [:]
        for line in String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            guard parts.count == 2, parts[0].count == 64 else { continue }
            result[String(parts[1]).trimmingCharacters(in: CharacterSet(charactersIn: "*"))] = String(parts[0]).lowercased()
        }
        return result
    }

    /// `/usr/bin/tar` (bsdtar: detects compression, refuses `..` and absolute member paths).
    static func extract(_ tarball: URL, into folder: URL) async throws {
        let child = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/usr/bin/tar"),
                                                        arguments: ["-x", "--no-same-owner", "-f", tarball.path, "-C", folder.path],
                                                        environment: ["PATH": "/usr/bin:/bin", "LANG": "en_US.UTF-8"], grace: 2))
        child.closeInput()
        let drain = Task { for await _ in child.lines {} }
        let code = await child.waitForExit()
        await drain.value
        guard code == 0 else {
            throw ShadowError.processFailed("Unpacking \(tarball.lastPathComponent) failed (tar exit \(code)). \(child.recentErrors)")
        }
    }
}
