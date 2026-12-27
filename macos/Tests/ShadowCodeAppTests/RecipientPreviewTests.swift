import AppKit
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct RecipientPreviewTests {
    @Test func previewMatchesDispatchIncludingCopiedNamesAndRemovedSelections() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo", "Bo Two"])
        let room = try await app.room("Review")
        try await app.coordinator.setPaused(true, roomID: room.id)
        let cases: [(String, [String], Set<String>)] = [
            ("@Bo Review the decision", ["bo"], ["bo"]),
            ("@Bo Review this quote: “@Ada picked blue”", ["bo"], ["ada", "bo"]),
            ("@Bo Two Check @Ada/file.md", [], ["bo two"]),
            ("Check @Ada/file.md", [], ["ada", "bo", "bo two"]),
        ]
        for (body, mentions, expected) in cases {
            let draft = Draft(roomID: room.id, body: body, mentions: mentions)
            let preview = RecipientPreview(draft: draft, room: room, model: app.model)
            let recipients = try #require(preview.recipients)
            #expect(Set(recipients.map(\.id)) == expected)
            let tasks = try await app.coordinator.sendDraft(draft, attachmentList: "- @Ada", quickChat: false)
            #expect(Set(tasks.map(\.ownerAgentID)) == expected)
            #expect(tasks.allSatisfy { $0.state == .paused })
        }
        try await app.coordinator.setParticipant(false, agentID: "bo", roomID: room.id)
        let stale = Draft(roomID: room.id, body: "@Bo Check", mentions: ["bo"])
        let remaining = try #require(try await app.coordinator.room(room.id))
        #expect(RecipientPreview(draft: stale, room: remaining, model: app.model).recipients == nil)
        await #expect(throws: ShadowError.self) {
            try await app.coordinator.sendDraft(stale, attachmentList: "", quickChat: true)
        }
        await app.close()
    }

    @Test func sameNamePickerRetainsOnlyTheSelectedAgentAndAmbiguousTextIsRefused() async throws {
        let app = try await InterfaceFixture(agents: ["Outside"])
        let online = AgentRecord(id: "online", kind: .grokBot, name: "Alex", executablePath: "/fixture", modelID: nil,
                                 state: .connected, lastCheckAt: nil, lastCheckSummary: "", createdAt: Date(timeIntervalSince1970: 1))
        let local = AgentRecord(id: "local", kind: .hermes, name: "Alex", executablePath: "/fixture", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "", createdAt: Date(timeIntervalSince1970: 2))
        try await app.coordinator.store.save(online)
        try await app.coordinator.store.save(local)
        let room = try await app.room("Same name", agents: [local.id, online.id])
        try await app.coordinator.setPaused(true, roomID: room.id)
        try #require(app.model.roomAgents(room).map(\.id) == [local.id, online.id])
        let path = "/fixture/Project/Notes.md"
        for ids in [[], [online.id, local.id]] {
            let ambiguous = Draft(roomID: room.id, body: "@Alex Review", mentions: ids)
            #expect(RecipientPreview(draft: ambiguous, room: room, model: app.model).recipients == nil)
            await #expect(throws: ShadowError.self) {
                try await app.coordinator.sendDraft(ambiguous, attachmentList: "", quickChat: true)
            }
        }
        #expect(try await app.coordinator.tasks(roomID: room.id).isEmpty)
        app.model.selection = .room(room.id)
        let editor = HostedView(ComposerView(room: room), model: app.model, size: CGSize(width: 460, height: 320))
        await editor.settle()
        let field = try #require(editor.views(NSTextView.self).first)
        field.insertText("@", replacementRange: NSRange(location: 0, length: 0))
        #expect(await eventually { app.spoken.last?.text == "2 agents, Alex · Hermes" })
        field.doCommand(by: #selector(NSResponder.insertTab(_:)))
        await editor.settle()
        #expect(field.string == "@Alex ")
        try await app.model.flushDraft(room.id)
        let reloaded = try #require(try await app.coordinator.draft(roomID: room.id))
        #expect(reloaded.mentions == [local.id])
        for directory in [[online, local], [local, online]] {
            #expect(MentionQuery.stillMentioned(reloaded.mentions, in: "@alex Review", agents: directory) == [local.id])
        }
        field.insertText("", replacementRange: NSRange(location: 0, length: 6))
        await editor.settle()
        field.insertText("@Alex Review", replacementRange: NSRange(location: 0, length: 0))
        await editor.settle()
        #expect(try await app.model.roomDraft(room.id)?.mentions == [])
        editor.close()
        for agent in [local, online] {
            let draft = Draft(roomID: room.id, body: "@Alex Review", mentions: [agent.id], attachments: [path])
            let preview = RecipientPreview(draft: draft, room: room, model: app.model)
            let ids = try #require(preview.recipients).map(\.id)
            #expect(ids == [agent.id])
            let view = HostedView(preview, model: app.model, size: CGSize(width: 380, height: 540))
            await view.settle()
            let elements = await view.elements()
            let words = elements.map { $0.label + " " + $0.value }.joined(separator: "\n")
            #expect(words.contains("Alex · Grok Bot · Online") == (agent.id == online.id))
            #expect(words.contains("Alex · Hermes · Local model") == (agent.id == local.id))
            #expect(words.contains("Agents share a name"))
            #expect(words.contains("full paths of attached files"))
            #expect(words.contains("result folder path") == (agent.id == online.id))
            #expect(!words.contains(path))
            view.close()
            let tasks = try await app.coordinator.sendDraft(draft, attachmentList: "- \(path)", quickChat: true)
            #expect(tasks.map(\.ownerAgentID) == ids)
            #expect(tasks.allSatisfy { $0.state == .paused })
        }
        await app.close()
    }

    @Test func additionalRecipientsRequireReviewAndCannotChangeAfterConfirmation() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo", "Grace"])
        let room = try await app.room("Before sending", agents: ["ada", "bo"])
        try await app.coordinator.setPaused(true, roomID: room.id)
        let draft = Draft(roomID: room.id, body: "@Ada ask @Bo to review", mentions: ["ada"], updatedAt: Date(timeIntervalSince1970: 456))
        var confirmed: Set<String>?
        let preview = RecipientPreview(draft: draft, room: room, model: app.model) { confirmed = $0 }
        #expect(preview.needsConfirmation)
        let view = HostedView(preview, model: app.model, size: CGSize(width: 380, height: 580))
        await view.settle()
        #expect(await view.press("Send to 2 agents"))
        view.close()
        let ids = try #require(confirmed)
        #expect(ids == ["ada", "bo"])
        try await app.coordinator.setParticipant(false, agentID: "bo", roomID: room.id)
        await #expect(throws: ShadowError.self) {
            try await app.coordinator.sendDraft(draft, attachmentList: "", quickChat: false, expectedRecipients: ids)
        }
        #expect(try await app.coordinator.tasks(roomID: room.id).isEmpty)
        #expect(try await app.coordinator.draft(roomID: room.id) == draft)
        try await app.coordinator.setParticipant(true, agentID: "bo", roomID: room.id)
        let sent = try await app.coordinator.sendDraft(draft, attachmentList: "", quickChat: false, expectedRecipients: ids)
        #expect(Set(sent.map(\.ownerAgentID)) == ids)
        await app.close()
    }

    @Test func typingAfterAPickCannotSubstituteALongerAgentName() async throws {
        let app = try await InterfaceFixture(agents: ["Sam", "Sam Review"])
        let room = try await app.room("Prefix")
        let members = app.model.roomAgents(room)
        let text = "@Sam Review this"
        let retained = MentionQuery.retained(["sam"], from: "@Sam ", to: text, agents: members)
        #expect(retained == ["sam"])
        try await app.coordinator.setPaused(true, roomID: room.id)
        let draft = Draft(roomID: room.id, body: text, mentions: retained, updatedAt: Date(timeIntervalSince1970: 789))
        #expect(RecipientPreview(draft: draft, room: room, model: app.model).recipients == nil)
        for quick in [false, true] {
            await #expect(throws: ShadowError.self) {
                try await app.coordinator.sendDraft(draft, attachmentList: "", quickChat: quick)
            }
        }
        #expect(try await app.coordinator.tasks(roomID: room.id).isEmpty)
        #expect(try await app.coordinator.draft(roomID: room.id) == draft)
        await app.close()
    }

    @Test func compactComposersExposeRecipientsAndTheGuidanceExplainsMissingReplies() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        let room = try await app.room("Check")
        app.model.selection = .room(room.id)
        for quick in [false, true] {
            let editor = HostedView(ComposerView(room: room, quickChat: quick), model: app.model,
                                    size: CGSize(width: 420, height: 100), dark: quick)
            await editor.settle()
            let elements = await editor.elements()
            #expect(elements.contains { $0.role == "AXButton" && $0.label == "Recipients" })
            #expect(elements.contains { $0.label == "Send" })
            let field = try #require(editor.views(NSTextView.self).first?.enclosingScrollView)
            #expect(editor.hosting.bounds.contains(editor.hosting.convert(field.bounds, from: field)))
            editor.close()
        }
        let draft = Draft(roomID: room.id, body: "@Bo Review Ada’s decision")
        let view = HostedView(RecipientPreview(draft: draft, room: room, model: app.model), model: app.model,
                              size: CGSize(width: 360, height: 448))
        await view.settle()
        let elements = await view.elements()
        let words = elements.map { $0.label + " " + $0.value }.joined(separator: "\n")
        #expect(elements.contains { $0.label == "Bo · Hermes · Local model" || $0.value == "Bo · Hermes · Local model" })
        #expect(words.contains("can miss other agents’ replies"))
        #expect(words.contains("pasted @names"))
        #expect(words.contains("don’t make messages private"))
        #expect(elements.contains { $0.label == "Done" })
        #expect(try await app.coordinator.messages(roomID: room.id).isEmpty)
        #expect(try await app.coordinator.draft(roomID: room.id) == nil)
        view.close()
        await app.close()
    }
}
