import Foundation

/// Decides whether a path an agent names lies inside an approved folder. Paths are
/// resolved (`..`, symbolic links) before the check, so neither traversal nor a symlink
/// planted inside the folder can point outside it.
public struct PathGuard: Sendable {
    public let root: URL
    private let canonicalRoot: String
    /// The folder's name as it was given and as it resolves, for `split`.
    private let rootSpellings: [String]
    /// The agent turns unusual spaces into plain ones in the whole path, the project's own folder included.
    private let agentRewritesSpaces: Bool

    public init(root: URL, agentRewritesSpaces: Bool = false) {
        let standardized = root.standardizedFileURL
        self.root = standardized.resolvingSymlinksInPath()
        self.canonicalRoot = Self.resolveFollowingSymlinks(standardized.path) ?? self.root.path
        self.rootSpellings = [canonicalRoot, self.root.path, standardized.path]
        self.agentRewritesSpaces = agentRewritesSpaces
    }

    /// The resolved location, or nil when it is outside the root (or traverses a symlink loop).
    public func resolve(_ path: String) -> URL? {
        // Agents expand a leading "~" to a home folder, so it is never a name inside the project.
        guard !path.isEmpty, !path.contains("\0"), path.utf8.first != UInt8(ascii: "~") else { return nil }
        guard let resolved = Self.resolveFollowingSymlinks(full(path)) else { return nil }
        let place = Self.components(resolved), folder = Self.components(canonicalRoot)
        guard place.starts(with: folder) else { return nil }
        if place.count == folder.count { return root }
        return root.appendingPathComponent(place.dropFirst(folder.count).joined(separator: "/"))
    }

    public func contains(_ path: String) -> Bool { resolve(path) != nil }

    private func full(_ path: String) -> String { path.utf8.first == UInt8(ascii: "/") ? path : canonicalRoot + "/" + path }

    /// Split on bytes, as the system does: Swift treats "/" and a combining mark after it as one character.
    private static func components(_ path: String) -> [String] {
        path.utf8.split(separator: UInt8(ascii: "/")).map { String(decoding: $0, as: UTF8.self) }
    }

    /// Resolves symlinks component by component using `lstat` on raw POSIX paths (no trailing
    /// slashes, so symlinks to directories like `/tmp` and `/var` are resolved rather than followed
    /// silently), preventing dangling symlinks and `symlink/..` traversals from escaping the root.
    private static func resolveFollowingSymlinks(_ rawPath: String) -> String? {
        let manager = FileManager.default
        var current: [String] = []
        var queue = components(rawPath)
        var symlinksFollowed = 0
        let maxSymlinks = 40

        while !queue.isEmpty {
            let component = queue.removeFirst()
            if component == "." { continue }
            if component == ".." {
                _ = current.popLast()
                continue
            }
            let next = "/" + (current + [component]).joined(separator: "/")
            var info = stat()
            if lstat(next, &info) == 0 {
                if (info.st_mode & S_IFMT) == S_IFLNK {
                    symlinksFollowed += 1
                    guard symlinksFollowed <= maxSymlinks,
                          let target = try? manager.destinationOfSymbolicLink(atPath: next) else {
                        return nil
                    }
                    if target.utf8.first == UInt8(ascii: "/") { current = [] }
                    queue.insert(contentsOf: components(target), at: 0)
                } else {
                    current.append(component)
                }
            } else if errno == ENOENT || errno == ENOTDIR {
                current.append(component)
            } else {
                return nil
            }
        }
        return "/" + current.joined(separator: "/")
    }
}

/// Agents rewrite a path before they open it: they drop a leading "@", expand "~", read file
/// URLs, decode "%2F", turn unusual spaces into plain ones and drop quotes or leftover markup.
/// Pi's gate (`PiAdapter.gate`) holds the same rule in JavaScript; `PathSpellingTests` runs one table on both.
extension PathGuard {
    /// Whether the path stays inside the folder however an agent may read it. False when in doubt.
    func containsEveryReading(of path: String) -> Bool {
        var open = [path]
        // Compared as bytes: to Swift, composed and decomposed accents are equal.
        var seen: Set<[UInt8]> = [Array(path.utf8)]
        while let reading = open.popLast() {
            guard isPlain(reading), contains(reading), !fallsBackOutside(reading) else { return false }
            for next in otherReadings(reading) where seen.insert(Array(next.utf8)).inserted {
                guard seen.count <= 128 else { return false }
                open.append(next)
            }
        }
        return true
    }

    /// The part of a full path that is the project's own folder, which the agent didn't spell, and the rest.
    private func split(_ path: String) -> (folder: String, rest: String) {
        if path != "/", rootSpellings.contains(where: { $0.utf8.elementsEqual(path.utf8) }) { return (path, "") }
        for root in rootSpellings where root != "/" && path.utf8.starts(with: (root + "/").utf8) {
            return (root + "/", String(decoding: path.utf8.dropFirst(root.utf8.count + 1), as: UTF8.self))
        }
        return ("", path)
    }

