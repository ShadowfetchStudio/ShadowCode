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
/// URLs, decode "%2F", turn unusual spaces into plain ones, correct Office endings, drop quotes or leftover markup
/// and try similar names when there is no such file.
/// Pi's gate (`PiAdapter.gate`) holds the same rule in JavaScript; `PathSpellingTests` runs one table on both.
extension PathGuard {
    /// Whether the path stays inside the folder however an agent may read it. False when in doubt.
    func containsEveryReading(of path: String) -> Bool {
        var open = [path]
        // Compared as bytes: to Swift, composed and decomposed accents are equal.
        var seen: Set<[UInt8]> = [Array(path.utf8)]
        while let reading = open.popLast() {
            guard isPlain(reading), contains(reading), !hasSimilarNameOutside(reading) else { return false }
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
              !rest.unicodeScalars.contains("<"), !rest.unicodeScalars.contains("\u{1680}") else { return false }
        // Worked out from the text, it starts above the folder, which the agent may know by another name.
        guard Self.components(Self.tidied(rest)).first != ".." else { return false }
        // A mark joined to one of these hides it from code that compares whole characters.
        guard !rest.contains(where: { $0.unicodeScalars.count > 1 && $0.unicodeScalars.contains { "/@~:%\\".unicodeScalars.contains($0) } }) else { return false }
        guard folder.isEmpty else { return true }
        return !rest.isEmpty && rest.unicodeScalars.first != "~"
            && rest.range(of: "^(file:|(media\\s*:\\s*)?[a-z][a-z0-9+.-]*:/)", options: [.regularExpression, .caseInsensitive]) == nil
    }

    private static let opening = Set("@\"'`([{\u{2018}\u{201C}".unicodeScalars)
    private static let closing = Set("\"'`)]}>\u{2019}\u{201D}".unicodeScalars)

    private func otherReadings(_ path: String) -> [String] {
        let (folder, rest) = split(path)
        var readings = [rest.precomposedStringWithCompatibilityMapping,
                        String(String.UnicodeScalarView(rest.unicodeScalars.filter { $0.properties.generalCategory != .format })),
                        Self.percentDecoded(rest),
                        rest.replacingOccurrences(of: "\\", with: "/"), rest.replacingOccurrences(of: "\\", with: "")]
        if let corrected = Self.endingCorrected(rest) { readings.append(corrected) }
        if let last = rest.unicodeScalars.last, Self.closing.contains(last) { readings.append(String(rest.unicodeScalars.dropLast())) }
        if folder.isEmpty, let first = rest.unicodeScalars.first, Self.opening.contains(first) {
            readings.append(String(rest.unicodeScalars.dropFirst()))
        }
        return readings.map { folder + $0 } + [Self.tidied(path), agentRewritesSpaces ? Self.plainSpaces(path) : folder + Self.plainSpaces(rest)]
    }

    /// Every other kind of space, such as the narrow one in the names of screenshots, made plain.
    /// Agents leave out one, the Ogham space mark, so `isPlain` refuses it.
    private static func plainSpaces(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.map { $0.properties.generalCategory == .spaceSeparator && $0 != "\u{1680}" ? " " : $0 }))
    }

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

    /// OpenClaw corrects these endings: "x.docodex" becomes "x.docx". Nil when there is nothing to correct.
    private static func endingCorrected(_ text: String) -> String? {
        let bytes = Array(text.utf8), lower = bytes.map { (65...90).contains($0) ? $0 + 32 : $0 }
        for kind in ["doc", "ppt", "xls"] {
            for tail in ["odex", "codex", "xodex", "xcodex"] where lower.reversed().starts(with: ".\(kind)\(tail)".utf8.reversed()) {
                return String(decoding: bytes.dropLast(kind.utf8.count + tail.utf8.count), as: UTF8.self) + kind + "x"
            }
        }
        return nil
    }

    /// The similar names agents try when there is no file by the name they were given. OpenClaw
    /// changes the last part of a path and Pi all of it: plain spaces, the narrow space before AM
    /// and PM, straight or curly apostrophes, composed or decomposed accents.
    private static func similar(_ text: String) -> [String] {
        var names = [text]
        func also(_ changes: [(String) -> String]) {
            var seen = Set(names.map { Array($0.utf8) })
            for name in names { for change in changes { let new = change(name); if seen.insert(Array(new.utf8)).inserted { names.append(new) } } }
        }
        func quotes(_ from: Set<Unicode.Scalar>, _ to: Unicode.Scalar) -> (String) -> String {
            { String(String.UnicodeScalarView($0.unicodeScalars.map { from.contains($0) ? to : $0 })) }
        }
        also([plainSpaces])
        also([{ narrowed($0, beforeDot: true) }, { narrowed($0, beforeDot: false) }])
        also([quotes(["\u{2018}", "\u{2019}"], "'"), quotes(["'", "\u{2018}"], "\u{2019}"), quotes(["'"], "\u{2019}")])
        also([\.precomposedStringWithCanonicalMapping, \.decomposedStringWithCanonicalMapping])
        return names
    }

    /// The narrow space macOS puts before AM and PM: Pi expects a full stop after them, OpenClaw the end of the word.
    private static func narrowed(_ text: String, beforeDot: Bool) -> String {
        var scalars = Array(text.unicodeScalars)
        for index in scalars.indices where scalars[index] == " " && index + 2 < scalars.count {
            guard "AaPp".unicodeScalars.contains(scalars[index + 1]), "Mm".unicodeScalars.contains(scalars[index + 2]) else { continue }
            let after = index + 3 < scalars.count ? scalars[index + 3] : nil
            let endsWord = after.map { !($0.isASCII && ($0.properties.isAlphabetic || ("0"..."9").contains($0) || $0 == "_")) } ?? true
            if beforeDot ? after == "." : endsWord { scalars[index] = "\u{202F}" }
        }
        return String(String.UnicodeScalarView(scalars))
    }

    /// Whether a similar name that an agent may try leads outside the folder.
    private func hasSimilarNameOutside(_ path: String) -> Bool {
        let (folder, rest) = split(path)
        let start = rest.utf8.lastIndex(of: UInt8(ascii: "/")).map { rest.utf8.index(after: $0) } ?? rest.startIndex
        let before = String(decoding: rest.utf8[..<start], as: UTF8.self), last = String(decoding: rest.utf8[start...], as: UTF8.self)
        let names = Self.similar(rest) + Self.similar(last).map { before + $0 }
        if names.contains(where: { !contains(folder + $0) }) { return true }
        // Without such a folder, OpenClaw cuts a full path that ends in "/" one character late: "ab/" can open "aab".
        if path.utf8.last == UInt8(ascii: "/"), access(full(path), F_OK) != 0 { return true }
        // Pi changes the project folder's own name too, which can name a folder beside it.
        guard agentRewritesSpaces else { return false }
        let places = path.utf8.first == UInt8(ascii: "/") ? [path] : rootSpellings.map { $0 + "/" + path }
        return places.contains { place in
            var info = stat()
            return access(place, F_OK) != 0 && Self.similar(place).contains { lstat($0, &info) == 0 && !contains($0) }
        }
    }

    /// How an agent can change this name into the name of another file in the folder.
    enum Rewriting { case space, at, ending, linkedFolder }

    /// Nil when the agent opens the file by the name it gave, as far as ShadowCode can tell.
    func rewriting(of path: String) -> Rewriting? {
        guard agentRewritesSpaces else { return nil }
        if !Self.plainSpaces(path).utf8.elementsEqual(path.utf8) { return .space }
        // OpenClaw keeps the "@" when such a file or folder exists at that moment, and Pi never does.
        if path.utf8.first == UInt8(ascii: "@") { return .at }
        if Self.endingCorrected(path) != nil { return .ending }
        // Both work ".." out from the text; the card follows links.
        if let real = resolve(path)?.path, resolve(Self.tidied(path))?.path.utf8.elementsEqual(real.utf8) != true { return .linkedFolder }
        return nil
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
