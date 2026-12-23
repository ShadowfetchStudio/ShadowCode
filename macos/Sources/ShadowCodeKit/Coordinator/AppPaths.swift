import CryptoKit
import Foundation

/// Where ShadowCode keeps its library. A full-path `SHADOWCODE_HOME` moves it (tests,
/// isolated launches). It moves the library and nothing else: macOS keeps settings and saved
/// keys per bundle identifier, wherever the library is. So the variable is for test builds
/// and other copies, and the released app refuses to start with it.
///
/// Without the variable, the folder in ~/Library/Application Support follows the copy's
/// bundle identifier: `ShadowCode` for the released app and nothing else, `ShadowCode.test`
/// for a test build, `ShadowCode.dev` for every other copy (a build with another identifier
/// or with none, such as the bare program). Only the released app opens real data.
public struct AppPaths: Sendable {
    public let root: URL
    public var database: URL { root.appendingPathComponent("shadowcode.sqlite") }
    public var models: URL { root.appendingPathComponent("Models", isDirectory: true) }
    public var agents: URL { root.appendingPathComponent("Agents", isDirectory: true) }
    public var logs: URL { root.appendingPathComponent("Logs", isDirectory: true) }
    /// The home folder a test build gives its agents (`AppBootstrap.agentHome`). Other copies don't have one.
    public var testHome: URL { root.appendingPathComponent("Home", isDirectory: true) }
    /// Agent programs ShadowCode set up itself (OpenClaw and its Node.js).
    public var runtimes: URL { root.appendingPathComponent("Runtimes", isDirectory: true) }

    public init(root: URL) { self.root = root }

    /// The released app's bundle identifier.
    public static let releasedBundleID = "com.shadowfetch.shadowcode"

    /// Throws when this copy must not start: `SHADOWCODE_HOME` is set for the released app,
    /// or is set but is not a full path. No other folder is used in its place.
    public static func standard(bundleID: String? = Bundle.main.bundleIdentifier,
                                environment: [String: String] = ProcessInfo.processInfo.environment) throws -> AppPaths {
        if let override = environment["SHADOWCODE_HOME"] {
            guard bundleID != releasedBundleID else {
                throw ShadowError.unavailable(
                    reason: "SHADOWCODE_HOME is for test builds. This is the released ShadowCode, which would still use your real settings and saved keys, so it did not start.",
                    nextStep: "Unset SHADOWCODE_HOME, or use a test build.")
            }
            guard override.hasPrefix("/") else {
                throw ShadowError.unavailable(reason: "SHADOWCODE_HOME is not a full path, so ShadowCode did not start.",
                                              nextStep: "Set SHADOWCODE_HOME to a full path that starts with a slash, or unset it.")
            }
            return AppPaths(root: URL(fileURLWithPath: override, isDirectory: true))
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return AppPaths(root: support.appendingPathComponent(folderName(bundleID: bundleID), isDirectory: true))
    }

    /// The data folder's name for a copy with this identifier.
    static func folderName(bundleID: String?) -> String {
        if bundleID == releasedBundleID { return "ShadowCode" }
        return bundleID?.hasSuffix(".test") == true ? "ShadowCode.test" : "ShadowCode.dev"
    }

    public func agentProfile(_ agentID: String) -> URL { agents.appendingPathComponent(agentID, isDirectory: true) }
    /// Documents agents made with ShadowCode's `create_document`, one folder per room.
    public var documents: URL { root.appendingPathComponent("Documents", isDirectory: true) }
    public func documents(roomID: String) -> URL { documents.appendingPathComponent(roomID, isDirectory: true) }

    public func prepare() throws {
        for folder in [root, models, agents, logs] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }
    }
}

public enum FileHash {
    /// SHA-256 of a file, read in 8 MB pieces.
    public static func sha256(data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    public static func sha256(_ url: URL, progress: (@Sendable (Double) throws -> Void)? = nil) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let total = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value ?? 0
        var hasher = SHA256()
        var done: Int64 = 0
        while let chunk = try handle.read(upToCount: 8 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
            done += Int64(chunk.count)
            if total > 0 { try progress?(Double(done) / Double(total)) }
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
