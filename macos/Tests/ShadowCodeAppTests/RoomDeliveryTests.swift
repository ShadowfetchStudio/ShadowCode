import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// Exercise the visible model and the real scripted ACP process together.
/// Nothing reloads the model for us while the original, stop and retry race.
@MainActor @Suite(.serialized) struct RoomDeliveryTests {
    @Test(arguments: [false, true])
    func aResumedPlanWinsInDispatchOrderAfterOverflow(clear: Bool) async throws {
        try await checkResumedPlan(clear: clear, fillRoom: nil)
    }

    @Test(arguments: [false, true], [false, true])
    func aResumedPlanSurvivesTheHistoryCutoff(clear: Bool, fillRoom: Bool) async throws {
        try await checkResumedPlan(clear: clear, fillRoom: fillRoom)
    }

    private func checkResumedPlan(clear: Bool, fillRoom: Bool?) async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        do {
            let room = try await app.room("Resumed")
            let model = app.model
            model.selection = nil
            let other = try await app.room("Elsewhere")
            let store = app.coordinator.store
            let agent = app.agents[0].id
            let original = TaskRecord(workspaceID: app.workspace.id, roomID: room.id, ownerAgentID: agent,
                                      correlationID: "earlier", objective: "First", createdAt: .now.addingTimeInterval(-20))
            let later = TaskRecord(workspaceID: app.workspace.id, roomID: room.id, ownerAgentID: agent,
                                   correlationID: "later", objective: "Second", createdAt: .now.addingTimeInterval(-15))
            try await store.createTask(original, message: nil)
            try await store.transition(original.id, to: .paused, reason: "Wait")
            try await store.createTask(later, message: nil)
            try await store.transition(later.id, to: .running, reason: "Sent", dispatch: true)
            try await store.savePlan(taskID: later.id, steps: [PlanStep(id: 1, text: "Second", status: "completed")])
            try await store.transition(later.id, to: .succeeded, reason: "Complete")
            if let fillRoom {
                // Leave the earlier dispatch just inside the page and the
                // later dispatch just outside, for the same room and agent.
                for index in 1...199 {
                    let task = TaskRecord(workspaceID: app.workspace.id, roomID: fillRoom ? room.id : other.id,
                                          ownerAgentID: app.agents[1].id, correlationID: "filler-\(index)",
                                          objective: "Unrelated", state: .succeeded,
                                          createdAt: later.createdAt.addingTimeInterval(Double(index) / 100))
                    try await store.createTask(task, message: nil)
                }
            }
            try await store.transition(original.id, to: .queued, reason: "Resumed")
            try await store.transition(original.id, to: .running, reason: "Sent", dispatch: true)
            let final = clear ? [] : [PlanStep(id: 1, text: "First", status: "completed")]
            try await store.savePlan(taskID: original.id, steps: final)
            try await store.transition(original.id, to: .succeeded, reason: "Complete")
            let tasks = try await app.coordinator.tasks()
            if fillRoom != nil {
                try #require(tasks.count == 200 && tasks.last?.id == later.id && !tasks.contains { $0.id == original.id })
            } else {
                try #require(tasks.map(\.id) == [later.id, original.id])
            }
            let firstSent = try #require(try await store.task(later.id)?.dispatchedAt)
            let lastSent = try #require(try await store.task(original.id)?.dispatchedAt)
            try #require(lastSent > firstSent)
            let key = "\(room.id):\(agent)"
            await model.handle(.plan(roomID: room.id, agentID: agent, steps: final))
            await model.reconcileProgress { model.allTasks = tasks }
            if let fillRoom {
                model.selection = .room(room.id)
                await model.loadRoom(room.id)
                try #require(model.roomTasks.count == (fillRoom ? 200 : 2))
                #expect(model.plans[key] == (clear ? nil : final), "opening a hidden room")
                await model.reconcileProgress { await model.loadRoom(room.id) }
            }
            #expect(model.plans[key] == (clear ? nil : final))
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test(arguments: [false, true])
    func openingAnOlderRoomAfterOverflowRebuildsItsLastPlan(clear: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let hidden = try await app.room("Earlier")
            let recent = try await app.room("Now")
            let agent = app.agents[0].id
            let key = "\(hidden.id):\(agent)"
            let model = app.model
            model.selection = .room(recent.id)
            await model.reloadAll()
            let old = TaskRecord(workspaceID: app.workspace.id, roomID: hidden.id, ownerAgentID: agent,
                                 correlationID: "old", objective: "Earlier")
            let store = app.coordinator.store
            try await store.createTask(old, message: nil)
            _ = try await store.transition(old.id, to: .running, reason: "Sent", dispatch: true)
            let stale = [PlanStep(id: 1, text: "Read", status: "in_progress")]
            try await store.savePlan(taskID: old.id, steps: stale)
            await model.handle(.plan(roomID: hidden.id, agentID: agent, steps: stale))
            // The old task completes after the history page is already full.
            for index in 1...200 {
                let later = TaskRecord(workspaceID: app.workspace.id, roomID: recent.id, ownerAgentID: agent,
                                       correlationID: "later-\(index)", objective: "Other", state: .succeeded,
                                       createdAt: old.createdAt.addingTimeInterval(Double(index)))
                try await store.createTask(later, message: nil)
            }
            let final = clear ? [] : [PlanStep(id: 1, text: "Read", status: "completed")]
            try await store.savePlan(taskID: old.id, steps: final)
            _ = try await store.transition(old.id, to: .succeeded, reason: "Complete")
            #expect(model.plans[key] == stale)
            await model.reconcileProgress {
                await model.updateTasks { try await app.coordinator.tasks() }
            }
            try #require(model.allTasks.count == 200 && !model.allTasks.contains { $0.id == old.id })
            model.selection = .room(hidden.id)
            await model.loadRoom(hidden.id)
            try #require(model.roomTasks.first?.id == old.id && model.roomTasks.first?.plan == final)
            #expect(model.plans[key] == (clear ? nil : final))
            // A live event must supersede a deferred repair even before
            // opening that room for the first time after another overflow.
            model.selection = nil
            await model.reconcileProgress {
                await model.updateTasks { try await app.coordinator.tasks() }
            }
            let next = [PlanStep(id: 2, text: "Next", status: "in_progress")]
            await model.handle(.plan(roomID: hidden.id, agentID: agent, steps: next))
            model.selection = .room(hidden.id)
            await model.loadRoom(hidden.id)
            #expect(model.plans[key] == next)
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test func lostMemoryChangesReloadOnlyTheProjectNowOnScreen() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let folder = app.root.appendingPathComponent("Second")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let other = try await app.coordinator.addWorkspace(name: "Other", folder: folder)
            let model = app.model
            await model.reloadAll()
            model.showMemory(of: other.id)
            try #require(await eventually { model.memoryWorkspace?.id == other.id && model.memoriesLoaded })
            let (stream, updates) = CoordinatorUpdates.makeStream {}
            for n in 0..<256 { updates.yield(.notSaved(String(n))) }
            for project in [app.workspace, other] {
                try await app.coordinator.store.save(MemoryRecord(workspaceID: project.id, kind: .observation,
                                                                 title: project.name, body: "A note", source: "You"))
                let change = CoordinatorEvent.memoryChanged(workspaceID: project.id)
                #expect(updates.yield(change) == change)
            }
            updates.finish()
            #expect(model.memories.isEmpty)
            var markers = 0
            for await event in stream where event == .memorySnapshotChanged {
                markers += 1
                await model.handle(event)
            }
            #expect(markers == 1)
            #expect(model.memories.map(\.title) == [other.name])
            #expect(model.memories.map(\.workspaceID) == [other.id])
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    /// A new plan can have the same text as the one before the snapshot.
    /// Control the delivery order explicitly, without a race against a timer.
    @Test(arguments: [false, true])
    func aRepeatedPlanWinsOverAnOlderRead(cleared: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let model = app.model
        let agent = app.agents[0].id
        let key = "background:\(agent)"
        let repeated = cleared ? [] : [PlanStep(id: 1, text: "Current", status: "in_progress")]
        let event = CoordinatorEvent.plan(roomID: "background", agentID: agent, steps: repeated)
        await model.handle(event)
        var older = TaskRecord(workspaceID: app.workspace.id, roomID: "background", ownerAgentID: agent,
                               correlationID: "old", objective: "Review", state: .running)
        older.plan = [PlanStep(id: 1, text: "Earlier", status: "in_progress")]
        var second = TaskRecord(workspaceID: app.workspace.id, roomID: "unaffected", ownerAgentID: agent,
                                correlationID: "other", objective: "Run", state: .running)
        second.plan = older.plan
        await model.reconcileProgress {
            model.allTasks = [older, second]
            await model.handle(event)
        }
        #expect(model.plans[key] == (cleared ? nil : repeated))
        #expect(model.plans["unaffected:\(agent)"] == second.plan)
        await app.close()
    }

    @Test func withdrawalDuringReadDoesNotAnnounceAnObsoleteRequest() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let model = app.model
            let room = try await app.room("Changes")
            let stale = ApprovalRequest(id: "earlier", taskID: "t", agentID: app.agents[0].id,
                                        roomID: room.id, kind: .execute, title: "First build",
                                        detail: "", diffs: [], options: [], state: .pending, createdAt: .now)
            model.announcer.gathering = .milliseconds(10)
            try await model.loadApprovals {
                // The store has no pending rows. Only this older read still has one.
                await model.handle(.approvalsChanged)
                return [stale]
            }
            #expect(model.pendingApprovals.isEmpty)
            model.announcer.announce("Read finished")
            try #require(await eventually { app.spoken.contains { $0.text.contains("Read finished") } })
            #expect(app.spoken.allSatisfy { !$0.urgent && !$0.text.contains("First build") })
            #expect(model.pendingApprovals.isEmpty)
            _ = try await app.approval("current", in: room, title: "Second build")
            #expect(await eventually { app.spoken.contains { $0.urgent && $0.text.contains("Second build") } })
            #expect(app.spoken.filter(\.urgent).count == 1)
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test func cancellingATaskReadBeforeReturnDoesNotPublishIt() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let model = app.model
        let record = TaskRecord(workspaceID: app.workspace.id, roomID: "background", ownerAgentID: app.agents[0].id,
                                correlationID: "stopped", objective: "Check", state: .running)
        let read = Task { @MainActor in
            await model.updateTasks {
                withUnsafeCurrentTask { $0?.cancel() }
                return [record]
            }
        }
        await read.value
        #expect(read.isCancelled)
        #expect(model.allTasks.isEmpty)
        #expect(model.workingAgentCount == 0)
        await model.updateTasks { [record] }
        #expect(model.allTasks == [record])
        #expect(model.workingAgentCount == 1)
        await app.close()
    }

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
