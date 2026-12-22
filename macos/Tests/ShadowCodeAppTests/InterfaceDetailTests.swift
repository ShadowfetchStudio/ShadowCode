import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// Find, drafts with files, undo, project removal and the consent text.
@MainActor @Suite(.serialized) struct InterfaceDetailTests {
    func say(_ text: String, in room: Room, _ app: InterfaceFixture, at date: Date = .now) async throws -> Message {
        let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: "ada", correlationID: "c-\(UUID())", objective: text, state: .succeeded)
        let message = Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .agent("ada"), correlationID: task.correlationID,
                              createdAt: date, body: text, taskID: task.id)
        try await app.coordinator.store.createTask(task, message: message)
        return message
    }

    // MARK: SC-049, SC-010

    @Test func findReadsTheMessagesOncePerChange() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let first = try await say("apple pie", in: room, app, at: .now.addingTimeInterval(-3))
        let second = try await say("pear and apple", in: room, app, at: .now.addingTimeInterval(-2))
        await app.model.reloadAll()
        app.model.selection = .room(room.id)
        #expect(await eventually { app.model.messages.count == 2 })
        let finder = MessageFinder()
        let view = HostedView(VStack { FindBar(finder: finder); Color.clear }, model: app.model, size: CGSize(width: 600, height: 300))
        await view.settle(0.5)
        let field = try #require(view.views(NSTextField.self).first)
        view.window.makeFirstResponder(field)
        func type(_ text: String) { (view.window.firstResponder as? NSTextView)?.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0)) }
        type("app")
        await view.settle(0.5)
        #expect(finder.scans == 1)
        #expect(finder.matches == [first.id, second.id])
        #expect(app.model.findMatchID == first.id)
        #expect(app.spoken.map(\.text) == ["2 matches"])
        // Quick typing is one search.
        for letter in ["l", "e", " "] { type(letter); await view.settle(0.03) }
        await view.settle(0.5)
        #expect(finder.scans == 2)
        #expect(finder.needle == "apple")
        #expect(await view.press("Next match"))
        await view.settle(0.3)
        #expect(app.model.findMatchID == second.id)
        #expect(app.spoken.last?.text == "2 of 2")
        #expect(finder.scans == 2, "moving between matches reads nothing")
        // A reply arriving while Find is open is found, and the place is kept.
        let third = try await say("another apple", in: room, app)
        await app.model.loadRoom(room.id)
        await view.settle(0.5)
        #expect(finder.scans == 3)
        #expect(finder.matches == [first.id, second.id, third.id])
        #expect(app.model.findMatchID == second.id)
        type("zzz")
        await view.settle(0.5)
        #expect(finder.matches.isEmpty && app.model.findMatchID == nil)
        #expect(app.spoken.last?.text == "Not found")
        view.close()
        await app.close()
    }

    // MARK: SC-031

    @Test func attachedFilesStayWithTheDraftAndMissingOnesAreMarked() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let kept = app.project.appendingPathComponent("kept.txt"), lost = app.project.appendingPathComponent("lost.txt")
        for file in [kept, lost] { try "x".write(to: file, atomically: true, encoding: .utf8) }
        app.model.stageDraft(Draft(roomID: room.id, body: "Look at these", attachments: [kept.path, lost.path]))
        try await app.model.flushDraft(room.id)
        try FileManager.default.removeItem(at: lost)
        app.model.selection = .room(room.id)
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1)
        #expect(view.views(NSTextView.self).contains { $0.string == "Look at these" })
        let labels = await view.elements().map(\.label)
        #expect(labels.contains("Remove attachment kept.txt"))
        #expect(labels.contains("Remove attachment lost.txt, missing"))
        try view.shoot("composer-attachments")
        // Removing one is saved, and so is a draft with files and no text yet.
        #expect(await view.press("Remove attachment lost.txt, missing"))
        await view.settle(1)
        #expect(try await app.coordinator.draft(roomID: room.id)?.attachments == [kept.path])
        view.close()
        await app.close()
    }

    @Test func aDraftKeepsItsFilesInTheLibrary() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let start = Date.now
        try await app.coordinator.saveDraft(Draft(roomID: room.id, body: "", attachments: ["/x/a.txt"], updatedAt: start))
        #expect(try await app.coordinator.draft(roomID: room.id)?.attachments == ["/x/a.txt"])
        // Sending clears both, and a late autosave of the same moment does not bring them back.
        try await app.coordinator.saveDraft(Draft(roomID: room.id, body: "", updatedAt: start))
        #expect(try await app.coordinator.draft(roomID: room.id) == nil)
        try await app.coordinator.saveDraft(Draft(roomID: room.id, body: "old", attachments: ["/x/a.txt"], updatedAt: start))
        #expect(try await app.coordinator.draft(roomID: room.id) == nil)
        #expect(try await app.coordinator.store.schemaVersion() == 8, "older versions can still open the library")
        await app.close()
    }

    // MARK: SC-074

    @Test(arguments: [("completed", "Completed"), ("in_progress", "In progress"), ("failed", "Failed"), ("pending", "Waiting")])
    func aToolRowSaysHowItWent(status: String, words: String) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let call = ToolCallRecord(id: 1, taskID: "t", roomID: "r", callID: "c", title: "Read notes.md", kind: "read", status: status, startedAt: .now, updatedAt: .now)
        let view = HostedView(ToolCallRow(call: call), model: app.model, size: CGSize(width: 400, height: 60))
        let elements = await view.elements()
        let row = try #require(elements.first { ($0.label + $0.value).contains("Read notes.md") })
        #expect(row.value.contains(words), "\(row.label) | \(row.value)")
        #expect(!elements.contains { ($0.label + $0.value).contains("Selected") || ($0.label + $0.value).contains("Dotted") })
        view.close()
        await app.close()
    }

    // MARK: SC-032, SC-029

    @Test func undoOfAConflictStaysInTheInspectorAfterItsBannerIsClosed() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        app.model.selection = .room(room.id)
        app.model.lastConflictResolution = ResolvedEditConflict(conflictID: "c", roomID: room.id, path: "/x/notes.md", firstAgentName: "Ada",
                                                                secondAgentName: "Bo", choice: .keepFirst, beforeResolutionText: "", afterResolutionText: "")
        app.model.showInspector = false
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1)
        let undo = "Undo conflict resolution in notes.md"
        #expect(await view.elements().filter { $0.label == undo }.count == 1)
        #expect(await view.press("Dismiss"))
        await view.settle(0.5)
        #expect(await !view.elements().contains { $0.label == undo })
        app.model.showInspector = true
        await view.settle(1)
        #expect(await view.elements().contains { $0.label == undo })
        view.close()
        await app.close()
    }

    @Test func closingADeletionBannerKeepsItsUndo() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let first = try await app.room("First"), second = try await app.room("Second")
        for room in [first, second] {
            app.model.deleteRoom(room)
            #expect(await eventually { app.model.pendingDeletion?.room.id == room.id })
        }
        app.model.closeDeletionBanner(try #require(app.model.deletionInBanner))
        #expect(app.model.deletionInBanner?.room.id == first.id)
        app.model.undoDelete()
        #expect(await eventually { app.model.rooms.map(\.id) == [second.id] })
        await app.close()
    }

    // MARK: SC-005

    @Test func memoryFollowsSearchAndTheProjectPicker() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let folder = app.root.appendingPathComponent("Second")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let second = try await app.coordinator.addWorkspace(name: "Second", folder: folder)
        for (project, title) in [(app.workspace, "Alpha"), (second, "Beta")] {
            try await app.coordinator.saveMemory(MemoryRecord(workspaceID: project.id, kind: .observation, title: title, body: "Body", source: "You"))
        }
        let room = try await app.room("One")
        app.model.selection = .room(room.id)
        app.model.selection = .memory
        #expect(await eventually { app.model.memories.map(\.title) == ["Alpha"] })
        app.model.showMemory(of: second.id)
        #expect(app.model.memories.isEmpty && !app.model.memoriesLoaded)
        #expect(await eventually { app.model.memories.map(\.title) == ["Beta"] })
        // It stays there after another page, and after a change in the other project.
        app.model.selection = .projects
        app.model.selection = .memory
        try await app.coordinator.saveMemory(MemoryRecord(workspaceID: app.workspace.id, kind: .observation, title: "Gamma", body: "Body", source: "You"))
        await app.model.reloadAll()
        #expect(app.model.memoryWorkspace?.id == second.id)
        #expect(app.model.memories.map(\.title) == ["Beta"])
        let view = HostedView(RootView(), model: app.model)
        #expect(await view.elements().contains { ($0.label + $0.value).contains("Beta") })
        view.close()
        await app.close()
    }

    // MARK: SC-040

    @Test func removingAProjectTakesItsRoomsAndMemoriesButNotItsFolder() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let folder = app.root.appendingPathComponent("Second")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "keep".write(to: folder.appendingPathComponent("keep.txt"), atomically: true, encoding: .utf8)
        let second = try await app.coordinator.addWorkspace(name: "Second", folder: folder)
        let room = try await app.coordinator.createRoom(workspaceID: second.id, title: "Second", agentIDs: ["ada"])
        try await app.coordinator.saveMemory(MemoryRecord(workspaceID: second.id, kind: .observation, title: "Beta", body: "Body", source: "You"))
        let kept = try await app.room("Kept")
        app.model.selection = .room(room.id)
        let view = HostedView(ProjectsView(), model: app.model)
        #expect(await view.elements().contains { $0.label == "Remove project Second" })
        view.close()
        let contents = try await app.coordinator.workspaceContents(second.id)
        #expect(ProjectRemovalText.message(contents) == "This deletes 1 room and 1 memory. It can't be undone. The project folder and its files are not touched.")
        app.model.removeProject(second)
        #expect(await eventually { app.model.workspaces.map(\.id) == [app.workspace.id] && app.model.rooms.map(\.id) == [kept.id] })
        #expect(app.model.selection == nil)
        #expect(try await app.coordinator.memories(workspaceID: second.id).isEmpty)
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent("keep.txt").path))
        #expect(app.model.error == nil)
        await app.close()
    }

    @Test func aProjectWithWorkIsNotRemoved() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        try await app.approval("busy", in: room)
        #expect(ProjectRemovalText.message(try await app.coordinator.workspaceContents(app.workspace.id)).contains("Stop its work first"))
        app.model.removeProject(app.workspace)
        #expect(await eventually { app.model.error != nil })
        #expect(app.model.workspaces.count == 1 && app.model.rooms.count == 1)
        await app.close()
    }

    @Test func aSavedTemplateCanBeDeleted() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let mine = try await app.coordinator.saveTemplate(name: "Mine", from: room.id)
        for (id, offered) in [("", false), (RoomTemplate.builtIns[0].id, false), (mine.id, true)] {
            let view = HostedView(RoomEditorSheet(request: .create(workspaceID: nil), templateID: id), model: app.model, size: CGSize(width: 480, height: 620))
            await view.settle(0.6)
            #expect(await view.elements().contains { $0.label.hasPrefix("Delete template") } == offered)
            if offered {
                try await app.coordinator.deleteTemplate(id)
                #expect(try await app.coordinator.roomTemplates().map(\.id) == RoomTemplate.builtIns.map(\.id))
            }
            view.close()
        }
        await app.close()
    }

    // MARK: SC-037

    @Test func thePaletteSpeaksResultsAndMoves() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        for name in ["Plan one", "Plan two"] { _ = try await app.room(name) }
        let view = HostedView(CommandPalette(), model: app.model, size: CGSize(width: 560, height: 420))
        await view.settle(0.6)
        let field = try #require(view.views(NSTextField.self).first)
        view.window.makeFirstResponder(field)
        (view.window.firstResponder as? NSTextView)?.insertText("Plan", replacementRange: NSRange(location: NSNotFound, length: 0))
        await view.settle(0.9)
        let spoken = try #require(app.spoken.last?.text)
        #expect(spoken.hasPrefix("2 results, Plan "), "\(app.spoken)")
        view.close()
        await app.close()
    }

    // MARK: SC-052

    @Test func quickChatReadsOnlyTheEndOfTheConversation() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        for index in 0..<9 { _ = try await say("message \(index)", in: room, app, at: .now.addingTimeInterval(Double(index - 20))) }
        #expect(try await app.coordinator.recentMessages(roomID: room.id, limit: 6).map(\.body) == (3...8).map { "message \($0)" })
        // With an edit, the end of the version shown.
        let all = try await app.coordinator.messages(roomID: room.id)
        try await app.model.editMessage(all[8], newText: "edited")
        let shown = try await app.coordinator.messages(roomID: room.id)
        #expect(try await app.coordinator.recentMessages(roomID: room.id, limit: 6).map(\.id).first == shown.suffix(6).map(\.id).first)
        await app.close()
    }

    // MARK: SC-020

    @Test func theWholeRequestCanBeReadOnTheCard() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let detail = "$ " + (1...40).map { "step\($0)" }.joined(separator: " \\\n  ")
        let request = try await app.approval("long", in: room, detail: detail)
        let view = HostedView(ApprovalCard(approval: request), model: app.model, size: CGSize(width: 600, height: 420))
        await view.settle(0.6)
        let box = try #require(view.views(NSScrollView.self).max { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) })
        #expect(box.frame.height == 160)
        #expect(try #require(box.documentView).frame.height > 500, "every line is laid out, and the box scrolls")
        try view.shoot("card-long-command")
        view.close()
        // The title is never cut either.
        let long = try await app.approval("title", in: room, title: (1...60).map { "word\($0)" }.joined(separator: " "))
        let titled = HostedView(ApprovalCard(approval: long), model: app.model, size: CGSize(width: 600, height: 300))
        await titled.settle(0.6)
        #expect(titled.views(NSScrollView.self).contains { ($0.documentView?.frame.height ?? 0) > 60 && $0.frame.height <= 60 }, "four or more lines, and the title scrolls")
        try titled.shoot("card-long-title")
        titled.close()
        // Hidden text: Approve is off and the card says why.
        let hidden = try await app.approval("hidden", in: room, detail: "$ BUILD_NAME=\(Redactor.placeholder) make")
        let card = HostedView(ApprovalCard(approval: hidden), model: app.model, size: CGSize(width: 600, height: 300))
        await card.settle(0.6)
        #expect(await card.elements().contains { ($0.label + $0.value).contains("can only be denied") })
        await card.press("Approve Once")
        await card.settle(0.3)
        #expect(try await app.coordinator.approvals().allSatisfy { $0.state == .pending })
        try card.shoot("card-hidden-text")
        card.close()
        await app.close()
    }

    // MARK: SC-035

    /// Vivid system colours belong to symbols. Words use the inks.
    @Test func wordsDoNotUseVividColours() throws {
        let views = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/ShadowCodeApp/Views")
        let names = ["RoomView", "InspectorView", "Composer", "Companion", "SidebarView", "WorkspaceViews", "ActivityInboxMemory", "RootView", "RoomEditorSheet", "MissionControlView"]
        let raw = try NSRegularExpression(pattern: #"(?:Text|Label)\((?:[^\n]*)\)(?:\s*\.[a-zA-Z]+(?:\([^\n]*?\))?)*?\s*\.foregroundStyle\((?:Color)?\.(?:orange|red|green|yellow|tertiary)\)"#)
        for name in names {
            let source = try String(contentsOf: views.appendingPathComponent("\(name).swift"), encoding: .utf8)
            for match in raw.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
                let text = String(source[Range(match.range, in: source)!])
                // A dot between two labels.
                if !text.hasPrefix(#"Text("·")"#) { Issue.record("\(name): \(text)") }
            }
        }
    }
}
