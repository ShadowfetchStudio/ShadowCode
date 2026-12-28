import Foundation
import Testing
@testable import ShadowCodeApp
import ShadowCodeKit

/// The shared-model queue as the app shows it, and the OpenClaw setup state.
@MainActor @Suite(.serialized) struct ModelQueuePresentationTests {
    func makeModel() async throws -> AppModel {
        let root = try appTestScratch.get()
            .appendingPathComponent("sc-app-queue-\(UUID().uuidString.prefix(8))")
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: coordinator, settings: MemorySettings())
        await model.start()
        return model
    }

    @Test func agentsSeeWhetherTheyGenerateOrWaitAndBehindWhom() async throws {
        let model = try await makeModel()
        let hermes = AgentRecord(kind: .hermes, name: "Hermes", executablePath: "/x", modelID: nil, state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        let openclaw = AgentRecord(kind: .openclaw, name: "OpenClaw", executablePath: "/y", modelID: nil, state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await model.coordinator.store.save(hermes)
        try await model.coordinator.store.save(openclaw)
        try await model.reloadAgents()
        model.modelQueue = ModelQueueSnapshot(active: ModelSlotEntry(agentID: hermes.id, modelID: nil, startedAt: .now),
                                              waiting: [ModelSlotEntry(agentID: openclaw.id, modelID: nil)])
        #expect(model.modelSlotState(agentID: hermes.id) == .serving(loading: false))
        #expect(model.modelSlotState(agentID: openclaw.id) == .waiting(position: 1, behind: "Hermes"))
        #expect(model.modelSlotState(agentID: openclaw.id)?.text == "Waiting for the local model (1st in line, behind Hermes)")
        #expect(model.slotName(ModelSlotEntry(agentID: ModelSlotEntry.user, modelID: nil, purpose: .benchmark)) == "Measure Speed")
        model.modelQueue = ModelQueueSnapshot()
        #expect(model.modelSlotState(agentID: openclaw.id) == nil)
        #expect(ModelSlotState.suffix(2) == "nd" && ModelSlotState.suffix(3) == "rd" && ModelSlotState.suffix(11) == "th" && ModelSlotState.suffix(22) == "nd")
        await model.shutdown()
    }

    @Test func contextBudgetsAreLoadedWithTheAgents() async throws {
        let model = try await makeModel()
        let agent = AgentRecord(kind: .hermes, name: "Hermes", executablePath: "/x", modelID: nil, state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await model.coordinator.store.save(agent)
        try await model.coordinator.setContextBudget(16_384, agentID: agent.id)
        try await model.reloadAgents()
        #expect(model.contextBudgets[agent.id] == 16_384)
        await model.shutdown()
    }

    @Test func aFailedOpenClawSetupShowsWhyAndInstallsNothing() async throws {
        let model = try await makeModel()
        let notAnArchive = try appTestScratch.get().appendingPathComponent("not-an-archive-\(UUID().uuidString.prefix(6))")
        try FileManager.default.createDirectory(at: notAnArchive, withIntermediateDirectories: true)
        var finished = false
        model.setUpOpenClaw(from: notAnArchive) { _ in finished = true }
        for _ in 0..<100 where model.openClawSetup?.failure == nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(model.openClawSetup?.failure?.message.contains("isn't the OpenClaw 2026.12.8 offline archive") == true)
        #expect(!finished)
        #expect(!FileManager.default.fileExists(atPath: OpenClawInstall.managedRoot(model.coordinator.paths.runtimes).path))
        await model.shutdown()
    }
}

/// KNOWN_ISSUES 21: replies whose task ended early are labelled, finished ones are not.
@Suite struct ReplyInterruptionTests {
    func pair(state: TaskState, failure: String? = nil, complete: Bool = true) -> (Message, TaskRecord) {
        var task = TaskRecord(workspaceID: "w", roomID: "r", ownerAgentID: "a", correlationID: "c", objective: "x", state: state)
        task.failureReason = failure
        let message = Message(workspaceID: "w", roomID: "r", sender: .agent("a"), recipient: .user, correlationID: "c",
                              body: "Half a rep", taskID: task.id, complete: complete)
        return (message, task)
    }

    @Test func labels() {
        let (crash, crashTask) = pair(state: .failed, failure: "Interrupted: ShadowCode stopped unexpectedly while this was running.", complete: false)
        #expect(ReplyInterruption(message: crash, task: crashTask)?.label == "Interrupted")
        let (quit, quitTask) = pair(state: .failed, failure: "Stopped because ShadowCode quit. It isn't re-sent automatically.")
        #expect(ReplyInterruption(message: quit, task: quitTask)?.label == "Interrupted")
        let (stopped, stoppedTask) = pair(state: .cancelled, failure: nil)
        #expect(ReplyInterruption(message: stopped, task: stoppedTask)?.label == "Stopped")
        let (failed, failedTask) = pair(state: .failed, failure: "Stopped at the limit of 12 turns.")
        #expect(ReplyInterruption(message: failed, task: failedTask)?.label == "Incomplete")
        let (done, doneTask) = pair(state: .succeeded)
        #expect(ReplyInterruption(message: done, task: doneTask) == nil)
        let (streaming, runningTask) = pair(state: .running, complete: false)
        #expect(ReplyInterruption(message: streaming, task: runningTask) == nil, "still arriving, not interrupted")
        var user = done; user.sender = .user
        #expect(ReplyInterruption(message: user, task: failedTask) == nil)
    }
}

extension ModelQueuePresentationTests {
    @Test func stoppingTheSecondMatchingPromptAfterTheQueueGrows() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let room = try await app.room("Repeat")
            var tasks: [TaskRecord] = []
            for i in 0..<4 {
                var task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: app.agents[0].id,
                                      correlationID: "item-\(i)", objective: i < 2 ? "Review" : "Later \(i)", state: .paused)
                task.createdAt = .now.addingTimeInterval(Double(i - 5))
                try await app.coordinator.store.createTask(task, message: nil)
                tasks.append(task)
            }
            let model = app.model
            model.roomTasks = Array(tasks.prefix(3).reversed())
            let view = HostedView(TaskStrip(), model: model, size: CGSize(width: 760, height: 200))
            defer { view.close() }
            await view.settle(0.3)
            for count in [3, 4] {
                if count == 4 {
                    model.roomTasks = Array(tasks.reversed())
                    await view.settle(0.4)
                }
                let elements = await view.elements()
                for verb in ["Stop", "Resume"] {
                    for position in 1...2 {
                        let expected = "\(verb) Ada’s task \(position), Review"
                        #expect(elements.filter { $0.label == expected }.count == 1)
                    }
                    #expect(!elements.contains { $0.label == "\(verb) Ada’s task, Review" })
                }
            }
            let roomIndex = try #require(model.rooms.firstIndex { $0.id == room.id })
            model.rooms[roomIndex].activeBranchID = "alternate"
            await view.settle(0.3)
            let versions = await view.elements()
            for position in 1...2 {
                let expected = "Open conversation version for task \(position), Review"
                #expect(versions.filter { $0.label == expected }.count == 1)
                #expect(!versions.contains { $0.label == "Resume Ada’s task \(position), Review" })
            }
            #expect(!versions.contains { $0.label == "Open conversation version for Review" })
            model.rooms[roomIndex] = room
            await view.settle(0.3)
            let elements = await view.elements()
            let first = try #require(elements.first { $0.label == "Stop Ada’s task 1, Review" })
            let second = try #require(elements.first { $0.label == "Stop Ada’s task 2, Review" })
            let a = view.frame(of: first), b = view.frame(of: second)
            try #require(!a.isEmpty && !b.isEmpty && a.minY > b.maxY)
            view.click(CGPoint(x: b.midX, y: b.midY))
            let deadline = ContinuousClock.now + .seconds(4)
            while try await app.coordinator.store.task(tasks[1].id)?.state == .paused, ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(20))
            }
            for (index, task) in tasks.enumerated() {
                let stored = try await app.coordinator.store.task(task.id)
                #expect(stored?.state == (index == 1 ? .cancelled : .paused))
                #expect(stored?.dispatchedAt == nil)
            }
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test(arguments: [1, 3, 4])
    func taskControlsStayCurrentAcrossQueueAndVersionChanges(count: Int) async throws {
        let model = try await makeModel()
        let room = Room(workspaceID: "w", title: "Notes")
        var agent = AgentRecord(kind: .hermes, name: "Ada", executablePath: "/fixture", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        model.rooms = [room]
        model.agentDirectory = [agent.id: agent]
        let tasks = (0..<count).map { index in
            TaskRecord(workspaceID: "w", roomID: room.id, ownerAgentID: agent.id, correlationID: "\(index)",
                       objective: "Check \(index)", state: .paused)
        }
        model.roomTasks = Array(tasks.reversed())
        let view = HostedView(TaskStrip(), model: model, size: CGSize(width: 760, height: 170))
        func labels() async -> [String] {
            await view.settle(0.25)
            return await view.elements().flatMap { $0.label == $0.value ? [$0.label] : [$0.label, $0.value] }
        }
        let first = await labels()
        let firstTask = count == 1 ? "Ada’s task, Check 0" : "Ada’s task 1, Check 0"
        #expect(first.filter { $0 == "Resume \(firstTask)" }.count == 1)
        #expect(first.filter { $0 == "Stop \(firstTask)" }.count == 1)
        model.roomTasks.insert(TaskRecord(workspaceID: "w", roomID: room.id, ownerAgentID: agent.id,
                                          correlationID: "next", objective: "Next", state: .queued), at: 0)
        let appended = await labels()
        #expect(appended.filter { $0 == "Resume Ada’s task 1, Check 0" }.count == 1)
        agent.name = "Renamed"
        model.agentDirectory[agent.id] = agent
        let renamed = await labels()
        #expect(renamed.contains("Resume Renamed’s task 1, Check 0"))
        #expect(!renamed.contains("Stop Ada’s task 1, Check 0"))
        model.rooms[0].activeBranchID = "alternate"
        let changed = await labels()
        #expect(changed.contains("Open conversation version for task 1, Check 0"))
        #expect(!changed.contains("Resume Renamed’s task 1, Check 0"))
        #expect(changed.contains("Stop Renamed’s task 1, Check 0"))
        model.rooms[0] = room
        let restored = await labels()
        #expect(restored.contains("Resume Renamed’s task 1, Check 0"))
        model.roomTasks[count].state = .running
        let running = await labels()
        #expect(!running.contains("Resume Renamed’s task 1, Check 0"))
        #expect(running.contains("Stop Renamed’s task 1, Check 0"))
        if count == 4 {
            // The task itself stays unchanged as other agents enter and leave the local model.
            var holder = AgentRecord(kind: .hermes, name: "Bo", executablePath: "/fixture", modelID: nil,
                                     state: .connected, lastCheckAt: nil, lastCheckSummary: "")
            model.agentDirectory[holder.id] = holder
            let slot = ModelSlotEntry(agentID: agent.id, modelID: "fixture")
            let queued = ModelSlotEntry(agentID: holder.id, modelID: "fixture")
            let states = ["Waiting for the local model (1st in line, behind Bo)",
                          "Waiting for the local model (1st in line, behind Bea)",
                          "Loading the local model…", "Using the local model"]
            func checkSlot(_ expected: String?) async {
                let visible = await labels()
                #expect(visible.contains("Stop Renamed’s task 1, Check 0"))
                #expect(visible.filter { states.contains($0) } == (expected.map { [$0] } ?? []))
            }
            model.modelQueue = ModelQueueSnapshot(active: queued, waiting: [slot])
            await checkSlot(states[0])
            holder.name = "Bea"
            model.agentDirectory[holder.id] = holder
            await checkSlot(states[1])
            model.modelQueue = ModelQueueSnapshot(active: slot, loadingModelID: "fixture")
            await checkSlot(states[2])
            model.modelQueue = ModelQueueSnapshot(active: slot)
            await checkSlot(states[3])
            model.modelQueue = ModelQueueSnapshot()
            await checkSlot(nil)
        }
        model.roomTasks[count].state = .succeeded
        let finished = await labels()
        #expect(!finished.contains("Stop Renamed’s task 1, Check 0"))
        if count > 1 {
            #expect(finished.contains("Resume Renamed’s task 1, Check 1"))
            #expect(!finished.contains("Resume Renamed’s task 2, Check 1"))
        } else {
            #expect(finished.contains("Stop Renamed’s task, Next"))
        }
        view.close()
        await model.shutdown()
    }

    @Test func largeQueueKeepsThePendingApprovalAndNextTurnInView() {
        var tasks = (0...500).map { index in
            TaskRecord(workspaceID: "w", roomID: "r", ownerAgentID: "a", correlationID: "\(index)",
                       objective: "Turn \(index)", state: index == 0 ? .queued : .paused)
        }
        tasks[2].state = .awaitingApproval
        tasks[15].state = .running
        tasks[25].state = .succeeded
        tasks[26].state = .failed
        tasks[27].state = .cancelled
        let rows = TaskStrip.ordered(tasks.reversed())
        #expect(rows.prefix(4).map(\.id) == [tasks[2], tasks[15], tasks[0], tasks[1]].map(\.id))
        #expect(rows.count == 498)
        #expect(Set(rows.map(\.id)) == Set(tasks.filter { !$0.state.isTerminal }.map(\.id)))
        #expect(rows.last?.id == tasks.last?.id)
    }
}
