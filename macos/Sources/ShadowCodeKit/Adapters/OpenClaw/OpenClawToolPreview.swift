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
        switch tool {
        case "write":
            if let path = path(params), let content = params["content"].string {
                diffs.append(FileDiff(path: absolute(path, workspace), oldText: current(path, workspace),
                                      newText: content, insideWorkspace: ChangePreview.inside(path, workspace)))
            }
        case "edit":
            let requested = params["edits"].array ?? [params]
            let edits = requested.compactMap { edit -> (String, String)? in
                guard let old = edit["oldText"].string ?? edit["old_string"].string else { return nil }
                return (old, edit["newText"].string ?? edit["new_string"].string ?? "")
            }
            // A part that can't be read is never left out of the card: the whole edit is refused.
            if let path = path(params), !edits.isEmpty, edits.count == requested.count, !hasEditBesideList(params) {
                let original = current(path, workspace)
                if let original, let applied = apply(edits, to: original) {
                    diffs.append(FileDiff(path: absolute(path, workspace), oldText: original, newText: applied,
                                          insideWorkspace: ChangePreview.inside(path, workspace)))
                } else {
                    // The text to replace isn't in the file as it is now; show the requested
                    // replacement itself (OpenClaw will report the mismatch if approved).
                    diffs.append(FileDiff(path: absolute(path, workspace), oldText: edits.map(\.0).joined(separator: "\n…\n"),
                                          newText: edits.map(\.1).joined(separator: "\n…\n"), insideWorkspace: ChangePreview.inside(path, workspace)))
                    notes.append(partial(path, workspace))
                }
            }
        case "apply_patch":
            if let parsed = patch(params["input"].string ?? params["patch"].string ?? "", workspace: workspace) {
                diffs = parsed.diffs
                notes += parsed.notes
                alsoNames = parsed.moves
                missing = ChangePreview.rewritten(parsed.names, workspace)
            }
        default:
            break
        }
        diffs = ChangePreview.withExisting(diffs, workspace)
        let names = diffs.map { ($0.path as NSString).lastPathComponent }
        let verb = tool == "write" ? (diffs.first?.isNew == true ? "Create" : "Replace") : "Edit"
        let title = names.isEmpty ? "Change files" : "\(verb) \(names.prefix(3).joined(separator: ", "))\(names.count > 3 ? " and \(names.count - 3) more" : "")"
        let outside = diffs.filter { !$0.insideWorkspace }.map(\.path)
        if diffs.isEmpty { notes.append("ShadowCode couldn't read the whole change, so it can't be shown.") }
        if !outside.isEmpty { notes.append("Outside the project folder: \(outside.joined(separator: ", ")). ShadowCode won't approve changes there.") }
        return PermissionAsk.card(requestID: requestID, kind: .edit, title: String(title.prefix(200)),
                                  text: (["OpenClaw wants to use its \(tool) tool."] + notes).joined(separator: "\n"), diffs: diffs,
                                  options: [ApprovalOption(id: "allow_once", kind: "allow_once", name: "Approve"),
                                            ApprovalOption(id: "reject_once", kind: "reject_once", name: "Deny")],
                                  missing: missing, alsoNames: alsoNames)
    }

    static func path(_ params: JSONValue) -> String? {
        // Two names that disagree leave it open which file the tool would change.
        let values = Set(["path", "file_path", "filePath"].compactMap { params[$0].string }.filter { !$0.isEmpty })
        return values.count == 1 ? values.first : nil
    }

    /// Pi and OpenClaw add a replacement written beside the list of edits to that list.
    static func hasEditBesideList(_ params: JSONValue) -> Bool {
        !params["edits"].isNull && ["oldText", "old_string", "old_str"].contains { params[$0].string != nil }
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

    static func content(_ path: String, _ workspace: PathGuard) -> Content {
        guard let url = workspace.resolve(path) else { return .hidden("ShadowCode can't read it") }
        var info = stat()
        guard lstat(url.path, &info) == 0 else { return errno == ENOENT || errno == ENOTDIR ? .missing : .hidden("ShadowCode can't read it") }
        if (info.st_mode & S_IFMT) == S_IFDIR { return .folder }
        guard (info.st_mode & S_IFMT) == S_IFREG else { return .hidden("it isn't a regular file") }
        guard access(url.path, R_OK) == 0 else { return .hidden("ShadowCode can't read it") }
        guard Int(info.st_size) <= readLimit else {
            return .hidden("it is too large (\(Int64(info.st_size).formatted(.byteCount(style: .file))))")
        }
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
    static func apply(_ edits: [(String, String)], to text: String) -> String? {
        guard !edits.isEmpty else { return nil }
        var result = text
        for (old, new) in edits {
            guard !old.isEmpty, let range = result.range(of: old),
                  result.range(of: old, range: range.upperBound..<result.endIndex) == nil else { return nil }
            result.replaceSubrange(range, with: new)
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
    static func patch(_ input: String, workspace: PathGuard) -> (diffs: [FileDiff], notes: [String], moves: [String], names: [String])? {
        var diffs: [FileDiff] = []
        var notes: [String] = []
        var moves: [String] = []
        var names: [String] = []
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
                flush(); mode = line.hasPrefix("*** Add") ? .add : .update; path = target; names.append(target)
            } else if let target = name("*** Delete File:") {
                guard mode != .ended, !target.isEmpty else { return nil }
                flush(); names.append(target)
                let text = current(target, workspace)
                diffs.append(FileDiff(path: absolute(target, workspace), oldText: text ?? "", newText: "", insideWorkspace: inside(target)))
                notes.append("Deletes \(target)." + (content(target, workspace).reason.map { " Its content can't be shown, because \($0)." } ?? ""))
            } else if let target = name("*** Move to:") {
                guard mode == .update, moveTarget == nil, old.isEmpty, new.isEmpty, !target.isEmpty else { return nil }
                moveTarget = target
                moves.append(target); names.append(target)
                notes.append("Moves \(path) to \(target).")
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

/// Diffs for an ACP permission request whose `toolCall.content` carries none, built from the
/// tool's `rawInput`. Grok Build 1.0.112 sends `{variant: "Write", file_path, content}` and
/// `{variant: "SearchReplace", file_path, old_string, new_string, replace_all}` with no diff
/// content (seen live 2026-12-15); without this the card would show no change at all.
public enum RawInputPreview {
    /// `unreadable`: the input is an edit, but part of it couldn't be read, so nothing is shown.
    public static func diffs(_ raw: JSONValue, workspace: PathGuard) -> (diffs: [FileDiff], notes: [String], unreadable: Bool) {
        guard let path = OpenClawToolPreview.path(raw) else { return ([], [], false) }
        let absolute = OpenClawToolPreview.absolute(path, workspace)
        let inside = ChangePreview.inside(path, workspace)
        let original = OpenClawToolPreview.current(path, workspace)
        if let content = raw["content"].string ?? raw["contents"].string, raw["old_string"].isNull {
            return ([FileDiff(path: absolute, oldText: original, newText: content, insideWorkspace: inside)], [], false)
        }
        let requested = raw["edits"].array ?? [raw]
        let edits: [(String, String)] = requested.compactMap { edit in
            // goose's developer edit uses `before`/`after`.
            guard let old = edit["old_string"].string ?? edit["oldText"].string ?? edit["old_str"].string ?? edit["before"].string else { return nil }
            return (old, edit["new_string"].string ?? edit["newText"].string ?? edit["new_str"].string ?? edit["after"].string ?? "")
        }
        let listed = raw["edits"].array != nil
        let elsewhere = listed && requested.contains { ($0["path"].string ?? $0["file_path"].string ?? path) != path }
        guard !edits.isEmpty, edits.count == requested.count, !elsewhere, !OpenClawToolPreview.hasEditBesideList(raw) else { return ([], [], listed) }
        if let original {
            let applied: String? = raw["replace_all"].bool == true
                ? edits.reduce(original) { text, edit in edit.0.isEmpty ? text : text.replacingOccurrences(of: edit.0, with: edit.1) }
                : OpenClawToolPreview.apply(edits, to: original)
            if let applied, applied != original {
                return ([FileDiff(path: absolute, oldText: original, newText: applied, insideWorkspace: inside)], [], false)
            }
        }
        return ([FileDiff(path: absolute, oldText: edits.map(\.0).joined(separator: "\n…\n"), newText: edits.map(\.1).joined(separator: "\n…\n"),
                          insideWorkspace: inside)],
                [OpenClawToolPreview.partial(path, workspace)], false)
    }
}
