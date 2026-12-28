import Foundation
import Testing
@testable import ShadowCodeKit

/// Inspect complete outbound prompts. A script's message argument strips the
/// history, so checking just its response cannot establish what was shared.
@Suite(.serialized, .timeLimit(.minutes(2))) struct RoomContextTests {
    private func turn(_ text: String, in room: String, using c: Coordinator) async throws {
        let tasks = try await c.send(text, roomID: room)
        try #require(tasks.count == 1)
        try #require(try await c.ended(tasks[0].id)?.state == .succeeded)
    }

    enum SessionState: CaseIterable, Sendable { case open, closed, relaunched }

    @Test(arguments: SessionState.allCases)
    func interveningDecisionOnReuseAndRelaunch(state: SessionState) async throws {
        let author = ScriptedAdapter { session, _ in
            await session.say("Choose PEARL-17")
            await session.finish()
        }
        let reviewer = ScriptedAdapter(kind: .opencode) { session, _ in
            await session.say("Ready")
            await session.finish()
        }
        let fixture = try await ScriptedRoom([author, reviewer])
        let room = fixture.room.id
        let first = fixture.coordinator
        try await turn("@Agent 2 Stand by", in: room, using: first)
        try await turn("@Agent 1 Decide", in: room, using: first)
        let reply = try #require(try await first.messages(roomID: room).last)
        try #require(reply.complete && reply.sender == .agent(fixture.agents[0].id) && reply.body == "Choose PEARL-17")
        let authorPrompts = await author.agent.prompts
        try #require(authorPrompts.count == 1)
        #expect(!authorPrompts[0].contains("PEARL-17"))

        let c: Coordinator
        switch state {
        case .open:
            c = first
        case .closed:
            let session = try #require(await reviewer.agent.sessions.first)
            await session.close()
            c = first
        case .relaunched:
            await first.shutdown()
            c = try await fixture.relaunched()
        }
        let followUp = "@Agent 2 Check the decision"
        try await turn(followUp, in: room, using: c)
        let prompts = await reviewer.agent.prompts
        try #require(prompts.count == 2)
        #expect(!prompts[0].contains("PEARL-17"))
        if state != .open {
            #expect(await reviewer.agent.sessions.count == 2)
            #expect(prompts[1].contains("Agent 1: \"Choose PEARL-17\""))
            #expect(prompts[1].components(separatedBy: "PEARL-17").count == 2)
            #expect(prompts[1].hasSuffix("The user's new message:\n" + followUp))
        } else {
            #expect(await reviewer.agent.sessions.count == 1)
            #expect(prompts[1] == followUp)
            let draft = Draft(roomID: room, body: "@Agent 2 Check this decision from Agent 1: \(reply.body)",
                              mentions: [fixture.agents[1].id])
            let sent = try await c.sendDraft(draft, attachmentList: "", quickChat: false)
            try #require(sent.map(\.ownerAgentID) == [fixture.agents[1].id])
            try #require(try await c.ended(sent[0].id)?.state == .succeeded)
            #expect(await reviewer.agent.sessions.count == 1)
            #expect(await reviewer.agent.prompts == prompts + [draft.body])
        }
        #expect(await author.agent.prompts == authorPrompts)
        await c.shutdown()
    }

    @Test func delayedOpenExcludesLaterReplyAndQueuedRequestIncludesThePastedDecision() async throws {
        let author = ScriptedAdapter { session, _ in await session.say("PLUM-31"); await session.finish() }
        let reviewer = ScriptedAdapter(kind: .opencode) { session, _ in await session.finish() }
        let fixture = try await ScriptedRoom([author, reviewer])
        let c = fixture.coordinator, room = fixture.room.id
        await reviewer.agent.pauseNextOpen()
        let initial = try #require(try await c.send("@Agent 2 Stand by", roomID: room).first)
        let queued: TaskRecord
        let request = "@Agent 2 Review PLUM-31"
        do {
            try #require(try await eventually { await reviewer.agent.sessions.count == 1 })
            try await turn("@Agent 1 Choose", in: room, using: c)
            try #require(try await c.messages(roomID: room).last?.body == "PLUM-31")
            queued = try #require(try await c.send(request, roomID: room).first)
            #expect(try await c.store.task(queued.id)?.state == .queued)
            #expect(await reviewer.agent.prompts.isEmpty)
        } catch {
            await reviewer.agent.resumeOpening()
            await c.shutdown()
            throw error
        }
        await reviewer.agent.resumeOpening()
        try #require(try await c.ended(initial.id)?.state == .succeeded)
        try #require(try await c.ended(queued.id)?.state == .succeeded)
        let prompts = await reviewer.agent.prompts
        try #require(prompts.count == 2)
        #expect(prompts[0].hasSuffix("@Agent 2 Stand by"))
        #expect(!prompts[0].contains("PLUM-31"))
        #expect(prompts[1] == request)
        #expect(await reviewer.agent.sessions.count == 1)
        await c.shutdown()
    }

    @Test func switchedVersionsKeepSharedAncestryAndExcludeOtherDecisions() async throws {
        let author = ScriptedAdapter { session, text in
            if text.hasSuffix("start") { await session.say("ROOT-11") }
            else if text.hasSuffix("original") { await session.say("PARENT-12") }
            else if text.hasSuffix("alternative") { await session.say("CHILD-13") }
            else { await session.say("SIBLING-14") }
            await session.finish()
        }
        let reviewer = ScriptedAdapter(kind: .opencode) { session, _ in await session.finish() }
        let fixture = try await ScriptedRoom([author, reviewer])
        let c = fixture.coordinator, room = fixture.room.id
        try await turn("@Agent 1 start", in: room, using: c)
        try await turn("@Agent 1 original", in: room, using: c)
        let original = try #require(try await c.messages(roomID: room).first { $0.body == "@Agent 1 original" })
        let edit = try #require(try await c.editMessage(original.id, newText: "@Agent 1 alternative").first)
        try #require(try await c.ended(edit.id)?.state == .succeeded)
        try await turn("@Agent 2 Check the alternative", in: room, using: c)
        try await c.showRevision(original.id)
        let sibling = try #require(try await c.editMessage(original.id, newText: "@Agent 1 second choice").first)
        try #require(try await c.ended(sibling.id)?.state == .succeeded)
        try await turn("@Agent 2 Check the second choice", in: room, using: c)
        try await c.showRevision(original.id)
        try await turn("@Agent 2 Check the original", in: room, using: c)
        let prompts = await reviewer.agent.prompts
        let decisions = ["CHILD-13", "SIBLING-14", "PARENT-12"]
        try #require(prompts.count == decisions.count)
        #expect(await reviewer.agent.sessions.count == decisions.count)
        for (prompt, expected) in zip(prompts, decisions) {
            #expect(prompt.contains("ROOT-11"))
            #expect(decisions.filter { prompt.contains($0) } == [expected])
        }
        await c.shutdown()
    }

    @Test func webhookObjectiveExcludesAutomaticHistoryEvenOnRetry() async throws {
        let author = ScriptedAdapter { session, _ in await session.say("ORCHID-19"); await session.finish() }
        let rest = AdapterProfile(transport: .rest, cancellation: .none, auth: .agentManaged, locality: .remote)
        let webhook = ScriptedAdapter(kind: .grokBot, profile: rest) { session, text in
            await session.finish(text.contains("Retry") ? "refusal" : "end_turn")
        }
        let fixture = try await ScriptedRoom([author, webhook])
        let c = fixture.coordinator, room = fixture.room.id
        try await turn("@Agent 1 Decide", in: room, using: c)
        let question = "@Agent 2 Retry this"
        let failure = try #require(try await c.send(question, roomID: room).first)
        try #require(try await c.ended(failure.id)?.state == .failed)
        let retry = try await c.retry(taskID: failure.id)
        try #require(try await c.ended(retry.id)?.state == .failed)
        let explicit = "@Agent 2 Check ORCHID-19"
        try await turn(explicit, in: room, using: c)
        #expect(await webhook.agent.prompts == [question, question, explicit])
        await c.shutdown()
    }

    /// Exercise the actual webhook serializer with an in-memory transport.
    /// Refuse each run immediately, so Retry requires no process or network.
    private actor WebhookCapture {
        private(set) var bodies: [JSONValue] = []
        func record(_ data: Data) throws { bodies.append(try JSONValue.decode(data)) }
    }

    @Test func attachmentAndResultPathsReachTheWebhookOnSendAndRetry() async throws {
        let author = ScriptedAdapter { session, _ in await session.say("PRIVATE-PEER-27"); await session.finish() }
        let capture = WebhookCapture()
        let webhook = GrokBotAdapter(limiter: GrokBotRateLimiter(), transport: { request in
            try await capture.record(request.httpBody ?? Data())
            throw ShadowError.processFailed("Controlled fixture refusal.")
        }, app: Fixtures.fakeAgent)
        let fixture = try await ScriptedRoom([author, webhook])
        let c = fixture.coordinator, room = fixture.room.id
        let reviewer = fixture.agents[1].id
        // ScriptedRoom already connected this agent. Seed its in-memory fixture directly.
        try c.secrets.write(FakeGrokBot.testKey, for: GrokBotAdapter.keyAccount(reviewer))
        try await c.setSetting(GrokBotAdapter.webhookSetting(reviewer), "https://example.invalid/routine")
        try await turn("@Agent 1 Decide", in: room, using: c)
        let path = "/fixture/Review @Agent 1 draft.md"
        let draft = Draft(roomID: room, body: "@Agent 2 Review this", mentions: [reviewer], attachments: [path])
        let tasks = try await c.sendDraft(draft, attachmentList: "- \(path)", quickChat: false)
        try #require(tasks.map(\.ownerAgentID) == [reviewer])
        try #require(try await c.ended(tasks[0].id)?.state == .failed)
        try #require(await capture.bodies.count == 1)
        let retry = try await c.retry(taskID: tasks[0].id)
        try #require(try await c.ended(retry.id)?.state == .failed)
        let bodies = await capture.bodies
        try #require(bodies.count == 2)
        for body in bodies {
            let taskID = try #require(body["task_id"].string)
            let folder = GrokBotAdapter.dropRoot(home: fixture.root).appendingPathComponent(taskID)
            #expect(body["objective"].string == draft.body + "\n\nAttached files:\n- " + path)
            #expect(body["deliver_to"].string == folder.path)
            #expect(body["how_to_deliver"].string?.contains(folder.path) == true)
            #expect(Set(body.object?.keys.map { $0 } ?? []) == ["shadowcode_task", "task_id", "nonce", "objective", "deliver_to", "how_to_deliver"])
        }
        #expect(bodies[0]["deliver_to"] != bodies[1]["deliver_to"])
        #expect(await author.agent.prompts.count == 1)
        await c.shutdown()
    }
}
