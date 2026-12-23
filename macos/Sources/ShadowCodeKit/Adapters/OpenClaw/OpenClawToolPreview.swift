import Foundation

/// Turns an OpenClaw file tool call (`write`, `edit`, `apply_patch`, with the parameters
/// OpenClaw 2026.12.8 uses) into the approval card's title, text and diffs. Paths are
/// resolved like OpenClaw resolves them: relative to the session's working folder.
public enum OpenClawToolPreview {
    /// Files larger than this are not read for the preview.
    static let readLimit = 2 << 20

    public static func ask(requestID: String, tool: String, params: JSONValue, workspace: PathGuard) -> PermissionAsk {
        var diffs: [FileDiff] = []
        var notes: [String] = []
        var alsoNames: [String] = []
        var missing = ChangePreview.rewritten(in: params, workspace)
        let files = CardFiles(workspace)
        switch tool {
        case "write":
            if let path = path(params), case .whole(let content) = ChangeNames.piWrite.read(params) {
                diffs.append(FileDiff(path: absolute(path, workspace), oldText: current(path, workspace),
                                      newText: content, insideWorkspace: ChangePreview.inside(path, workspace)))
            }
        case "edit":
            // A part that can't be read is never left out of the card: the whole edit is refused.
            if let path = path(params), case .edits(let edits, _) = ChangeNames.piEdit.read(params) {
                let original = current(path, workspace)
                if let original, let applied = apply(edits, to: original) {
                    diffs.append(FileDiff(path: absolute(path, workspace), oldText: original, newText: applied,
                                          insideWorkspace: ChangePreview.inside(path, workspace)))
                } else {
                    // The text to replace isn't in the file as it is now; show the requested
                    // replacement itself (OpenClaw will report the mismatch if approved).
                    diffs.append(FileDiff(path: absolute(path, workspace), oldText: edits.map(\.old).joined(separator: "\n…\n"),
                                          newText: edits.map(\.new).joined(separator: "\n…\n"), insideWorkspace: ChangePreview.inside(path, workspace)))
                    notes.append(partial(path, workspace))
                }
            }
        case "apply_patch":
            if let parsed = patch(params["input"].string ?? params["patch"].string ?? "", files: files) {
                diffs = parsed.diffs
                notes += parsed.notes
                alsoNames = parsed.moves
                missing = ChangePreview.rewritten(parsed.names, workspace)
            }
        default:
            break
        }
        diffs = ChangePreview.withExisting(diffs, files)
        let names = diffs.map { ($0.path as NSString).lastPathComponent }
        let verb = tool == "write" ? (diffs.first?.isNew == true ? "Create" : "Replace") : "Edit"
        let title = names.isEmpty ? "Change files" : "\(verb) \(names.prefix(3).joined(separator: ", "))\(names.count > 3 ? " and \(names.count - 3) more" : "")"
        let outside = diffs.filter { !$0.insideWorkspace }.map(\.path)
        if diffs.isEmpty { notes.append("ShadowCode couldn't read the whole change, so it can't be shown.") }
        if !outside.isEmpty { notes.append("Outside the project folder: \(outside.joined(separator: ", ")). ShadowCode won't approve changes there.") }
        return PermissionAsk.card(requestID: requestID, kind: .edit, title: String(title.prefix(200)),
                                  notes: (["OpenClaw wants to use its \(tool) tool."] + notes).joined(separator: "\n"), text: "", diffs: diffs,
                                  options: [ApprovalOption(id: "allow_once", kind: "allow_once", name: "Approve"),
                                            ApprovalOption(id: "reject_once", kind: "reject_once", name: "Deny")],
                                  missing: missing, alsoNames: alsoNames)
    }

    static let pathNames = ["path", "file_path", "filePath"]

    static func path(_ params: JSONValue) -> String? {
        // Names that disagree, or one that isn't text, leave it open which file the tool would change.
        let given = pathNames.map { params[$0] }.filter { !$0.isNull }
        let values = Set(given.compactMap(\.string).filter { !$0.isEmpty })
        return values.count == 1 && given.allSatisfy { $0.string != nil } ? values.first : nil
    }