    private func isPlain(_ path: String) -> Bool {
        let (folder, rest) = split(path)
        let breaks: [Unicode.GeneralCategory?] = [.control, .lineSeparator, .paragraphSeparator]
        // Agents trim the ends, of spaces and of some invisible characters.
        let trimmed: [Unicode.GeneralCategory?] = [.spaceSeparator, .format]
        guard !rest.unicodeScalars.contains(where: { breaks.contains($0.properties.generalCategory) }),
              ![rest.unicodeScalars.first, rest.unicodeScalars.last].contains(where: { trimmed.contains($0?.properties.generalCategory) }),
              // Markup left over from a tool call, such as "</arg_value>>".
              !rest.unicodeScalars.contains("<") else { return false }
        // A mark joined to one of these hides it from code that compares whole characters.
        guard !rest.contains(where: { $0.unicodeScalars.count > 1 && $0.unicodeScalars.contains { "/@~:%\\".unicodeScalars.contains($0) } }) else { return false }
        guard folder.isEmpty else { return true }
        return !rest.isEmpty && rest.unicodeScalars.first != "~"
            && rest.range(of: "^(file:|[a-z][a-z0-9+.-]*:/)", options: [.regularExpression, .caseInsensitive]) == nil
    }

    private static let opening = Set("@\"'`([{\u{2018}\u{201C}".unicodeScalars)
    private static let closing = Set("\"'`)]}>\u{2019}\u{201D}".unicodeScalars)

    private func otherReadings(_ path: String) -> [String] {
        let (folder, rest) = split(path)
        var readings = [rest.precomposedStringWithCompatibilityMapping,
                        String(String.UnicodeScalarView(rest.unicodeScalars.filter { $0.properties.generalCategory != .format })),
                        Self.percentDecoded(rest),
                        rest.replacingOccurrences(of: "\\", with: "/"), rest.replacingOccurrences(of: "\\", with: "")]
        if let last = rest.unicodeScalars.last, Self.closing.contains(last) { readings.append(String(rest.unicodeScalars.dropLast())) }
        if folder.isEmpty, let first = rest.unicodeScalars.first, Self.opening.contains(first) {
            readings.append(String(rest.unicodeScalars.dropFirst()))
        }
        return readings.map { folder + $0 } + [Self.tidied(path), agentRewritesSpaces ? Self.plainSpaces(path) : folder + Self.plainSpaces(rest)]
    }

    /// Every other kind of space, such as the narrow one in the names of screenshots, made plain.
    private static func plainSpaces(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.map { $0.properties.generalCategory == .spaceSeparator ? " " : $0 }))
    }

    /// Whether the agent changes a space in this name, which can make it the name of another file in the folder.
    func isRewritten(_ path: String) -> Bool { agentRewritesSpaces && !Self.plainSpaces(path).utf8.elementsEqual(path.utf8) }

    /// Without ".", ".." and extra slashes, worked out from the text alone. That is another place
    /// than the system finds when a folder before the ".." is a link.
    private static func tidied(_ path: String) -> String {
        let isFull = path.utf8.first == UInt8(ascii: "/")
        var parts: [String] = []
        for part in components(path) where part != "." {
            if part != ".." { parts.append(part) } else if let last = parts.last, last != ".." { parts.removeLast() } else if !isFull { parts.append(part) }
        }
        return parts.isEmpty && !isFull ? "." : (isFull ? "/" : "") + parts.joined(separator: "/")
    }

    /// Decodes every valid "%" pair and leaves the others, so "100%.txt" keeps its name.
    private static func percentDecoded(_ text: String) -> String {
        let bytes = Array(text.utf8)
        var result: [UInt8] = [], index = 0
        while index < bytes.count {
            if bytes[index] == UInt8(ascii: "%"), index + 2 < bytes.count,
               let high = Character(Unicode.Scalar(bytes[index + 1])).hexDigitValue, let low = Character(Unicode.Scalar(bytes[index + 2])).hexDigitValue {
                result.append(UInt8(high * 16 + low)); index += 3
            } else {
                result.append(bytes[index]); index += 1
            }
        }
        return String(decoding: result, as: UTF8.self)
    }

    /// Pi looks for a file under similar names when there is none by the name it was given: the
    /// narrow space of screenshots, a curly apostrophe, decomposed accents.
    private func fallsBackOutside(_ path: String) -> Bool {
        func exists(_ path: String) -> Bool { var info = stat(); return lstat(full(path), &info) == 0 }
        var names = [path]
        names += names.map { $0.replacingOccurrences(of: " (AM|PM)\\.", with: "\u{202F}$1.", options: [.regularExpression, .caseInsensitive]) }
        names += names.map { $0.replacingOccurrences(of: "'", with: "\u{2019}") }
        names += names.map(\.decomposedStringWithCanonicalMapping)
        let others = names.filter { !$0.utf8.elementsEqual(path.utf8) }
        return !others.isEmpty && !exists(path) && others.contains { exists($0) && !contains($0) }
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
