import Foundation

/// Decides whether a path an agent names lies inside an approved folder. Paths are
/// resolved (`..`, symbolic links) before the check, so neither traversal nor a symlink
/// planted inside the folder can point outside it.
public struct PathGuard: Sendable {
    public let root: URL
    private let canonicalRoot: String

    public init(root: URL) {
        let standardized = root.standardizedFileURL
        self.root = standardized.resolvingSymlinksInPath()
        self.canonicalRoot = Self.resolveFollowingSymlinks(standardized.path) ?? self.root.path
    }

    /// The resolved location, or nil when it is outside the root (or traverses a symlink loop).
    public func resolve(_ path: String) -> URL? {
        // Agents expand a leading "~" to a home folder, so it is never a name inside the project.
        guard !path.isEmpty, !path.contains("\0"), !path.hasPrefix("~") else { return nil }
        let rawPath = path.hasPrefix("/") ? path : canonicalRoot + "/" + path
        guard let resolved = Self.resolveFollowingSymlinks(rawPath) else { return nil }
        let canonicalPrefix = canonicalRoot.hasSuffix("/") ? canonicalRoot : canonicalRoot + "/"
        guard resolved == canonicalRoot || resolved.hasPrefix(canonicalPrefix) else { return nil }
        if resolved == canonicalRoot { return root }
        let relative = String(resolved.dropFirst(canonicalPrefix.count))
        return root.appendingPathComponent(relative)
    }

    public func contains(_ path: String) -> Bool { resolve(path) != nil }

    /// Resolves symlinks component by component using `lstat` on raw POSIX paths (no trailing
    /// slashes, so symlinks to directories like `/tmp` and `/var` are resolved rather than followed
    /// silently), preventing dangling symlinks and `symlink/..` traversals from escaping the root.
    private static func resolveFollowingSymlinks(_ rawPath: String) -> String? {
        let manager = FileManager.default
        var current = "/"
        var queue = rawPath.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        var symlinksFollowed = 0
        let maxSymlinks = 40

        while !queue.isEmpty {
            let component = queue.removeFirst()
            if component == "." || component.isEmpty { continue }
            if component == ".." {
                if current != "/" {
                    if let slash = current.lastIndex(of: "/"), slash != current.startIndex {
                        current = String(current[..<slash])
                    } else {
                        current = "/"
                    }
                }
                continue
            }
            let next = current == "/" ? "/" + component : current + "/" + component
            var info = stat()
            if lstat(next, &info) == 0 {
                if (info.st_mode & S_IFMT) == S_IFLNK {
                    symlinksFollowed += 1
                    guard symlinksFollowed <= maxSymlinks,
                          let target = try? manager.destinationOfSymbolicLink(atPath: next) else {
                        return nil
                    }
                    if target.hasPrefix("/") { current = "/" }
                    let targetParts = target.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
                    queue.insert(contentsOf: targetParts, at: 0)
                } else {
                    current = next
                }
            } else if errno == ENOENT || errno == ENOTDIR {
                current = next
            } else {
                return nil
            }
        }
        return current
    }
}

/// Limits for input that crosses a trust boundary.
public enum Limits {
    public static let messageCharacters = 32_000
    public static let nameCharacters = 80
    public static let agentLineBytes = 8 << 20
    public static let gatewayBodyBytes = 4 << 20
    public static let memoryCharacters = 8_000

    public static func name(_ raw: String, field: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ShadowError.invalidInput("\(field) can't be empty.") }
        guard trimmed.count <= nameCharacters else { throw ShadowError.invalidInput("\(field) is longer than \(nameCharacters) characters.") }
        guard !trimmed.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else {
            throw ShadowError.invalidInput("\(field) contains control characters.")
        }
        return trimmed
    }

    public static let textCharacters = 4_000

    /// Optional multi-line text (purpose, instructions): trimmed, may be empty.
    public static func text(_ raw: String, field: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count <= textCharacters else { throw ShadowError.invalidInput("\(field) can be up to \(textCharacters.formatted()) characters.") }
        return trimmed
    }

    /// Limits a user can set: at least 1 turn, 1,000 tokens and 30 seconds; at most 500 turns,
    /// 10 million tokens and 24 hours.
    public static func budget(_ budget: Budget) throws -> Budget {
        guard (1...500).contains(budget.maxTurns) else { throw ShadowError.invalidInput("Turns must be between 1 and 500.") }
        guard (1_000...10_000_000).contains(budget.maxTokens) else { throw ShadowError.invalidInput("Tokens must be between 1,000 and 10,000,000.") }
        guard (30...86_400).contains(budget.deadlineSeconds) else { throw ShadowError.invalidInput("The time limit must be between 30 seconds and 24 hours.") }
        return budget
    }

    public static func message(_ raw: String) throws -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ShadowError.invalidInput("Write a message first.") }
        guard !trimmed.utf8.contains(0) else {
            throw ShadowError.invalidInput("The message contains a null character. Remove it before sending.")
        }
        guard trimmed.count <= messageCharacters else {
            throw ShadowError.invalidInput("Messages can be up to \(messageCharacters.formatted()) characters.")
        }
        return trimmed
    }
}
