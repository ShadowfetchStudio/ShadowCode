import Foundation
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// Exercise the active setup observer. A handshake opens a session, but only
/// AgentSession.prompt counts as a message. No provider or model is run.
@MainActor @Suite(.serialized) struct OnboardingRecoveryTests {
    private actor Recorder: AgentSession {
        let isAlive = true
        private(set) var prompts: [String] = []
        private(set) var opened: [ConnectionConfig] = []
        func record(_ config: ConnectionConfig) { opened.append(config) }

        private let failFirst: Bool

        init(failFirst: Bool = false) { self.failFirst = failFirst }

        func prompt(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
            prompts.append(text)
            let reply = failFirst && prompts.count == 1 ? "Unexpected reply" : ConnectionCheck.phrase
            return AsyncThrowingStream { continuation in
                continuation.yield(.text(reply))
                continuation.finish()
            }
        }

        func answer(permission requestID: String, optionID: String?, gate: AnswerGate) async -> Bool { false }
        func cancel() async {}
        func close() async {}
    }

    private struct Adapter: AgentAdapter {
        let kind: AgentKind
        let recorder: Recorder
        var gate: SetupScreensTests.Gate?
        var ready = true
        var onOpen: @Sendable (ConnectionConfig) throws -> Void = { _ in }
        let role = ConnectionRole.agent
        var capabilities: AdapterCapabilities { kind == .grok ? [.usesAccount] : [.localModel] }
        var profile: AdapterProfile {
            AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none,
                           locality: kind == .grok ? .remote : .local)
        }

        func detect(home: URL) async -> Detection {
            ready ? Detection(state: .ready, executable: OnboardingTests.fakeAgent) : Detection(state: .notInstalled)
        }

