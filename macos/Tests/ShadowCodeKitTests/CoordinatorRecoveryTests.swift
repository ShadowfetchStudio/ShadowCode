import Foundation
import Testing
@testable import ShadowCodeKit

/// SC-003 and SC-015: an approval is a decision, never proof that the work happened.
@Suite(.serialized, .timeLimit(.minutes(2))) struct CoordinatorRecoveryTests {
    /// The first turn runs `first`; later turns (retries, regenerated replies) run `then`.
    private static func adapter(first: @escaping ScriptedSession.Behaviour, then: @escaping ScriptedSession.Behaviour) -> ScriptedAdapter {
        let turns = Counter()
        return ScriptedAdapter { session, text in
            if await turns.next() == 1 { try await first(session, text) } else { try await then(session, text) }
        }
    }

    private actor Counter { var value = 0; func next() -> Int { value += 1; return value } }

    @Test func anEditApprovedJustBeforeTheAgentDiedIsAskedAgainAndWrites() async throws {
        let adapter = Self.adapter(
            first: { session, _ in try await session.edit("a.txt", to: "new\n", dieBeforeWriting: true) },
            then: { session, _ in try await session.edit("a.txt", to: "new\n"); await session.finish() })
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let task = try await room.send("Write it")
        try await c.decide(approvalID: try #require(try await c.card(for: task.id)).id, optionID: "allow")
        #expect(try await c.ended(task.id)?.state == .failed)
        #expect(room.text("a.txt") == nil)
        let retry = try await c.retry(taskID: task.id)
        let card = try #require(try await c.card(for: retry.id), "the card is shown again")
        #expect(try await c.messages(roomID: room.room.id).contains { $0.contentType == .notice && $0.body.contains("an earlier attempt") })
        try await c.decide(approvalID: card.id, optionID: "allow")
        #expect(try await c.ended(retry.id)?.state == .succeeded)
        #expect(room.text("a.txt") == "new\n")
        let prompt = try #require(await adapter.agent.prompts.last)
        #expect(prompt.contains("can't confirm") && !prompt.contains("already completed"))
        await c.shutdown()
    }

    @Test func aCommandAlwaysAsksAgain() async throws {
        // Even after a finished turn: ShadowCode can't see whether a command ran.
        for dies in [true, false] {
            let run: ScriptedSession.Behaviour = { session, _ in
                if await session.ask(.command("make")) == "allow" {
                    if dies { throw ShadowError.processFailed("The agent stopped unexpectedly.") }
                    try Data("ran".utf8).write(to: session.folder.appendingPathComponent("ran"))
                }
                await session.finish()
            }
            let room = try await ScriptedRoom([Self.adapter(first: run, then: { session, _ in
                if await session.ask(.command("make")) == "allow" { try Data("ran".utf8).write(to: session.folder.appendingPathComponent("ran")) }
                await session.finish()
            })])
            let c = room.coordinator
            let task = try await room.send("Build")
            try await c.decide(approvalID: try #require(try await c.card(for: task.id)).id, optionID: "allow")
            #expect(try await c.ended(task.id) != nil)
            try? FileManager.default.removeItem(at: room.file("ran"))
            let retry = try await c.retry(taskID: task.id)
            let card = try #require(try await c.card(for: retry.id))
            try await c.decide(approvalID: card.id, optionID: "allow")
            #expect(try await c.ended(retry.id)?.state == .succeeded)
            #expect(room.text("ran") == "ran")
            await c.shutdown()
        }
    }

    @Test(arguments: [true, false])
    func failedQuitOffersRetryAndNeverResends(retry: Bool) async throws {
        let adapter = ScriptedAdapter { session, _ in
            await session.say("First")
            await session.say(" and last")
            try await session.edit("a.txt", to: "never")
        }
        let room = try await ScriptedRoom([adapter], locksLibrary: true)
        let task = try await room.send("Work")
        _ = try #require(try await room.coordinator.card(for: task.id))
        let store = room.coordinator.store
        let session = try #require(await adapter.agent.sessions.first)
        try await store.setWritesFail(true)
        let attempts = Counter()
        await room.coordinator.shutdown {
            #expect(await session.closed)
            let attempt = await attempts.next()
            guard retry, attempt == 1 else { return false }
            do { try await store.setWritesFail(false) } catch { return false }
            return true
        }
        #expect(await attempts.value == 1)
        #expect(try await store.setting(Coordinator.runningKey) == (retry ? "0" : "1"))
        let next = try await room.relaunched()
        #expect(try await next.store.task(task.id)?.state == .failed)
        #expect(try await next.approvals(pendingOnly: true).isEmpty)
        #expect(await adapter.agent.prompts.count == 1)
        let replies = try await next.store.allMessages(roomID: room.room.id).filter {
            $0.taskID == task.id && $0.sender == .agent(room.agents[0].id)
        }
        #expect(replies.count == 1)
        #expect(replies.first?.complete == true)
        if retry { #expect(replies.first?.body == "First and last") }
        #expect(room.text("a.txt") == nil)
        await next.shutdown()
    }

    @Test func aQuitBetweenApprovalAndActionAsksAgain() async throws {
        let adapter = Self.adapter(
            first: { session, _ in
                guard await session.ask(.edit(session.folder.appendingPathComponent("a.txt"), old: nil, new: "new\n")) == "allow" else { return }
                await session.untilCancelled()
            },
            then: { session, _ in try await session.edit("a.txt", to: "new\n"); await session.finish() })
        let room = try await ScriptedRoom([adapter])
        let task = try await room.send("Write it")
        try await room.coordinator.decide(approvalID: try #require(try await room.coordinator.card(for: task.id)).id, optionID: "allow")
        await room.coordinator.shutdown()
        let c = try await room.relaunched()
        let retry = try await c.retry(taskID: task.id)
        let card = try #require(try await c.card(for: retry.id))
        try await c.decide(approvalID: card.id, optionID: "allow")
        #expect(try await c.ended(retry.id)?.state == .succeeded)
        #expect(room.text("a.txt") == "new\n")
        await c.shutdown()
    }

    @Test func anEditThatIsInPlaceIsSkippedEvenWithoutARecord() async throws {
        // Written, then the agent died and the turn failed.
        let adapter = Self.adapter(
            first: { session, _ in
                try await session.edit("a.txt", to: "new\n")
                throw ShadowError.processFailed("The agent stopped unexpectedly.")
            },
            then: { session, _ in try await session.edit("a.txt", to: "new\n"); await session.finish() })
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let task = try await room.send("Write it")
        try await c.decide(approvalID: try #require(try await c.card(for: task.id)).id, optionID: "allow")
        #expect(try await c.ended(task.id)?.state == .failed)
        let retry = try await c.retry(taskID: task.id)
        #expect(try await c.ended(retry.id)?.state == .succeeded)
        #expect(try await c.store.approvals(taskID: retry.id).map(\.state) == [.denied])
        #expect(await adapter.agent.prompts.last?.contains("already in place") == true)
        await c.shutdown()
    }

    /// SC-101: the edit was made, and then the person put the file back.
    @Test func anEditThePersonUndidIsLeftAloneAndSaidSo() async throws {
        let adapter = Self.adapter(
            first: { session, _ in
                try await session.edit("a.txt", to: "new\n")
                throw ShadowError.processFailed("The agent stopped unexpectedly.")
            },
            then: { session, _ in
                try await session.edit("a.txt", to: "new\n")
                try await session.edit("a.txt", to: "new\n")
                await session.finish()
            })
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        try Data("old\n".utf8).write(to: room.file("a.txt"))
        let task = try await room.send("Write it")
        try await c.decide(approvalID: try #require(try await c.card(for: task.id)).id, optionID: "allow")
        #expect(try await c.ended(task.id)?.state == .failed)
        try Data("old\n".utf8).write(to: room.file("a.txt"))
        let retry = try await c.retry(taskID: task.id)
        #expect(try await c.ended(retry.id)?.state == .succeeded)
        #expect(room.text("a.txt") == "old\n", "the person's file is left alone")
        let prompt = try #require(await adapter.agent.prompts.last)
        #expect(!prompt.contains("already in place") && prompt.contains("changed since"))
        let notices = try await c.messages(roomID: room.room.id).filter { $0.contentType == .notice && $0.body.contains("changed since") }
        #expect(notices.count == 1, "said once, however often the agent asks")
        await c.shutdown()
    }

    @Test(arguments: ["one\n…\ntwo", ""])
    func aPreviewOfPartsIsNeverProof(preview: String) async throws {
        // Pathological on purpose: the file happens to hold exactly the preview's text.
        let ask: ScriptedSession.Behaviour = { session, _ in
            let file = session.folder.appendingPathComponent("a.txt")
            _ = await session.ask(.edit(file, old: "1\n…\n2", new: preview))
            await session.finish()
        }
        let room = try await ScriptedRoom([ScriptedAdapter(behaviour: ask)])
        let c = room.coordinator
        try Data(preview.utf8).write(to: room.file("a.txt"))
        let task = try await room.send("Edit")
        try await c.decide(approvalID: try #require(try await c.card(for: task.id)).id, optionID: "allow")
        #expect(try await c.ended(task.id)?.state == .succeeded)
        #expect(try await c.store.completedApprovals(taskID: task.id).isEmpty)
        let retry = try await c.retry(taskID: task.id)
        #expect(try await c.card(for: retry.id) != nil)
        await c.shutdown()
    }

    @Test func regeneratingAReplyShowsAnOrdinaryCard() async throws {
        let adapter = ScriptedAdapter { session, _ in
            try await session.edit("a.txt", to: "new\n")
            await session.say("Done")
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let task = try await room.send("Write it")
        try await c.decide(approvalID: try #require(try await c.card(for: task.id)).id, optionID: "allow")
        #expect(try await c.ended(task.id)?.state == .succeeded)
        #expect(try await c.store.completedApprovals(taskID: task.id).count == 1)
        try Data("changed by me\n".utf8).write(to: room.file("a.txt"))
        let reply = try #require(try await c.messages(roomID: room.room.id).last { $0.taskID == task.id })
        let again = try await c.regenerate(reply.id)
        #expect(again.dependencies.isEmpty && again.revisionOf == reply.revisionRoot)
        let card = try #require(try await c.card(for: again.id))
        try await c.decide(approvalID: card.id, optionID: "allow")
        #expect(try await c.ended(again.id)?.state == .succeeded)
        #expect(room.text("a.txt") == "new\n")
        #expect(await adapter.agent.prompts.last?.contains("Recovery note") == false)
        await c.shutdown()
    }
}
