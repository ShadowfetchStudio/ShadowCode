import AppKit
import Foundation
import SwiftUI
import Testing
@testable import ShadowCodeApp
import ShadowCodeKit

/// Onboarding against a real coordinator with an isolated data folder. "Hermes" is played by
/// the scripted ACP fixture, so the connection check gets a real reply over a real process.
@MainActor @Suite(.serialized) struct OnboardingTests {
    nonisolated static let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Fixtures")
    nonisolated static let fakeAgent = fixtures.appendingPathComponent("fake_acp_agent.py")

    struct ScriptedAdapter: AgentAdapter {
        let kind: AgentKind
        var ready = true
        var localModel = false
        var authRequired = false
        let role = ConnectionRole.agent
        var capabilities: AdapterCapabilities { localModel ? [.streaming, .approvals, .localModel] : [.streaming, .approvals, .usesAccount] }
        let profile = AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none, locality: .local)
        func detect(home: URL) async -> Detection {
            ready ? Detection(state: .ready, executable: OnboardingTests.fakeAgent) : Detection(state: .notInstalled, installSteps: ["Install it."])
        }
        func explanation() -> AdapterExplanation { UnsupportedAdapter(kind: kind).explanation() }
        func check(_ config: ConnectionConfig) async -> HealthCheck { await ConnectionCheck.run(adapter: self, config: config) }
        func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
            var environment = LaunchSpec.baseEnvironment(home: NSHomeDirectory())
            if authRequired { environment["FAKE_ACP_AUTH_REQUIRED"] = "1" }
            let spec = LaunchSpec(executable: OnboardingTests.fakeAgent, environment: environment, workingDirectory: workingDirectory, grace: 1)
            return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory, stderrLog: nil, knownSecrets: [])
        }
    }

    func makeModel(_ adapters: [AgentKind: any AgentAdapter]) async throws -> (AppModel, URL) {
        let root = URL(fileURLWithPath: NSTemporaryDirectory()).resolvingSymlinksInPath()
            .appendingPathComponent("sc-onboarding-\(UUID().uuidString.prefix(8))")
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: adapters)
        let model = AppModel(coordinator: coordinator)
        await model.start()
        return (model, project)
    }

    func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<300 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return condition()
    }

    @Test func firstLaunchOpensSetupAndPreselectsInstalledHermesAndOpenClawOnly() async throws {
        let (model, _) = try await makeModel([.hermes: ScriptedAdapter(kind: .hermes), .grok: ScriptedAdapter(kind: .grok),
                                              .openclaw: ScriptedAdapter(kind: .openclaw, ready: false)])
        #expect(model.showOnboarding)
        let onboarding = try #require(model.onboarding)
        await onboarding.locate()
        #expect(onboarding.selection == ["hermes"], "installed Hermes is preselected; Grok and a missing OpenClaw are not")
        #expect(onboarding.installed["grok"] != nil)
        #expect(onboarding.installed["openclaw"] == nil, "a supported agent counts as installed only when its adapter finds it")
        // Coming-soon and unsupported entries can't be chosen.
        onboarding.toggle(AgentDirectory.entry("opencode")!)
        onboarding.toggle(AgentDirectory.entry("autogpt")!)
        onboarding.toggle(AgentDirectory.entry("grokbot")!)
        #expect(onboarding.selection == ["hermes"])
        onboarding.toggle(AgentDirectory.entry("grok")!)
        #expect(onboarding.chosen.map(\.id) == ["grok", "hermes"], "subscriptions first")
        await onboarding.finish()
        #expect(!model.showOnboarding)
        #expect(try await model.coordinator.setting(OnboardingModel.completedKey) == "1")
        await model.shutdown()
    }

    @Test func connectNeedsARealReplyThenTheFirstRoomGetsTheAgentAndAStarterPrompt() async throws {
        let (model, project) = try await makeModel([.hermes: ScriptedAdapter(kind: .hermes)])
        let onboarding = try #require(model.onboarding)
        await onboarding.locate()
        onboarding.next()
        #expect(onboarding.step == .choose)
        onboarding.next()
        #expect(onboarding.step == .connect, "no local model is needed, so that step is left out")
        #expect(await eventually { onboarding.states["hermes"]?.isConnected == true })
        guard case .connected(let agentID, let detail) = onboarding.states["hermes"] else { Issue.record("not connected"); return }
        #expect(detail.hasPrefix("It replied in"))
        #expect(model.agents.map(\.id) == [agentID])
        #expect(model.agents.first?.name == "Hermes Agent")
        #expect(onboarding.canContinue)
        onboarding.next()
        #expect(onboarding.step == .room)
        await onboarding.createRoom(folder: project)
        let room = try #require(model.rooms.first)
        #expect(room.agentIDs == [agentID])
        #expect(room.title == "First Room")
        #expect(try await model.coordinator.draft(roomID: room.id)?.body == onboarding.starterPrompt)
        #expect(model.selection == .room(room.id))
        #expect(!model.showOnboarding)
        // Nothing was sent: the room has no messages until the person presses Send.
        #expect(try await model.coordinator.store.messages(roomID: room.id).isEmpty)
        await model.shutdown()
    }

    @Test func localAgentsWaitForAModelAndGrokAsksToSignIn() async throws {
        let (model, _) = try await makeModel([.hermes: ScriptedAdapter(kind: .hermes, localModel: true),
                                              .grok: ScriptedAdapter(kind: .grok, authRequired: true)])
        let onboarding = try #require(model.onboarding)
        await onboarding.locate()
        onboarding.toggle(AgentDirectory.entry("grok")!)
        onboarding.step = .choose
        onboarding.next()
        #expect(onboarding.step == .model, "Hermes thinks with the local model and none is installed")
        #expect(onboarding.recommendedModel?.id == ModelCatalog.qwen3_4b.id)
        onboarding.next()
        #expect(await eventually { onboarding.chosen.allSatisfy { onboarding.states[$0.id]?.isFinished == true } })
        #expect(onboarding.states["hermes"] == .needsModel)
        guard case .needsSignIn = onboarding.states["grok"] else { Issue.record("expected sign-in, got \(String(describing: onboarding.states["grok"]))"); return }
        var started: URL?
        onboarding.startSignIn = { started = $0 }
        onboarding.signIn(AgentDirectory.entry("grok")!)
        #expect(started == OnboardingTests.fakeAgent)
        #expect(model.agents.isEmpty, "nothing is connected without a real reply")
        await model.shutdown()
    }
}
