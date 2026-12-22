import Foundation

/// Files that a request would change and that are no longer as they were when it was made.
/// `Coordinator.decide` throws this instead of approving. Handing it back approves anyway, but
/// only for exactly what it describes.
public struct NewerChanges: Error, Sendable, Equatable {
    public enum Change: Sendable, Equatable {
        case changed, created, deleted
        /// Another approved request for the same file has not been carried out yet.
        case unfinished
        /// A folder, a special file, or one that is too large or can't be read.
        case unchecked
    }

    public struct File: Sendable, Equatable {
        public var name: String
        public var change: Change
    }

    public var approvalID: String
    public var files: [File]
    /// What was on disk, by the name in the request.
    var found: [String: FileState]
    /// The approved requests that were still being carried out.
    var unfinished: Set<String>

    /// Whether this warning already told the person all of what `newer` says.
    func covers(_ newer: NewerChanges) -> Bool {
        approvalID == newer.approvalID && found == newer.found && newer.unfinished.isSubset(of: unfinished)
    }

    public var title: String {
        guard files.count == 1, let file = files.first else { return "\(files.count.formatted()) files may have newer changes" }
        return switch file.change {
        case .changed: "“\(file.name)” has changed"
        case .created: "“\(file.name)” now exists"
        case .deleted: "“\(file.name)” was deleted or moved"
        case .unfinished: "Another change to “\(file.name)” was just approved"
        case .unchecked: "ShadowCode can't check “\(file.name)”"
        }
    }

    public var message: String {
        guard files.count == 1, let file = files.first else {
            let shown = files.prefix(6).map { file in
                switch file.change {
                case .changed: "• \(file.name) has changed."
                case .created: "• \(file.name) now exists."
                case .deleted: "• \(file.name) was deleted or moved."
                case .unfinished: "• Another change to \(file.name) was just approved."
                case .unchecked: "• \(file.name) can't be checked."
                }
            }
            let more = files.count > shown.count ? ["• And \((files.count - shown.count).formatted()) more."] : []
            return (["Since this was proposed:"] + shown + more + ["Approving could replace newer changes."]).joined(separator: "\n")
        }
        return switch file.change {
        case .changed: "It changed after this was proposed. Approving could replace those changes."
        case .created: "It was created after this was proposed. Approving could replace it."
        case .deleted: "This happened after the change was proposed. Approving could undo it."
        case .unfinished: "That change may not be saved yet. Approving this one too could replace it."
        case .unchecked: "It may have changed after this was proposed. Approving could replace newer changes."
        }
    }
}

extension NewerChanges: LocalizedError {
    public var errorDescription: String? { "\(title). \(message)" }
}

/// What is on disk at a place a request names.
struct FileState: Sendable, Equatable {
    enum Content: Sendable, Equatable {
        case missing
        /// SHA-256 of the whole file.
        case bytes(String)
        /// Not read. It never counts as unchanged, but the stamp tells one warning from the next.
        case unchecked(Stamp)
    }

    struct Stamp: Sendable, Equatable {
        var values: [Int64]
    }

    /// Links are followed, so a link that leads somewhere else is a different place.
    var path: String
    var content: Content

    /// Larger files are not read: a card must not wait for a disk image. Agents' previews stop at 2 MB.
    static let sizeLimit = 64 << 20

    /// The state now, and when the file was last touched. Reads the file, so call it off the actors.
    static func read(_ path: String) -> (state: FileState, touched: Date?) {
        var info = stat()
        guard lstat(path, &info) == 0 else {
            let reason = errno
            return (FileState(path: path, content: reason == ENOENT || reason == ENOTDIR ? .missing : .unchecked(Stamp(values: [Int64(reason)]))), nil)
        }
        let touched = Date(timeIntervalSince1970: Double(info.st_ctimespec.tv_sec) + Double(info.st_ctimespec.tv_nsec) / 1e9)
        // Opening a pipe would wait, and reading a file that is only in iCloud would download it.
        if (info.st_mode & S_IFMT) == S_IFREG, info.st_size <= sizeLimit, info.st_flags & UInt32(SF_DATALESS) == 0,
           let hash = try? FileHash.sha256(URL(fileURLWithPath: path)) {
            return (FileState(path: path, content: .bytes(hash)), touched)
        }
        let stamp = Stamp(values: [Int64(info.st_dev), Int64(info.st_ino), Int64(info.st_mode), info.st_size,
                                   Int64(info.st_mtimespec.tv_sec), Int64(info.st_mtimespec.tv_nsec),
                                   Int64(info.st_ctimespec.tv_sec), Int64(info.st_ctimespec.tv_nsec)])
        return (FileState(path: path, content: .unchecked(stamp)), touched)
    }

