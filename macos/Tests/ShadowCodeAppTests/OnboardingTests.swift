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
        var account = true
        /// Called before each connection, so a test can count attempts or hold one.
        var onOpen: @Sendable () async -> Void = {}
        /// Where this agent's program may be. Set, the first one present is found and really run.
        var places: [URL] = []
        let role = ConnectionRole.agent
        var capabilities: AdapterCapabilities { localModel ? [.streaming, .approvals, .localModel] : account ? [.streaming, .approvals, .usesAccount] : [.streaming, .approvals] }
        let profile = AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none, locality: .local)
        func detect(home: URL) async -> Detection {
            if !places.isEmpty {
                guard let found = places.first(where: { FileManager.default.isExecutableFile(atPath: $0.path) }) else { return Detection(state: .notInstalled) }
                return Detection(state: .ready, executable: found)
            }
            return ready ? Detection(state: .ready, executable: OnboardingTests.fakeAgent) : Detection(state: .notInstalled, installSteps: ["Install it."])
        }
        func explanation() -> AdapterExplanation { UnsupportedAdapter(kind: kind).explanation() }
        func check(_ config: ConnectionConfig) async -> HealthCheck { await ConnectionCheck.run(adapter: self, config: config) }
        func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
            await onOpen()
            var environment = LaunchSpec.baseEnvironment(home: NSHomeDirectory())
            if authRequired { environment["FAKE_ACP_AUTH_REQUIRED"] = "1" }
            let spec = LaunchSpec(executable: places.isEmpty ? OnboardingTests.fakeAgent : config.executable, environment: environment, workingDirectory: workingDirectory, grace: 1)
            return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory, stderrLog: nil, knownSecrets: [])
        }
    }

    func makeModel(_ adapters: [AgentKind: any AgentAdapter]) async throws -> (AppModel, URL) {
        let root = try appTestScratch.get()
            .appendingPathComponent("sc-onboarding-\(UUID().uuidString.prefix(8))")
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: adapters)
        let model = AppModel(coordinator: coordinator, settings: MemorySettings())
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

    @Test func aLateSearchCannotChangeAnExplicitChoiceOrAnEmptyConnectionStep() async throws {
        let (model, _) = try await makeModel([.hermes: ScriptedAdapter(kind: .hermes)])
        let entry = try #require(AgentDirectory.entries.first { $0.id == "hermes" })
        for continueImmediately in [false, true] {
            let setup = OnboardingModel(app: model)
            setup.next()
            if continueImmediately {
                setup.next()
                #expect(setup.step == .connect)
            } else {
                setup.toggle(entry)
                setup.toggle(entry)
            }
            await setup.locate()
            #expect(setup.located)
            #expect(setup.selection.isEmpty)
            #expect(setup.canContinue)
        }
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
        onboarding.toggle(AgentDirectory.entry("openhands")!)
        onboarding.toggle(AgentDirectory.entry("autogpt")!)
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
        // Not the memory of the Mac that runs the tests, which may be too small for any model.
        model.modelLimits = ModelLimits(physicalBytes: 32 << 30)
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

    /// SC-096: the sign-in is started the way the adapter starts Grok Build afterwards: the
    /// home the app chose, so the sign-in is where the agent looks for it, and an environment
    /// built from scratch. The home, and the `grok` in it, belong to this test.
    @Test func grokSignInUsesTheAdaptersHomeAndACleanEnvironment() async throws {
        let (model, project) = try await makeModel([.grok: GrokBuildAdapter()])
        let home = model.coordinator.home
        let grok = try StubGrok(in: home.appendingPathComponent(".grok/bin"), record: project.appendingPathComponent("record"))
        let onboarding = try #require(model.onboarding)
        await onboarding.locate()
        try #require(onboarding.installed["grok"]?.path == grok.program.path, "only the stand-in may be started")

        onboarding.signIn(AgentDirectory.entry("grok")!)
        guard case .needsSignIn = onboarding.states["grok"] else { Issue.record("the sign-in didn't start"); return }
        try #require(await eventually { grok.runs.count == 1 })
        _ = await model.coordinator.checkConnection(kind: .grok, executable: grok.program, modelID: nil, agentID: "made-up")
        try #require(await eventually { grok.runs.count == 2 })
        let signIn = grok.runs[0], agent = grok.runs[1]

        #expect(signIn.arguments == "login")
        #expect(agent.arguments == "agent stdio")
        #expect(signIn.home == home.path)
        #expect(signIn.home == agent.home, "the agent must find the sign-in")
        #expect(signIn.findsOpen, "Grok Build opens the browser with macOS's open command")
        // The rest are added by the shell the stand-in runs in and by macOS itself.
        let expected: Set = ["PATH", "HOME", "LANG", "LC_ALL", "TMPDIR", "USER", "PWD", "SHLVL", "OLDPWD", "_", "__CF_USER_TEXT_ENCODING"]
        #expect(signIn.variables.subtracting(expected).isEmpty, "passed on from the app: \(signIn.variables.subtracting(expected).sorted())")
        await model.shutdown()
    }

    /// Grok Bot stand-in: the webhook answers 200 and, like the real Bot after a run, writes
    /// result.md and result.json into the request's deliver_to folder.
    nonisolated static func simulatedGrokBot(key: String) -> GrokBotWebhook.Transport {
        { request in
            let response = { (status: Int) in HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: [:])! }
            guard request.value(forHTTPHeaderField: "Authorization") == "Bearer \(key)" else { return (Data(), response(401)) }
            let body = try JSONValue.decode(request.httpBody ?? Data())
            let folder = URL(fileURLWithPath: body["deliver_to"].string ?? "/nonexistent")
            let objective = body["objective"].string ?? ""
            let phrase = objective.components(separatedBy: ": ").last ?? objective
            let marker: JSONValue = ["task_id": body["task_id"], "nonce": body["nonce"]]
            Task.detached {
                try? await Task.sleep(for: .milliseconds(100))
                try? Data(phrase.utf8).write(to: folder.appendingPathComponent("result.md"))
                try? marker.encoded().write(to: folder.appendingPathComponent("result.json"))
            }
            return (Data(), response(200))
        }
    }

    /// Grok Bot is a Preview: it can still be chosen and set up, and its tile says Preview
    /// (badge, description and VoiceOver label), never Supported.
    @Test func aPreviewAgentCanBeChosenAndSaysPreview() async throws {
        let (model, _) = try await makeModel([.grokBot: ScriptedAdapter(kind: .grokBot, ready: false)])
        let onboarding = try #require(model.onboarding)
        let entry = try #require(AgentDirectory.entry("grokbot"))
        #expect(entry.support == .preview(.grokBot))
        #expect(onboarding.isSelectable(entry))
        let tile = AgentTile(entry: entry, onboarding: onboarding)
        #expect(tile.badge.text == "Preview")
        #expect(tile.help.contains(DirectoryEntry.previewNote))
        #expect(tile.accessibilityText.contains("preview, not yet verified end to end"))
        #expect(!tile.accessibilityText.contains("Supported"))
        #expect(tile.accessibilityText.hasSuffix(", not selected"))
        onboarding.toggle(entry)
        #expect(onboarding.chosen.map(\.id) == ["grokbot"])
        #expect(tile.accessibilityText.hasSuffix(", selected"))
        await model.shutdown()
    }

    @Test func grokBotConnectsAfterItsRoutineRoundTripAndForgetsAnAbandonedSetup() async throws {
        let app = try appTestScratch.get().appendingPathComponent("gb-\(UUID().uuidString.prefix(8))/Grok Bot.app")
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        let adapter = GrokBotAdapter(checkTimeout: .seconds(10), limiter: GrokBotRateLimiter(),
                                     transport: Self.simulatedGrokBot(key: "fake-routine-key"), app: app)
        let (model, _) = try await makeModel([.grokBot: adapter])
        let onboarding = try #require(model.onboarding)
        await onboarding.locate()
        let entry = try #require(AgentDirectory.entry("grokbot"))
        #expect(onboarding.installed["grokbot"] != nil)
        onboarding.toggle(entry)
        await onboarding.connect(entry)
        #expect(onboarding.states["grokbot"] == .needsSetup)

        // A wrong key: one plain sentence, not connected.
        onboarding.setUpGrokBot(entry)
        var setup = try #require(onboarding.grokBotSetup)
        setup.webhook = "https://example.invalid/routines/trigger"
        setup.key = "wrong-routine-key"
        #expect(setup.canTest)
        setup.startTest()
        #expect(await eventually { if case .failed = setup.state { true } else { false } })
        if case .failed(let text) = setup.state { #expect(text.contains("refused the webhook key")) }
        await setup.discardIfUnconnected()
        #expect(!(await model.coordinator.hasKey(GrokBotAdapter.keyAccount(setup.agentID))), "an abandoned setup forgets the key")

        // The right key: Connected after the round trip; the key stays only in the secret store.
        onboarding.setUpGrokBot(entry)
        setup = try #require(onboarding.grokBotSetup)
        setup.webhook = "https://example.invalid/routines/trigger"
        setup.key = "fake-routine-key"
        setup.startTest()
        #expect(await eventually { if case .connected = setup.state { true } else { false } })
        #expect(setup.key.isEmpty)
        #expect(onboarding.states["grokbot"]?.isConnected == true)
        #expect(model.agents.contains { $0.kind == .grokBot && $0.state == .connected })
        #expect(await model.coordinator.hasKey(GrokBotAdapter.keyAccount(setup.agentID)))
        #expect(try await model.coordinator.setting(GrokBotAdapter.webhookSetting(setup.agentID)) == "https://example.invalid/routines/trigger")
        await model.shutdown()
        #expect(await model.coordinator.hasKey(GrokBotAdapter.keyAccount(setup.agentID)))
        #expect(try await model.coordinator.setting(GrokBotAdapter.webhookSetting(setup.agentID)) == "https://example.invalid/routines/trigger")
    }
}

