import Foundation

/// One file agents changed in a room with the user's approval: listed once, with every
/// approved change to it (newest first) so the per-task detail is kept.
public struct ChangedFile: Sendable, Equatable, Identifiable {
    public struct Change: Sendable, Equatable, Identifiable {
        public var approvalID: String
        public var taskID: String
        public var agentID: String
        public var at: Date
        /// True when this change created the file.
        public var created: Bool
        public var id: String { approvalID }
    }

    public var path: String
    public var changes: [Change]
    public var id: String { path }
    public var latest: Change { changes[0] }
    public var name: String { URL(fileURLWithPath: path).lastPathComponent }
}

public enum ChangedFiles {
    /// Approved file changes grouped by path. The newest change decides a file's place in
    /// the list; paths are compared after standardizing (so `a/./b` and `a/b` are one file).
    public static func summarize(_ approvals: [ApprovalRequest]) -> [ChangedFile] {
        var byPath: [String: [ChangedFile.Change]] = [:]
        for approval in approvals where approval.state == .approved {
            let at = approval.decidedAt ?? approval.createdAt
            for diff in approval.diffs {
                let path = URL(fileURLWithPath: diff.path).standardizedFileURL.path
                let change = ChangedFile.Change(approvalID: approval.id, taskID: approval.taskID, agentID: approval.agentID,
                                                at: at, created: diff.oldText == nil)
                // One approval can list the same file twice; keep it once.
                if byPath[path]?.contains(where: { $0.approvalID == approval.id }) == true { continue }
                byPath[path, default: []].append(change)
            }
        }
        return byPath.map { path, changes in
            ChangedFile(path: path, changes: changes.sorted { ($0.at, $0.approvalID) > ($1.at, $1.approvalID) })
        }
        .sorted { ($0.latest.at, $0.path) > ($1.latest.at, $1.path) }
    }
}
