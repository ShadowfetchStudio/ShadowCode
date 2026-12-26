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
/// or with none, such as the bare program). Only the released app opens real data: the others
/// also refuse a `SHADOWCODE_HOME` that is its folder.
public struct AppPaths: Sendable {
    public let root: URL
    public var database: URL { root.appendingPathComponent("shadowcode.sqlite") }
    public var models: URL { root.appendingPathComponent("Models", isDirectory: true) }
    public var agents: URL { root.appendingPathComponent("Agents", isDirectory: true) }
    public var logs: URL { root.appendingPathComponent("Logs", isDirectory: true) }
    /// The home folder a test build, or a copy without an identifier, gives its agents
    /// (`AppBootstrap.agentHome`). Other copies don't have one.
    public var testHome: URL { root.appendingPathComponent("Home", isDirectory: true) }
    /// Agent programs ShadowCode set up itself (OpenClaw and its Node.js).
    public var runtimes: URL { root.appendingPathComponent("Runtimes", isDirectory: true) }

    public init(root: URL) { self.root = root }

    /// The released app's bundle identifier.
    public static let releasedBundleID = "com.shadowfetch.shadowcode"

    /// Throws when this copy must not start: the released app was given a private library or home
    /// folder (its settings and saved keys would still be the person's), or `SHADOWCODE_HOME`
    /// is set but is not a full path, or is the released app's library. No other folder is used
    /// in its place.
    public static func standard(bundleID: String? = Bundle.main.bundleIdentifier,
                                environment: [String: String] = ProcessInfo.processInfo.environment,
                                accountHome: URL? = accountHome) throws -> AppPaths {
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
            let root = URL(fileURLWithPath: override, isDirectory: true)
            guard !isInReleasedLibrary(root, accountHome: accountHome) else {
                throw ShadowError.unavailable(reason: "SHADOWCODE_HOME is the library of the released ShadowCode, so this copy did not start.",
                                              nextStep: "Set SHADOWCODE_HOME to another folder, or unset it.")
            }
            return AppPaths(root: root)
        }
        // macOS follows this variable, and not HOME, for the library. An empty
        // value makes it the library folder of the whole Mac.
        if bundleID == releasedBundleID, let home = environment["CFFIXED_USER_HOME"],
           !home.hasPrefix("/") || accountHome.map({ isSame(URL(fileURLWithPath: home), $0) }) != true {
            throw ShadowError.unavailable(
                reason: "CFFIXED_USER_HOME names another home folder. This is the released ShadowCode, which would still use your saved keys, so it did not start.",
                nextStep: "Unset CFFIXED_USER_HOME, or use a test build.")
        }
        return AppPaths(root: support.appendingPathComponent(folderName(bundleID: bundleID), isDirectory: true))
    }

    private static var support: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0] }

    /// The home folder of the account that runs this copy, from the system's user record. HOME
    /// and the variables Foundation follows can name another folder; this doesn't follow them.
    public static var accountHome: URL? {
        guard let folder = getpwuid(getuid())?.pointee.pw_dir else { return nil }
        return URL(fileURLWithPath: String(cString: folder), isDirectory: true)
    }

    /// Whether a folder is the released app's library or lies inside it. A copy that was given a
    /// private home still has to know the library in the person's own.
    private static func isInReleasedLibrary(_ folder: URL, accountHome: URL?) -> Bool {
        let released = [support, accountHome?.appendingPathComponent("Library/Application Support")].compactMap {
            $0?.appendingPathComponent(folderName(bundleID: releasedBundleID))
        }
        var place = resolved(folder)
        while !released.contains(where: { isSame(place, $0) }) {
            guard place.path != "/" else { return false }
            place.deleteLastPathComponent()
        }
        return true
    }

    /// Whether two paths name one folder. Capital letters, links and macOS's second path to
    /// the same disk (/System/Volumes/Data) make no difference.
    public static func isSame(_ one: URL, _ other: URL) -> Bool {
        let paths = [resolved(one).path, resolved(other).path]
        if paths[0].caseInsensitiveCompare(paths[1]) == .orderedSame { return true }
        var files = [stat(), stat()]
        guard stat(paths[0], &files[0]) == 0, stat(paths[1], &files[1]) == 0 else { return false }
        return files[0].st_dev == files[1].st_dev && files[0].st_ino == files[1].st_ino
    }

    /// The path with its links followed, also when its last folders don't exist yet.
    private static func resolved(_ url: URL) -> URL {
        var existing = url.path, missing: [String] = []
        while existing != "/", !existing.isEmpty {
            if let real = realpath(existing, nil) {
                defer { free(real) }
                existing = String(cString: real)
                break
            }
            missing.append((existing as NSString).lastPathComponent)
            existing = (existing as NSString).deletingLastPathComponent
        }
        return URL(fileURLWithPath: ([existing] + missing.reversed()).joined(separator: "/")).standardizedFileURL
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
        return try sha256(handle, total: total, progress: progress)
    }

    /// The caller owns the descriptor and can check its identity on both sides of the read.
    static func sha256(_ handle: FileHandle, total: Int64, progress: (@Sendable (Double) throws -> Void)?) throws -> String {
        var hasher = SHA256()
        var done: Int64 = 0
        // Without a pool for each piece, every piece stays in memory until the whole file is read.
        while try autoreleasepool(invoking: {
            guard let chunk = try handle.read(upToCount: 8 << 20), !chunk.isEmpty else { return false }
            hasher.update(data: chunk)
            done += Int64(chunk.count)
            if total > 0 { try progress?(Double(done) / Double(total)) }
            return true
        }) {}
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