    /// The states of the named files, by name. A name that leads outside the project has none, and
    /// nothing there is read.
    /// (A plain async function, so it runs off the coordinator and other rooms go on.)
    static func read(_ names: [String], in scope: PathGuard) async -> [String: (state: FileState, touched: Date?)] {
        var found: [String: (state: FileState, touched: Date?)] = [:]
        for name in Set(names) {
            if let url = scope.resolve(name) { found[name] = read(url.path) }
        }
        return found
    }
}

/// The files a request would change, as they were when its card was made.
struct NotedFiles: Sendable {
    /// The paths as the request gives them, each once.
    let names: [String]
    let scope: PathGuard
    /// Nil when nothing was noted. A file without a state had already changed when the card was made.
    private(set) var states: [String: FileState]?

    init(names given: [String], scope: PathGuard) {
        self.scope = scope
        // Some agents drop a leading "@" before they open a file, so both places count.
        let both = given.flatMap { name -> [String] in
            let local = Self.local(name, scope)
            return local.hasPrefix("@") ? [name, String(local.dropFirst())] : [name]
        }
        names = both.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    static func note(_ ask: PermissionAsk, in scope: PathGuard) async -> NotedFiles {
        var noted = NotedFiles(names: ask.diffs.map(\.path) + ask.alsoNames, scope: scope)
        guard !noted.names.isEmpty else { return noted }
        var states = await FileState.read(noted.names, in: scope)
        // The card shows what the agent saw when it asked. A file that was touched after that, or
        // that is gone although the card shows its text, is not the file on the card.
        states = states.filter { $0.value.touched.map { $0 <= ask.made } ?? true }
        for diff in ask.diffs where diff.oldText?.isEmpty == false && states[diff.path]?.state.content == .missing { states[diff.path] = nil }
        noted.states = states.mapValues(\.state)
        return noted
    }

    /// The path inside the project, or the name alone.
    func title(_ name: String) -> String { Self.local(name, scope) }

    private static func local(_ name: String, _ scope: PathGuard) -> String {
        guard name.hasPrefix("/") else { return name }
        let place = scope.resolve((name as NSString).deletingLastPathComponent)?.path ?? ""
        let root = scope.root.path, file = (name as NSString).lastPathComponent
        return place.hasPrefix(root + "/") ? place.dropFirst(root.count + 1) + "/" + file : file
    }

    /// What to tell the person before this may be approved, or nil when every file is as it was.
    /// `approved`: other requests that were approved and may not be carried out yet.
    func newerChanges(_ approvalID: String, now: [String: FileState], approved: [String: [FileState]]) -> NewerChanges? {
        var files: [NewerChanges.File] = []
        var unfinished: Set<String> = []
        for name in names {
            guard let current = now[name] else { continue }
            // Still exactly as when the other request was approved: its change is yet to come.
            let waiting = approved.filter { $0.value.contains { $0.content == current.content && $0.path.lowercased() == current.path.lowercased() } }
            unfinished.formUnion(waiting.keys)
            if let change = change(name, now: current) ?? (waiting.isEmpty ? nil : .unfinished) {
                files.append(.init(name: title(name), change: change))
            }
        }
        return files.isEmpty ? nil : NewerChanges(approvalID: approvalID, files: files, found: now, unfinished: unfinished)
    }

    private func change(_ name: String, now: FileState) -> NewerChanges.Change? {
        guard let states else { return .unchecked }
        if case .unchecked = now.content { return .unchecked }
        guard let before = states[name] else { return now.content == .missing ? .deleted : .changed }
        if case .unchecked = before.content { return .unchecked }
        if before == now { return nil }
        return now.content == .missing ? .deleted : before.content == .missing ? .created : .changed
    }
}
