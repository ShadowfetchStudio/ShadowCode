import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct EditAttachmentRoutingTests {
    @Test func editingASentDraftRoutesOnlyTypedNamesAndPreservesThePayload() async throws {
        let app = try await InterfaceFixture(agents: ["Sam", "Alex", "Jess"])
        let c = app.coordinator
        let room = try await app.room("Review")
        let path = "/Project/Review @Alex draft.md"
        let draft = Draft(roomID: room.id, body: "@Sam Check this", mentions: ["sam"], attachments: [path])
        let sent = try await c.sendDraft(draft, attachmentList: "- " + path, quickChat: false)
        try #require(sent.map(\.ownerAgentID) == ["sam"])
        try #require(try await eventually { try await c.store.task(sent[0].id)?.state == .succeeded })
        let original = try #require(try await c.messages(roomID: room.id).first)
        let list = "\n\nAttached files:\n- " + path
        try #require(original.body == draft.body + list)
        try await app.model.editMessage(original, newText: "@Sam Check again" + list)
        var current = try #require(try await c.messages(roomID: room.id).first)
        #expect(current.mentions == ["sam"])
        #expect(current.recipient == .agent("sam"))
        let tasks = try await c.tasks(roomID: room.id).filter { $0.correlationID == current.correlationID }
        try #require(tasks.map(\.ownerAgentID) == ["sam"])
        #expect(tasks[0].objective == "@Sam Check again" + list)
        #expect(current.body == tasks[0].objective)
        try #require(try await eventually { try await c.store.task(tasks[0].id)?.state == .succeeded })

        // Follow the same branch through a real additional mention, its removal,
        // and a change of recipient. The filename alone must never retain Alex.
        try await c.setPaused(true, roomID: room.id)
        let cases: [(String, Set<String>)] = [
            (current.body + "\n@Alex too", ["sam", "alex"]),
            ("@Sam Check once more" + list + "\nThanks", ["sam"]),
            ("Please review" + list + "\n@Jess only", ["jess"]),
            ("@Alex Review without files", ["alex"]),
        ]
        for (body, expected) in cases {
            try await app.model.editMessage(current, newText: body)
            current = try #require(try await c.messages(roomID: room.id).first)
            #expect(current.body == body && current.revisionOf == original.id)
            #expect(Set(current.mentions) == expected)
            let turns = try await c.tasks(roomID: room.id).filter { $0.correlationID == current.correlationID }
            #expect(Set(turns.map(\.ownerAgentID)) == expected)
            #expect(turns.allSatisfy { $0.objective == body })
        }
        #expect(try await c.store.message(original.id) == original)
        await app.close()
    }

    @Test func changingTheFileBulletOrStatusDoesNotRecruitARecipient() async throws {
        let app = try await InterfaceFixture(agents: ["Sam", "Alex"])
        let room = try await app.room("Bullets")
        let c = app.coordinator
        try await c.setPaused(true, roomID: room.id)
        let path = "/Project/Review @Alex draft.md"
        let draft = Draft(roomID: room.id, body: "@Sam Check", attachments: [path])
        try await c.sendDraft(draft, attachmentList: "- " + path + " (file not found)", quickChat: false)
        for bullet in ["• ", "- "] {
            let original = try #require(try await c.messages(roomID: room.id).first)
            let change = "@Sam Check again\n\nAttached files:\n" + bullet + path
            try await app.model.editMessage(original, newText: change)
            let latest = try #require(try await c.messages(roomID: room.id).first)
            #expect(latest.body == change)
            #expect(latest.mentions == ["sam"])
        }
        await app.close()
    }

    @Test func multilineFileNamesAndLiteralLookalikesStayDistinct() async throws {
        let app = try await InterfaceFixture(agents: ["Sam", "Alex", "Jess"])
        let c = app.coordinator
        let path = "/Project/Review\n@Alex draft.md"
        let list = "\n\nAttached files:\n- " + path
        for attached in [true, false] {
            let room = try await app.room(attached ? "Generated" : "Literal")
            try await c.setPaused(true, roomID: room.id)
            let draft = Draft(roomID: room.id, body: "@Sam Check" + (attached ? "" : list), attachments: attached ? [path] : [])
            let sent = try await c.sendDraft(draft, attachmentList: attached ? "- " + path : "", quickChat: false)
            let expected: Set<String> = attached ? ["sam"] : ["sam", "alex"]
            try #require(Set(sent.map(\.ownerAgentID)) == expected)
            let original = try #require(try await c.messages(roomID: room.id).first)
            let tasks = try await c.editMessage(original.id, newText: "@Sam Check again" + list)
            #expect(Set(tasks.map(\.ownerAgentID)) == expected)
            #expect(tasks.allSatisfy { $0.objective == "@Sam Check again" + list })
        }
        await app.close()
    }

    @Test func removingEitherFileKeepsTheOtherPathOutOfRoutingAcrossEdits() async throws {
        let app = try await InterfaceFixture(agents: ["Sam", "Alex", "Jess"])
        let c = app.coordinator
        let path = "/Project/Review @Alex draft.md"
        let other = "/Project/notes.md"
        for paths in [[path, other], [other, path]] {
            let room = try await app.room(paths[0] == path ? "Remove last" : "Remove first")
            try await c.setPaused(true, roomID: room.id)
            let draft = Draft(roomID: room.id, body: "@Sam Check", attachments: paths)
            let list = paths.map { "- " + $0 }.joined(separator: "\n")
            let sent = try await c.sendDraft(draft, attachmentList: list, quickChat: false)
            try #require(sent.map(\.ownerAgentID) == ["sam"])
            var current = try #require(try await c.messages(roomID: room.id).first)
            let kept = "\n\nAttached files:\n- " + path
            let edits = [("@Sam Check again" + kept, "sam"), ("Check" + kept + "\n@Jess please", "jess")]
            for (body, expected) in edits {
                try await app.model.editMessage(current, newText: body)
                current = try #require(try await c.messages(roomID: room.id).first)
                #expect(current.mentions == [expected])
                #expect(current.body == body)
                let tasks = try await c.tasks(roomID: room.id).filter { $0.correlationID == current.correlationID }
                #expect(tasks.map(\.ownerAgentID) == [expected])
                #expect(tasks.allSatisfy { $0.objective == body })
            }
        }
        await app.close()
    }

    @Test func aNameSharedByThePromptAndPathCannotSilentlyBecomeABroadcast() async throws {
        let app = try await InterfaceFixture(agents: ["Sam", "Alex", "Jess"])
        let c = app.coordinator
        let path = "/Project/Review @Alex draft.md"
        let list = "\n\nAttached files:\n- " + path
        for attached in [true, false] {
            let room = try await app.room(attached ? "Attached" : "Pasted")
            try await c.setPaused(true, roomID: room.id)
            let draft = Draft(roomID: room.id, body: "@Alex Check" + (attached ? "" : list), attachments: attached ? [path] : [])
            let sent = try await c.sendDraft(draft, attachmentList: attached ? "- " + path : "", quickChat: false)
            try #require(sent.map(\.ownerAgentID) == ["alex"])
            let original = try #require(try await c.messages(roomID: room.id).first)
            try #require(original.body == "@Alex Check" + list)
            do {
                try await app.model.editMessage(original, newText: "Check" + list)
                Issue.record("An ambiguous path must not create a new version or send to the room")
            } catch ShadowError.invalidInput(let message) {
                #expect(message.contains("outside the file list"))
                #expect(message.contains("remove the path"))
                #expect(message.contains("everyone in the room"))
            }
            #expect(try await c.messages(roomID: room.id).map(\.id) == [original.id])
            #expect(try await c.tasks(roomID: room.id).map(\.id) == sent.map(\.id))

            let explicit = "Check" + list + "\n@Alex please"
            try await app.model.editMessage(original, newText: explicit)
            let edited = try #require(try await c.messages(roomID: room.id).first)
            #expect(edited.mentions == ["alex"])
            #expect(edited.body == explicit)
            let changed = try await c.editMessage(edited.id, newText: "@Jess please")
            #expect(changed.map(\.ownerAgentID) == ["jess"])
        }
        await app.close()
    }
}
