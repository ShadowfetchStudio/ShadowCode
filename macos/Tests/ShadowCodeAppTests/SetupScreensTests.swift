import Foundation
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// What the setup, agent, model and Settings screens say and do, read from the screens
/// themselves. Memory sizes are simulated; agents are scripted; nothing is downloaded.
@MainActor @Suite(.serialized) struct SetupScreensTests {
    typealias Scripted = OnboardingTests.ScriptedAdapter
    let hermes = AgentDirectory.entry("hermes")!

    func makeModel(_ adapters: [AgentKind: any AgentAdapter] = [.hermes: Scripted(kind: .hermes, localModel: true)]) async throws -> AppModel {
        try await OnboardingTests().makeModel(adapters).0
    }

    func eventually(_ condition: () -> Bool) async -> Bool { await OnboardingTests().eventually(condition) }

    /// Setup on the Connect step with Hermes waiting for a model.
    func waitingForModel(_ model: AppModel) async throws -> OnboardingModel {
        let setup = try #require(model.onboarding)
        await setup.locate()
        setup.next()
        setup.next()
        #expect(setup.step == .model)
        setup.next()
        #expect(await eventually { setup.states["hermes"] == .needsModel })
        return setup
    }

    /// Registers a tiny stand-in for the catalog model; no download, no model runtime.
    func installStandIn(_ model: AppModel) async throws {
        var entry = ModelCatalog.qwen3_4b
        let file = model.coordinator.paths.root.appendingPathComponent("stand-in.gguf")
        try Data("GGUF stand-in".utf8).write(to: file)
        entry.sha256 = try FileHash.sha256(file)
        entry.sizeBytes = 13
        try await model.coordinator.importModel(entry, from: file)
    }

