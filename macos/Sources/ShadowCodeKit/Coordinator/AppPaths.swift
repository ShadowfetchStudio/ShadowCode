import CryptoKit
import Foundation

/// Where ShadowCode keeps its data. `SHADOWCODE_HOME` moves all of it (tests, isolated
/// launches); otherwise it is ~/Library/Application Support/ShadowCode (or a `.test`
/// folder for the test bundle id, so a test build never sees real data).
public struct AppPaths: Sendable {
    public let root: URL
    public var database: URL { root.appendingPathComponent("shadowcode.sqlite") }
    public var models: URL { root.appendingPathComponent("Models", isDirectory: true) }
    public var agents: URL { root.appendingPathComponent("Agents", isDirectory: true) }
    public var logs: URL { root.appendingPathComponent("Logs", isDirectory: true) }
    /// Agent programs ShadowCode set up itself (OpenClaw and its Node.js).
    public var runtimes: URL { root.appendingPathComponent("Runtimes", isDirectory: true) }

    public init(root: URL) { self.root = root }

    public static func standard(bundleID: String? = Bundle.main.bundleIdentifier,
                                environment: [String: String] = ProcessInfo.processInfo.environment) -> AppPaths {
        if let override = environment["SHADOWCODE_HOME"], override.hasPrefix("/") {
            return AppPaths(root: URL(fileURLWithPath: override, isDirectory: true))
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let name = bundleID?.hasSuffix(".test") == true ? "ShadowCode.test" : "ShadowCode"
        return AppPaths(root: support.appendingPathComponent(name, isDirectory: true))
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