        func explanation() -> AdapterExplanation { UnsupportedAdapter(kind: kind).explanation() }
        func check(_ config: ConnectionConfig) async -> HealthCheck { await ConnectionCheck.run(adapter: self, config: config) }
        func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
            if kind == .grok {
                // GrokBuildAdapter puts the ACP log next to the check workspace.
                try Data("diagnostic".utf8).write(to: config.profileDirectory.appendingPathComponent("shadowcode-acp.log"))
                await recorder.record(config)
            }
            if let gate {
                await gate.count(kind.rawValue)
                await gate.wait()
            }
            try onOpen(config)
            return recorder
        }
    }

    private let hermes = AgentDirectory.entry("hermes")!
    private let grok = AgentDirectory.entry("grok")!

    @Test(arguments: ["ABORT, 'draft write failed'", "IGNORE"])
    func failedStarterDraftLeavesNoRoomAndRetryCreatesJustOne(refusal: String) async throws {
        let (app, folder) = try await OnboardingTests().makeModel([:])
        let setup = try #require(app.onboarding)
        setup.step = .room
        setup.starterPrompt = "Keep my draft.  "
        let db = try SQLiteConnection(path: app.coordinator.paths.database.path)
        try db.execute("""
            CREATE TRIGGER refuse_starter BEFORE INSERT ON drafts
            BEGIN SELECT RAISE(\(refusal)); END;
            """)
        await setup.createRoom(folder: folder, confirmedAgentIDs: [])
        #expect(setup.failure != nil && app.showOnboarding)
        #expect(try await app.coordinator.rooms().isEmpty)
        #expect(app.rooms.isEmpty)
        try db.execute("DROP TRIGGER refuse_starter")
        await setup.createRoom(confirmedAgentIDs: [])
        let rooms = try await app.coordinator.rooms()
        let room = try #require(rooms.first)
        #expect(rooms.count == 1 && app.rooms.map(\.id) == [room.id])
        #expect(!app.showOnboarding && app.currentRoom?.id == room.id)
        #expect(try await app.coordinator.draft(roomID: room.id)?.body == "Keep my draft.  ")
        #expect(try await app.coordinator.messages(roomID: room.id).isEmpty)
        await app.shutdown()
    }

    @Test(arguments: [true, false])
    func savedRoutineSurvivesStopOrRefreshFailure(stop: Bool) async throws {
        let adapter = GrokBotAdapter(checkTimeout: .seconds(10), limiter: GrokBotRateLimiter(),
                                     transport: OnboardingTests.simulatedGrokBot(key: "fixture key"), app: OnboardingTests.fakeAgent)
        let (app, _) = try await OnboardingTests().makeModel([.grokBot: adapter])
        let gate = SetupScreensTests.Gate()
        var connected: [String] = []
        let setup = GrokBotSetupModel(app: app) { connected.append($0) }
        setup.reloadAgents = {
            await gate.count("refresh")
            await gate.wait()
            try Task.checkCancellation()
            throw ShadowError.storage("Agent list unavailable")
        }
        let id = setup.agentID, address = "https://example.invalid/routine"
        setup.webhook = address
        setup.key = "fixture key"
        setup.startTest()
        let reached = await eventually { await gate.attempts["refresh"] == 1 }
        if stop { setup.stopTest() }
        #expect(setup.key.isEmpty && setup.state == .testing)
        await gate.release()
        try #require(reached)
        try #require(await eventually { if case .connected = setup.state { true } else { false } })
        #expect(connected == [id])
        #expect(app.agents.map(\.id) == [id] && app.agent(id)?.state == .connected)
        setup.key = "unverified replacement"
        #expect(!setup.canTest)
        setup.startTest()
        let c = app.coordinator
        await #expect(throws: ShadowError.self) {
            try await c.saveGrokBotRoutine(agentID: id, webhook: "https://example.invalid/other", key: "unverified replacement")
        }
        await setup.discardIfUnconnected()
        #expect(try c.secrets.read(GrokBotAdapter.keyAccount(id)) == "fixture key")
        #expect(try await c.setting(GrokBotAdapter.webhookSetting(id)) == address)
        #expect(try await c.agents().map(\.id) == [id])
        await app.shutdown()
    }

    @Test(arguments: [false, true])
    func installationOnRoomWaitsForOneReplyAndProtectsTheReviewedRoster(existingProject: Bool) async throws {
        let gate = SetupScreensTests.Gate(), local = Recorder()
        let (app, project) = try await OnboardingTests().makeModel([.hermes: Adapter(kind: .hermes, recorder: local, gate: gate)])
        if existingProject { app.workspaces = [try await app.project(for: project)] }
        let folder = existingProject ? nil : project
        let setup = try #require(app.onboarding)
        var spoken: [String] = []
        app.announcer.isFront = { true }
        app.announcer.speak = { spoken.append($0.text) }
        setup.selection = [hermes.id]
        setup.next()
        setup.next()
        let model = ModelCatalog.qwen3_4b
        app.downloads[model.id] = DownloadProgress(modelID: model.id, phase: .downloading, received: 1, total: model.sizeBytes)
        setup.next()
        try #require(await eventually { setup.canContinue && setup.states["hermes"] == .needsModel })
        setup.next()
        setup.starterPrompt = "Keep this edited draft."
        let original = setup.connectedAgentIDs
        let before = await ScreenText.of(OnboardingView(onboarding: setup), model: app)
        #expect(before.contains("Step 4 of 4") && before.contains("Wait here") && before.contains("Open Empty Room"))
        if existingProject { app.downloads[model.id]?.phase = .installed }
        try await SetupScreensTests().installStandIn(app)
        let reached = await eventually { await gate.attempts["hermes"] == 1 }
        app.downloads[model.id]?.phase = .installed
        #expect(reached && !setup.canContinue)
        setup.modelsChanged()
        await setup.createRoom(folder: folder, confirmedAgentIDs: original)
        #expect(app.rooms.isEmpty)
        if existingProject {
            setup.back()
            setup.modelsChanged()
        }
        await gate.release()
        try #require(await eventually { setup.canContinue && setup.states["hermes"]?.isConnected == true })
        if !existingProject {
            #expect(setup.step == .room)
            #expect(await ScreenText.of(OnboardingView(onboarding: setup), model: app).contains("Your first room has Hermes Agent"))
            setup.back()
        }
        #expect(setup.step == .connect)
        let after = await ScreenText.of(OnboardingView(onboarding: setup), model: app)
        #expect(after.contains("Step 3 of 4") && !after.contains("Download it above"))
        #expect(await eventually { spoken.contains { $0.contains("Hermes Agent: Connected.") } })
        #expect(spoken.joined().components(separatedBy: "Hermes Agent: Connected.").count == 2)
        setup.next()
        #expect(await ScreenText.of(OnboardingView(onboarding: setup), model: app).contains("Step 4 of 4"))
        await setup.createRoom(folder: folder, confirmedAgentIDs: original)
        #expect(app.rooms.isEmpty, "A folder chosen for an empty roster must not silently add a participant.")
        let connected = try #require(setup.connectedAgentIDs.first)
        await setup.createRoom(folder: folder, confirmedAgentIDs: [connected])
        let room = try #require(try await app.coordinator.rooms().first)
        #expect(room.agentIDs == [connected])
        #expect(try await app.coordinator.draft(roomID: room.id)?.body == "Keep this edited draft.")
        #expect(try await app.coordinator.store.messages(roomID: room.id).isEmpty)
        #expect(await local.prompts.count == 1)
        #expect(await gate.attempts["hermes"] == 1)
        await app.shutdown()
    }

    @Test(arguments: [OnboardingModel.Step.model, .connect])
    func progressSurvivesInstallationUntilTheChoiceChanges(arrival: OnboardingModel.Step) async throws {
        let local = Recorder()
        let (app, _) = try await OnboardingTests().makeModel([.hermes: Adapter(kind: .hermes, recorder: local)])
        let setup = try #require(app.onboarding)
        setup.selection = [hermes.id]
        setup.next()
        setup.next()
        if arrival == .connect {
            setup.next()
            try #require(await eventually { setup.canContinue })
        }
        let step = arrival == .model ? "Step 2 of 4" : "Step 3 of 4"
        #expect(await ScreenText.of(OnboardingView(onboarding: setup), model: app).contains(step))
        try await SetupScreensTests().installStandIn(app)
        try #require(await eventually { !app.installedModels.isEmpty })
        #expect(await ScreenText.of(OnboardingView(onboarding: setup), model: app).contains(step))
        if arrival == .model { setup.next() }
        try #require(await eventually { setup.canContinue && setup.connectedAgentIDs.count == 1 })
        setup.back()
        #expect(setup.step == .model)
        #expect(await ScreenText.of(OnboardingView(onboarding: setup), model: app).contains("is installed"))
        setup.back()
        setup.toggle(hermes)
        #expect(!OnboardingView(onboarding: setup).visibleSteps.contains(.model))
        app.showOnboarding = false
        app.showOnboarding = true
        let fresh = try #require(app.onboarding)
        fresh.selection = [hermes.id]
        fresh.next()
        fresh.next()
        #expect(fresh.step == .connect)
        #expect(await ScreenText.of(OnboardingView(onboarding: fresh), model: app).contains("Step 2 of 3"))
        #expect(await local.prompts.count == 1)
        await app.shutdown()
    }

    @Test(arguments: ["ready", "signed out", "cancel", "unrelated file", "replacement"])
    func onlyAConfirmedGrokCheckGetsAnAgentFolder(scenario: String) async throws {
        let gate = SetupScreensTests.Gate(), account = Recorder()
        let keep = Data("keep".utf8)
        let adapter = Adapter(kind: .grok, recorder: account, gate: gate, onOpen: { config in
            if scenario == "signed out" { throw ShadowError.processFailed("Sign in to continue.") }
            let folder = config.profileDirectory
            if scenario == "unrelated file" {
                try keep.write(to: folder.appendingPathComponent("check-workspace/keep"))
            } else if scenario == "replacement" {
                try FileManager.default.moveItem(at: folder, to: folder.appendingPathExtension("moved"))
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
                try keep.write(to: folder.appendingPathComponent("shadowcode-acp.log"))
            }
        })
        let (app, _) = try await OnboardingTests().makeModel([.grok: adapter])
        let paths = app.coordinator.paths, home = app.coordinator.home, manager = FileManager.default
        let other = paths.agentProfile("other")
        try manager.createDirectory(at: other, withIntermediateDirectories: false)
        let original = other.appendingPathComponent("shadowcode-acp.log")
        try keep.write(to: original)
        let setup = try #require(app.onboarding)
        setup.selection = [grok.id]
        setup.next()
        setup.next()
        let started = await eventually { await gate.attempts["grok"] == 1 }
        if scenario == "cancel" { setup.back() }
        await gate.release()
        try #require(started)
        let first = try #require(await account.opened.first)
        if scenario == "cancel" {
            try #require(await eventually { !manager.fileExists(atPath: first.profileDirectory.path) })
            #expect(setup.step == .choose && setup.states["grok"] == nil)
        } else {
            try #require(await eventually { setup.canContinue })
            if scenario == "signed out" {
                #expect(setup.states["grok"] == .needsSignIn("Sign in to continue."))
            } else {
                #expect(setup.states["grok"] == .needsConfirmation)
            }
            if scenario == "ready" {
                setup.retry(grok)
                try #require(await eventually { setup.canContinue })
                setup.back()
                setup.next()
                try #require(await eventually { setup.canContinue && setup.states["grok"] == .needsConfirmation })
            }
        }

        let probes = await account.opened
        #expect(probes.count == (scenario == "ready" ? 3 : 1))
        for probe in probes {
            #expect(probe.home == home)
            if scenario == "unrelated file" {
                #expect(try Data(contentsOf: probe.profileDirectory.appendingPathComponent("check-workspace/keep")) == keep)
                #expect(!manager.fileExists(atPath: probe.profileDirectory.appendingPathComponent("shadowcode-acp.log").path))
            } else if scenario == "replacement" {
                #expect(try Data(contentsOf: probe.profileDirectory.appendingPathComponent("shadowcode-acp.log")) == keep)
            } else {
                #expect(!manager.fileExists(atPath: probe.profileDirectory.path))
            }
        }
        #expect(try manager.contentsOfDirectory(atPath: paths.agents.path) == ["other"])
        #expect(try Data(contentsOf: original) == keep)
        #expect(try await app.coordinator.agents().isEmpty)
        #expect(await account.prompts.isEmpty)
        if scenario == "ready" {
            setup.confirmAccountTest(grok)
            try #require(await eventually { setup.states["grok"]?.isConnected == true })
            let id = try #require(setup.connectedAgentIDs.first)
            #expect(try manager.contentsOfDirectory(atPath: paths.agents.path).sorted() == [id, "other"].sorted())
            #expect(manager.fileExists(atPath: paths.agentProfile(id).appendingPathComponent("shadowcode-acp.log").path))
            #expect(await account.prompts.count == 1)
        }
        await app.shutdown()
    }

    @Test func eachGrokPromptNeedsItsOwnDecisionAndLocalRecoveryCannotRetryIt() async throws {
        let account = Recorder(failFirst: true), local = Recorder(failFirst: true)
        let (app, _) = try await OnboardingTests().makeModel([.grok: Adapter(kind: .grok, recorder: account),
                                                             .hermes: Adapter(kind: .hermes, recorder: local)])
        let setup = try #require(app.onboarding)
        setup.selection = [grok.id, hermes.id]
        setup.next()
        setup.next()
        setup.next()
        try #require(await eventually { setup.canContinue && setup.states["grok"] == .needsConfirmation })
        #expect(setup.states["hermes"] == .needsModel)
        #expect(await account.prompts.isEmpty)
        let view = HostedView(OnboardingView(onboarding: setup), model: app)
        defer { view.close() }
        await view.settle()
        #expect(ScreenText.text(in: view).contains("count toward your plan"))
        try #require(ScreenText.press("Check Connection…", in: view))
        try #require(await view.elements().contains { $0.label == "Send Test Message" })
        try #require(await view.press("Cancel"))
        try #require(await eventually { view.window.attachedSheet == nil })
        try #require(await view.elements().allSatisfy { $0.label != "Send Test Message" })
        #expect(setup.states["grok"] == .needsConfirmation)
        #expect(await account.prompts.isEmpty)
        try #require(ScreenText.press("Check Connection…", in: view))
        try #require(await view.elements().contains { $0.label == "Send Test Message" })
        try #require(await view.press("Send Test Message"))
        try #require(await eventually { view.window.attachedSheet == nil })
        try #require(await eventually { if case .failed = setup.states["grok"] { true } else { false } })
        #expect(await account.prompts.count == 1)
        let model = ModelCatalog.qwen3_4b
        app.downloads[model.id] = DownloadProgress(modelID: model.id, phase: .downloading, received: 1, total: model.sizeBytes)
        setup.next()
        let mixed = await ScreenText.of(OnboardingView(onboarding: setup), model: app)
        #expect(mixed.contains("connection check failed for Grok") && mixed.contains("Wait here for Hermes"))
        app.downloads[model.id]?.phase = .installed
        try await SetupScreensTests().installStandIn(app)
        try #require(await eventually { if case .failed = setup.states["hermes"] { true } else { false } })
        setup.modelsChanged()
        #expect(await ScreenText.of(OnboardingView(onboarding: setup), model: app).contains("connection check failed"))
        setup.back()
        setup.modelsChanged()
        #expect(await local.prompts.count == 1, "A failed reply must wait for an explicit retry.")
        setup.retry(hermes)
        setup.retry(hermes)
        try #require(await eventually { setup.states["hermes"]?.isConnected == true })
        #expect(await local.prompts.count == 2)
        #expect(await account.prompts.count == 1)
        setup.retry(grok)
        try #require(await eventually { setup.states["grok"] == .needsConfirmation })
        #expect(await account.prompts.count == 1)
        setup.confirmAccountTest(grok)
        setup.confirmAccountTest(grok)
        setup.next()
        #expect(setup.step == .connect)
        try #require(await eventually { setup.states["grok"]?.isConnected == true })
        #expect(setup.connectedAgentIDs.count == 2)
        let prompts = await account.prompts
        #expect(prompts.count == 2 && prompts.allSatisfy { $0.hasSuffix(ConnectionCheck.phrase) })
        app.showOnboarding = false
        app.showOnboarding = true
        let returning = try #require(app.onboarding)
        returning.selection = [grok.id]
        returning.next()
        returning.next()
        try #require(await eventually { returning.states["grok"]?.isConnected == true })
        #expect(await account.prompts == prompts)
        await app.shutdown()
    }

    @Test(arguments: ["skip", "close", "deselect", "open empty"])
    func leavingSetupCannotStartALateCheck(action: String) async throws {
        let local = Recorder(), account = Recorder()
        let (app, project) = try await OnboardingTests().makeModel([.grok: Adapter(kind: .grok, recorder: account),
                                                                   .hermes: Adapter(kind: .hermes, recorder: local)])
        let setup = try #require(app.onboarding)
        setup.selection = [grok.id, hermes.id]
        setup.next()
        setup.next()
        setup.next()
        try #require(await eventually { setup.canContinue && setup.states["hermes"] == .needsModel })
        setup.next()
        switch action {
        case "skip": await setup.finish()
        case "close": app.showOnboarding = false
        case "deselect":
            setup.back()
            setup.back()
            setup.back()
            setup.toggle(hermes)
            setup.next()
            try #require(await eventually { setup.canContinue })
        default:
            await setup.createRoom(folder: project, confirmedAgentIDs: [])
            #expect(app.rooms.count == 1 && app.rooms.first?.agentIDs == [])
        }
        try await SetupScreensTests().installStandIn(app)
        try #require(await eventually { !app.installedModels.isEmpty })
        setup.modelsChanged()
        #expect(setup.canContinue)
        #expect(await local.prompts.isEmpty)
        #expect(await account.prompts.isEmpty)
        #expect(try await app.coordinator.agents().isEmpty)
        if action == "open empty" { #expect(try await app.coordinator.rooms().first?.agentIDs == []) }
        await app.shutdown()
    }

    @Test(arguments: [true, false])
    func missingGrokAndBackBeforeDispatchSendNothing(ready: Bool) async throws {
        let account = Recorder()
        let (app, _) = try await OnboardingTests().makeModel([.grok: Adapter(kind: .grok, recorder: account, ready: ready)])
        let setup = try #require(app.onboarding)
        setup.selection = [grok.id]
        setup.next()
        setup.next()
        try #require(await eventually { setup.canContinue })
        #expect(setup.states["grok"] == (ready ? .needsConfirmation : .notInstalled([])))
        setup.confirmAccountTest(grok)
        setup.back()
        #expect(setup.step == .choose)
        setup.next()
        try #require(await eventually { setup.canContinue })
        await setup.finish()
        setup.confirmAccountTest(grok)
        #expect(await account.prompts.isEmpty)
        await app.shutdown()
    }
}
