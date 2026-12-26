import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct JourneyAppTests {
    /// The only use of the executable path is the coordinator's presence check. Nothing is launched.
    private struct DelayedCheck: AgentAdapter {
        let gate: SetupScreensTests.Gate
        let kind = AgentKind.hermes
        let role = ConnectionRole.agent
        let capabilities: AdapterCapabilities = [.localModel]
        let profile = AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none, locality: .local)
        func detect(home: URL) async -> Detection { Detection(state: .ready, executable: OnboardingTests.fakeAgent) }
        func explanation() -> AdapterExplanation { UnsupportedAdapter(kind: kind).explanation() }
        func check(_ config: ConnectionConfig) async -> HealthCheck {
            await gate.count("checks")
            await gate.wait()
            return HealthCheck(outcome: .passed, summary: "Synthetic reply", steps: [], reply: "OK", duration: .zero)
        }
        func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
            throw ShadowError.invalidInput("No external process in this test")
        }
    }

    @Test(arguments: [true, false]) func aLateModelCheckCannotConnectAfterSkipOrRemoval(skip: Bool) async throws {
        let gate = SetupScreensTests.Gate()
        let (model, _) = try await OnboardingTests().makeModel([.hermes: DelayedCheck(gate: gate)])
        let setup = try #require(model.onboarding)
        let entry = try #require(AgentDirectory.entry("hermes"))
        await setup.connect(entry)
        #expect(setup.states[entry.id] == .needsModel)
        #expect(await gate.attempts == [:])
        let fixture = SetupScreensTests()
        try await fixture.installStandIn(model)
        await model.reloadAll()
        let check = Task { await setup.connect(entry) }
        let reached = await eventually { await gate.attempts["checks"] == 1 }
        guard reached else {
            await gate.release()
            await check.value
            Issue.record("The synthetic check never started")
            await model.shutdown()
            return
        }
        if skip {
            await setup.finish()
        } else {
            try await model.coordinator.deleteModel(ModelCatalog.qwen3_4b.id)
            await model.reloadAll()
        }
        await gate.release()
        await check.value
        #expect(try await model.coordinator.agents().isEmpty)
        #expect(setup.states[entry.id]?.isConnected != true)
        if skip {
            #expect(!model.showOnboarding)
            model.showOnboarding = true
        } else {
            #expect(setup.states[entry.id] == .needsModel)
            try await fixture.installStandIn(model)
            await model.reloadAll()
        }
        // A fresh explicit check can still succeed. Only its record is persisted.
        let active = try #require(model.onboarding)
        await active.connect(entry)
        #expect(active.states[entry.id]?.isConnected == true)
        #expect(try await model.coordinator.agents().count == 1)
        #expect(await gate.attempts["checks"] == 2)
        await model.shutdown()
    }

    // SC26-42. Back is available during a running check. Removing the agent
    // before that reply must supersede the previous request to connect it.
    @Test func aHeldReplyCannotRegisterAnAgentRemovedAfterBack() async throws {
        let gate = SetupScreensTests.Gate()
        let (model, _) = try await OnboardingTests().makeModel([.hermes: DelayedCheck(gate: gate)])
        let setup = try #require(model.onboarding)
        let entry = try #require(AgentDirectory.entry("hermes"))
        try await SetupScreensTests().installStandIn(model)
        await model.reloadAll()
        setup.selection = [entry.id]
        setup.step = .connect
        let held = Task { await setup.connect(entry) }
        let reached = await eventually { await gate.attempts["checks"] == 1 }
        guard reached else {
            await gate.release()
            await held.value
            Issue.record("Synthetic connection did not reach its barrier")
            await model.shutdown()
            return
        }
        setup.back()
        #expect(setup.step == .choose)
        setup.toggle(entry)
        #expect(!setup.selection.contains(entry.id))
        await gate.release()
        await held.value
        #expect(try await model.coordinator.agents().isEmpty)
        #expect(setup.states[entry.id]?.isConnected != true)
        setup.toggle(entry)
        setup.step = .connect
        await setup.connect(entry)
        #expect(await gate.attempts["checks"] == 2)
        #expect(try await model.coordinator.agents().count == 1)
        await model.shutdown()
    }

    @Test func aDismissalForThePreviousDeleteLeavesTheNewUndoAvailable() async throws {
        let app = try await InterfaceFixture(agents: [])
        let room = try await app.room("Drafts")
        let body = "unsent fixture text"
        _ = try await app.coordinator.saveDraft(Draft(roomID: room.id, body: body))
        app.model.deleteRoom(room)
        try #require(await eventually { app.model.deletionInBanner != nil })
        let first = try #require(app.model.deletionInBanner)
        let db = try SQLiteConnection(path: app.coordinator.paths.database.path, readOnly: true)
        let deleted = try #require(try db.query("SELECT deleted_at FROM rooms WHERE id = ?", [room.id]).first?.date("deleted_at"))
        let persistedDeadline = deleted.addingTimeInterval(Double(Coordinator.deleteUndoWindow.components.seconds))
        #expect(first.deadline.timeIntervalSince1970 == persistedDeadline.timeIntervalSince1970)
        app.model.undoDelete(first)
        try #require(await eventually { app.model.pendingDeletion == nil && app.model.currentRoom?.id == room.id })
        app.model.deleteRoom(room)
        try #require(await eventually { app.model.deletionInBanner != nil })
        let second = try #require(app.model.deletionInBanner)
        try #require(second.deadline != first.deadline)
        app.model.closeDeletionBanner(first)
        app.model.undoDelete(first)
        #expect(app.model.deletionInBanner == second)
        #expect(app.model.pendingDeletion == second)
        app.model.closeDeletionBanner(second)
        #expect(app.model.deletionInBanner == nil)
        #expect(app.model.pendingDeletion?.bannerClosed == true)
        app.model.undoDelete()
        try #require(await eventually { app.model.pendingDeletion == nil && app.model.currentRoom?.id == room.id })
        #expect(try await app.coordinator.draft(roomID: room.id)?.body == body)
        #expect(app.model.error == nil)
        await app.close()
    }

    @Test func approvalKeysStayWithTheVisibleCardInTheirOwnWindow() async throws {
        let app = try await InterfaceFixture(agents: [])
        let page = HostedView(Color.clear, model: app.model)
        let other = HostedView(Color.clear, model: app.model)
        defer { page.close(); other.close() }
        var time = ContinuousClock.now
        let saved = ApprovalGate.now
        ApprovalGate.now = { time }
        defer { ApprovalGate.now = saved }
        let gate = ApprovalGate()
        let clip = NSView(frame: CGRect(x: 20, y: 20, width: 240, height: 100))
        clip.clipsToBounds = true
        let card = NSView(frame: clip.bounds)
        let reader = ApprovalKeyReader.KeyView(frame: .zero)
        page.hosting.addSubview(clip)
        clip.addSubview(card)
        page.hosting.addSubview(reader)
        gate.show(["waiting"])
        gate.place(card, for: "waiting")
        reader.first = "waiting"
        reader.gate = gate
        var answers = [Bool]()
        var reveals = [String]()
        reader.approve = { answers.append(true) }
        reader.deny = { answers.append(false) }
        reader.reveal = { reveals.append($0) }
        func press(_ key: String, in window: NSWindow) throws {
            time += ApprovalGate.settling
            let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
                                                     windowNumber: window.windowNumber, context: nil, characters: key,
                                                     charactersIgnoringModifiers: key, isARepeat: false, keyCode: key == "y" ? 16 : 2))
            _ = reader.performKeyEquivalent(with: event)
        }
        try press("y", in: other.window)
        #expect(answers.isEmpty && reveals.isEmpty)
        clip.isHidden = true
        try press("y", in: page.window)
        clip.isHidden = false
        card.setFrameOrigin(CGPoint(x: 200, y: 0))
        try press("d", in: page.window)
        #expect(answers.isEmpty)
        #expect(reveals == ["waiting", "waiting"])
        // The ancestor's visible rectangle may be the full width but offset to
        // either side of the card. Neither edge nor a vertical sliver is enough.
        card.setFrameOrigin(CGPoint(x: -180, y: 0))
        try press("y", in: page.window)
        card.setFrameOrigin(CGPoint(x: 0, y: 80))
        try press("d", in: page.window)
        #expect(answers.isEmpty)
        #expect(reveals == Array(repeating: "waiting", count: 4))
        card.setFrameOrigin(.zero)
        try press("y", in: page.window)
        try press("d", in: page.window)
        #expect(answers == [true, false])
        await app.close()
    }

    @Test func savedTranscriptCarriesEarlierEditsButNeverSettingsDraftOrDiagnostics() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Notes")
        let old = try await InterfaceDetailTests().say("Private earlier fixture", in: room, app)
        let c = app.coordinator
        try await c.store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .room(room.id),
                                         correlationID: old.correlationID, body: "Revised fixture", revisionOf: old.id))
        try await c.setSetting("private-note", "settings only")
        _ = try await c.saveDraft(Draft(roomID: room.id, body: "draft only"))
        try await c.store.log("check", "diagnostics only")
        #expect(AppModel.exportNotice.contains("earlier edits") && AppModel.exportNotice.contains("secrets"))
        for format in RoomExportFormat.allCases {
            let file = app.root.appendingPathComponent("notes." + format.fileExtension)
            let result = app.model.exports.save(to: file, contents: { try await c.exportRoom(room.id, format: format) },
                                                onFailure: { _ in Issue.record("Fixture export failed") })
            try #require(await result.value)
            let data = try Data(contentsOf: file)
            let text = String(decoding: data, as: UTF8.self)
            for included in [old.body, "Revised fixture"] { #expect(text.contains(included)) }
            for excluded in ["settings only", "draft only", "diagnostics only", app.root.path] { #expect(!text.contains(excluded)) }
            if format == .json {
                let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
                let messages = try #require(object["messages"] as? [[String: Any]])
                #expect(messages.compactMap { $0["body"] as? String } == [old.body, "Revised fixture"])
            }
        }
        let report = try await c.diagnostics(appVersion: "fixture")
        #expect(report.contains("diagnostics only"))
        for excluded in ["settings only", "draft only", old.body, "Revised fixture"] { #expect(!report.contains(excluded)) }
        await app.close()
    }
}
