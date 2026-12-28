import Foundation
import Testing
@testable import ShadowCodeKit

/// SC-002, SC-011, SC-013, SC-014 and SC-047: every way a task can end.
@Suite(.serialized, .timeLimit(.minutes(3))) struct CoordinatorEndingTests {
    enum Cause: String, CaseIterable { case stop, time, turns, tokens }

    struct Case: CustomStringConvertible {
        var cause: Cause, card: Bool, cooperative: Bool, writesFail: Bool
        var description: String { "\(cause.rawValue), \(card ? "with" : "no") card, \(cooperative ? "obeys" : "ignores") Stop\(writesFail ? ", writes fail" : "")" }
    }

    static let cases: [Case] = Cause.allCases.flatMap { cause in
        [true, false].flatMap { card in [true, false].flatMap { cooperative in
            // A turn or token count can't be saved while writes fail, so only these two are checked that way.
            (cause == .stop || cause == .time ? [false, true] : [false]).map { Case(cause: cause, card: card, cooperative: cooperative, writesFail: $0) }
        } }
    }

    /// Runs together: the agents that ignore Stop each take the 10 seconds they are given.
    @Test func everyWayOfEndingRecordsItsCauseAndWritesNothing() async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            for item in Self.cases { group.addTask { try await Self.check(item) } }
            try await group.waitForAll()
        }
    }

    private static func check(_ item: Case) async throws {
        let adapter = ScriptedAdapter(obeysCancel: item.cooperative) { session, text in
            guard text.contains("Work") else { await session.say("ok"); return await session.finish() }
            await session.say("Partial")
            if item.cause == .turns { for n in 0..<3 { await session.emit(.toolCall(id: "\(n)", title: "Step", kind: "read", status: "completed")) } }
            if item.cause == .tokens { await session.emit(.usage(used: 5_000, size: 10_000)) }
            if item.card {
                try await session.edit("a.txt", to: "written")
                // It tries again after being told no.
                try await session.edit("a.txt", to: "written")
            }
            await session.untilCancelled()
            await session.finish("cancelled")
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        // This matrix needs an open card when the one-second clock fires.
        // On a busy disk the card itself can take longer to persist. Arm the
        // real one-second wait at that boundary. The independent deadline
        // budget test still starts its clock at production dispatch.
        let (ready, signal) = AsyncStream.makeStream(of: Void.self)
        defer { signal.finish() }
        if item.cause == .time && item.card {
            await c.setWaitForWorkLimit { duration in
                for await _ in ready { break }
                try await Task.sleep(for: duration)
            }
        }
        let budget = Budget(maxTurns: item.cause == .turns ? 2 : 50, maxTokens: item.cause == .tokens ? 1_000 : 1_000_000,
                            deadlineSeconds: item.cause == .time ? 1 : 600)
        let task = try await room.send("Work", budget: budget)
        let next = try await room.send("Next", budget: .standard)
        if item.card, item.cause == .stop || item.cause == .time {
            _ = try #require(try await c.card(for: task.id), "\(item)")
        } else {
            _ = try await eventually { try await c.store.task(task.id)?.state != .queued }
            _ = try await eventually { await adapter.agent.prompts.count == 1 }
        }
        if item.writesFail { try await c.store.setWritesFail(true) }
        signal.finish()
        if item.cause == .stop { try await c.stop(taskID: task.id) }
        if item.writesFail {
            try await Task.sleep(for: .seconds(2))
            try await c.store.setWritesFail(false)
        }
        let ended = try #require(try await c.ended(task.id, .seconds(30)), "\(item) never ended")
        let expected = switch item.cause {
        case .stop: "Stopped by you."
        case .time: "Stopped at the time limit of 1 second."
        case .turns: "Stopped at the limit of 2 turns."
        case .tokens: "Stopped at the limit of \(1_000.formatted()) tokens."
        }
        #expect(ended.state == (item.cause == .stop ? .cancelled : .failed), "\(item)")
        #expect(try await c.transitions(taskID: task.id).last?.reason == expected, "\(item)")
        #expect(ended.failureReason == (item.cause == .stop ? nil : expected), "\(item)")
        #expect(try await c.store.approvals(taskID: task.id).allSatisfy { $0.state == .expired }, "\(item)")
        #expect(try await c.messages(roomID: room.room.id).contains { $0.taskID == task.id && $0.body == "Partial" && $0.complete }, "\(item)")
        // The agent takes its next message afterwards.
        #expect(try await c.ended(next.id, .seconds(20))?.state == .succeeded, "\(item)")
        #expect(room.text("a.txt") == nil, "\(item)")
        for session in await adapter.agent.sessions { #expect(await !session.allowedAfterCancel, "\(item)") }
        await c.shutdown()
    }

    @Test(arguments: [true, false], [true, false])
    func quittingRecordsTheWorkAsInterruptedAndWritesNothing(card: Bool, cooperative: Bool) async throws {
        let room = try await ScriptedRoom([ScriptedAdapter(obeysCancel: cooperative) { session, _ in
            if card { try await session.edit("a.txt", to: "written") }
            await session.untilCancelled()
            await session.finish("cancelled")
        }])
        let task = try await room.send("Work")
        if card { _ = try #require(try await room.coordinator.card(for: task.id)) }
        else { #expect(try await eventually { try await room.coordinator.store.task(task.id)?.state == .running }) }
        await room.coordinator.shutdown()
        let c = try await room.relaunched()
        let ended = try #require(try await c.store.task(task.id))
        #expect(ended.state == .failed && ended.failureReason?.hasPrefix("Stopped because ShadowCode quit") == true)
        #expect(try await c.approvals(pendingOnly: true).isEmpty)
        #expect(room.text("a.txt") == nil)
        await c.shutdown()
    }

    // MARK: Races with a card

    private static let editing = ScriptedSessionBehaviours.edit

    @Test func stopWhileACardIsOpeningLeavesNoCardAndNoFile() async throws {
        let adapter = ScriptedAdapter(behaviour: Self.editing)
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        await c.setBeforeApprovalWait { [weak c] _ in
            guard let c, let task = try? await c.tasks().first else { return }
            try? await c.stop(taskID: task.id)
        }
        let task = try await room.send("Work")
        #expect(try await c.ended(task.id)?.state == .cancelled)
        #expect(try await c.store.approvals(taskID: task.id).map(\.state) == [.expired])
        #expect(room.text("a.txt") == nil)
        await c.shutdown()
    }

    @Test func approvedAndThenStoppedBeforeTheAgentHearsItWritesNothing() async throws {
        let adapter = ScriptedAdapter(behaviour: Self.editing)
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        await c.setBeforeApprovalWait { [weak c] id in
            guard let c, let task = try? await c.tasks().first else { return }
            try? await c.decide(approvalID: id, optionID: "allow")
            try? await c.stop(taskID: task.id)
        }
        let task = try await room.send("Work")
        #expect(try await c.ended(task.id)?.state == .cancelled)
        #expect(await !adapter.agent.sessions[0].answers.contains("allow"))
        #expect(room.text("a.txt") == nil)
        await c.shutdown()
    }

    @Test func approveAndStopAtTheSameMomentNeverWritesAfterStop() async throws {
        let adapter = ScriptedAdapter(behaviour: Self.editing)
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        for round in 0..<60 {
            try? FileManager.default.removeItem(at: room.file("a.txt"))
            let task = try await room.send("Work \(round)")
            let card = try #require(try await c.card(for: task.id))
            async let approved: Bool = {
                if round % 3 == 1 { await Task.yield() }
                do { try await c.decide(approvalID: card.id, optionID: "allow"); return true } catch { return false }
            }()
            if round % 3 == 2 { for _ in 0..<(round % 7) { await Task.yield() } }
            try await c.stop(taskID: task.id)
            let told = await approved
            let ended = try #require(try await c.ended(task.id))
            // Done only when the approval reached the agent and it finished before Stop was recorded.
            if ended.state == .succeeded { #expect(told, "round \(round)") } else { #expect(ended.state == .cancelled, "round \(round)") }
            if !told { #expect(room.text("a.txt") == nil, "round \(round)") }
            #expect(try await c.store.approvals(taskID: task.id).allSatisfy { $0.state != .pending }, "round \(round)")
            let after = room.text("a.txt")
            try await Task.sleep(for: .milliseconds(5))
            #expect(room.text("a.txt") == after)
        }
        for session in await adapter.agent.sessions { #expect(await !session.allowedAfterCancel) }
        await c.shutdown()
    }

    /// SC-079: the answer is on its way, but the session is busy when Stop comes.
    @Test func stopBeatsAnApprovalTheSessionHasNotTakenYet() async throws {
        let adapter = ScriptedAdapter(behaviour: Self.editing)
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let task = try await room.send("Work")
        let card = try #require(try await c.card(for: task.id))
        let session = await adapter.agent.sessions[0]
        let busy = DispatchSemaphore(value: 0), free = DispatchSemaphore(value: 0)
        Task { await session.occupy(busy, until: free) }
        await Task.detached { Self.wait(busy) }.value
        try await c.decide(approvalID: card.id, optionID: "allow")
        // The run's next step is the hop into the session.
        try await Task.sleep(for: .milliseconds(150))
        let stop = Task { try await c.stop(taskID: task.id) }
        let recorded = try await eventually { await c.answerGates[task.id]?.isOpen == false }
        free.signal()
        try #require(recorded)
        try await stop.value
        #expect(try await c.ended(task.id)?.state == .cancelled)
        #expect(await !session.answers.contains("allow"))
        #expect(room.text("a.txt") == nil)
        // The history doesn't claim that anything was allowed.
        #expect(try await c.store.approvals(taskID: task.id).map(\.state) == [.expired])
        #expect(try await c.activityLog().contains { $0.kind == "approval" && $0.text.hasPrefix("Approval not sent to Agent 1: ") })
        await c.shutdown()
    }

    private static func wait(_ semaphore: DispatchSemaphore) { semaphore.wait() }

    /// The other way round: the agent was told yes, then stopped. That stays on record.
    @Test func anApprovalSentBeforeStopStaysApproved() async throws {
        let adapter = ScriptedAdapter { session, _ in
            try await session.edit("a.txt", to: "written")
            await session.untilCancelled()
            await session.finish("cancelled")
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let task = try await room.send("Work")
        let card = try #require(try await c.card(for: task.id))
        try await c.decide(approvalID: card.id, optionID: "allow")
        #expect(try await eventually { room.text("a.txt") == "written" })
        try await c.stop(taskID: task.id)
        #expect(try await c.ended(task.id)?.state == .cancelled)
        let after = try await c.store.approvals(taskID: task.id)
        #expect(after.map(\.state) == [.approved] && after.map(\.decision) == ["allow"])
        #expect(try await !c.activityLog().contains { $0.text.hasPrefix("Approval not sent") })
        await c.shutdown()
    }

    /// Whatever the timing, the record says "approved" exactly when the agent was told yes.
    @Test func theRecordSaysWhatTheAgentWasTold() async throws {
        let adapter = ScriptedAdapter(behaviour: Self.editing)
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        for round in 0..<120 {
            let task = try await room.send("Work \(round)")
            let card = try #require(try await c.card(for: task.id))
            async let approved: Bool = { do { try await c.decide(approvalID: card.id, optionID: "allow"); return true } catch { return false } }()
            for _ in 0..<(round % 40) { await Task.yield() }
            try await c.stop(taskID: task.id)
            let accepted = await approved
            _ = try #require(try await c.ended(task.id))
            var allowed = 0
            for session in await adapter.agent.sessions { allowed += await session.answers.filter { $0 == "allow" }.count }
            var recorded = 0
            for task in try await c.store.tasks(roomID: room.room.id) {
                recorded += try await c.store.approvals(taskID: task.id).filter { $0.state == .approved }.count
            }
            #expect(recorded == allowed, "round \(round)")
            if !accepted { #expect(try await c.store.approvals(taskID: task.id).map(\.state) == [.expired], "round \(round)") }
        }
        await c.shutdown()
    }

    @Test func stopDuringLaunchAlwaysEndsTheTask() async throws {
        let adapter = ScriptedAdapter(behaviour: Self.editing)
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        for round in 0..<60 {
            let task = try await room.send("Work \(round)")
            for _ in 0..<(round % 12) { await Task.yield() }
            try await c.stop(taskID: task.id)
            #expect(try await c.ended(task.id)?.state == .cancelled, "round \(round)")
            #expect(try await c.approvals(pendingOnly: true).isEmpty, "round \(round)")
        }
        #expect(room.text("a.txt") == nil)
        await c.shutdown()
    }

    // MARK: What the agent says at the end

    @Test(arguments: [("max_tokens", "length limit"), ("max_turn_requests", "limit of steps"), ("refusal", "refused"),
                      ("cancelled", "stopped before it finished"), ("something_new", "something_new")])
    func aTurnThatWasCutShortIsNotDone(reason: String, says: String) async throws {
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in
            await session.say("Half")
            await session.finish(reason)
        }])
        let c = room.coordinator
        let task = try await room.send("Work")
        let ended = try #require(try await c.ended(task.id))
        #expect(ended.state == .failed && ended.failureReason?.contains(says) == true)
        let messages = try await c.messages(roomID: room.room.id)
        #expect(messages.contains { $0.taskID == task.id && $0.body == "Half" && $0.complete })
        #expect(messages.contains { $0.contentType == .error && $0.body == ended.failureReason })
        // It stays usable and can be retried.
        #expect(try await c.ended(try await c.retry(taskID: task.id).id) != nil)
        await c.shutdown()
    }

    @Test func aTurnThatEndsWithoutSayingSoIsNotDone() async throws {
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in await session.say("Half") }])
        let task = try await room.send("Work")
        let ended = try #require(try await room.coordinator.ended(task.id))
        #expect(ended.state == .failed && ended.failureReason?.contains("without saying it was finished") == true)
        await room.coordinator.shutdown()
    }

    @Test func endingBecauseOfADenialStaysDone() async throws {
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in await session.finish("denied") }])
        let task = try await room.send("Work")
        #expect(try await room.coordinator.ended(task.id)?.state == .succeeded)
        await room.coordinator.shutdown()
    }

    // MARK: Saves that fail

    @Test func aFinishThatCannotBeSavedIsKeptAndReported() async throws {
        let gate = AsyncStream<Void>.makeStream()
        let room = try await ScriptedRoom([ScriptedAdapter { session, text in
            await session.say("All of it")
            if text.contains("Work") { for await _ in gate.stream { break } }
            await session.finish()
        }])
        let c = room.coordinator
        let events = await c.events()
        let warned = Task { for await event in events { if case .notSaved = event { return true } }; return false }
        let task = try await room.send("Work")
        #expect(try await eventually { try await c.messages(roomID: room.room.id).contains { $0.body == "All of it" } })
        try await c.store.setWritesFail(true)
        gate.continuation.yield()
        #expect(await warned.value)
        #expect(try await c.store.task(task.id)?.state == .running)
        try await c.store.setWritesFail(false)
        #expect(try await c.ended(task.id)?.state == .succeeded)
        #expect(try await c.messages(roomID: room.room.id).contains { $0.taskID == task.id && $0.body == "All of it" && $0.complete })
        #expect(try await c.ended(try await room.send("Next").id)?.state == .succeeded)
        await c.shutdown()
    }

    @Test func aDeletedTaskIsNotSavedForever() async throws {
        let gate = AsyncStream<Void>.makeStream()
        let room = try await ScriptedRoom([ScriptedAdapter { session, text in
            if text.contains("Work") { for await _ in gate.stream { break } }
            await session.finish()
        }])
        let c = room.coordinator
        let task = try await room.send("Work")
        #expect(try await eventually { try await c.store.task(task.id)?.state == .running })
        try await c.store.setWritesFail(true)
        gate.continuation.yield()
        try await Task.sleep(for: .milliseconds(400))
        try await c.store.deleteTaskAsWritesReturn(task.id)
        #expect(try await c.ended(try await room.send("Next").id)?.state == .succeeded)
        await c.shutdown()
    }

    @Test func stopEndsATaskThatNothingIsRunning() async throws {
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in await session.finish() }])
        let c = room.coordinator
        let left = TaskRecord(workspaceID: room.workspace.id, roomID: room.room.id, ownerAgentID: room.agents[0].id,
                              correlationID: "left", objective: "Left behind", state: .awaitingApproval)
        try await c.store.createTask(left, message: nil)
        try await c.stop(taskID: left.id)
        #expect(try await c.store.task(left.id)?.state == .cancelled)
        // Stopping something that already ended changes nothing.
        try await c.stop(taskID: left.id)
        await c.shutdown()
    }

    /// The agent's work in another room goes on when one room's session is given up on.
    @Test func givingUpOnATaskClosesOnlyItsOwnSession() async throws {
        let adapter = ScriptedAdapter(obeysCancel: false) { session, _ in await session.say("Busy"); await session.untilCancelled() }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let other = try await c.createRoom(workspaceID: room.workspace.id, title: "Other", agentIDs: [room.agents[0].id])
        let first = try await room.send("Work")
        let second = try await c.send("Work", roomID: other.id)[0]
        #expect(try await eventually { await adapter.agent.prompts.count == 2 })
        try await c.stop(taskID: first.id)
        #expect(try await c.ended(first.id, .seconds(20))?.state == .cancelled)
        #expect(try await c.store.task(second.id)?.state == .running)
        var closed = 0
        for session in await adapter.agent.sessions where await session.closed { closed += 1 }
        #expect(closed == 1)
        await c.shutdown()
    }
}

enum ScriptedSessionBehaviours {
    static let edit: ScriptedSession.Behaviour = { session, _ in
        let wrote = try await session.edit("a.txt", to: "written")
        await session.finish(wrote ? "end_turn" : "cancelled")
    }
}
