import Foundation
import Testing
@testable import ShadowCodeKit

/// The library keeps the version older builds accept, opens on a full disk, and looks requests up by index.
@Suite struct LibraryStorageTests {
    let folder = temporaryDirectory()
    var url: URL { folder.appendingPathComponent("db.sqlite") }

    /// A room with one running task, ready for requests.
    func seed(_ store: Store) async throws -> (Room, TaskRecord) {
        let workspace = Workspace(name: "W", rootPath: folder.path)
        let agent = AgentRecord(kind: .hermes, name: "Hermes", executablePath: "/bin/true", modelID: nil, state: .connected,
                                lastCheckAt: nil, lastCheckSummary: "")
        try await store.insert(workspace)
        try await store.save(agent)
        let room = Room(workspaceID: workspace.id, title: "R", agentIDs: [agent.id])
        try await store.save(room)
        let task = TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: agent.id, correlationID: "c", objective: "x")
        try await store.createTask(task, message: nil)
        try await store.transition(task.id, to: .running, reason: "go", dispatch: true)
        return (room, task)
    }

    func request(_ id: String, _ task: TaskRecord, title: String = "write", detail: String = "") -> ApprovalRequest {
        ApprovalRequest(id: id, taskID: task.id, agentID: task.ownerAgentID, roomID: task.roomID, kind: .edit, title: title, detail: detail,
                        diffs: [FileDiff(path: "a.txt", oldText: nil, newText: "x", insideWorkspace: true)],
                        options: [ApprovalOption(id: "allow", kind: "allow_once", name: "Allow")], state: .pending, createdAt: .now)
    }

    @Test func requestLookupsUseAnIndexWithoutANewLibraryVersion() async throws {
        let store = try Store(url: url)
        #expect(try await store.schemaVersion() == 8)
        let db = try SQLiteConnection(path: url.path)
        func plan(_ sql: String) throws -> String {
            try db.query("EXPLAIN QUERY PLAN " + sql).compactMap { $0.string("detail") }.joined(separator: "; ")
        }
        #expect(try plan("SELECT rowid AS seq, * FROM approvals WHERE task_id = 'a'").contains("USING INDEX approvals_by_task"))
        #expect(try plan("SELECT rowid AS seq, * FROM approvals WHERE state = 'pending'").contains("USING INDEX approvals_by_state"))
        #expect(try plan("SELECT rowid AS seq, * FROM approvals WHERE room_id = 'r' AND state = 'pending'").contains("USING INDEX"))
        #expect(!(try plan("UPDATE approvals SET state = 'expired' WHERE task_id = 'a' AND state = 'pending'").contains("SCAN")))
    }

    @Test func aFullLibraryStillOpensWithoutTheAdditions() async throws {
        let first = try Store(url: url)
        let (_, task) = try await seed(first)
        try await first.openApproval(request("a", task))
        // An older library: none of the later additions, and no free page to add one.
        let old = try SQLiteConnection(path: url.path)
        for name in ["approvals_by_task", "approvals_by_state", "transitions_by_task"] { try old.execute("DROP INDEX \(name)") }
        try old.execute("DROP TABLE completed_approvals")
        try old.execute("VACUUM")

        let full = try Store(url: url) { db in
            let pages = try #require(try db.query("PRAGMA page_count").first?.int("page_count"))
            try db.execute("PRAGMA max_page_count = \(pages)")
        }
        #expect(try await full.approvals(pendingOnly: true).map(\.id) == ["a"])
        #expect(try await full.completedApprovals(taskID: task.id).isEmpty)
        await #expect(throws: ShadowError.self) { try await full.recordCompletedApprovals(["a"]) }
        #expect(try old.query("SELECT 1 FROM sqlite_master WHERE name IN ('approvals_by_task','completed_approvals')").isEmpty)

        // With room again, the next launch adds them.
        let later = try Store(url: url)
        #expect(try await later.schemaVersion() == 8)
        #expect(try old.query("SELECT 1 FROM sqlite_master WHERE name IN ('approvals_by_task','approvals_by_state','completed_approvals')").count == 3)
    }

    @Test func onlyAnApprovedRequestCanBeRecordedAsCompleted() async throws {
        let store = try Store(url: url)
        let (room, task) = try await seed(store)
        try await store.openApproval(request("yes", task))
        try await store.decide(approvalID: "yes", optionID: "allow", approved: true)
        #expect(try await store.completedApprovals(taskID: task.id).isEmpty, "Approval alone is not completion")
        try await store.openApproval(request("no", task))
        try await store.decide(approvalID: "no", optionID: "deny", approved: false)
        try await store.openApproval(request("open", task))
        try await store.recordCompletedApprovals(["yes", "no", "open", "missing"])
        try await store.recordCompletedApprovals(["yes"])
        #expect(try await store.completedApprovals(taskID: task.id) == ["yes"])
        #expect(try await Store(url: url).completedApprovals(taskID: task.id) == ["yes"])
        try await store.deleteRoom(room.id)
        #expect(try SQLiteConnection(path: url.path).query("SELECT 1 FROM completed_approvals").isEmpty)
    }

    /// Every text column of every table, so a value can't hide in one the test forgot.
    func columns(holding marker: String) throws -> [String] {
        let db = try SQLiteConnection(path: url.path)
        var found: [String] = []
        for table in try db.query("SELECT name FROM sqlite_master WHERE type = 'table'").compactMap({ $0.string("name") }) {
            for column in try db.query("PRAGMA table_info(\(table))").compactMap({ $0.string("name") })
            where try !db.query("SELECT 1 FROM \(table) WHERE instr(CAST(\(column) AS TEXT), ?) > 0", [marker]).isEmpty { found.append("\(table).\(column)") }
        }
        return found
    }

    // MARK: SC-071

    @Test func aCredentialInARequestTitleIsNotStored() async throws {
        let store = try Store(url: url)
        let (_, task) = try await seed(store)
        let value = "fixture-value-not-real"
        for (id, approved) in [("a", true), ("b", false)] {
            try await store.openApproval(request(id, task, title: "Run DEMO_TOKEN=\(value) make", detail: "$ DEMO_TOKEN=\(value) make"))
            let decided = try await store.decide(approvalID: id, optionID: "allow", approved: approved)
            #expect(decided.title == "Run DEMO_TOKEN=[redacted] make")
        }
        try await store.openApproval(request("c", task, title: "Run DEMO_TOKEN=\(value) make"))
        _ = try await store.expireApproval("c")
        #expect(try columns(holding: value) == [])
        #expect(try await store.transitions(taskID: task.id).contains { $0.reason == "Asked to: Run DEMO_TOKEN=[redacted] make" })
    }

    @Test func redactingTwiceChangesNothing() {
        for text in ["DEMO_TOKEN=fixture-value-not-real make", "{\"api_key\": \"fixture-value-not-real\"}", "PASSWORD: fixture-value-not-real"] {
            let once = Redactor.redact(text)
            #expect(once.contains("[redacted]") && Redactor.redact(once) == once)
        }
        #expect(!Redactor.redact("DEMO_TOKEN=[redacted]fixture-value-not-real").contains("fixture-value"))
    }
}
