import AppKit
import Carbon.HIToolbox
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct BoardWorkflowTests {
    @Test func restoreFailureKeepsTheOriginalUndoAndDraft() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let first = try await app.room("First"), second = try await app.room("Second")
        _ = try await InterfaceDetailTests().say("Example", in: second, app)
        _ = try await app.coordinator.saveDraft(Draft(roomID: second.id, body: "Unsent"))
        for room in [first, second] {
            app.model.deleteRoom(room)
            try #require(await eventually { app.model.pendingDeletion?.room.id == room.id })
        }
        let deletion = try #require(app.model.deletionInBanner)
        let db = try SQLiteConnection(path: app.coordinator.paths.database.path)
        try db.execute("""
            CREATE TRIGGER refuse_restore BEFORE UPDATE OF deleted_at ON rooms
            WHEN NEW.deleted_at IS NULL BEGIN SELECT RAISE(ABORT, 'simulated write failure'); END;
            """)
        app.model.undoDelete()
        try #require(await eventually { app.model.error != nil })
        #expect(app.model.deletionInBanner == deletion)
        #expect(app.model.pendingDeletions.map(\.room.id) == [first.id, second.id])
        try db.execute("DROP TRIGGER refuse_restore")
        app.model.error = nil
        app.model.undoDelete()
        app.model.undoDelete(deletion)
        try #require(await eventually { app.model.currentRoom?.id == second.id })
        #expect(try await app.coordinator.messages(roomID: second.id).map(\.body) == ["Example"])
        #expect(try await app.coordinator.draft(roomID: second.id)?.body == "Unsent")
        #expect(app.model.pendingDeletion?.room.id == first.id)
        #expect(app.model.error == nil)
        await app.close()
    }

    @Test func shortcutCaptureStaysInItsWindow() async throws {
        let app = try await InterfaceFixture(agents: [])
        let view = HostedView(Color.clear, model: app.model)
        let other = HostedView(Color.clear, model: app.model)
        let capture = ShortcutCapture()
        capture.anchor = view.hosting
        var results = [ShortcutCapture.Result]()
        func begin() { capture.start(allowed: false) { results.append($0) } }
        func press(_ key: UInt16, in window: NSWindow, modifiers: NSEvent.ModifierFlags = []) -> Bool {
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
                                         windowNumber: window.windowNumber, context: nil, characters: "a",
                                         charactersIgnoringModifiers: "a", isARepeat: false, keyCode: key)!
            return capture.handle(event)
        }
        defer { capture.cancel(); view.close(); other.close() }
        for key: UInt16 in [0, 51, 117] {
            begin()
            begin()
            #expect(!press(key, in: other.window))
            #expect(!capture.recording)
        }
        #expect(results == [.cancel, .cancel, .cancel])
        results.removeAll()
        for notification in [NSWindow.didResignKeyNotification, NSWindow.willCloseNotification, NSApplication.willResignActiveNotification] {
            begin()
            #expect(capture.recording)
            NotificationCenter.default.post(name: notification, object: view.window)
            #expect(!capture.recording)
            #expect(!press(51, in: view.window))
        }
        begin()
        capture.cancel() // leaving General
        capture.cancel()
        begin()
        #expect(press(53, in: view.window))
        begin()
        #expect(press(51, in: view.window))
        begin()
        #expect(press(0, in: view.window, modifiers: [.command]))
        #expect(results == [.cancel, .cancel, .cancel, .cancel, .cancel, .save(nil), .save(GlobalShortcut(keyCode: 0, modifiers: UInt32(cmdKey)))])
        #expect(!capture.recording)
        await app.close()
    }

    @Test func fileOnlyModelHasProgressAndLocalRecovery() async throws {
        let app = try await InterfaceFixture(agents: [])
        let model = app.model, entry = ModelCatalog.museGlimmer30B
        let screen = await ScreenText.of(ModelsView(), model: model)
        for supported in ModelCatalog.all { #expect(screen.contains(supported.name)) }
        let row = CatalogRow(entry: entry, installed: nil, requestDownload: {})
        let ready = await ScreenText.of(row, model: model)
        #expect(ready.contains(entry.fileName))
        #expect(ready.contains("Use a File on This Mac…"))
        #expect(!ready.contains("Download…"))
        model.downloads[entry.id] = DownloadProgress(modelID: entry.id, phase: .verifying, received: 0, total: entry.sizeBytes)
        let checking = await ScreenText.of(ModelsView(), model: model)
        #expect(checking.contains("Checking the file against its published checksum"))
        let file = app.root.appendingPathComponent("wrong.gguf")
        try Data("stand-in".utf8).write(to: file)
        do {
            try await app.coordinator.importModel(entry, from: file)
            Issue.record("Wrong file passed verification")
        } catch {
            let reason = error.localizedDescription
            #expect(reason.contains(entry.fileName))
            #expect(!reason.contains("download"))
            model.downloads[entry.id] = DownloadProgress(modelID: entry.id, phase: .failed(reason), received: 0, total: entry.sizeBytes)
            let failed = await ScreenText.of(row, model: model)
            #expect(failed.contains("checksum"))
            #expect(failed.contains("Use a File on This Mac…"))
            #expect(!failed.contains("Download…"))
        }
        await app.close()
    }

    @Test func projectActionsKeepTheirFullWidthInACompactList() async throws {
        let app = try await InterfaceFixture(agents: [])
        let wide = HostedView(ProjectsView(), model: app.model, size: CGSize(width: 1180, height: 560))
        let compact = HostedView(ProjectsView(), model: app.model, size: CGSize(width: 540, height: 560))
        let full = await wide.elements(), small = await compact.elements()
        for label in ["New Conversation…", "Show in Finder", "Remove project Project"] {
            let a = try #require(full.first { $0.label == label })
            let b = try #require(small.first { $0.label == label })
            let frame = compact.frame(of: b)
            #expect(frame.width > 0 && frame.width >= wide.frame(of: a).width - 1)
            #expect(frame.minX >= 0 && frame.maxX <= 540)
        }
        wide.close()
        compact.close()
        await app.close()
    }

    @Test func approvalLinksIdentifyTheirTargetsWithoutShowingDetails() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        let room = try await app.room("Discussion")
        app.model.selection = .room(room.id)
        for (index, agent) in app.agents.enumerated() {
            try await app.approval("edit-\(index)", in: room, agent: agent, kind: .edit, title: "Edit notes.md", detail: "Private detail")
        }
        let view = HostedView(InspectorView(), model: app.model, size: CGSize(width: 292, height: 640))
        await view.settle()
        for (index, agent) in app.agents.enumerated() {
            let label = "\(agent.name) · Edit notes.md"
            #expect(ScreenText.press(label, in: view))
            #expect(app.model.scrollTarget == "edit-\(index)")
        }
        #expect(!ScreenText.text(in: view).contains("Private detail"))
        #expect(app.model.pendingApprovals.count == 2)
        view.close()
        try await app.approval("another", in: room, agent: app.agents[0], kind: .edit, title: "Edit notes.md")
        let links = ApprovalLink.requests(app.model.pendingApprovals, model: app.model)
        #expect(Set(links.map(\.label)).count == 3)
        await app.close()
    }

    @Test func unavailableTilesAreDisabledAndPreviewRemainsSelectable() async throws {
        let model = try await SetupScreensTests().makeModel()
        let setup = try #require(model.onboarding)
        for id in ["autogpt", "openhands", "grokbot", "hermes"] {
            let entry = try #require(AgentDirectory.entry(id))
            let tile = AgentTile(entry: entry, onboarding: setup)
            let view = HostedView(tile, model: model, size: CGSize(width: 320, height: 120))
            await view.settle()
            let label = tile.accessibilityText
            #expect(ScreenText.text(in: view).contains(label))
            #expect(!tile.help.isEmpty)
            #expect(ScreenText.press(label, in: view) == (entry.support.kind != nil))
            view.close()
        }
        await model.shutdown()
    }

    @Test func helpAndSaveNoticeReflectWhatLeavesTheMac() async throws {
        let help = try HelpDocumentsTests.text("macos/Resources/Help.html")
        #expect(help.contains("Tools, web requests and connected services can still send data over the network."))
        #expect(help.contains("15 minutes by default"))
        #expect(help.contains("Settings › Permissions"))
        let app = try await InterfaceFixture(agents: ["Ada"])
        try await app.coordinator.setSetting("approvals.expiry_minutes", "5")
        #expect(await app.coordinator.approvalExpiry() == .seconds(300))
        var room = try await app.room("Example")
        room.instructions = "Room guidance"
        _ = try await app.coordinator.updateRoom(room)
        let old = try await InterfaceDetailTests().say("Earlier private wording", in: room, app)
        try await app.coordinator.store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user,
            recipient: .room(room.id), correlationID: old.correlationID, body: "Revised wording", revisionOf: old.id))
        for format in RoomExportFormat.allCases {
            let data = try await app.coordinator.exportRoom(room.id, format: format)
            let text = String(decoding: data, as: UTF8.self)
            for phrase in [room.instructions, old.body, "Revised wording"] { #expect(text.contains(phrase)) }
        }
        for phrase in ["project name", "instructions", "earlier edits", "secrets", "before sharing"] {
            #expect(AppModel.exportNotice.contains(phrase))
        }
        await app.close()
    }
}
