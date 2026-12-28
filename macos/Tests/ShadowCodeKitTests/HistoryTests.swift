import Foundation
import Testing
@testable import ShadowCodeKit

/// Defects found in the M1 screenshots: removed agents lost their name in history, and a
/// file changed twice was listed twice.
@Suite struct HistoryTests {
    @Test func removingAnAgentKeepsATombstoneAndNeverRewritesMessages() async throws {
        let folder = temporaryDirectory()
        let store = try Store(url: folder.appendingPathComponent("db.sqlite"))
        let workspace = Workspace(name: "W", rootPath: folder.path)
        try await store.insert(workspace)
        let agent = AgentRecord(kind: .hermes, name: "Hermes Research", executablePath: "/bin/true", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "", avatarRef: "Avatars/x.png")
        try await store.save(agent)
        let room = Room(workspaceID: workspace.id, title: "R", agentIDs: [agent.id])
        try await store.save(room)
        let reply = Message(workspaceID: workspace.id, roomID: room.id, sender: .agent(agent.id), recipient: .user,
                            correlationID: "c", body: "Earlier answer")
        try await store.insert(reply)
        let before = try await store.messages(roomID: room.id)

        try await store.removeAgent(agent.id)

        #expect(try await store.agents().isEmpty)
        let tombstone = try #require(try await store.agentDirectory().first { $0.id == agent.id })
        #expect(tombstone.name == "Hermes Research")
        var renamed = agent
        renamed.name = "Late edit"
        let stale = renamed
        await #expect(throws: ShadowError.self) { try await store.save(stale) }
        #expect(try await store.agentDirectory().first { $0.id == stale.id } == tombstone)
        #expect(try await store.agents().isEmpty)
        #expect(tombstone.kind == .hermes)
        #expect(tombstone.avatarRef == "Avatars/x.png")
        #expect(tombstone.isRemoved && tombstone.removedAt != nil)
        #expect(try await store.rooms().first?.agentIDs == [])
        #expect(try await store.messages(roomID: room.id) == before)

        // Adding the same runtime again is a new agent; the old messages keep the old sender.
        let again = AgentRecord(kind: .hermes, name: "Hermes", executablePath: "/bin/true", modelID: nil, state: .connected,
                                lastCheckAt: nil, lastCheckSummary: "")
        try await store.save(again)
        #expect(try await store.agents().map(\.id) == [again.id])
        #expect(try await store.agentDirectory().count == 2)
        // Removing twice keeps the first removal date.
        try await store.removeAgent(agent.id)
        #expect(try await store.agentDirectory().first { $0.id == agent.id }?.removedAt == tombstone.removedAt)
    }

    @Test func coordinatorRemovalKeepsTheSenderForHistory() async throws {
        let root = temporaryDirectory()
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: [:])
        let agent = AgentRecord(kind: .openclaw, name: "Claw", executablePath: "/bin/true", modelID: nil, state: .connected,
                                lastCheckAt: nil, lastCheckSummary: "")
        try await coordinator.store.save(agent)
        try await coordinator.removeAgent(agent.id)
        #expect(try await coordinator.agents().isEmpty)
        #expect(try await coordinator.agentDirectory().map(\.name) == ["Claw"])
    }

    func approval(_ id: String, task: String, at: TimeInterval, state: ApprovalState = .approved, _ diffs: [FileDiff]) -> ApprovalRequest {
        ApprovalRequest(id: id, taskID: task, agentID: "a", roomID: "r", kind: .edit, title: "t", detail: "", diffs: diffs,
                        options: [], state: state, createdAt: Date(timeIntervalSince1970: at),
                        decidedAt: Date(timeIntervalSince1970: at + 1), decision: nil)
    }

    @Test func changedFilesAreListedOncePerPathNewestFirstWithEveryChangeKept() {
        let calc = "/p/calc.py"
        let list = ChangedFiles.summarize([
            approval("1", task: "t1", at: 100, [FileDiff(path: calc, oldText: nil, newText: "a", insideWorkspace: true)]),
            approval("2", task: "t2", at: 200, [FileDiff(path: "/p/./calc.py", oldText: "a", newText: "b", insideWorkspace: true),
                                                FileDiff(path: "/p/readme.md", oldText: "x", newText: "y", insideWorkspace: true)]),
            approval("3", task: "t3", at: 300, state: .denied, [FileDiff(path: calc, oldText: "b", newText: "c", insideWorkspace: true)]),
            approval("4", task: "t4", at: 50, [FileDiff(path: "/p/old.txt", oldText: "1", newText: "2", insideWorkspace: true)]),
        ])
        // calc.py and readme.md were last changed by the same approval; ties go by path (descending).
        #expect(list.map(\.path) == ["/p/readme.md", calc, "/p/old.txt"])
        let file = list.first { $0.path == calc }!
        #expect(file.changes.map(\.taskID) == ["t2", "t1"]) // the denied change is not listed
        #expect(file.latest.created == false)
        #expect(file.changes.last?.created == true)
    }
}

@Suite struct StorageTests {
    @Test func storageIsMeasuredAndLinkedModelsAreCountedSeparately() throws {
        let root = temporaryDirectory()
        let paths = AppPaths(root: root.appendingPathComponent("data"))
        try paths.prepare()
        try Data(count: 100_000).write(to: paths.models.appendingPathComponent("own.gguf"))
        let outside = root.appendingPathComponent("owner.gguf")
        try Data(count: 50_000).write(to: outside)
        try FileManager.default.createSymbolicLink(at: paths.models.appendingPathComponent("linked.gguf"), withDestinationURL: outside)
        try Data("log line\n".utf8).write(to: paths.logs.appendingPathComponent("app.log"))
        let report = StorageReport.measure(paths, home: paths.root)
        let models = try #require(report.items.first { $0.name == "Downloaded models" })
        #expect(models.bytes >= 100_000 && models.bytes < 150_000) // the linked file isn't counted here
        #expect(report.linkedModelBytes == 50_000)
        #expect(report.items.first { $0.name == "Logs" }!.bytes > 0)
    }

    @Test func diagnosticsRemoveCredentialsAndTheHomeFolder() throws {
        let root = temporaryDirectory()
        let paths = AppPaths(root: root)
        try paths.prepare()
        try Data("calling with Authorization: Bearer abcdefghijklmnop0123456789 from /Users/someone/project\n".utf8)
            .write(to: paths.logs.appendingPathComponent("hermes.log"))
        let event = ActivityEvent(id: 1, workspaceID: nil, roomID: nil, taskID: nil, agentID: nil, kind: "agent",
                                  text: "key sk-proj-ABCDEFGHIJKLMNOPQRSTUVWX in /Users/someone/x", at: .now)
        let text = DiagnosticsExport.text(paths: paths, activity: [event], schema: 5, appVersion: "3.0.0", home: "/Users/someone")
        #expect(!text.contains("abcdefghijklmnop0123456789"))
        #expect(!text.contains("sk-proj-ABCDEFGHIJKLMNOPQRSTUVWX"))
        #expect(!text.contains("/Users/someone"))
        #expect(text.contains("~/project") && text.contains("Database schema: 5"))
    }
}
