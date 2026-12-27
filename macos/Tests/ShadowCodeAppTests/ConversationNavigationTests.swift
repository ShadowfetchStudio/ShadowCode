import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct ConversationNavigationTests {
    @Test func recoveredReplyKeepsItsWarningOutsideBothTaskPages() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Recovery"), store = app.coordinator.store
        let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: app.agents[0].id,
                              correlationID: "cut", objective: "First", state: .running,
                              createdAt: Date(timeIntervalSince1970: 1000))
        let partial = Message(workspaceID: room.workspaceID, roomID: room.id, sender: .agent(task.ownerAgentID),
                              recipient: .user, correlationID: task.correlationID, body: "Half a reply",
                              taskID: task.id, complete: false)
        try await store.createTask(task, message: partial)
        for index in 0..<Store.displayHistoryLimit {
            let later = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: task.ownerAgentID,
                                   correlationID: "later\(index)", objective: "Later", state: .succeeded)
            try await store.createTask(later, message: nil)
        }
        let report = try await store.recoverAfterRestart()
        try #require(report.interrupted == [task.id])
        let model = app.model
        model.selection = .room(room.id)
        await model.reloadAll()
        let reply = try #require(model.messages.first { $0.id == partial.id })
        #expect(reply.complete && reply.body == partial.body)
        #expect(model.taskByID[task.id] == nil && !model.roomTasks.contains { $0.id == task.id })
        #expect(model.replyIssues[task.id] == .interrupted)
        let view = HostedView(MessageRow(message: reply, liveBody: nil), model: model)
        await view.settle()
        let elements = await view.elements()
        #expect(elements.contains { $0.label == "Interrupted reply" || $0.value == "Interrupted reply" })
        view.close()
        model.selection = .inbox
        #expect(model.replyIssues.isEmpty)
        await app.close()
    }

    @Test func searchRevealsOlderRowsOnlyOnTheShownPath() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Versions"), c = app.coordinator
        let model = app.model
        model.selection = .inbox
        try await c.setPaused(true, roomID: room.id)
        for id in ["inherited", "superseded"] {
            try await c.store.insert(Message(id: id, workspaceID: room.workspaceID, roomID: room.id, sender: .user,
                                             recipient: .room(room.id), correlationID: id, createdAt: Date(timeIntervalSince1970: 1000),
                                             body: "Find marker \(id)"))
        }
        try await c.editMessage("superseded", newText: "Find marker edited")
        let edit = try #require(try await c.messages(roomID: room.id).last)
        try #require(edit.revisionOf == "superseded")
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.run("""
            WITH RECURSIVE seed(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM seed WHERE n < 50000)
            INSERT INTO messages(id, workspace_id, room_id, sender, recipient, correlation_id, created_at, content_type, body, branch_id)
            SELECT 'later'||n, ?, ?, 'user', 'agent:ada', 'c'||n, (SELECT created_at FROM messages WHERE id = ?),
                   'markdown', 'Later', ? FROM seed ORDER BY n
            """, [room.workspaceID, room.id, edit.id, edit.branchID])

        let search = PaletteSearch()
        search.update("Find marker", in: model)
        await search.load(search.request, in: model) { try await c.search($0) }
        let hits = search.entries(in: model)
        // First open the room, then replace the off-page anchor in the open room.
        for id in [edit.id, "inherited"] {
            let hit = try #require(hits.first { $0.id == "message-" + id })
            search.run(hit, for: search.request) {}
            try #require(await eventually { model.messages.first?.id == id || model.error != nil })
            #expect(model.error == nil && model.scrollTarget == id)
            #expect(model.messages.count == 50_000 && model.messages.first?.id == id)
            #expect(model.messages.dropFirst().first?.id == "later2" && model.messages.last?.id == "later50000")
            #expect(model.historyGapAfter == id)
            #expect(try await c.room(room.id)?.activeBranchID == edit.branchID)
            model.scrollTarget = nil
        }
        await model.loadRoom(room.id)
        #expect(model.messages.first?.id == "inherited" && model.historyGapAfter == "inherited")

        let old = try #require(hits.first { $0.id == "message-superseded" })
        search.run(old, for: search.request) {}
        #expect(await eventually { model.error?.message.contains("isn't in the conversation shown here") == true })
        #expect(model.scrollTarget == nil)
        #expect(!model.messages.contains { $0.id == "superseded" })
        #expect(try await c.room(room.id)?.activeBranchID == edit.branchID)
        #expect(try await c.tasks(roomID: room.id).count == 1)
        await app.close()
    }

    @Test func revisionArrowsRevealTheSelectedRowWithoutSendingAgain() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Versions")
        let c = app.coordinator
        try await c.setPaused(true, roomID: room.id)
        try await c.send("Original", roomID: room.id)
        let original = try #require(try await c.messages(roomID: room.id).first)
        try await c.editMessage(original.id, newText: "Edited")
        let edit = try #require(try await c.messages(roomID: room.id).first)
        app.model.selection = .room(room.id)
        await app.model.reloadAll()
        let before = try await c.tasks(roomID: room.id)
        for (message, label, target) in [(edit, "Previous version", original), (original, "Next version", edit)] {
            let view = HostedView(RevisionSwitcher(message: message), model: app.model)
            await view.settle()
            #expect(await view.press(label))
            #expect(await eventually { app.model.messages.first?.id == target.id && app.model.scrollTarget == target.id })
            view.close()
        }
        #expect(try await c.tasks(roomID: room.id) == before)
        #expect(app.model.error == nil)
        await app.close()
    }
}
