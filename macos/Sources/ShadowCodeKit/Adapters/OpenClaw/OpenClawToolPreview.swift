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
        switch tool {
        case "write":
            if let path = path(params) {
                diffs.append(FileDiff(path: absolute(path, workspace), oldText: current(path, workspace),
                                      newText: params["content"].string ?? "", insideWorkspace: workspace.contains(path)))
            }
        case "edit":
            if let path = path(params) {
                let edits = (params["edits"].array ?? [params]).compactMap { edit -> (String, String)? in
                    guard let old = edit["oldText"].string ?? edit["old_string"].string else { return nil }
                    return (old, edit["newText"].string ?? edit["new_string"].string ?? "")
                }
                let original = current(path, workspace)
                if let original, let applied = apply(edits, to: original) {
                    diffs.append(FileDiff(path: absolute(path, workspace), oldText: original, newText: applied,
                                          insideWorkspace: workspace.contains(path)))
                } else {
                    // The text to replace isn't in the file as it is now; show the requested
                    // replacement itself (OpenClaw will report the mismatch if approved).
                    diffs.append(FileDiff(path: absolute(path, workspace), oldText: edits.map(\.0).joined(separator: "\n…\n"),
                                          newText: edits.map(\.1).joined(separator: "\n…\n"), insideWorkspace: workspace.contains(path)))
                    notes.append(original == nil ? "The file can't be read for a full preview; this shows the requested replacement."
                                                 : "The text to replace wasn't found exactly as written; this shows the requested replacement.")
                }
            }
        case "apply_patch":
            let parsed = patch(params["input"].string ?? params["patch"].string ?? "", workspace: workspace)
            diffs = parsed.diffs
            notes += parsed.notes
        default:
            break
        }
        let names = diffs.map { ($0.path as NSString).lastPathComponent }
        let verb = tool == "write" ? (diffs.first?.oldText == nil ? "Create" : "Replace") : "Edit"
        let title = names.isEmpty ? "Change files" : "\(verb) \(names.prefix(3).joined(separator: ", "))\(names.count > 3 ? " and \(names.count - 3) more" : "")"
        let outside = diffs.filter { !$0.insideWorkspace }.map(\.path)
        if !outside.isEmpty { notes.append("Outside the project folder: \(outside.joined(separator: ", ")). ShadowCode won't approve changes there.") }
        return PermissionAsk(requestID: requestID, kind: .edit, title: String(title.prefix(200)),
                             detail: (["OpenClaw wants to use its \(tool) tool."] + notes).joined(separator: "\n"),
                             diffs: Array(diffs.prefix(20)),
                             options: [ApprovalOption(id: "allow_once", kind: "allow_once", name: "Approve"),
                                       ApprovalOption(id: "reject_once", kind: "reject_once", name: "Deny")])
    }

    static func path(_ params: JSONValue) -> String? {
        let value = params["path"].string ?? params["file_path"].string ?? params["filePath"].string
        return value?.isEmpty == false ? value : nil
    }

    static func absolute(_ path: String, _ workspace: PathGuard) -> String {
        path.hasPrefix("/") ? URL(fileURLWithPath: path).standardizedFileURL.path
                            : workspace.root.appendingPathComponent(path).standardizedFileURL.path
    }

    static func current(_ path: String, _ workspace: PathGuard) -> String? {
        guard let url = workspace.resolve(path) else { return nil }
        var info = stat()
        guard lstat(url.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG,
              Int(info.st_size) <= readLimit, let data = try? Data(contentsOf: url) else { return nil }
        return String(data: data, encoding: .utf8)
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

    /// The `*** Begin Patch` format: Add File (+lines), Delete File, Update File with `@@`
    /// hunks of context (space), removed (-) and added (+) lines, optional Move to.
    static func patch(_ input: String, workspace: PathGuard) -> (diffs: [FileDiff], notes: [String]) {
        var diffs: [FileDiff] = []
        var notes: [String] = []
        enum Mode { case none, add, update }
        var mode = Mode.none
        var path = ""
        var moveTarget: String?
        var old: [String] = [], new: [String] = []
        func flush() {
            guard mode != .none, !path.isEmpty else { return }
            let inside = workspace.contains(path) && (moveTarget.map { workspace.contains($0) } ?? true)
            switch mode {
            case .add: diffs.append(FileDiff(path: absolute(path, workspace), oldText: nil, newText: new.joined(separator: "\n"), insideWorkspace: inside))
            case .update: diffs.append(FileDiff(path: absolute(path, workspace), oldText: old.joined(separator: "\n"), newText: new.joined(separator: "\n"), insideWorkspace: inside))
            case .none: break
            }
            mode = .none; path = ""; moveTarget = nil; old = []; new = []
        }
        for raw in input.split(separator: "\n", omittingEmptySubsequences: false).prefix(20_000) {
            let line = String(raw).trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
            if line.hasPrefix("*** Add File: ") {
                flush(); mode = .add; path = String(line.dropFirst("*** Add File: ".count))
            } else if line.hasPrefix("*** Update File: ") {
                flush(); mode = .update; path = String(line.dropFirst("*** Update File: ".count))
            } else if line.hasPrefix("*** Delete File: ") {
                flush()
                let target = String(line.dropFirst("*** Delete File: ".count))
                diffs.append(FileDiff(path: absolute(target, workspace), oldText: current(target, workspace) ?? "", newText: "",
                                      insideWorkspace: workspace.contains(target)))
                notes.append("Deletes \(target).")
            } else if line.hasPrefix("*** Move to: ") {
                let target = String(line.dropFirst("*** Move to: ".count))
                moveTarget = target
                notes.append("Moves \(path) to \(target).")
                if !workspace.contains(target) { notes.append("Outside the project folder: \(absolute(target, workspace)).") }
            } else if line.hasPrefix("*** ") {
                if line.hasPrefix("*** End Patch") { flush() }
            } else if line.hasPrefix("@@") {
                if mode == .update && (!old.isEmpty || !new.isEmpty) { old.append("…"); new.append("…") }
            } else if mode == .add, line.hasPrefix("+") {
                new.append(String(line.dropFirst()))
            } else if mode == .update {
                if line.hasPrefix("+") { new.append(String(line.dropFirst())) }
                else if line.hasPrefix("-") { old.append(String(line.dropFirst())) }
                else if line.hasPrefix(" ") { old.append(String(line.dropFirst())); new.append(String(line.dropFirst())) }
            }
        }
        flush()
        if diffs.isEmpty { notes.append("The patch couldn't be read for a preview.") }
        return (diffs, notes)
    }
}

/// Diffs for an ACP permission request whose `toolCall.content` carries none, built from the
/// tool's `rawInput`. Grok Build 1.0.112 sends `{variant: "Write", file_path, content}` and
/// `{variant: "SearchReplace", file_path, old_string, new_string, replace_all}` with no diff
/// content (seen live 2026-12-15); without this the card would show no change at all.
public enum RawInputPreview {
    public static func diffs(_ raw: JSONValue, workspace: PathGuard) -> (diffs: [FileDiff], notes: [String]) {
        guard let path = OpenClawToolPreview.path(raw) else { return ([], []) }
        let absolute = OpenClawToolPreview.absolute(path, workspace)
        let inside = workspace.contains(path)
        let original = OpenClawToolPreview.current(path, workspace)
        if let content = raw["content"].string ?? raw["contents"].string, raw["old_string"].isNull {
            return ([FileDiff(path: absolute, oldText: original, newText: content, insideWorkspace: inside)], [])
        }
        let edits: [(String, String)] = (raw["edits"].array ?? [raw]).compactMap { edit in
            // goose's developer edit uses `before`/`after`.
            guard let old = edit["old_string"].string ?? edit["oldText"].string ?? edit["old_str"].string ?? edit["before"].string else { return nil }
            return (old, edit["new_string"].string ?? edit["newText"].string ?? edit["new_str"].string ?? edit["after"].string ?? "")
        }
        guard !edits.isEmpty else { return ([], []) }
        if let original {
            let applied: String? = raw["replace_all"].bool == true
                ? edits.reduce(original) { text, edit in edit.0.isEmpty ? text : text.replacingOccurrences(of: edit.0, with: edit.1) }
                : OpenClawToolPreview.apply(edits, to: original)
            if let applied, applied != original {
                return ([FileDiff(path: absolute, oldText: original, newText: applied, insideWorkspace: inside)], [])
            }
        }
        return ([FileDiff(path: absolute, oldText: edits.map(\.0).joined(separator: "\n…\n"), newText: edits.map(\.1).joined(separator: "\n…\n"),
                          insideWorkspace: inside)],
                [original == nil ? "The file can't be read for a full preview; this shows the requested replacement."
                                 : "The text to replace wasn't found exactly as written; this shows the requested replacement."])
    }
}
