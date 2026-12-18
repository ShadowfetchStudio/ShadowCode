import Foundation

/// Decides whether a path an agent names lies inside an approved folder. Paths are
/// resolved (`..`, symbolic links) before the check, so neither traversal nor a symlink
/// planted inside the folder can point outside it.
public struct PathGuard: Sendable {
    public let root: URL

    public init(root: URL) {
        self.root = root.standardizedFileURL.resolvingSymlinksInPath()
    }

    /// The resolved location, or nil when it is outside the root.
    public func resolve(_ path: String) -> URL? {
        guard !path.isEmpty, !path.contains("\0") else { return nil }
        let candidate = path.hasPrefix("/") ? URL(fileURLWithPath: path) : root.appendingPathComponent(path)
        let resolved = Self.resolveExistingPrefix(candidate.standardizedFileURL)
        let rootPath = root.path.hasSuffix("/") ? root.path : root.path + "/"
        return resolved.path == root.path || resolved.path.hasPrefix(rootPath) ? resolved : nil
    }

    public func contains(_ path: String) -> Bool { resolve(path) != nil }

    /// Resolves symlinks in the longest existing prefix (a file about to be created does
    /// not exist yet, but its folder does and may be a link).
    private static func resolveExistingPrefix(_ url: URL) -> URL {
        var existing = url
        var rest: [String] = []
        let manager = FileManager.default
        while !manager.fileExists(atPath: existing.path), existing.path != "/" {
            rest.insert(existing.lastPathComponent, at: 0)
            existing.deleteLastPathComponent()
        }
        var resolved = existing.resolvingSymlinksInPath()
        for part in rest { resolved.appendPathComponent(part) }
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