    static func absolute(_ path: String, _ workspace: PathGuard) -> String {
        path.hasPrefix("/") ? URL(fileURLWithPath: path).standardizedFileURL.path
                            : workspace.root.appendingPathComponent(path).standardizedFileURL.path
    }

    /// What is under a name now. `hidden` says why its text can't be shown, to follow "because".
    enum Content: Equatable {
        case missing, folder, text(String), hidden(String)

        var reason: String? {
            switch self {
            case .missing: "there is no such file"
            case .folder: "it is a folder"
            case .text: nil
            case .hidden(let reason): reason
            }
        }
    }

    /// `total`: how much more text the card can take.
    static func content(_ path: String, _ workspace: PathGuard, total: Int = CardFiles.limit) -> Content {
        guard let url = workspace.resolve(path) else { return .hidden("ShadowCode can't read it") }
        var info = stat()
        guard lstat(url.path, &info) == 0 else { return errno == ENOENT || errno == ENOTDIR ? .missing : .hidden("ShadowCode can't read it") }
        if (info.st_mode & S_IFMT) == S_IFDIR { return .folder }
        guard (info.st_mode & S_IFMT) == S_IFREG else { return .hidden("it isn't a regular file") }
        guard access(url.path, R_OK) == 0 else { return .hidden("ShadowCode can't read it") }
        guard Int(info.st_size) <= readLimit else {
            return .hidden("it is too large (\(Int64(info.st_size).formatted(.byteCount(style: .file))))")
        }
        guard Int(info.st_size) <= total else { return .hidden("the request names too many large files") }
        guard let data = try? Data(contentsOf: url) else { return .hidden("ShadowCode can't read it") }
        return String(data: data, encoding: .utf8).map(Content.text) ?? .hidden("it isn't text")
    }

    static func current(_ path: String, _ workspace: PathGuard) -> String? {
        if case .text(let text) = content(path, workspace) { text } else { nil }
    }

    /// What an edit's card says when it can't show the whole file.
    static func partial(_ path: String, _ workspace: PathGuard) -> String {
        content(path, workspace).reason.map { "This shows only the requested replacement, not the file, because \($0)." }
            ?? "The text to replace wasn't found exactly as written; this shows the requested replacement."
    }

    /// Applies each replacement once, in order; nil when one doesn't match exactly once.
    static func apply(_ edits: [ChangeNames.Reading.Replacement], to text: String) -> String? {
        guard !edits.isEmpty else { return nil }
        var result = text
        for edit in edits {
            let old = edit.old
            guard !old.isEmpty, let range = result.range(of: old),
                  result.range(of: old, range: range.upperBound..<result.endIndex) == nil else { return nil }
            result.replaceSubrange(range, with: edit.new)
        }
        return result
    }

    static let patchLineLimit = 20_000

    /// OpenClaw trims the line after "Update File", so spaces before "Move to" don't make it text of the file.
    private static func hidesMove(_ line: String) -> Bool {
        let text = line.unicodeScalars.drop { $0.properties.isWhitespace || $0 == "\u{FEFF}" }
        return text.count < line.unicodeScalars.count && text.starts(with: "*** Move to:".unicodeScalars)
    }