    func agent(_ kind: AgentKind, commands: Bool?) -> AgentRecord {
        var agent = AgentRecord(kind: kind, name: kind.displayName, executablePath: "/nonexistent/agent", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        agent.allowCommands = commands
        return agent
    }

    // MARK: SC-008, SC-024

    /// Words that promise a request before every command or change.
    static let promises = ["every change waits", "asks you before it changes a file, runs a command", "changes to files always need your approval",
                           "agents ask before changing any file", "always refused"]
    static let hermesRule = "Hermes asks before commands it considers dangerous. It runs other commands without asking, and a command can change files or use the network."

    @Test func noScreenPromisesARequestBeforeEveryHermesCommand() async throws {
        let model = try await makeModel()
        let project = model.coordinator.home.appendingPathComponent("project")
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        let room = try #require(model.currentRoom)
        let supervised = Binding.constant(Autonomy.supervised)
        let screens: [(String, String)] = [
            ("profile", await ScreenText.of(AgentProfileSheet(agent: agent(.hermes, commands: true)), model: model)),
            ("Add Agent", await ScreenText.of(AgentPermissionChoices(kind: .hermes, autonomy: supervised, allowCommands: .constant(true)), model: model)),
            ("Settings", await ScreenText.of(PermissionSettings(), model: model)),
            ("inspector", await ScreenText.of(PermissionsSection(room: room), model: model)),
        ]
        for (name, text) in screens {
            #expect(text.contains(Self.hermesRule), "\(name) must state how Hermes treats commands: \(text)")
            for promise in Self.promises { #expect(!text.lowercased().contains(promise), "\(name) says “\(promise)”") }
        }
        let welcome = await ScreenText.of(OnboardingView(onboarding: OnboardingModel(app: model)), model: model)
        #expect(welcome.contains("Different agents"))
        #expect(!welcome.lowercased().contains("every change waits"))
        await model.shutdown()
    }

    /// SC-110: Open Interpreter and goose can run commands while the setting is off.
    @Test func theInspectorDoesNotSayCommandsAreOffForEveryAgent() async throws {
        let model = try await makeModel()
        model.openProject(model.coordinator.home.appendingPathComponent("project"))
        #expect(await eventually { model.currentRoom != nil })
        let text = await ScreenText.of(PermissionsSection(room: try #require(model.currentRoom)), model: model)
        #expect(!text.contains("Commands are off"))
        #expect(text.contains("Most agents can't run commands unless you allow them."))
        await model.shutdown()
    }

    @Test func aProfileFollowingSettingsShowsTheInheritedCommandRule() async throws {
        let model = try await makeModel()
        try await model.coordinator.setSetting("agents.allow_commands", "1")
        let inherited = await ScreenText.of(AgentProfileSheet(agent: agent(.hermes, commands: nil)), model: model)
        #expect(inherited.contains("Settings › Permissions allows commands now."))
        #expect(!inherited.contains("runs a command or uses the network"), "the inherited setting counts, not only the profile's own")
        // Another agent's profile describes that agent, not Hermes.
        let pi = await ScreenText.of(AgentProfileSheet(agent: agent(.pi, commands: true)), model: model)
        #expect(pi.contains("Pi asks before each command."))
        #expect(pi.contains("Asks you before it changes a file, runs a command or uses the network."), "agents that do ask keep the full promise")
        #expect(!pi.contains("Hermes"))
        await model.shutdown()
    }

    @Test func permissionsExplainWhichActionsShadowCodeCanControl() async throws {
        let model = try await makeModel()
        var routine = agent(.grokBot, commands: nil)
        routine.autonomy = .readOnly
        let profile = await ScreenText.of(AgentProfileSheet(agent: routine), model: model)
        #expect(profile.contains("Read only cannot limit what Grok Bot does in its own app"))
        #expect(!profile.contains("Every request to change something is denied"))
        let settings = await ScreenText.of(PermissionSettings(), model: model)
        let warning = "Commands and external tools can change files elsewhere"
        #expect(settings.contains(warning))
        for allow in [false, true] {
            let step = AgentPermissionChoices(kind: .hermes, autonomy: .constant(.supervised), allowCommands: .constant(allow))
            #expect(await ScreenText.of(step, model: model).contains(warning))
        }
        model.openProject(model.coordinator.home.appendingPathComponent("project"))
        try #require(await eventually { model.currentRoom != nil })
        let inspector = PermissionsSection(room: try #require(model.currentRoom))
        #expect(await ScreenText.of(inspector, model: model).contains(warning))
        await model.shutdown()
    }

    @Test func theCommandDefaultSaysItAppliesToAllAgents() async throws {
        let model = try await makeModel()
        let text = await ScreenText.of(PermissionSettings(), model: model)
        #expect(text.contains("\nCommands\n"), "the section is named for what it does, not for one agent")
        #expect(text.contains("the default for all agents"))
        #expect(text.contains("Leave this off unless you need it."))
        await model.shutdown()
    }

    @Test func compactSetupKeepsBothFooterActionsInView() async throws {
        let model = try await makeModel()
        do {
            let setup = try #require(model.onboarding)
            await setup.locate()
            for dark in [false, true] {
                let size = CGSize(width: 760, height: 560)
                model.windowHeight = size.height
                let hosted = HostedView(OnboardingView(onboarding: setup), model: model, size: size, dark: dark)
                defer { hosted.close() }
                await hosted.settle()
                try SnapshotTests.verifySetupFooter(in: hosted.hosting, window: hosted.window, height: model.sheetHeight(680))
                setup.next()
                await hosted.settle()
                try SnapshotTests.verifySetupFooter(in: hosted.hosting, window: hosted.window, height: model.sheetHeight(680))
                setup.back()
            }
        } catch {
            await model.shutdown()
            throw error
        }
        await model.shutdown()
    }

    // MARK: SC-009

    @Test func setupOnASmallMacOffersNoDownloadAndSaysWhatToDo() async throws {
        let model = try await makeModel()
        model.modelLimits = ModelLimits(physicalBytes: 8 << 30)
        let setup = try #require(model.onboarding)
        await setup.locate()
        setup.next()
        setup.next()
        #expect(setup.step == .model)
        #expect(setup.recommendedModel == nil)
        #expect(OnboardingView(onboarding: setup).visibleSteps.count == 5, "no step is added or removed")
        let step = await ScreenText.of(OnboardingView(onboarding: setup), model: model)
        #expect(!step.contains("Download"))
        #expect(!step.contains("Recommended"))
        #expect(step.contains("doesn’t have enough memory") || step.contains("doesn't have enough memory"))
        #expect(step.contains("choose Grok"))
        #expect(step.contains("Continue Without a Model"))
        setup.next()
        #expect(await eventually { setup.states["hermes"] == .needsModel })
        #expect(setup.canContinue)
        let connect = await ScreenText.of(OnboardingView(onboarding: setup), model: model)
        #expect(!connect.contains("Download"))
        #expect(connect.contains("more memory than this Mac has"))
        await model.shutdown()
    }

    @Test func aLowMemoryLimitPointsToTheLimitNotTheMac() async throws {
        let model = try await makeModel()
        model.modelLimits = ModelLimits(physicalBytes: 24 << 30)
        try await model.coordinator.setSetting(ModelLimits.budgetKey, "4.0")
        let setup = try await waitingForModel(model)
        let connect = await ScreenText.of(OnboardingView(onboarding: setup), model: model)
        #expect(connect.contains("Settings › Local Models"))
        #expect(!connect.contains("Download"))
        // Raising the limit brings the recommendation back.
        model.modelLimits = ModelLimits(physicalBytes: 24 << 30, budgetSetting: "12.0")
        #expect(setup.recommendedModel?.id == ModelCatalog.qwen3_4b.id)
        await model.shutdown()
    }

    // MARK: SC-025

    @Test func setupDoesNotPromiseOtherModelsAndModelsStatesTheLimit() async throws {
        let model = try await makeModel()
        model.modelLimits = ModelLimits(physicalBytes: 24 << 30)
        let setup = try #require(model.onboarding)
        await setup.locate()
        setup.next()
        setup.next()
        let step = await ScreenText.of(OnboardingView(onboarding: setup), model: model)
        #expect(step.contains(ModelCatalog.qwen3_4b.name))
        #expect(!step.contains("ones you already have"))
        #expect(!step.contains("Other models"))
        let models = await ScreenText.of(ModelsView(), model: model)
        #expect(models.contains("ShadowCode works only with the models listed here."))
        await model.shutdown()
    }

    // MARK: SC-026

    actor Gate {
        private(set) var attempts: [String: Int] = [:]
        private var open = false
        private var waiters: [CheckedContinuation<Void, Never>] = []
        func count(_ name: String) { attempts[name, default: 0] += 1 }
        func release() { open = true; waiters.forEach { $0.resume() }; waiters = [] }
        func wait() async { if !open { await withCheckedContinuation { waiters.append($0) } } }
    }

    @Test func aFinishedModelConnectsWaitingAgentsOnceWithoutDisturbingACheckInProgress() async throws {
        let gate = Gate()
        var local = Scripted(kind: .hermes, localModel: true)
        local.onOpen = { await gate.count("hermes") }
        var slow = Scripted(kind: .pi)
        slow.onOpen = { await gate.count("pi"); await gate.wait() }
        // Grok fails its check: a failed row must not be retried by a model arriving.
        var refused = Scripted(kind: .grok, authRequired: true)
        refused.onOpen = { await gate.count("grok") }
        let model = try await makeModel([.hermes: local, .pi: slow, .grok: refused])
        model.modelLimits = ModelLimits(physicalBytes: 24 << 30)
        let setup = try #require(model.onboarding)
        await setup.locate()
        setup.selection = ["hermes", "pi", "grok"]
        setup.next()
        setup.next()
        setup.next()
        #expect(setup.step == .connect)
        for _ in 0..<200 where await gate.attempts["pi"] == nil { try await Task.sleep(for: .milliseconds(50)) }
        #expect(setup.states["hermes"] == .needsModel, "Hermes was reached before Pi, with no model")
        let grok = setup.states["grok"]
        try await installStandIn(model)
        try await Task.sleep(for: .milliseconds(300))
        if case .checking = setup.states["pi"] {} else { Issue.record("Pi's check was disturbed: \(String(describing: setup.states["pi"]))") }
        await gate.release()
        #expect(await eventually { setup.states["hermes"]?.isConnected == true && setup.states["pi"]?.isConnected == true })
        #expect(await gate.attempts == ["hermes": 1, "pi": 1, "grok": 1])
        #expect(setup.states["grok"] == grok)
        #expect(setup.step == .connect && model.showOnboarding, "setup stays open and keeps the chosen agents")
        #expect(setup.selection == ["hermes", "pi", "grok"])
        // Another model event does nothing more.
        setup.modelsChanged()
        try await Task.sleep(for: .milliseconds(300))
        #expect(await gate.attempts["hermes"] == 1)
        await model.shutdown()
    }

    @Test func aModelThatArrivesAfterTheChecksEndedStillConnects() async throws {
        let gate = Gate()
        var local = Scripted(kind: .hermes, localModel: true)
        local.onOpen = { await gate.count("hermes") }
        let model = try await makeModel([.hermes: local])
        let setup = try await waitingForModel(model)
        try await Task.sleep(for: .milliseconds(200))
        try await installStandIn(model)
        #expect(await eventually { setup.states["hermes"]?.isConnected == true })
        #expect(await gate.attempts["hermes"] == 1)
        await model.shutdown()
    }

    @Test func connectShowsTheDownloadAndOffersItAgainAfterAFailure() async throws {
        let model = try await makeModel()
        model.modelLimits = ModelLimits(physicalBytes: 24 << 30)
        let qwen = ModelCatalog.qwen3_4b
        let setup = try #require(model.onboarding)
        await setup.locate()
        setup.next()
        setup.next()
        model.downloads[qwen.id] = DownloadProgress(modelID: qwen.id, phase: .downloading, received: 1_000_000, total: qwen.sizeBytes)
        #expect(await ScreenText.of(OnboardingView(onboarding: setup), model: model).contains("Continue While Downloading"))
        setup.next()
        #expect(await eventually { setup.states["hermes"] == .needsModel })
        #expect(setup.canContinue, "a download never blocks setup")
        let during = await ScreenText.of(OnboardingView(onboarding: setup), model: model)
        #expect(during.contains("Downloading…"))
        #expect(during.contains("Connects when the model is ready."))
        // SC-111: only while setup is open. Closed, nothing connects the agent.
        #expect(during.contains("Keep setup open until then, or add it later in Agents."))
        #expect(!during.contains("Open Models"), "leaving setup would lose the chosen agents")
        model.downloads[qwen.id] = DownloadProgress(modelID: qwen.id, phase: .failed("The connection was lost."), received: 0, total: qwen.sizeBytes)
        let failed = await ScreenText.of(OnboardingView(onboarding: setup), model: model)
        #expect(failed.contains("The connection was lost."))
        #expect(failed.contains("Download Again"))
        await model.shutdown()
    }

    // MARK: SC-072

    @Test func agentCardsInARowShareTheirTopAndHeight() async throws {
        let model = try await makeModel([:])
        let elements = await ScreenText.elements(AgentsView(), model: model, size: CGSize(width: 900, height: 900))
        let names = AgentDirectory.entries.map(\.name)
        var cards: [String: CGRect] = [:]
        for element in elements {
            guard let name = names.first(where: { element.words.hasPrefix($0 + ", ") }) else { continue }
            cards[name] = element.frame
        }
        #expect(cards.count == names.count, "every card was found: \(cards.keys.sorted())")
        let rows = Dictionary(grouping: cards) { Int(($0.value.midY / 20).rounded()) }.values.filter { $0.count > 1 }
        #expect(rows.count >= 3)
        for row in rows {
            #expect(Set(row.map { $0.value.minY.rounded() }).count == 1, "\(row.map { ($0.key, $0.value) })")
            #expect(Set(row.map { $0.value.height.rounded() }).count == 1, "\(row.map { ($0.key, $0.value) })")
        }
        await model.shutdown()
    }

    // MARK: SC-075

    @Test func aSettingThatCannotBeSavedShowsAnErrorAndTheOldValue() async throws {
        let model = try await makeModel()
        let db = try SQLiteConnection(path: model.coordinator.paths.database.path)
        try db.execute("CREATE TRIGGER refuse_setting BEFORE INSERT ON settings BEGIN SELECT RAISE(ABORT, 'disk is full'); END;")
        let commands = StoredSetting("agents.allow_commands", default: "0")
        await commands.load(model.coordinator)
        commands.value = "1"
        await commands.save(model.coordinator)
        #expect(commands.value == "0", "the control must not look changed")
        #expect(commands.failure?.message.isEmpty == false)
        #expect(commands.failure?.nextStep?.isEmpty == false)
        #expect(try await model.coordinator.setting("agents.allow_commands") == nil)
        // It works again once the library accepts writes, and the error goes away.
        try db.execute("DROP TRIGGER refuse_setting")
        commands.value = "1"
        await commands.save(model.coordinator)
        #expect(commands.value == "1" && commands.failure == nil)
        #expect(try await model.coordinator.setting("agents.allow_commands") == "1")
        await model.shutdown()
    }

    // MARK: SC-076

    @Test func modelsUsesTheSavedMemoryLimitAndUnloadTime() async throws {
        let model = try await makeModel()
        model.modelLimits = ModelLimits(physicalBytes: 24 << 30)
        try await model.coordinator.setSetting(ModelLimits.budgetKey, "4.0")
        try await model.coordinator.setSetting(ModelLimits.idleKey, "60")
        let text = await ScreenText.of(ModelsView(), model: model)
        #expect(text.contains("unloads after 60 quiet minutes"))
        #expect(!text.contains("15 quiet minutes"))
        #expect(text.contains("may use up to 4 GB"))
        #expect(text.contains("Over your memory limit"))
        #expect(!text.contains("Runs well on this Mac"))
        await model.shutdown()
    }

    @Test func aNewKeyReportsItsResult() async throws {
        let model = try await makeModel()
        let pi = try await connected(.pi, OnboardingTests.fakeAgent, model)
        let before = try await model.coordinator.gateway.token(for: pi.id)
        let result = await AgentSettings.issueKey(for: pi, coordinator: model.coordinator)
        #expect(result == .init(issued: true, text: "Pi has a new key."))
        #expect(try await model.coordinator.gateway.token(for: pi.id) != before)
        #expect(await ScreenText.of(AgentSettings(), model: model).contains("Issue New Key…"), "the ellipsis says it asks first")
        await model.shutdown()
    }

    // MARK: SC-039

    /// A connected agent, saved the way Add Agent does.
    func connected(_ kind: AgentKind, _ program: URL, _ model: AppModel) async throws -> AgentRecord {
        let passed = HealthCheck(outcome: .passed, summary: "It replied.", steps: [], reply: "ok", duration: .zero)
        let agent = try await model.coordinator.connect(kind: kind, name: kind.displayName, executable: program, modelID: nil,
                                                        agentID: newID(), check: passed)
        await model.reloadAll()
        return agent
    }

    @Test func anAgentWhoseProgramMovedShowsAWarningAndCheckAgainReconnectsIt() async throws {
        let folder = try appTestScratch.get().appendingPathComponent("sc-moved-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let old = folder.appendingPathComponent("old-agent"), new = folder.appendingPathComponent("new-agent")
        try FileManager.default.copyItem(at: OnboardingTests.fakeAgent, to: old)
        let model = try await makeModel([.pi: Scripted(kind: .pi, account: false, places: [old, new])])
        var spoken: [String] = []
        model.announcer.isFront = { true }
        model.announcer.speak = { spoken.append($0.text) }
        var pi = try await connected(.pi, old, model)
        pi.role = "Reviewer"
        try await model.coordinator.updateAgent(pi)
        model.openProject(folder)
        #expect(await eventually { model.currentRoom != nil })
        let room = try #require(model.currentRoom)
        try await model.coordinator.setParticipant(true, agentID: pi.id, roomID: room.id)

        try FileManager.default.moveItem(at: old, to: folder.appendingPathComponent("elsewhere"))
        _ = try await model.coordinator.send("Hello", roomID: room.id)
        #expect(await eventually { model.agents.first?.state == .needsAttention })
        let profile = HostedView(AgentProfileSheet(agent: try #require(model.agents.first)), model: model, size: CGSize(width: 520, height: 1600))
        await profile.settle()
        #expect(ScreenText.text(in: profile).contains("Pi needs attention"))
        #expect(ScreenText.text(in: profile).contains(old.path), "the warning names the missing program")

        // Still missing: the warning stays, and the result is spoken.
        #expect(ScreenText.press("Check Again", in: profile))
        #expect(await eventually { spoken.contains { $0.contains("Check failed.") } })
        #expect(model.agents.first?.state == .needsAttention)

        // Found in its new place: connected, with its role kept.
        try FileManager.default.copyItem(at: OnboardingTests.fakeAgent, to: new)
        await profile.settle()
        #expect(ScreenText.press("Check Again", in: profile))
        #expect(await eventually { model.agents.first?.state == .connected }, "\(spoken)\n\(ScreenText.text(in: profile))")
        #expect(model.agents.first?.executablePath == new.path)
        #expect(model.agents.first?.role == "Reviewer")
        await profile.settle()
        let after = ScreenText.text(in: profile)
        #expect(!after.contains("needs attention") && after.contains(new.path))
        #expect(await eventually { spoken.contains { $0.contains("Check passed.") } })
        profile.close()
        await model.shutdown()
    }

    /// SC-114: a program that detection can't find is pointed at, and the agent stays the same agent.
    @Test(arguments: [false, true]) func locateReconnectsAnAgentWhoseProgramMovedToAnUnusualFolder(account: Bool) async throws {
        let folder = try appTestScratch.get().appendingPathComponent("sc-locate-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let old = folder.appendingPathComponent("old-agent"), moved = folder.appendingPathComponent("elsewhere"), notes = folder.appendingPathComponent("notes.txt")
        try FileManager.default.copyItem(at: OnboardingTests.fakeAgent, to: old)
        try Data("not a program".utf8).write(to: notes)
        let model = try await makeModel([.pi: Scripted(kind: .pi, account: account, places: [old])])
        var pi = try await connected(.pi, old, model)
        pi.role = "Reviewer"
        try await model.coordinator.updateAgent(pi)
        await model.reloadAll()

        var chosen: URL?
        var asked = 0
        func profile() async -> HostedView {
            let sheet = AgentProfileSheet(agent: model.agents[0], chooseProgram: { kind in
                #expect(kind == .pi)
                asked += 1
                return chosen
            })
            let view = HostedView(sheet, model: model, size: CGSize(width: 520, height: 1600))
            await view.settle()
            return view
        }
        let present = await profile()
        #expect(!ScreenText.text(in: present).contains("Locate Pi…"), "its program is where it was")
        present.close()

        try FileManager.default.moveItem(at: old, to: moved)
        let view = await profile()
        #expect(ScreenText.press("Locate Pi…", in: view), "\(ScreenText.text(in: view))")
        await view.settle()
        #expect(asked == 1 && model.agents.first?.state == .connected, "closing the panel changes nothing")

        // A file that is no program is refused, and the known place is kept.
        for file in [notes, moved] {
            chosen = file
            #expect(ScreenText.press("Locate Pi…", in: view))
            if account {
                #expect(await view.elements().contains { $0.label == "Send Test Message" }, "an account is asked about first")
                #expect(model.agents.first?.state == (file == notes ? .connected : .needsAttention), "nothing runs before the answer")
                // The alert closes as it is pressed and reports no press, so what follows shows that it worked.
                _ = await view.press("Send Test Message")
            }
            if file == notes {
                #expect(await eventually { model.agents.first?.state == .needsAttention })
                #expect(model.agents.first?.executablePath == old.path)
                await view.settle()
                #expect(ScreenText.text(in: view).contains(notes.path), "it names the file that was refused")
            }
        }
        #expect(await eventually { model.agents.first?.state == .connected }, "\(ScreenText.text(in: view))")
        #expect(model.agents.first?.executablePath == moved.path)
        #expect(model.agents.first?.id == pi.id && model.agents.first?.role == "Reviewer")
        await view.settle()
        #expect(!ScreenText.text(in: view).contains("Locate Pi…"))
        view.close()
        await model.shutdown()
    }

    /// CX-R3-2: another agent's program answers the same protocol. It is refused by the name it gives,
    /// the next step is on the screen, and Locate stays there to choose again.
    @Test func anotherAgentsProgramIsRefusedInLocateAndInAddAgent() async throws {
        let folder = try appTestScratch.get().appendingPathComponent("sc-mistaken-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let missing = folder.appendingPathComponent("hermes"), other = folder.appendingPathComponent("opencode"), right = folder.appendingPathComponent("right")
        let source = try String(contentsOf: OnboardingTests.fakeAgent, encoding: .utf8)
        for (file, name) in [(other, "OpenCode"), (right, "hermes-agent")] {
            let program = source.replacingOccurrences(of: #""name": "fake-agent""#, with: #""name": "\#(name)""#)
            try #require(program != source)
            try Data(program.utf8).write(to: file)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        }
        let model = try await makeModel([.hermes: Scripted(kind: .hermes, account: false, places: [missing])])
        let words = "Choose the \(AgentKind.hermes.displayName) program."
        let agent = try await connected(.hermes, missing, model)
        var chosen = other
        let view = HostedView(AgentProfileSheet(agent: agent, chooseProgram: { _ in chosen }), model: model, size: CGSize(width: 520, height: 1600))
        await view.settle()
        let locate = "Locate \(AgentKind.hermes.displayName)…"
        #expect(ScreenText.press(locate, in: view))
        #expect(await eventually { ScreenText.text(in: view).contains(words) }, "\(ScreenText.text(in: view))")
        #expect(model.agents.first?.state == .needsAttention && model.agents.first?.executablePath == missing.path)
        await view.settle()
        chosen = right
        #expect(ScreenText.press(locate, in: view), "Locate is still offered")
        #expect(await eventually { model.agents.first?.state == .connected }, "\(ScreenText.text(in: view))")
        #expect(model.agents.first?.executablePath == right.path)
        view.close()

        // Add Agent: both its first look and its test message.
        let first = await model.coordinator.probeConnection(kind: .hermes, executable: other, agentID: "new")
        #expect(first.outcome == .failed && first.summary.contains(words), "\(first.summary)")
        let test = await model.coordinator.checkConnection(kind: .hermes, executable: other, modelID: nil, agentID: "new")
        #expect(test.outcome == .failed && test.summary.contains(words), "\(test.summary)")
        await model.shutdown()
    }

    @Test func theReconnectGuidanceNamesARealAction() {
        #expect(WorkspaceSetupAction.reconnect.guidance.contains("Check Again"))
    }

    // MARK: SC-068

    @Test func removingAnAgentSaysWhereItsFolderIsAndDeletesItOnlyWhenChosen() async throws {
        let model = try await makeModel()
        for deleting in [false, true] {
            let pi = try await connected(.pi, OnboardingTests.fakeAgent, model)
            #expect(model.agents.contains { $0.id == pi.id && !$0.isRemoved })
            let folder = model.coordinator.paths.agentProfile(pi.id)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data("history".utf8).write(to: folder.appendingPathComponent("session"))
            let note = AgentProfileSheet.removalNote(folder: folder)
            #expect(note.contains(folder.lastPathComponent) && note.contains("private folder"))
            model.removeAgent(pi, deletingFolder: deleting)
            #expect(await eventually { !model.agents.contains { $0.id == pi.id && !$0.isRemoved } })
            if deleting { #expect(await eventually { !FileManager.default.fileExists(atPath: folder.path) }) }
            #expect(FileManager.default.fileExists(atPath: folder.path) == !deleting)
            #expect(model.error == nil)
        }
        await model.shutdown()
    }

    // MARK: Hand-offs

    @Test func cancellingAddAgentIgnoresLateSuccessAndAllowsANewCheck() async {
        let gate = Gate()
        let passed = HealthCheck(outcome: .passed, summary: "Old", steps: [], reply: nil, duration: .zero)
        let fresh = HealthCheck(outcome: .passed, summary: "New", steps: [], reply: nil, duration: .zero)
        var entered = false
        var published: [HealthCheck] = []
        let first = AddAgentWizard.startCheck {
            entered = true
            await gate.wait() // Deliberately ignore cancellation and return a success.
            return passed
        } publish: { published.append($0) }
        let started = await eventually { entered }
        first.cancel()
        let next = AddAgentWizard.startCheck { fresh } publish: { published.append($0) }
        await next.value
        await gate.release()
        await first.value
        #expect(started)
        #expect(published == [fresh])
    }

    @Test func cancellingAddAgentBeforeDispatchDoesNotStartAReply() async {
        var started = false
        let check = AddAgentWizard.startCheck {
            started = true
            return HealthCheck(outcome: .passed, summary: "Unexpected", steps: [], reply: nil, duration: .zero)
        } publish: { _ in Issue.record("Published a cancelled reply") }
        // No suspension between scheduling the main-actor task and dismissing.
        check.cancel()
        await check.value
        #expect(!started)
    }

    /// SC-010: the result of a check is spoken; focus stays where it was.
    @Test func addAgentSpeaksTheResultOfItsCheck() async throws {
        let model = try await makeModel([.pi: Scripted(kind: .pi)])
        var spoken: [String] = []
        model.announcer.isFront = { true }
        model.announcer.speak = { spoken.append($0.text) }
        model.addFromDirectory(.pi)
        let wizard = HostedView(AddAgentWizard(), model: model, size: CGSize(width: 620, height: 900))
        await wizard.settle(1)
        #expect(ScreenText.press("Check Connection", in: wizard))
        #expect(await eventually { !spoken.isEmpty })
        #expect(spoken.first?.hasPrefix("Check passed.") == true, "\(spoken)")
        wizard.close()
        await model.shutdown()
    }

    /// SC-027: support can tell which build this is, and people know where a report goes.
    @Test func settingsShowsTheBuildAndWhereDiagnosticsGo() async throws {
        #expect(GeneralSettings.versionText(["CFBundleShortVersionString": "3.0.1", "CFBundleVersion": "885"]) == "3.0.1 (build 885)")
        #expect(GeneralSettings.versionText(["CFBundleShortVersionString": "3.0.2"]) == "3.0.2")
        let model = try await makeModel()
        let text = await ScreenText.of(PrivacySettings(), model: model)
        #expect(text.contains("Help › Report a Problem"))
        #expect(text.contains("Reports are public"))
        #expect(text.contains("private details the filters may have missed"))
        #expect(text.contains("Saving does not send a report"))
        #expect(!text.contains("never in files or logs"))
        await model.shutdown()
    }

    /// SC-116: several builds share one version, so the file names the build too.
    @Test func theDiagnosticsFileNamesTheBuild() async throws {
        let model = try await makeModel()
        let view = HostedView(PrivacySettings(appInfo: ["CFBundleShortVersionString": "3.0.1", "CFBundleVersion": "885"]), model: model,
                              size: CGSize(width: 760, height: 1400))
        await view.settle()
        #expect(ScreenText.press("Export Diagnostics…", in: view))
        var words = ""
        for _ in 0..<10 where !words.contains("Version:") { words = await view.elements().filter(\.sheet).map { $0.label + $0.value }.joined(separator: "\n") }
        #expect(words.contains("Version: 3.0.1 (build 885)"), "\(words.prefix(400))")
        view.close()
        await model.shutdown()
    }
}
