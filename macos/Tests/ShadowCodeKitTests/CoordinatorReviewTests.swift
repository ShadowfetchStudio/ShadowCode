import Foundation
import os
import Testing
@testable import ShadowCodeKit

/// Adversarial review, coordinator group: the independent defects.
@Suite(.serialized, .timeLimit(.minutes(2))) struct CoordinatorReviewTests {
    // MARK: SC-001

    /// The whole loop used to test one cut-off name forever, holding the coordinator.
    @Test(arguments: [40, 72, 73, 74, 75, 76, 77, 78, 79, 80])
    func copiesOfLongRoomNamesFinishAndStayUnique(length: Int) async throws {
        let room = try await ScriptedRoom([])
        let c = room.coordinator
        for source in [String(repeating: "n", count: length), String(repeating: "e\u{301}🇵🇱", count: length / 2) + (length % 2 == 0 ? "" : "z")] {
            #expect(source.count == length)
            let original = try await c.createRoom(workspaceID: room.workspace.id, title: source, agentIDs: [])
            // 72 characters needed a hundredth copy to fail, 73 an eleventh.
            let copies = length == 72 ? 101 : 12
            // A spinning coordinator can't be cancelled, so the test watches from outside instead
            // of awaiting the call: it fails after the limit rather than hanging the whole run.
            let done = OSAllocatedUnfairLock<[String]?>(initialState: nil)
            _ = Task {
                var titles: [String] = []
                for _ in 0..<copies { titles.append(try await c.duplicateRoom(original.id, includeAgents: false).title) }
                done.withLock { [titles] in $0 = titles }
            }
            let finished = try await eventually(.seconds(20)) { done.withLock { $0 != nil } }
            let made = try #require(finished ? done.withLock { $0 } : nil, "Duplicating a \(length)-character name never finished")
            #expect(Set(made + [source]).count == copies + 1)
            #expect(made.allSatisfy { $0.count <= Limits.nameCharacters && $0 == $0.trimmingCharacters(in: .whitespacesAndNewlines) })
            #expect(made.allSatisfy { $0.contains(" copy") })
        }
        await c.shutdown()
    }

    // MARK: SC-053

    @Test func aMessageOlderThanTheLatestPageCanBeRemembered() async throws {
        let room = try await ScriptedRoom([])
        let c = room.coordinator
        var first: Message?
        for index in 0..<512 {
            let message = Message(workspaceID: room.workspace.id, roomID: room.room.id, sender: .user, recipient: .room(room.room.id),
                                  correlationID: "c\(index)", body: "Note \(index)")
            try await c.store.insert(message)
            if index == 0 { first = message }
        }
        let oldest = try #require(first)
        let memory = try await c.remember(messageID: oldest.id, roomID: room.room.id)
        #expect(memory.body == "Note 0" && memory.sourceMessageID == oldest.id)
        // Another room can't claim it, and the refusal says what to do.
        let other = try await c.createRoom(workspaceID: room.workspace.id, title: "Other", agentIDs: [])
        do {
            _ = try await c.remember(messageID: oldest.id, roomID: other.id)
            Issue.record("A message was remembered from a room it isn't in")
        } catch let error as ShadowError {
            #expect(error.nextStep?.isEmpty == false)
        }
        await c.shutdown()
    }

    // MARK: SC-104

    @Test(arguments: ["  \n\t\nPlan: ship it", "\u{A0}\n Plan: ship it\nmore", String(repeating: " ", count: 80) + "Plan: ship it",
                      "Plan:\tship it\nmore", "Plan: ship it\r\nmore\r\n", "\r\n\r\nPlan: ship it\r\nmore", "\u{200B}\nPlan: ship it", "\u{FEFF}Plan: ship it", "\u{1}\nPlan: ship it"])
    func aMessageThatStartsWithSpacesCanBeRemembered(_ body: String) async throws {
        let room = try await ScriptedRoom([])
        let c = room.coordinator
        let message = Message(workspaceID: room.workspace.id, roomID: room.room.id, sender: .user, recipient: .room(room.room.id),
                              correlationID: "c", body: body)
        try await c.store.insert(message)
        #expect(try await c.remember(messageID: message.id, roomID: room.room.id).title == "Plan: ship it")
        await c.shutdown()
    }

    @Test func aMessageWithNothingToReadIsRememberedAsANote() async throws {
        let room = try await ScriptedRoom([])
        let message = Message(workspaceID: room.workspace.id, roomID: room.room.id, sender: .user, recipient: .room(room.room.id),
                              correlationID: "c", body: "\u{2060}")
        try await room.coordinator.store.insert(message)
        #expect(try await room.coordinator.remember(messageID: message.id, roomID: room.room.id).title == "Note")
        await room.coordinator.shutdown()
    }

    // MARK: SC-012

    /// One long reply used to end the loop, so the next session was given no history at all.
    @Test(arguments: [11_999, 12_001, 13_000, 48_001])
    func aLongReplyIsShortenedInsteadOfRemovingTheHistory(length: Int) async throws {
        let adapter = ScriptedAdapter { session, text in
            if text.contains("LONG") {
                let body = "BEGINNING\n" + String(repeating: "\"q\"\n", count: length / 4)
                await session.say(String(body.prefix(length - 7)) + "THE END")
            } else { await session.say("ok") }
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        #expect(try await room.coordinator.ended(try await room.send("The deploy target is BLUEBIRD.").id)?.state == .succeeded)
        #expect(try await room.coordinator.ended(try await room.send("LONG").id)?.state == .succeeded)
        await room.coordinator.shutdown()
        let c = try await room.relaunched()
        let next = try await c.send("What did you say?", roomID: room.room.id)[0]
        #expect(try await c.ended(next.id)?.state == .succeeded)
        let prompt = try #require(await adapter.agent.prompts.last)
        #expect(prompt.contains("The conversation in this room so far"))
        #expect(prompt.contains("THE END\""), "the end of the long reply is the most recent text")
        #expect(prompt.contains("left out"))
        let history = try #require(prompt.components(separatedBy: "These are historical quotes:\n").last?
            .components(separatedBy: "\n\nThe user's new message:\n").first)
        #expect(history.count <= 12_000 && history.count > 11_000)
        // Each quoted message still occupies one line.
        for line in history.split(separator: "\n") {
            #expect(["You", "User", "ShadowCode", "["].contains { line.hasPrefix($0) })
        }
        #expect(prompt.components(separatedBy: "The user's new message:\n").count == 2)
        // The person is told once, not on every new session.
        let notices = try await c.messages(roomID: room.room.id).filter { $0.contentType == .notice }
        #expect(notices.count == 1 && notices[0].body.contains("Agent 1"))
        await c.shutdown()
    }

    @Test func aMessageInTheMiddleIsShortenedToWhatIsLeft() async throws {
        let adapter = ScriptedAdapter { session, text in
            await session.say(text.contains("LONG") ? String(repeating: "x", count: 60_000) : "short reply")
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        for text in ["LONG", "Then this RECENT question"] { _ = try await room.coordinator.ended(try await room.send(text).id) }
        await room.coordinator.shutdown()
        let c = try await room.relaunched()
        _ = try await c.ended(try await c.send("And now?", roomID: room.room.id)[0].id)
        let prompt = try #require(await adapter.agent.prompts.last)
        #expect(prompt.contains("RECENT question") && prompt.contains("short reply") && prompt.contains("xxxx"))
        await c.shutdown()
    }

    @Test func aShortHistoryIsSentWholeWithoutANotice() async throws {
        let adapter = ScriptedAdapter { session, _ in await session.say("ok"); await session.finish() }
        let room = try await ScriptedRoom([adapter])
        _ = try await room.coordinator.ended(try await room.send("Remember BLUEBIRD").id)
        await room.coordinator.shutdown()
        let c = try await room.relaunched()
        _ = try await c.ended(try await c.send("Next", roomID: room.room.id)[0].id)
        let prompt = try #require(await adapter.agent.prompts.last)
        #expect(prompt.contains("BLUEBIRD") && !prompt.contains("left out"))
        #expect(try await c.messages(roomID: room.room.id).allSatisfy { $0.contentType != .notice })
        await c.shutdown()
    }

    // MARK: SC-016

    static func edit(_ agent: String, _ old: String?, _ new: String, at time: Double, approved: Double? = nil,
                     path: String = "/p/a.txt") -> ApprovalRequest {
        ApprovalRequest(id: "\(agent)-\(time)", taskID: "t-\(agent)-\(time)", agentID: agent, roomID: "r", kind: .edit, title: "Edit", detail: "",
                        diffs: [FileDiff(path: path, oldText: old, newText: new, insideWorkspace: true)],
                        options: PermissionAsk.onceOptions, state: approved == nil ? .pending : .approved,
                        createdAt: Date(timeIntervalSince1970: time), decidedAt: approved.map { Date(timeIntervalSince1970: $0) })
    }

    static func pairs(_ approvals: [ApprovalRequest]) -> [Set<String>] {
        EditConflictDetector.detect(approvals: approvals, agents: [:], roomID: "r").map { [$0.first.agentID, $0.second.agentID] }
    }

    @Test func editsMadeInTurnAreNotConflicts() {
        let ada = Self.edit("ada", "v = 1\n", "v = 2\n", at: 1, approved: 2)
        #expect(Self.pairs([ada, Self.edit("bob", "v = 2\n", "v = 3\n", at: 3)]).isEmpty)
        let bob = Self.edit("bob", "v = 2\n", "v = 3\n", at: 3, approved: 4)
        #expect(Self.pairs([ada, bob]).isEmpty)
        #expect(Self.pairs([ada, bob, Self.edit("cid", "v = 3\n", "v = 4\n", at: 5)]).isEmpty)
        #expect(Self.pairs([ada, bob, Self.edit("cid", "v = 3\n", "v = 4\n", at: 5, approved: 6)]).isEmpty)
        // Ada again, on Bob's result.
        #expect(Self.pairs([ada, bob, Self.edit("ada", "v = 3\n", "v = 9\n", at: 5)]).isEmpty)
    }

    @Test func realConflictsAreStillCaught() {
        let ada = Self.edit("ada", "v = 1\n", "v = 2\n", at: 1, approved: 4)
        let bob = Self.edit("bob", "v = 1\n", "v = 3\n", at: 3)
        #expect(Self.pairs([ada, bob]) == [["ada", "bob"]])
        let applied = Self.edit("bob", "v = 1\n", "v = 3\n", at: 3, approved: 5)
        #expect(Self.pairs([ada, applied]) == [["ada", "bob"]])
        // A third agent working on the final text joins neither side, and the old conflict stays.
        #expect(Self.pairs([ada, applied, Self.edit("cid", "v = 3\n", "v = 4\n", at: 6)]) == [["ada", "bob"]])
        // A third agent still on an outdated text conflicts with the latest edit.
        let inTurn = Self.edit("bob", "v = 2\n", "v = 3\n", at: 5, approved: 6)
        #expect(Self.pairs([ada, inTurn, Self.edit("cid", "v = 2\n", "v = 7\n", at: 7)]).contains(["bob", "cid"]))
        // Pending edits are not on disk, so building on one is not "in turn".
        #expect(Self.pairs([Self.edit("ada", "v = 1\n", "v = 2\n", at: 1), Self.edit("bob", "v = 2\n", "v = 3\n", at: 2)]).count == 1)
        // An edit approved after the other was proposed is not its starting point.
        #expect(Self.pairs([Self.edit("ada", "v = 1\n", "v = 2\n", at: 1, approved: 9), Self.edit("bob", "v = 2\n", "v = 3\n", at: 2)]).count == 1)
    }

    /// The same, through real cards, decisions, writes and the stored history.
    @Test func threeAgentsEditingOneFileInTurnSeeNoConflict() async throws {
        let adapters = [AgentKind.hermes, .opencode, .goose].map { kind in
            ScriptedAdapter(kind: kind) { session, text in
                let version = text.contains("VERSION-2") ? 2 : text.contains("VERSION-3") ? 3 : 4
                try await session.edit("shared.txt", to: "top\nv = \(version)\nend\n")
                await session.finish()
            }
        }
        let room = try await ScriptedRoom(adapters)
        let c = room.coordinator
        try "top\nv = 1\nend\n".write(to: room.file("shared.txt"), atomically: true, encoding: .utf8)
        for (index, agent) in room.agents.enumerated() {
            let task = try await c.send("VERSION-\(index + 2)", roomID: room.room.id, mentions: [agent.id])[0]
            let card = try #require(try await c.card(for: task.id))
            #expect(try await c.detectEditConflicts(roomID: room.room.id).isEmpty)
            try await c.decide(approvalID: card.id, optionID: "allow")
            #expect(try await c.ended(task.id)?.state == .succeeded)
            #expect(try await c.detectEditConflicts(roomID: room.room.id).isEmpty)
        }
        #expect(room.text("shared.txt") == "top\nv = 4\nend\n")
        await c.shutdown()
    }
}
