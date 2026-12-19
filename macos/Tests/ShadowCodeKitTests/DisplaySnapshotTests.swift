import Foundation
import Testing
@testable import ShadowCodeKit

extension StoreTests {
    /// Keep a transaction open across observations only in this fixture. A display
    /// refresh should see committed state without waiting for a writer to finish.
    @Test func roomRefreshReadsOnlyCommittedHistoryAndTasks() async throws {
        let home = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: home.appendingPathComponent("data")),
                                secrets: MemorySecretStore(), home: home, llamaServer: nil)
        let w = Workspace(name: "Project", rootPath: home.path)
        var room = Room(workspaceID: w.id, title: "Queue")
        let agent = AgentRecord(kind: .hermes, name: "Fixture", executablePath: "/bin/true", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await seed(c.store, w, &room, agent)
        let task = TaskRecord(workspaceID: w.id, roomID: room.id, ownerAgentID: agent.id,
                              correlationID: "one", objective: "queued")
        try await c.store.createTask(task, message: nil)
        try await c.store.beginFixtureWrite()
        try await c.store.stagePause()
        #expect(try await c.tasks().first?.state == .queued)
        #expect(try await c.tasks(roomID: room.id).first?.state == .queued)
        let message = Message(workspaceID: w.id, roomID: room.id, sender: .user, recipient: .room(room.id),
                              correlationID: "one", body: "pending")
        try await c.store.insert(message)
        #expect(try await c.messages(roomID: room.id).isEmpty)
        #expect(try await c.conversation(roomID: room.id).messages.isEmpty)
        try await c.store.endFixtureWrite(commit: true)
        #expect(try await c.tasks().first?.state == .paused)
        #expect(try await c.messages(roomID: room.id).map(\.id) == [message.id])
        try await c.store.beginFixtureWrite()
        try await c.store.setMessagePinned(true, messageID: message.id)
        #expect(try await c.conversation(roomID: room.id).messages.first?.pinnedAt == nil)
        try await c.store.endFixtureWrite(commit: false)
        #expect(try await c.messages(roomID: room.id).first?.pinnedAt == nil)
    }

    @Test func snapshotStaysConsistentWhileAnotherConnectionCommits() throws {
        let url = temporaryDirectory().appendingPathComponent("snapshot.sqlite")
        let writer = try SQLiteConnection(path: url.path)
        try writer.execute("CREATE TABLE versions (number INTEGER)")
        try writer.execute("INSERT INTO versions VALUES (1)")
        let reader = try SQLiteConnection(path: url.path, readOnly: true)
        func version() throws -> Int? { try reader.query("SELECT number FROM versions").first?.int("number") }
        try reader.transaction(readOnly: true) {
            #expect(try version() == 1)
            try writer.execute("UPDATE versions SET number = 2")
            #expect(try version() == 1)
        }
        #expect(try version() == 2)
    }

    @Test func displayHandleCannotCreateOrChangeDatabase() async throws {
        let (writer, _, _, _, url) = try makeStore()
        let missing = url.deletingLastPathComponent().appendingPathComponent("missing.sqlite")
        #expect(throws: ShadowError.self) {
            _ = try SQLiteConnection(path: missing.path, readOnly: true)
        }
        #expect(!FileManager.default.fileExists(atPath: missing.path))

        let display = try Store(reading: writer)
        try await writer.setSetting("snapshot", "committed")
        await #expect(throws: ShadowError.self) {
            try await display.setSetting("snapshot", "replaced")
        }
        #expect(try await display.setting("snapshot") == "committed")
        #expect(try await writer.setting("snapshot") == "committed")
    }
}

private extension Store {
    func stagePause() throws { try db.execute("UPDATE tasks SET state = 'paused'") }
    func beginFixtureWrite() throws { try db.execute("BEGIN IMMEDIATE") }
    func endFixtureWrite(commit: Bool) throws { try db.execute(commit ? "COMMIT" : "ROLLBACK") }
}
