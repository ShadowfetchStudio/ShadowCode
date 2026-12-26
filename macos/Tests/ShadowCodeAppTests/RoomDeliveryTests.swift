import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// Exercise the visible model and the real scripted ACP process together.
/// Nothing reloads the model for us while the original, stop and retry race.
@MainActor @Suite(.serialized) struct RoomDeliveryTests {
    @Test(.timeLimit(.minutes(1)))
    func overflowReconcilesTheWindowQuickChatAndTasks() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let window = try await app.room("Window")
            let panel = try await app.room("Panel")
            let model = app.model
            model.selection = .room(window.id)
            model.quickChatRoomID = panel.id
            await model.reloadAll()
            await model.loadQuickChat()
            let agent = app.agents[0]
            let task = TaskRecord(workspaceID: window.workspaceID, roomID: window.id, ownerAgentID: agent.id,
                                  correlationID: "work", objective: "Check", state: .running)
            let queued = TaskRecord(workspaceID: window.workspaceID, roomID: window.id, ownerAgentID: agent.id,
                                    correlationID: "later", objective: "Later", createdAt: task.createdAt.addingTimeInterval(1))
            let background = TaskRecord(workspaceID: panel.workspaceID, roomID: panel.id, ownerAgentID: agent.id,
                                        correlationID: "panel", objective: "Panel", state: .running)
            let plan = [PlanStep(id: 1, text: "Read the proposal", status: "in_progress")]
            // Commit directly. The individual notifications never reach this listener.
            let store = app.coordinator.store
            for room in [window, panel] {
                try await store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user,
                                               recipient: .room(room.id), correlationID: "work", body: room.title))
            }
            try await store.createTask(task, message: nil)
            try await store.savePlan(taskID: task.id, steps: plan)
            try await store.createTask(queued, message: nil)
            try await store.createTask(background, message: nil)
            let other = [PlanStep(id: 2, text: "Review notes", status: "in_progress")]
            try await store.savePlan(taskID: background.id, steps: other)
            _ = try await store.setRoomPaused(true, roomID: window.id)
            let cancelled = Task { @MainActor in await model.loadQuickChat() }
            cancelled.cancel()
            await cancelled.value
            #expect(model.quickChatMessages.isEmpty)
            #expect(!model.allTasks.contains { $0.id == task.id })
            model.refreshRoomSnapshots()
            #expect(await eventually {
                model.messages.map(\.body) == ["Window"] && model.quickChatMessages.map(\.body) == ["Panel"]
                    && model.allTasks.contains { $0.id == task.id } && model.roomTasks.first?.id == queued.id
            })
            #expect(model.currentRoom?.paused == true)
            #expect(await eventually { model.plans["\(window.id):\(agent.id)"] == plan })
            model.selection = .room(panel.id)
            await model.loadRoom(panel.id)
            #expect(model.plans["\(panel.id):\(agent.id)"] == other)
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test(.timeLimit(.minutes(1)), arguments: ["EDIT note.txt", "HANG"])
    func waitingTurnStopsAndTwoRetriesProduceOneReply(blocker: String) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            try await exercise(app, blocker: blocker)
            await app.close()
        } catch {
            await app.close()
            throw error
        }
    }

    private func exercise(_ app: InterfaceFixture, blocker: String) async throws {
        let c = app.coordinator
        let model = app.model
        let room = try await app.room("Delivery")
        // Cross the threshold for using a second connection for display.
        let earlier = (0..<513).map { "Earlier \($0)" }
        for (index, body) in earlier.enumerated() {
            try await c.store.insert(Message(workspaceID: app.workspace.id, roomID: room.id,
                                             sender: .user, recipient: .room(room.id), correlationID: "history",
                                             createdAt: Date(timeIntervalSince1970: Double(index)), body: body))
        }
        model.selection = .room(room.id)
        let first = try #require(try await c.send(blocker, roomID: room.id).first)
        try #require(await eventually {
            blocker == "HANG" ? !model.streaming.isEmpty : model.pendingApprovals.first?.taskID == first.id
        })
        var waiting: [TaskRecord] = []
        for index in 1...8 {
            let tasks = try await c.send("Queued \(index)", roomID: room.id)
            try #require(tasks.count == 1)
            waiting.append(tasks[0])
        }
        let original = [first] + waiting
        let text = earlier + original.map(\.objective)
        func prompts() -> [Message] { model.messages.filter { $0.sender == .user } }
        func displayed(_ id: String) -> TaskRecord? { model.roomTasks.first { $0.id == id } }
        func openIDs() -> [String] { TaskStrip.ordered(model.roomTasks).map(\.id) }
        try #require(await eventually { openIDs() == original.map(\.id) && prompts().map(\.body) == text })
        let submissions = prompts()
        #expect(submissions.compactMap(\.taskID) == original.map(\.id))
        #expect(Set(submissions.map(\.id)).count == submissions.count)

        let withdrawn = waiting[3]
        model.stop(withdrawn)
        try #require(await eventually { displayed(withdrawn.id)?.state == .cancelled })
        #expect(displayed(withdrawn.id)?.dispatchedAt == nil)
        async let left = c.retry(taskID: withdrawn.id)
        async let right = c.retry(taskID: withdrawn.id)
        let (retry, duplicate) = try await (left, right)
        #expect(retry.id == duplicate.id && retry.id != withdrawn.id)
        #expect(retry.dependencies == [withdrawn.id])
        let expected = waiting.filter { $0.id != withdrawn.id } + [retry]
        let recipients = expected.map(\.id)
        try #require(await eventually { openIDs() == [first.id] + recipients })
        #expect(prompts() == submissions)
        #expect(model.roomTasks.filter { $0.state == .queued }.allSatisfy { $0.dispatchedAt == nil })

        model.stop(first)
        func replies() -> [Message] {
            model.messages.filter { $0.sender == .agent(app.agents[0].id) && $0.taskID != first.id }
        }
        try #require(await eventually(.seconds(20)) {
            displayed(first.id)?.state == .cancelled && model.pendingApprovals.isEmpty &&
                recipients.allSatisfy { displayed($0)?.state == .succeeded } &&
                replies().count == recipients.count && replies().allSatisfy(\.complete)
        })
        let after = try await c.retry(taskID: withdrawn.id)
        #expect(after.id == retry.id)
        #expect(try await c.inProgressCount() == 0)
        #expect(model.roomTasks.count == original.count + 1)
        #expect(openIDs().isEmpty)
        #expect(prompts() == submissions)
        #expect(replies().compactMap(\.taskID) == recipients)
        #expect(Set(replies().map(\.id)).count == recipients.count)
        for item in expected + [withdrawn] {
            let transitions = try await c.store.transitions(taskID: item.id)
            #expect(transitions.filter { $0.to == .running }.count == (item.id == withdrawn.id ? 0 : 1))
        }
        #expect(!FileManager.default.fileExists(atPath: app.project.appending(path: "note.txt").path))
        let stored = try await c.store.transcript(roomID: room.id)
        #expect(model.messages == stored)
        #expect(model.error == nil)
    }
}
