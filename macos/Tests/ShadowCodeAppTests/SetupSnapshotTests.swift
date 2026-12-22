import AppKit
import Foundation
import SwiftUI
import Testing
@testable import ShadowCodeApp
import ShadowCodeKit

/// Setup, agent, model and Settings screens with content in them, rendered offscreen into
/// SHADOWCODE_SETUP_SHOTS (opt-in). Agents are scripted fixtures; nothing is downloaded.
@MainActor @Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_SETUP_SHOTS"] != nil))
struct SetupSnapshotTests {
    let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHADOWCODE_SETUP_SHOTS"] ?? "/nonexistent")

    func shoot(_ name: String, _ view: some View, _ model: AppModel, _ size: CGSize, dark: Bool = false) async throws {
        let file = folder.appendingPathComponent("\(name)\(dark ? "-dark" : "").png")
        #expect(try await SnapshotTests().render(view, model: model, size: size, dark: dark, to: file))
    }

    @Test func changedScreens() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let (model, project) = try await OnboardingTests().makeModel([.hermes: OnboardingTests.ScriptedAdapter(kind: .hermes, localModel: true)])
        let sheet = CGSize(width: 760, height: 680)
        let setup = try #require(model.onboarding)
        await setup.locate()
        setup.next()
        setup.next()
        try await shoot("setup-model", OnboardingView(onboarding: setup), model, sheet)
        let qwen = ModelCatalog.qwen3_4b
        model.downloads[qwen.id] = DownloadProgress(modelID: qwen.id, phase: .downloading, received: qwen.sizeBytes / 3, total: qwen.sizeBytes)
        try await shoot("setup-model-downloading", OnboardingView(onboarding: setup), model, sheet)
        setup.next()
        for _ in 0..<100 where setup.states["hermes"] != .needsModel { try await Task.sleep(for: .milliseconds(50)) }
        try await shoot("setup-connect-downloading", OnboardingView(onboarding: setup), model, sheet)
        try await shoot("setup-connect-downloading", OnboardingView(onboarding: setup), model, sheet, dark: true)
        model.downloads[qwen.id] = DownloadProgress(modelID: qwen.id, phase: .failed("The connection was lost."), received: 0, total: qwen.sizeBytes)
        try await shoot("setup-connect-failed", OnboardingView(onboarding: setup), model, sheet)
        model.downloads = [:]

        // A small Mac and a low limit.
        model.modelLimits = ModelLimits(physicalBytes: 8 << 30)
        try await shoot("setup-connect-8gb", OnboardingView(onboarding: setup), model, sheet)
        setup.back()
        try await shoot("setup-model-8gb", OnboardingView(onboarding: setup), model, sheet)
        model.modelLimits = ModelLimits(physicalBytes: 24 << 30)
        try await model.coordinator.setSetting("models.memory_budget_gb", "4.0")
        try await model.coordinator.setSetting("models.idle_minutes", "60")
        await model.coordinator.applyModelSettings()
        await model.loadModelLimits()
        try await shoot("models-4gb-60min", ModelsView(), model, CGSize(width: 860, height: 760))

        try await shoot("agents", AgentsView(), model, CGSize(width: 900, height: 900))
        try await shoot("agents", AgentsView(), model, CGSize(width: 900, height: 900), dark: true)

        // Profiles: Hermes and Pi, both with commands allowed.
        for (kind, name) in [(AgentKind.hermes, "Hermes"), (.pi, "Pi")] {
            var agent = AgentRecord(kind: kind, name: name, executablePath: "/Applications/Example/\(name.lowercased())", modelID: nil,
                                    state: .connected, lastCheckAt: .now, lastCheckSummary: "It replied in 1.2 s.")
            agent.allowCommands = true
            try await model.coordinator.store.save(agent)
            try await model.reloadAgents()
            try await shoot("profile-\(name.lowercased())", AgentProfileSheet(agent: agent).defaultScrollAnchor(.bottom), model, CGSize(width: 520, height: 680))
        }
        var broken = try #require(model.agents.first { $0.kind == .pi })
        broken.state = .needsAttention
        broken.lastCheckSummary = "Its program is no longer at /Applications/Example/pi."
        try await model.coordinator.store.save(broken)
        try await model.reloadAgents()
        try await shoot("profile-needs-attention", AgentProfileSheet(agent: broken), model, CGSize(width: 520, height: 680))
        try await shoot("settings-permissions", PermissionSettings(), model, CGSize(width: 600, height: 560))
        try await shoot("settings-permissions", PermissionSettings(), model, CGSize(width: 600, height: 560), dark: true)
        try await shoot("settings-agents", AgentSettings(), model, CGSize(width: 600, height: 560))
        try await shoot("settings-general", GeneralSettings(), model, CGSize(width: 600, height: 560))
        try await shoot("settings-privacy", PrivacySettings(), model, CGSize(width: 600, height: 700))
        model.openProject(project)
        for _ in 0..<100 where model.currentRoom == nil { try await Task.sleep(for: .milliseconds(50)) }
        let room = try #require(model.currentRoom)
        try await shoot("inspector-permissions", PermissionsSection(room: room).padding(), model, CGSize(width: 300, height: 220))
        try await shoot("add-agent-permissions", AgentPermissionChoices(kind: .hermes, autonomy: .constant(.supervised), allowCommands: .constant(true)).padding(24),
                  model, CGSize(width: 620, height: 400))
        await model.shutdown()
    }
}
