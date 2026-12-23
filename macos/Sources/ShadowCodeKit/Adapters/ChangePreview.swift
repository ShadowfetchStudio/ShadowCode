import Foundation

/// The current text of the files that one card shows, up to a total for the whole card: a short
/// request can name many large files, or one file many times.
final class CardFiles {
    static let limit = 8 << 20
    let workspace: PathGuard
    private var left = limit

    init(_ workspace: PathGuard) { self.workspace = workspace }

    func content(_ path: String) -> OpenClawToolPreview.Content {
        let content = OpenClawToolPreview.content(path, workspace, total: left)
        if case .text(let text) = content { left -= text.utf8.count }
        return content
    }

    func current(_ path: String) -> String? {
        if case .text(let text) = content(path) { text } else { nil }
    }
}

/// Completes the preview of a file change: every path the request names is checked, whether or
/// not the agent attached a diff for it. A change that can't be shown is never offered for approval.
enum ChangePreview {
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
    static func withExisting(_ diffs: [FileDiff], _ files: CardFiles) -> [FileDiff] {
        diffs.map { diff in
            guard diff.oldText == nil, diff.insideWorkspace else { return diff }
            var diff = diff
            switch files.content(diff.path) {
            case .missing: break
            case .text(let text): diff.oldText = text
            case .folder: diff.unshown = "There is already a folder with this name, so the change may not work."
            case .hidden(let reason): diff.unshown = "Replaces an existing file. Its current content isn't shown, because \(reason)."
            }
            return diff
        }
    }

    /// What a card says when something is already at the place a file is moved to, or nil. Whether the
    /// agent would replace it isn't known. Renaming only the capitals of a name finds the same file.
    static func replaced(byMovingTo target: String, from sources: Set<FileID>, _ workspace: PathGuard) -> String? {
        guard let there = FileID(target, workspace), !sources.contains(there) else { return nil }
        return "There is already something at \(OpenClawToolPreview.absolute(target, workspace)). This move may replace it."
    }

    /// Which file on which disk a name leads to now; nil when there is none, or outside the project.
    struct FileID: Hashable {
        let disk: dev_t, number: ino_t

        init?(_ path: String, _ workspace: PathGuard) {
            var info = stat()
            guard ChangePreview.inside(path, workspace), let url = workspace.resolve(path), lstat(url.path, &info) == 0 else { return nil }
            (disk, number) = (info.st_dev, info.st_ino)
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
                         files: CardFiles) -> (diffs: [FileDiff], notes: [String], alsoNames: [String])? {
        let workspace = files.workspace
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
                guard let text = files.current(source) else { return nil }
                let replaced = files.current(target)
                // A target that exists but can't be read would be replaced unseen.
                guard replaced != nil || !FileManager.default.fileExists(atPath: target) else { return nil }
                diffs = [FileDiff(path: source, oldText: text, newText: "", insideWorkspace: true),
                         FileDiff(path: target, oldText: replaced, newText: text, insideWorkspace: true)]
                seen.formUnion([source, target])
            }
        }
        lazy var moved = Set((sources + given.map(\.path)).compactMap { FileID($0, workspace) })
        for path in sources + destinations where !inside(path, workspace) || !seen.contains(location(path)) {
            let place = location(path)
            if !inside(path, workspace) {
                // Its contents are never read. The card names it, and it can only be denied.
                guard !outside.contains(place) else { continue }
                outside.append(place)
                diffs.append(FileDiff(path: place, oldText: "", newText: "", insideWorkspace: false))
            } else if kind == "delete" {
                guard let text = files.current(path) else { return nil }
                diffs.append(FileDiff(path: place, oldText: text, newText: "", insideWorkspace: true))
                notes.append("Deletes \(place).")
            } else if !given.isEmpty {
                notes.append("Also names \(place).")
                also.append(place)
                if destinations.contains(path), let replaced = replaced(byMovingTo: path, from: moved, workspace) { notes.append(replaced) }
            }
            seen.insert(place)
        }
        guard !diffs.isEmpty else { return nil }
        if !outside.isEmpty { notes.insert("Outside the project folder: \(outside.joined(separator: ", "))", at: 0) }
        return (diffs, notes, also)
    }
}
