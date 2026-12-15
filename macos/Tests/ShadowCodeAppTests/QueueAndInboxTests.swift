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
