import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// The app model behind the room, sidebar, Memory and Projects.
@MainActor @Suite(.serialized) struct InterfaceStateTests {
    /// A question that was sent and answered, stored directly.
    func question(_ text: String, to ids: [String], in room: Room, of app: InterfaceFixture) async throws -> Message {
        let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: ids[0], correlationID: "c-\(UUID())",
                              objective: text, state: .succeeded)
        let message = Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .agent(ids[0]),
                              correlationID: task.correlationID, body: text, taskID: task.id, mentions: ids)
        try await app.coordinator.store.createTask(task, message: message)
        return message
    }

    func recipients(_ message: Message, _ text: String, _ app: InterfaceFixture) async throws -> Set<String> {
        let before = Set(try await app.coordinator.tasks().map(\.id))
        try await app.model.editMessage(message, newText: text)
        return Set(try await app.coordinator.tasks().filter { !before.contains($0.id) }.map(\.ownerAgentID))
    }

    // MARK: SC-004

    @Test func anEditedMessageGoesOnlyToTheAgentsItNames() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo", "Cy"])
        let first = try await app.room("One")
        #expect(try await recipients(question("@Ada review the plan", to: ["ada"], in: first, of: app), "@Bo review the plan", app) == ["bo"])
        // With no name left it goes to the whole room, as in the message field.
        let second = try await app.room("Two")
        #expect(try await recipients(question("@Ada review the plan", to: ["ada"], in: second, of: app), "review the plan", app) == ["ada", "bo", "cy"])
        let third = try await app.room("Three")
        #expect(try await recipients(question("@Ada and @Bo review", to: ["ada", "bo"], in: third, of: app), "@Ada review", app) == ["ada"])
        await app.close()
    }

    @Test func aMessageCanBeEditedAfterItsAgentLeftTheRoom() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        let room = try await app.room("One")
        let message = try await question("@Ada review the plan", to: ["ada"], in: room, of: app)
        try await app.coordinator.setParticipant(false, agentID: "ada", roomID: room.id)
        await app.model.reloadAll()
        #expect(try await recipients(message, "@Bo only you", app) == ["bo"])
        await app.close()
    }

    /// Its old name can't be matched, and a small correction must not reach everyone.
    @Test func aRenamedAgentKeepsAMessageThatStillUsesItsOldName() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        let room = try await app.room("One")
        let message = try await question("@Ada reveiw the plan", to: ["ada"], in: room, of: app)
        var ada = try #require(try await app.coordinator.agents().first { $0.id == "ada" })
        ada.name = "Grace"
        try await app.coordinator.store.save(ada)
        await app.model.reloadAll()
        #expect(try await recipients(message, "@Ada review the plan", app) == ["ada"])
        await app.close()
    }

    @Test func aReusedNameCannotTakeOverAnExistingDraftOrMessage() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        let room = try await app.room("Reused")
        let draft = Draft(roomID: room.id, body: "@Ada reveiw", mentions: ["ada"])
        try await app.coordinator.saveDraft(draft)
        let message = try await question(draft.body, to: ["ada"], in: room, of: app)
        var former = app.agents[0]
        former.name = "Grace"
        try await app.coordinator.store.save(former)
        var other = app.agents[1]
        other.name = "Ada"
        try await app.coordinator.store.save(other)
        try await app.coordinator.setPaused(true, roomID: room.id)
        await app.model.reloadAll()
        let saved = try #require(try await app.coordinator.draft(roomID: room.id))
        let correction = "@Ada review"
        let agents = app.model.roomAgents(room)
        let kept = MentionQuery.retained(saved.mentions, from: saved.body, to: correction, agents: agents)
        #expect(kept == ["ada"])
        #expect(MentionQuery.retained(kept, from: correction, to: "review", agents: agents).isEmpty)
        #expect(RecipientPreview(draft: saved, room: room, model: app.model).recipients == nil)
        await #expect(throws: ShadowError.self) {
            try await app.coordinator.sendDraft(saved, attachmentList: "", quickChat: false)
        }
        await #expect(throws: ShadowError.self) {
            try await app.model.editMessage(message, newText: correction)
        }
        #expect(try await app.coordinator.tasks(roomID: room.id).map(\.ownerAgentID) == ["ada"])
        #expect(try await app.coordinator.draft(roomID: room.id) == saved)
        #expect(try await recipients(message, "@Grace review", app) == ["ada"])
        await app.close()
    }

    @Test func editedTextCannotQuietlyKeepARemovedNameOrAddItsNewOwner() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        let room = try await app.room("After rename")
        let both = try await question("@Ada @Bo review", to: ["ada", "bo"], in: room, of: app)
        let prior = try await question("@Ada ask @Grace to reveiw", to: ["ada"], in: room, of: app)
        var ada = app.agents[0]
        ada.name = "Grace"
        try await app.coordinator.store.save(ada)
        try await app.coordinator.setPaused(true, roomID: room.id)
        await app.model.reloadAll()
        await #expect(throws: ShadowError.self) {
            try await app.model.editMessage(both, newText: "@Bo review")
        }
        var bo = app.agents[1]
        bo.name = "Ada"
        try await app.coordinator.store.save(bo)
        await app.model.reloadAll()
        await #expect(throws: ShadowError.self) {
            try await app.model.editMessage(prior, newText: "@Ada ask @Grace to review")
        }
        #expect(try await app.coordinator.tasks(roomID: room.id).count == 2)
        #expect(try await recipients(prior, "@Grace review", app) == ["ada"])
        await app.close()
    }

    // MARK: SC-005

    @Test func rememberOpensMemoryOnTheMessagesProject() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let folder = app.root.appendingPathComponent("Second")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let second = try await app.coordinator.addWorkspace(name: "Second", folder: folder)
        let room = try await app.coordinator.createRoom(workspaceID: second.id, title: "Second", agentIDs: ["ada"])
        await app.model.reloadAll()
        app.model.selection = .room(room.id)
        app.model.remember(try await question("Pages build with make site", to: ["ada"], in: room, of: app))
        #expect(await eventually(.seconds(4)) { app.model.selection == .memory && app.model.memories.map(\.workspaceID) == [second.id] })
        // Review and delete work there too.
        if let record = app.model.memories.first {
            app.model.reviewMemory(record, approve: true)
            #expect(await eventually(.seconds(4)) { app.model.memories.first?.isTrusted == true })
            app.model.deleteMemory(record)
            #expect(await eventually(.seconds(4)) { app.model.memories.isEmpty })
        }
        // New Memory saves to the project on screen.
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1)
        #expect(await view.press("New Memory…"))
        await view.settle(1)
        for field in view.sheetFields {
            field.window?.makeFirstResponder(field)
            (field.window?.firstResponder as? NSTextView)?.insertText("Written here", replacementRange: NSRange(location: 0, length: 0))
        }
        await view.settle(0.3)
        #expect(await view.press("Save"))
        #expect(try await eventually(.seconds(4)) { try await app.coordinator.memories(workspaceID: second.id).count == 1 })
        #expect(try await app.coordinator.memories(workspaceID: app.workspace.id).isEmpty)
        view.close()
        await app.close()
    }

    // MARK: SC-029

    @Test(arguments: [2, 3]) func everyDeletedRoomKeepsItsUndo(count: Int) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        var rooms: [Room] = []
        for index in 0..<count { rooms.append(try await app.room("Room \(index)")) }
        for (index, room) in rooms.enumerated() {
            app.model.deleteRoom(room)
            #expect(await eventually { app.model.rooms.count == count - index - 1 && app.model.pendingDeletion?.room.id == room.id })
        }
        for index in 0..<count {
            app.model.undoDelete()
            #expect(await eventually(.seconds(3)) { app.model.rooms.count == index + 1 })
        }
        #expect(Set(app.model.rooms.map(\.id)) == Set(rooms.map(\.id)))
        #expect(app.model.pendingDeletion == nil)
        #expect(app.model.error == nil)
        await app.close()
    }

    // MARK: SC-030, SC-041

    func editor(_ record: MemoryRecord, _ app: InterfaceFixture) async -> HostedView {
        let view = HostedView(Color.clear.sheet(isPresented: .constant(true)) { MemoryEditor(record: record).environment(app.model) }, model: app.model)
        await view.settle(1)
        return view
    }

    @Test func turningOnExpiresSavesTheDateShown() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let record = MemoryRecord(workspaceID: app.workspace.id, kind: .observation, title: "Key", body: "Rotates monthly", source: "You")
        let view = await editor(record, app)
        #expect(await view.press("Expires"))
        await view.settle(0.5)
        #expect(await view.press("Save"))
        #expect(try await eventually { try await !app.coordinator.memories(workspaceID: app.workspace.id).isEmpty })
        let expiry = try #require(try await app.coordinator.memories(workspaceID: app.workspace.id).first?.expiresAt)
        #expect(abs(expiry.timeIntervalSinceNow - 30 * 86_400) < 86_400)
        view.close()
        await app.close()
    }

    @Test func aMemoryThatCannotBeSavedStaysInTheEditor() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let long = String(repeating: "x", count: Limits.memoryCharacters + 1)
        let record = MemoryRecord(workspaceID: app.workspace.id, kind: .observation, title: "Long note", body: long, source: "You")
        let sheet = SheetHolder()
        let view = HostedView(SheetProbe(holder: sheet, record: record).environment(app.model), model: app.model)
        await view.settle(1)
        await view.press("Save")
        await view.settle(1)
        #expect(sheet.shown, "the sheet closed and the text is gone")
        #expect(try await app.coordinator.memories(workspaceID: app.workspace.id).isEmpty)
        view.close()
        await app.close()
    }

    // MARK: SC-066

    @Test func aStandingPermissionIsNeverSentForApproveOnce() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        var request = try await app.approval("standing", in: room)
        request.options = [ApprovalOption(id: "always", kind: "allow_always", name: "Always"), ApprovalOption(id: "no", kind: "reject_once", name: "No")]
        app.model.decide(request, allow: true)
        #expect(await eventually(.seconds(3)) { app.model.error != nil })
        #expect(app.model.error?.message.contains("once") == true)
        #expect(try await app.coordinator.approvals().first?.state == .pending)
        await app.close()
    }

    // MARK: SC-021

    @Test func theDeletionTextSaysWhatStays() {
        let text = RoomDeletionText.message(title: "One", contents: RoomContents(messages: 2, tasks: 1, activeTasks: 0, queuedTasks: 0, approvals: 0))
        #expect(text.contains("Documents"))
    }
}

@MainActor @Observable final class SheetHolder { var shown = true }
struct SheetProbe: View {
    @Bindable var holder: SheetHolder
    @Environment(AppModel.self) private var model
    let record: MemoryRecord
    var body: some View { Color.clear.sheet(isPresented: $holder.shown) { MemoryEditor(record: record).environment(model) } }
}