    /// The `*** Begin Patch` format: Add File (+lines), Delete File, Update File with `@@`
    /// hunks of context (space or blank), removed (-) and added (+) lines, optional Move to.
    /// Returns nil unless every line was understood, so a file can't be missing from the card.
    static func patch(_ input: String, files: CardFiles) -> (diffs: [FileDiff], notes: [String], moves: [String], names: [String])? {
        var diffs: [FileDiff] = []
        var notes: [String] = []
        var moves: [String] = []
        var names: [String] = []
        let workspace = files.workspace
        // Adding or deleting one file twice makes no sense, so what the agent would do isn't certain.
        var added: Set<String> = [], deleted: Set<String> = []
        enum Mode { case none, add, update, ended }
        var mode = Mode.none
        var path = ""
        var moveTarget: String?
        var old: [String] = [], new: [String] = []
        func inside(_ path: String) -> Bool { ChangePreview.inside(path, workspace) }
        func flush() {
            guard mode == .add || mode == .update else { return }
            diffs.append(FileDiff(path: absolute(path, workspace), oldText: mode == .add ? nil : old.joined(separator: "\n"),
                                  newText: new.joined(separator: "\n"), insideWorkspace: inside(path) && moveTarget.map(inside) ?? true))
            mode = .none; path = ""; moveTarget = nil; old = []; new = []
        }
        // Split on bytes: Swift treats CR LF as one character, which would join two patch lines.
        let lines = input.utf8.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
        guard lines.count <= patchLineLimit else { return nil }
        for raw in lines {
            let line = String(decoding: raw.last == UInt8(ascii: "\r") ? raw.dropLast() : raw, as: UTF8.self)
            func value(_ marker: String) -> String? {
                guard line.hasPrefix(marker) else { return nil }
                return line.dropFirst(marker.count).trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
            }
            // OpenClaw drops the one space after the marker. Any other stays in the name, so it can be refused.
            func name(_ marker: String) -> String? {
                guard line.hasPrefix(marker) else { return nil }
                let rest = line.dropFirst(marker.count)
                return String((rest.first == " " ? rest.dropFirst() : rest).reversed().drop { $0 == " " || $0 == "\t" }.reversed())
            }
            if let target = name("*** Add File:") ?? name("*** Update File:") {
                guard mode != .ended, !target.isEmpty else { return nil }
                flush(); mode = line.hasPrefix("*** Add") ? .add : .update
                if mode == .add, !added.insert(absolute(target, workspace)).inserted { return nil }
                path = target; names.append(target)
            } else if let target = name("*** Delete File:") {
                guard mode != .ended, !target.isEmpty, deleted.insert(absolute(target, workspace)).inserted else { return nil }
                flush(); names.append(target)
                let content = files.content(target)
                let text: String? = if case .text(let text) = content { text } else { nil }
                diffs.append(FileDiff(path: absolute(target, workspace), oldText: text ?? "", newText: "", insideWorkspace: inside(target)))
                notes.append("Deletes \(target)." + (content.reason.map { " Its content can't be shown, because \($0)." } ?? ""))
            } else if let target = name("*** Move to:") {
                guard mode == .update, moveTarget == nil, old.isEmpty, new.isEmpty, !target.isEmpty else { return nil }
                moveTarget = target
                moves.append(target); names.append(target)
                notes.append("Moves \(path) to \(target).")
                if let replaced = ChangePreview.replaced(byMoving: path, to: target, workspace) { notes.append(replaced) }
                if !inside(target) { notes.append("Outside the project folder: \(absolute(target, workspace)).") }
            } else if value("*** Begin Patch") == "" {
                guard mode == .none, diffs.isEmpty else { return nil }
            } else if value("*** End Patch") == "" {
                flush(); mode = .ended
            } else if value("*** End of File") == "" {
                guard mode == .update else { return nil }
            } else if line.hasPrefix("@@"), mode == .update {
                if !old.isEmpty || !new.isEmpty { old.append("…"); new.append("…") }
            } else if line.hasPrefix("+"), mode == .add || mode == .update {
                new.append(String(line.dropFirst()))
            } else if line.hasPrefix("-"), mode == .update {
                old.append(String(line.dropFirst()))
            } else if mode == .update, old.isEmpty, new.isEmpty, hidesMove(line) {
                return nil
            } else if line.isEmpty || line.hasPrefix(" "), mode == .update {
                old.append(String(line.dropFirst())); new.append(String(line.dropFirst()))
            } else if line.allSatisfy(\.isWhitespace), mode == .none || mode == .ended {
                continue
            } else {
                return nil
            }
        }
        flush()
        return diffs.isEmpty ? nil : (diffs, notes, moves, names)
    }
}

