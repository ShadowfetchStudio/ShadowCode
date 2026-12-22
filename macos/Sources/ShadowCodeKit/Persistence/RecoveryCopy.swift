import Darwin
import Foundation

/// The UI takes an activity id, never a file name parsed from a message.
public struct RecoveredEdit: LocalizedError, Sendable {
    public let activityID: Int64
    let copies: Int
    public var errorDescription: String? {
        copies > 1 ? "Other editors saved at the same time. Review both copies in Activity."
            : "Another editor saved at the same time. A separate copy is available."
    }
}

extension ActivityEvent {
    public var hasRecoveryCopy: Bool { kind == "saved copy" }
}

/// Keep the relative path out of activity text and exported events. A replacement
/// file at the same name must not inherit the original's Reveal action.
private struct RecoveryCopy: Codable {
    let path: String
    let identity: String

    static func identity(of url: URL) -> String? {
        var info = stat()
        guard url.lastPathComponent.hasPrefix("."), url.lastPathComponent.contains(".shadowcode-"),
              lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_nlink == 1 else { return nil }
        return "\(info.st_dev):\(info.st_ino):\(info.st_birthtimespec.tv_sec):\(info.st_birthtimespec.tv_nsec)"
    }
}

extension Store {
    func recordRecovery(_ copy: URL, original: URL, roomID: String) throws -> Int64 {
        guard let room = try room(roomID),
              let workspace = try workspaces().first(where: { $0.id == room.workspaceID }) else {
            throw ShadowError.notFound("The project for this copy is unavailable.")
        }
        let scope = PathGuard(root: URL(fileURLWithPath: workspace.rootPath))
        // An ancestor of the project can have two names (for example a mounted
        // volume or a temporary folder). Only the parent may resolve through a link.
        let parent = copy.deletingLastPathComponent()
        guard parent.path == original.deletingLastPathComponent().path,
              let identity = RecoveryCopy.identity(of: copy),
              let directory = scope.resolve(parent.path),
              let resolved = scope.resolve(copy.path),
              resolved.path == directory.appendingPathComponent(copy.lastPathComponent).path,
              RecoveryCopy.identity(of: resolved) == identity else {
            throw ShadowError.denied("The saved copy changed or is outside this project.")
        }
        let relative = String(resolved.path.dropFirst(scope.root.path.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let link = RecoveryCopy(path: relative, identity: identity)
        let value = String(decoding: try JSONEncoder().encode(link), as: UTF8.self)
        // Keep existing schema-8 databases compatible. The two records commit together.
        return try db.transaction {
            let event = try log("saved copy", "Another editor also saved \(original.lastPathComponent). Review both versions.",
                                workspaceID: workspace.id, roomID: roomID)
            try setSetting("recovery.\(event.id)", value)
            return event.id
        }
    }

    func recoveryURL(_ id: Int64) throws -> URL {
        guard let row = try db.query("SELECT room_id, workspace_id FROM activity WHERE id = ? AND kind = 'saved copy'", [id]).first,
              let roomID = row.string("room_id"),
              // The copy outlives its room, so the project alone is enough.
              let workspaceID = row.string("workspace_id"), try room(roomID).map({ $0.workspaceID == workspaceID }) ?? true,
              let workspace = try workspaces().first(where: { $0.id == workspaceID }),
              let value = try setting("recovery.\(id)"),
              let link = try? JSONDecoder().decode(RecoveryCopy.self, from: Data(value.utf8)) else {
            throw ShadowError.notFound("The saved copy or its project is unavailable.")
        }
        let scope = PathGuard(root: URL(fileURLWithPath: workspace.rootPath))
        guard !link.path.hasPrefix("/"), let url = scope.resolve(link.path),
              url.path == scope.root.appendingPathComponent(link.path).path,
              RecoveryCopy.identity(of: url) == link.identity else {
            throw ShadowError.denied("The saved copy moved, was replaced or is no longer in this project.")
        }
        return url
    }
}
