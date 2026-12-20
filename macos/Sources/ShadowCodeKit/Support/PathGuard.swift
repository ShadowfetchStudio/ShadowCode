import Foundation

/// Decides whether a path an agent names lies inside an approved folder. Paths are
/// resolved (`..`, symbolic links) before the check, so neither traversal nor a symlink
/// planted inside the folder can point outside it.
public struct PathGuard: Sendable {
    public let root: URL

    public init(root: URL) {
        self.root = root.standardizedFileURL.resolvingSymlinksInPath()
    }

    /// The resolved location, or nil when it is outside the root (or traverses a symlink loop).
    public func resolve(_ path: String) -> URL? {
        guard !path.isEmpty, !path.contains("\0") else { return nil }
        let rawPath = path.hasPrefix("/") ? path : root.path + "/" + path
        guard let resolved = Self.resolveFollowingSymlinks(rawPath) else { return nil }
        let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
        return resolved.path == root.path || resolved.path.hasPrefix(rootPath) ? resolved : nil
    }

    public func contains(_ path: String) -> Bool { resolve(path) != nil }

    /// Resolves symlinks component by component using `lstat`, so dangling symlinks and
    /// `symlink/..` traversals cannot escape the workspace root.
    private static func resolveFollowingSymlinks(_ rawPath: String) -> URL? {
        let manager = FileManager.default
        var resolved = URL(fileURLWithPath: "/")
        var queue = rawPath.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        var symlinksFollowed = 0
        let maxSymlinks = 40

        while !queue.isEmpty {
            let component = queue.removeFirst()
            if component == "." || component.isEmpty { continue }
            if component == ".." {
                if resolved.path != "/" { resolved.deleteLastPathComponent() }
                continue
            }
            let next = resolved.appendingPathComponent(component)
            var info = stat()
            if lstat(next.path, &info) == 0 {
                if (info.st_mode & S_IFMT) == S_IFLNK {
                    symlinksFollowed += 1
                    guard symlinksFollowed <= maxSymlinks,
                          let target = try? manager.destinationOfSymbolicLink(atPath: next.path) else {
                        return nil
                    }
                    if target.hasPrefix("/") { resolved = URL(fileURLWithPath: "/") }
                    let targetParts = target.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
                    queue.insert(contentsOf: targetParts, at: 0)
                } else {
                    resolved = next
                }
            } else if errno == ENOENT || errno == ENOTDIR {
                resolved = next
            } else {
                return nil
            }
        }
        return resolved.standardizedFileURL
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