/// The names one agent's file tools use for the text of a change. Agents ignore names that are not
/// theirs, so a card made from such a name could show another change than the one that is made.
public struct ChangeNames: Sendable, Equatable {
    /// The whole new text of a file.
    var whole: String?
    var old: String?, new: String?
    /// Whether `edits` lists several replacements.
    var list = false
    /// The switch that replaces every match.
    var every: String?

    /// Pi 1.10.0 and OpenClaw 2026.12.8 (their source).
    static let piWrite = ChangeNames(whole: "content")
    static let piEdit = ChangeNames(old: "oldText", new: "newText", list: true)
    /// goose 1.63.0's developer tools (its program).
    static let goose = ChangeNames(whole: "content", old: "before", new: "after")
    /// Grok Build 1.0.112 (seen live 2026-12-15; its source is not public).
    static let grokBuild = ChangeNames(whole: "content", old: "old_string", new: "new_string", every: "replace_all")
    /// OpenCode sends its own diff for an edit, so only a write is read here.
    static let openCode = ChangeNames(whole: "content")
    /// For an agent whose names aren't known: a request that uses exactly one of these sets is read.
    static let any = [ChangeNames(whole: "content"), ChangeNames(whole: "contents"), piEdit, goose.pair,
                      ChangeNames(old: "old_string", new: "new_string", list: true, every: "replace_all"),
                      ChangeNames(old: "old_str", new: "new_str", list: true),
                      ChangeNames(old: "oldString", new: "newString", list: true, every: "replaceAll")]
    private var pair: ChangeNames { ChangeNames(old: old, new: new) }

    /// Names that make a request a change to a file, compared without "_" and capitals.
    private static let changes: Set = ["content", "contents", "edits", "before", "after",
                                       "oldstring", "newstring", "oldtext", "newtext", "oldstr", "newstr"]
    /// Other names that may hold text of a change, or say how often it is made.
    private static let more: Set = ["text", "newcontent", "newcontents", "filecontent", "filetext", "patch", "patchtext", "diff",
                                    "search", "find", "replace", "replacement", "with", "insert", "inserttext", "changes", "operations",
                                    "replaceall"]
    private static func plain(_ name: String) -> String { name.replacingOccurrences(of: "_", with: "").lowercased() }

    enum Reading: Equatable {
        case whole(String)
        case edits([Replacement], every: Bool)
        struct Replacement: Equatable { var old: String, new: String }
    }

    static func isText(_ name: String) -> Bool { changes.union(more).contains(plain(name)) }

    static func isChange(_ raw: JSONValue) -> Bool {
        (raw.object ?? [:]).contains { !$0.value.isNull && changes.contains(plain($0.key)) }
    }

    /// The change as the agent will read it. Nil when another name that may hold text is present, or
    /// a value isn't of the type the agent expects: then it isn't certain what the agent would do.
    func read(_ raw: JSONValue) -> Reading? {
        let own = [whole, old, new, list ? "edits" : nil, every].compactMap { $0 }
        guard let given = raw.object?.filter({ !$0.value.isNull && $0.value != .bool(false) }),
              !given.keys.contains(where: { !own.contains($0) && Self.changes.union(Self.more).contains(Self.plain($0)) }) else { return nil }
        var all = false
        if let every, !raw[every].isNull {
            guard let value = raw[every].bool else { return nil }
            all = value
        }
        // Null counts as absent, false doesn't.
        let named = [whole, old, new, list ? "edits" : nil].compactMap { $0 }.filter { !raw[$0].isNull }
        if let whole, named == [whole] { return raw[whole].string.map(Reading.whole) }
        if let old, let new, named == [old, new] {
            guard let before = raw[old].string, let after = raw[new].string else { return nil }
            return .edits([.init(old: before, new: after)], every: all)
        }
        guard named == ["edits"], let entries = raw["edits"].array, !entries.isEmpty else { return nil }
        let single = ChangeNames(old: old, new: new)
        let path = OpenClawToolPreview.path(raw).map(JSONValue.string)
        var edits: [Reading.Replacement] = []
        for entry in entries {
            // An edit of the list may not name another file.
            guard OpenClawToolPreview.pathNames.allSatisfy({ entry[$0].isNull || entry[$0] == path }),
                  case .edits(let one, _) = single.read(entry) else { return nil }
            edits += one
        }
        return .edits(edits, every: all)
    }
}

