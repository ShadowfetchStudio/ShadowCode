import Foundation

/// Completes the preview of a file change: every path the request names is checked, whether or
/// not the agent attached a diff for it. A change that can't be shown is never offered for approval.
enum ChangePreview {
    /// What Activity says when a change is refused without a card.
    static func declined(_ title: String) -> String { "Declined, because ShadowCode couldn't show the change: \(title)" }

    /// Whether an agent's path stays inside the project, however the agent may read it.
    static func inside(_ path: String, _ workspace: PathGuard) -> Bool { workspace.containsEveryReading(of: path) }

    /// Why a change to one of these names can only be denied although it is inside the project, or nil.
    static func rewritten(_ names: [String], _ workspace: PathGuard) -> String? {
        switch names.lazy.compactMap(workspace.rewriting).first {
        case nil: nil
        case .space: "This name contains an unusual space, so ShadowCode can't tell which file would change. It can only be denied."
        case .at: "The agent may leave out the \u{201C}@\u{201D} at the start of this name, so another file could change. It can only be denied."
        case .ending: "The agent may change the ending of this name, so another file could change. It can only be denied."
        case .linkedFolder: "This name goes through a linked folder and back, so ShadowCode can't tell which file would change. It can only be denied."
        }
    }

    /// The same, for the names in a tool's input.
    static func rewritten(in input: JSONValue, _ workspace: PathGuard) -> String? { rewritten(paths(input, pathKeys + destinationKeys), workspace) }

    /// A change without old text is a new file only when nothing is there. Otherwise its text is
    /// added, or the reason why it can't be shown. What agents say about it isn't relied on.
    static func withExisting(_ diffs: [FileDiff], _ workspace: PathGuard) -> [FileDiff] {
        diffs.map { diff in
            guard diff.oldText == nil, diff.insideWorkspace else { return diff }
            var diff = diff
            switch OpenClawToolPreview.content(diff.path, workspace) {
            case .missing: break
            case .text(let text): diff.oldText = text
            case .folder: diff.unshown = "There is already a folder with this name, so the change may not work."
            case .hidden(let reason): diff.unshown = "Replaces an existing file. Its current content isn't shown, because \(reason)."
            }
            return diff
        }
    }

    private static let pathKeys = ["path", "file_path", "filePath", "filepath", "file", "target_file", "paths", "files"]
    private static let sourceKeys = ["source", "src", "from", "old_path", "oldPath"]
    private static let destinationKeys = ["destination", "dest", "new_path", "newPath", "move_path", "movePath"]

    /// The paths in a tool's input: at the top level, in a nested argument object, and in each listed edit.
    private static func paths(_ raw: JSONValue, _ keys: [String]) -> [String] {
        var objects = [raw] + ["arguments", "args", "input", "params", "parameters"].map { raw[$0] }
        objects += objects.flatMap { object in ["edits", "files", "changes", "operations"].flatMap { object[$0].array ?? [] } }
        return objects.flatMap { object in
            keys.flatMap { key in (object[key].string.map { [$0] } ?? object[key].array?.compactMap(\.string) ?? []).filter { !$0.isEmpty } }
        }
    }

    /// `kind` is ACP's `edit`, `delete` or `move`. Returns nil if any part of the change can't be shown.
    static func complete(_ given: [FileDiff], kind: String, input: JSONValue, locations: [String],
                         workspace: PathGuard) -> (diffs: [FileDiff], notes: [String], alsoNames: [String])? {
        func location(_ path: String) -> String { workspace.resolve(path)?.path ?? OpenClawToolPreview.absolute(path, workspace) }
        // "from" and "to" can hold text in an edit, so they count as paths only in a move.
        let isMove = kind == "move"
        let destinations = paths(input, destinationKeys + (isMove ? ["to", "target"] : []))
        let sources = paths(input, pathKeys + (isMove ? sourceKeys : [])) + locations
        var diffs = given
        var notes: [String] = []
        var also: [String] = []
        var seen = Set(given.map { location($0.path) })
        var outside = given.filter { !$0.insideWorkspace }.map(\.path)

        if isMove, given.isEmpty {
            let targets = Set(destinations.map(location))
            let origins = Set(sources.map(location)).subtracting(targets)
            guard origins.count == 1, targets.count == 1, let source = origins.first, let target = targets.first else { return nil }
            notes.append("Moves \(source) to \(target).")
            if inside(source, workspace), inside(target, workspace), destinations.allSatisfy({ inside($0, workspace) }) {
                guard let text = OpenClawToolPreview.current(source, workspace) else { return nil }
                let replaced = OpenClawToolPreview.current(target, workspace)
                // A target that exists but can't be read would be replaced unseen.
                guard replaced != nil || !FileManager.default.fileExists(atPath: target) else { return nil }
                diffs = [FileDiff(path: source, oldText: text, newText: "", insideWorkspace: true),
                         FileDiff(path: target, oldText: replaced, newText: text, insideWorkspace: true)]
                seen.formUnion([source, target])
            }
        }
        for path in sources + destinations where !inside(path, workspace) || !seen.contains(location(path)) {
            let place = location(path)
            if !inside(path, workspace) {
                // Its contents are never read. The card names it, and it can only be denied.
                guard !outside.contains(place) else { continue }
                outside.append(place)
                diffs.append(FileDiff(path: place, oldText: "", newText: "", insideWorkspace: false))
            } else if kind == "delete" {
                guard let text = OpenClawToolPreview.current(path, workspace) else { return nil }
                diffs.append(FileDiff(path: place, oldText: text, newText: "", insideWorkspace: true))
                notes.append("Deletes \(place).")
            } else if !given.isEmpty {
                notes.append("Also names \(place).")
                also.append(place)
            }
            seen.insert(place)
        }
        guard !diffs.isEmpty else { return nil }
        if !outside.isEmpty { notes.insert("Outside the project folder: \(outside.joined(separator: ", "))", at: 0) }
        return (diffs, notes, also)
    }
}
