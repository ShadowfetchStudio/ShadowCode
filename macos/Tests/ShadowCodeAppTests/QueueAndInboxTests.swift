import Foundation
import Testing
@testable import ShadowCodeApp
import ShadowCodeKit

/// The shared-model queue as the app shows it, and the OpenClaw setup state.
@MainActor @Suite(.serialized) struct ModelQueuePresentationTests {
    func makeModel() async throws -> AppModel {
        let root = URL(fileURLWithPath: NSTemporaryDirectory()).resolvingSymlinksInPath()
            .appendingPathComponent("sc-app-queue-\(UUID().uuidString.prefix(8))")
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: coordinator)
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
        let notAnArchive = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("not-an-archive-\(UUID().uuidString.prefix(6))")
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