/// Diffs for an ACP permission request whose `toolCall.content` carries none, built from the
/// tool's `rawInput`. Grok Build 1.0.112 sends `{variant: "Write", file_path, content}` and
/// `{variant: "SearchReplace", file_path, old_string, new_string, replace_all}` with no diff
/// content (seen live 2026-12-15); without this the card would show no change at all.
public enum RawInputPreview {
    /// Replaces the exact bytes, as agents do. Swift compares whole characters, so it doesn't find a
    /// line feed after a carriage return. Nil when the result would be longer than `limit`.
    static func replacingAll(_ edit: ChangeNames.Reading.Replacement, in text: String, limit: Int) -> String? {
        let text = Array(text.utf8), old = Array(edit.old.utf8), new = Array(edit.new.utf8)
        var result: [UInt8] = []
        let whole = text.withUnsafeBufferPointer { text in
            var from = 0
            while from < text.count, let found = memmem(text.baseAddress! + from, text.count - from, old, old.count) {
                let at = UnsafeRawPointer(text.baseAddress!).distance(to: UnsafeRawPointer(found))
                result += text[from..<at]
                result += new
                from = at + old.count
                if result.count > limit { return false }
            }
            result += text[from...]
            return result.count <= limit
        }
        return whole ? String(decoding: result, as: UTF8.self) : nil
    }

    /// `names`: what the agent's tools use; nil when that isn't known.
    /// `unreadable`: the input is a change, but it isn't certain what the agent would make of it, so nothing is shown.
    public static func diffs(_ raw: JSONValue, names: ChangeNames? = nil, workspace: PathGuard) -> (diffs: [FileDiff], notes: [String], unreadable: Bool) {
        guard ChangeNames.isChange(raw), OpenClawToolPreview.pathNames.contains(where: { !raw[$0].isNull }) else { return ([], [], false) }
        // Each set refuses the names of the others, so at most one of them can read the request.
        guard let path = OpenClawToolPreview.path(raw),
              let change = (names.map { [$0] } ?? ChangeNames.any).lazy.compactMap({ $0.read(raw) }).first else { return ([], [], true) }
        let absolute = OpenClawToolPreview.absolute(path, workspace)
        let inside = ChangePreview.inside(path, workspace)
        let original = OpenClawToolPreview.current(path, workspace)
        switch change {
        case .whole(let content):
            return ([FileDiff(path: absolute, oldText: original, newText: content, insideWorkspace: inside)], [], false)
        case .edits(let edits, let every):
            if let original {
                var applied: String? = original
                // Replacing every match can turn a short request into any amount of text.
                if every {
                    for edit in edits where !edit.old.isEmpty {
                        applied = applied.flatMap { replacingAll(edit, in: $0, limit: CardFiles.limit) }
                    }
                    guard applied != nil else { return ([], [], true) }
                } else { applied = OpenClawToolPreview.apply(edits, to: original) }
                if let applied, !applied.utf8.elementsEqual(original.utf8) {
                    return ([FileDiff(path: absolute, oldText: original, newText: applied, insideWorkspace: inside)], [], false)
                }
            }
            return ([FileDiff(path: absolute, oldText: edits.map(\.old).joined(separator: "\n…\n"),
                              newText: edits.map(\.new).joined(separator: "\n…\n"), insideWorkspace: inside)],
                    [OpenClawToolPreview.partial(path, workspace)], false)
        }
    }
}
