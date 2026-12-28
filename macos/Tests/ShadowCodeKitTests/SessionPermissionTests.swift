import Foundation
import Testing
@testable import ShadowCodeKit

/// No shell, network, or agent process. Record the policy delivered to each session.
private actor PolicySession: AgentSession {
    nonisolated let commands: Bool
    private(set) var isAlive = true
    private(set) var prompts = 0
    private(set) var delivered: [String] = []
    init(commands: Bool) { self.commands = commands }
    func prompt(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        prompts += 1
        delivered.append(text)
        return AsyncThrowingStream { stream in
            stream.yield(.text("Ready"))
            stream.yield(.finished(stopReason: "end_turn", inputTokens: 1, outputTokens: 1))
            stream.finish()
        }
    }
    func answer(permission requestID: String, optionID: String?, gate: AnswerGate) -> Bool { false }
    func cancel() {}
    func close() { isAlive = false }
}

private actor PolicyTrace {
    private(set) var sessions: [PolicySession] = []
    var grants: [Bool] { sessions.map(\.commands) }
    private var gate: CheckedContinuation<Void, Never>?
    private var hold = false
    func pause() { hold = true }
    func resume() {
        hold = false
        gate?.resume()
        gate = nil
    }
    func open(_ config: ConnectionConfig) async -> PolicySession {
        let session = PolicySession(commands: config.allowCommands)
        sessions.append(session)
        if hold { await withCheckedContinuation { gate = $0 } }
        return session
    }
}

private struct PolicyAdapter: AgentAdapter {
    let trace = PolicyTrace()
    let kind = AgentKind.hermes
    let role = ConnectionRole.agent
    let capabilities: AdapterCapabilities = [.streaming, .cancellation]
    let profile = FakeACPAdapter().profile
    func detect(home: URL) async -> Detection { await FakeACPAdapter().detect(home: home) }
    func explanation() -> AdapterExplanation { FakeACPAdapter().explanation() }
    func check(_ config: ConnectionConfig) async -> HealthCheck { Self.check }
    static let check = HealthCheck(outcome: .passed, summary: "ok", steps: [], reply: "ok", duration: .zero)
    func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        await trace.open(config)
    }
}

@Suite(.serialized) struct SessionPermissionTests {
    private func fixture(_ root: URL, _ adapter: PolicyAdapter) async throws -> (Coordinator, Room, AgentRecord) {
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")), secrets: MemorySecretStore(),
                                home: root, llamaServer: nil, adapters: [.hermes: adapter])
        _ = try await c.bootstrap()
        let w = try await c.addWorkspace(name: "Work", folder: project)
        let a = try await c.connect(kind: .hermes, name: "Writer", executable: Fixtures.fakeAgent,
                                    modelID: nil, agentID: "writer", check: PolicyAdapter.check)
        let room = try await c.createRoom(workspaceID: w.id, title: "Review", agentIDs: [a.id])
        try await c.setSetting("agents.allow_commands", "1")
        return (c, room, a)
    }

    @Test func discoveryCheckClosesItsSessionWithoutPrompting() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, _, _) = try await fixture(root, adapter)
        let result = await c.probeConnection(kind: .hermes, executable: Fixtures.fakeAgent, agentID: "discovery")
        #expect(result.outcome == .passed)
        #expect(result.summary == "Hermes responded to ShadowCode.")
        let sessions = await adapter.trace.sessions
        #expect(sessions.count == 1)
        for session in sessions {
            #expect(await session.prompts == 0)
            #expect(await !session.isAlive)
        }
        await c.shutdown()
    }

    private func turn(_ c: Coordinator, _ room: Room) async throws {
        let work = try await c.send("Review", roomID: room.id, mentions: room.agentIDs)
        let task = try #require(work.first)
        let done = try await eventually { try await c.store.task(task.id)?.state == .succeeded }
        try #require(done)
    }

    @Test func resumingRoomAfterAnEditOnlySendsTheVisibleVersion() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, _) = try await fixture(root, adapter)
        try await c.setPaused(true, roomID: room.id)
        let old = try #require(try await c.send("WITHDRAWN-72", roomID: room.id).first)
        let original = try #require(try await c.messages(roomID: room.id).first)
        let revised = try #require(try await c.editMessage(original.id, newText: "Reviewed version").first)
        let replacement = try #require(try await c.messages(roomID: room.id).first)
        try #require(revised.state == .paused && old.state == .paused && revised.branchID != old.branchID)
        try await c.setPaused(false, roomID: room.id)
        let done = try await eventually { try await c.store.task(revised.id)?.state == .succeeded }
        try #require(done)
        let untouched = try #require(try await c.store.task(old.id))
        #expect(untouched.state == .paused && untouched.dispatchedAt == nil)
        for session in await adapter.trace.sessions {
            let deliveries = await session.delivered
            #expect(deliveries.count == 1 && deliveries[0].contains("Reviewed version"))
            #expect(!deliveries.contains { $0.contains("WITHDRAWN-72") })
        }
        do {
            try await c.resume(taskID: old.id)
            Issue.record("Opened a paused task in a different version")
        } catch ShadowError.conflict { }
        try await c.showRevision(original.id)
        try await c.resume(taskID: old.id)
        let explicitlySent = try await eventually { try await c.store.task(old.id)?.state == .succeeded }
        #expect(explicitlySent)
        try await c.showRevision(replacement.id)
        #expect(try await c.messages(roomID: room.id).allSatisfy { !$0.body.contains("WITHDRAWN-72") })
        await c.shutdown()
    }

    @Test func retryInAPausedRoomWaitsForResume() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, _) = try await fixture(root, adapter)
        try await c.setPaused(true, roomID: room.id)
        let old = try #require(try await c.send("Cancelled", roomID: room.id).first)
        try await c.stop(taskID: old.id)
        let retried = try await c.retry(taskID: old.id)
        #expect(retried.state == .paused)
        let sent = try await eventually(.milliseconds(300)) { await !adapter.trace.sessions.isEmpty }
        #expect(!sent)
        let stored = try #require(try await c.store.task(retried.id))
        #expect(stored.state == .paused && stored.dispatchedAt == nil)
        try await c.setPaused(false, roomID: room.id)
        let done = try await eventually { try await c.store.task(retried.id)?.state == .succeeded }
        #expect(done)
        await c.shutdown()
    }

    @Test func anOldVersionCannotRetryIntoADifferentConversation() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, _) = try await fixture(root, adapter)
        try await c.setPaused(true, roomID: room.id)
        let old = try #require(try await c.send("Old request", roomID: room.id).first)
        try await c.stop(taskID: old.id)
        let original = try #require(try await c.messages(roomID: room.id).first)
        let revised = try #require(try await c.editMessage(original.id, newText: "Replacement").first)
        do {
            _ = try await c.retry(taskID: old.id)
            Issue.record("Retried an inactive version")
        } catch ShadowError.conflict { }
        let work = try await c.tasks(roomID: room.id)
        #expect(Set(work.map(\.id)) == [old.id, revised.id])
        await c.shutdown()
    }

    @Test func interruptedRecoveryLeavesEverySelectedTurnPaused() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, agent) = try await fixture(root, adapter)
        var ids: [String] = []
        for i in 1...5 {
            let turn = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: agent.id,
                                  correlationID: newID(), objective: "Review \(i)", state: .paused)
            try await c.store.createTask(turn, message: nil)
            ids.append(turn.id)
        }
        let selected = Set(ids.dropLast())
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.execute("""
            CREATE TRIGGER fail_resume BEFORE UPDATE OF state ON tasks
            WHEN NEW.state = 'queued' AND (SELECT count(*) FROM tasks WHERE state = 'queued') = 2
            BEGIN SELECT RAISE(ABORT, 'simulated third write failure'); END;
            """)
        await #expect(throws: (any Error).self) { _ = try await c.resumeHeld(selected) }
        let afterFailure = try await c.tasks(roomID: room.id)
        #expect(afterFailure.count == 5)
        #expect(afterFailure.allSatisfy { $0.state == .paused && $0.dispatchedAt == nil })
        #expect(await adapter.trace.sessions.isEmpty)
        try db.execute("DROP TRIGGER fail_resume")
        try await c.setPaused(true, roomID: room.id)
        #expect(try await c.resumeHeld(selected) == 0)
        #expect(await adapter.trace.sessions.isEmpty)
        await c.shutdown()
    }

    @Test func aDepartedParticipantCannotConsumeTheOriginalFailureOnRetry() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let (c, room, agent) = try await fixture(root, PolicyAdapter())
        let item = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: agent.id,
                              correlationID: newID(), objective: "Retry me", state: .failed)
        try await c.store.createTask(item, message: nil)
        try await c.setParticipant(false, agentID: agent.id, roomID: room.id)
        await #expect { _ = try await c.retry(taskID: item.id) } throws: {
            $0.localizedDescription.contains("no longer in this room")
        }
        #expect(try await c.store.task(item.id)?.needsAttention == true)
        #expect(try await c.tasks(roomID: room.id).map(\.id) == [item.id])
        await c.shutdown()
    }

    @Test func rejectionOfARetryKeepsTheOriginalInTheInbox() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let (c, room, agent) = try await fixture(root, PolicyAdapter())
        let item = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: agent.id,
                              correlationID: newID(), objective: "Failed test", state: .failed)
        try await c.store.createTask(item, message: nil)
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.execute("""
            CREATE TRIGGER fail_retry BEFORE INSERT ON tasks
            BEGIN SELECT RAISE(ABORT, 'refused retry'); END;
            """)
        await #expect(throws: (any Error).self) { _ = try await c.retry(taskID: item.id) }
        #expect(try await c.store.task(item.id)?.needsAttention == true)
        #expect(try await c.tasks(roomID: room.id).map(\.id) == [item.id])
        await c.shutdown()
    }

    @Test func busyQueueDropsDuplicateResumesAndDrainsInOrder() {
        var queue = TurnQueue()
        let first = TurnTicket(id: "active", transition: 1)
        let startsNow = queue.enqueue(first)
        let sameTurn = queue.enqueue(first)
        #expect(!sameTurn)
        #expect(startsNow)
        let ids = (0..<4096).map(String.init)
        for id in ids + ["active"] {
            let ticket = TurnTicket(id: id, transition: 2)
            let started = queue.enqueue(ticket)
            let duplicate = queue.enqueue(ticket)
            #expect(!started && !duplicate)
        }
        var order: [String] = []
        while let next = queue.advance() { order.append(next.id) }
        #expect(order == ids + ["active"])
        let reusable = queue.enqueue(TurnTicket(id: "new", transition: 3))
        #expect(reusable)
        #expect(queue.active?.id == "new")
    }

    @Test func switchingCannotMoveAnActiveTurnIntoAnotherVersion() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, _) = try await fixture(root, adapter)
        try await c.setPaused(true, roomID: room.id)
        let old = try #require(try await c.send("Hidden", roomID: room.id).first)
        let message = try #require(try await c.messages(roomID: room.id).first)
        let edited = try #require(try await c.editMessage(message.id, newText: "Active").first)
        await adapter.trace.pause()
        try await c.setPaused(false, roomID: room.id)
        try #require(try await eventually { await adapter.trace.sessions.count == 1 })
        await #expect(throws: ShadowError.self) { try await c.showTaskVersion(old.id) }
        #expect(try await c.store.room(room.id)?.activeBranchID == edited.branchID)
        #expect(try await c.resumeHeld([old.id, edited.id]) == 0)
        await adapter.trace.resume()
        try #require(try await eventually { try await c.store.task(edited.id)?.state == .succeeded })
        #expect(try await c.store.task(old.id)?.state == .paused)
        await c.shutdown()
    }

    @Test func nextTurnUsesChangedCommandPermission() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, _) = try await fixture(root, adapter)
        try await turn(c, room)
        try await turn(c, room)
        let first = try #require(await adapter.trace.sessions.first)
        #expect(await first.prompts == 2)
        try await c.setSetting("agents.allow_commands", "0")
        try await turn(c, room)
        #expect(await adapter.trace.grants == [true, false])
        #expect(await first.prompts == 2)
        #expect(await !first.isAlive)
        await c.shutdown()
    }

    @Test func lateAgentStartCannotOutliveShutdown() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, _) = try await fixture(root, adapter)
        await adapter.trace.pause()
        _ = try await c.send("Wait for start", roomID: room.id, mentions: room.agentIDs)
        let opened = try await eventually { await adapter.trace.sessions.count == 1 }
        try #require(opened)
        let session = try #require(await adapter.trace.sessions.first)
        // Quit now drains a launch before returning the library. Hold the
        // opener until it reaches that wait, then allow the late reply.
        let quit = Task { await c.shutdown() }
        let draining = try? await eventually { await c.isDrainingSessions }
        let stillOpening = await session.isAlive
        await adapter.trace.resume()
        await quit.value
        #expect(draining == true)
        #expect(stillOpening)
        #expect(await !session.isAlive)
        #expect(await session.prompts == 0)
        await session.close()
    }

    @Test func stopDuringAgentLaunchDoesNotDeliverAPrompt() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, _) = try await fixture(root, adapter)
        await adapter.trace.pause()
        let work = try await c.send("Stop before prompt", roomID: room.id, mentions: room.agentIDs)
        let id = try #require(work.first?.id)
        let opened = try await eventually { await adapter.trace.sessions.count == 1 }
        try #require(opened)
        let session = try #require(await adapter.trace.sessions.first)
        try await c.stop(taskID: id)
        await adapter.trace.resume()
        let cancelled = try await eventually(.seconds(2)) { try await c.store.task(id)?.state == .cancelled }
        #expect(cancelled)
        #expect(await session.prompts == 0)
        await c.shutdown()
    }

    @Test(arguments: [false, true])
    func reducedAccessDuringLaunchRequiresReview(_ readOnly: Bool) async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, agent) = try await fixture(root, adapter)
        await adapter.trace.pause()
        let work = try await c.send("Wait for permission check", roomID: room.id, mentions: room.agentIDs)
        let id = try #require(work.first?.id)
        let opened = try await eventually { await adapter.trace.sessions.count == 1 }
        try #require(opened)
        let first = try #require(await adapter.trace.sessions.first)
        if readOnly {
            var revised = agent
            revised.autonomy = .readOnly
            _ = try await c.updateAgent(revised)
        } else {
            try await c.setSetting("agents.allow_commands", "0")
        }
        await adapter.trace.resume()
        let settled = try await eventually { try await c.store.task(id)?.state.isTerminal == true }
        try #require(settled)
        #expect(try await c.store.task(id)?.state == .failed)
        #expect(await first.prompts == 0)
        try await turn(c, room)
        #expect(await adapter.trace.grants == [true, false])
        #expect(await !first.isAlive)
        await c.shutdown()
    }
}

private extension PolicyTrace {
    func clearAfterEnd() async throws {
        for item in sessions {
            guard !(await item.isAlive) else { throw ShadowError.conflict("Idle test session retained after delete") }
        }
        sessions.removeAll(keepingCapacity: true)
    }
}

extension SessionPermissionTests {
    /// One coordinator for the entire run. No shell, network, login account or installed agents.
    /// Keep the sample size fixed and release the fixture's closed sessions between rooms.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_SESSION_SECONDS"] != nil),
          .timeLimit(.minutes(780)))
    func keepOneCoordinatorAliveAcrossRooms() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, initial, _) = try await fixture(root, adapter)
        let env = ProcessInfo.processInfo.environment
        let seconds = try #require(env["SHADOWCODE_SESSION_SECONDS"].flatMap(Int.init))
        try #require((1...43_200).contains(seconds))
        let pause = seconds >= 600 ? 1800 : 0
        let start = ProcessInfo.processInfo.systemUptime
        let tracePhases = env["SHADOWCODE_SESSION_PHASES"] == "1"
        func mark() -> TimeInterval { tracePhases ? ProcessInfo.processInfo.systemUptime : 0 }
        var index = 0
        var turns = 0, undo = 0
        let began = ContinuousClock.now
        var durations = [Double]()
        repeat {
            let begin = ProcessInfo.processInfo.systemUptime
            let room: Room
            if index == 0 { room = initial }
            else { room = try await c.createRoom(workspaceID: initial.workspaceID, title: "Cycle \(index)", agentIDs: initial.agentIDs) }
            let first = index.isMultiple(of: 2)
            try await c.setSetting("agents.allow_commands", first ? "1" : "0")
            let ready = mark()
            if first {
                try await c.setPaused(true, roomID: room.id)
                let a = try #require(try await c.send("First \(index)", roomID: room.id).first)
                let b = try #require(try await c.send("Second \(index)", roomID: room.id).first)
                try #require(a.state == .paused && b.state == .paused)
                try await c.setPaused(false, roomID: room.id)
                let done = try await eventually { try await c.store.task(b.id)?.state == .succeeded }
                try #require(done)
                let session = try #require(await adapter.trace.sessions.first)
                let deliveries = await session.delivered
                try #require(deliveries.count == 2 && deliveries[0].contains("First \(index)") &&
                             deliveries[1].contains("Second \(index)"))
            } else {
                try await turn(c, room)
                try await turn(c, room)
            }
            let paired = mark()
            try await c.setSetting("agents.allow_commands", first ? "0" : "1")
            try await turn(c, room)
            guard await adapter.trace.grants == [first, !first] else { throw ShadowError.conflict("Unexpected grant at \(index)") }
            let sessions = await adapter.trace.sessions
            guard await sessions[0].prompts == 2, await sessions[1].prompts == 1 else { throw ShadowError.conflict("Unexpected delivery") }
            let changed = mark()
            turns += 3
            let body = "cycle \(index) " + String(repeating: "éか x", count: index.isMultiple(of: 30) ? 18724 : 230)
            guard try await c.saveDraft(Draft(roomID: room.id, body: body)),
                  try await c.draft(roomID: room.id)?.body.utf8.elementsEqual(body.utf8) == true else {
                throw ShadowError.conflict("Draft round trip at \(index)")
            }
            let drafted = mark()
            let messages = try await c.messages(roomID: room.id)
            guard messages.count >= 6 else { throw ShadowError.conflict("Missing transcript") }
            let data = try await c.exportRoom(room.id, format: .json)
            guard !data.isEmpty else { throw ShadowError.conflict("Empty export") }
            let exported = mark()
            try await c.deleteRoom(room.id)
            if index.isMultiple(of: 4) {
                guard try await c.undoDeleteRoom(room.id), try await c.draft(roomID: room.id)?.body == body,
                      try await c.messages(roomID: room.id).count == messages.count else {
                    throw ShadowError.conflict("Undo mismatch")
                }
                try await c.deleteRoom(room.id)
                undo += 1
            }
            guard try await c.rooms().isEmpty else { throw ShadowError.conflict("Room visible after deletion") }
            try await adapter.trace.clearAfterEnd()
            index += 1
            let end = ProcessInfo.processInfo.systemUptime
            if tracePhases {
                // One record after timing. Never log a draft, path or agent output.
                // Uptime lets simultaneous synthetic processes compare intervals.
                print(String(format: "LIFE-PHASE round=%d start=%.6f setup=%.3f pair=%.3f policy=%.3f draft=%.3f export=%.3f cleanup=%.3f total=%.3f",
                    index, begin, (ready - begin) * 1000, (paired - ready) * 1000, (changed - paired) * 1000,
                    (drafted - changed) * 1000, (exported - drafted) * 1000, (end - exported) * 1000, (end - begin) * 1000))
            }
            durations.append(end - begin)
            if index <= 2 || index.isMultiple(of: 10) || end-start >= Double(seconds) {
                durations.sort()
                print(String(format: "LIFE round=%d t=%.2f turns=%d undo=%d footprintMB=%.3f descriptors=%d p50=%.2fms max=%.2fms",
                      index, end - start, turns, undo, Double(SystemMemory.ownFootprint) / 1_048_576, EnduranceTests.openFiles,
                      durations[durations.count / 2] * 1000, (durations.last ?? 0) * 1000))
                durations.removeAll(keepingCapacity: true)
            }
            if pause > 0 { try await Task.sleep(for: .milliseconds(pause)) }
        } while ContinuousClock.now - began < .seconds(seconds)
        await c.purgeDeletedRooms(everything: true)
        let gone = try await c.store.room(initial.id)
        #expect(gone == nil)
        await c.shutdown()
        print("LIFE completed rooms=\(index) turns=\(turns) undo=\(undo)")
    }
}

extension SessionPermissionTests {
    /// A single Resume joins the back of the live queue. A slow first turn
    /// must not let a previous place in line survive.
    @Test(arguments: [false, true])
    func individuallyResumedTurnsGoLastWhileTheAgentIsStillStarting(bulk: Bool) async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let adapter = PolicyAdapter()
        let (c, room, _) = try await fixture(root, adapter)
        await adapter.trace.pause()
        let labels = ["Q-001", "Q-002", "Q-003", "Q-004"]
        do {
            var tasks: [TaskRecord] = []
            for text in labels {
                let result = try await c.send(text, roomID: room.id)
                tasks.append(try #require(result.first))
            }
            try #require(try await eventually { await adapter.trace.sessions.count == 1 })
            try await c.pause(taskID: tasks[1].id)
            try await c.pause(taskID: tasks[2].id)
            if bulk {
                let count = try await c.resumeHeld([tasks[2].id, tasks[1].id])
                #expect(count == 2)
            } else {
                try await c.resume(taskID: tasks[2].id)
                try await c.resume(taskID: tasks[1].id)
            }
        } catch {
            await adapter.trace.resume()
            await c.shutdown()
            throw error
        }
        await adapter.trace.resume()
        let settled = try await eventually {
            let rows = try await c.tasks(roomID: room.id)
            return rows.count == 4 && rows.allSatisfy { $0.state == .succeeded }
        }
        var delivered: [String] = []
        for session in await adapter.trace.sessions {
            for prompt in await session.delivered {
                delivered.append(labels.first { prompt.hasSuffix($0) } ?? "unrecognized")
            }
        }
        await c.shutdown()
        #expect(settled)
        let suffix = bulk ? ["Q-002", "Q-003"] : ["Q-003", "Q-002"]
        #expect(delivered == ["Q-001", "Q-004"] + suffix)
    }

    @Test func delayedDispatchCannotClaimAResumedTurn() async throws {
        let root = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let (c, room, agent) = try await fixture(root, PolicyAdapter())
        try await c.setPaused(true, roomID: room.id)
        let held = try #require(try await c.send("Wait", roomID: room.id).first)
        let old = try #require(try await c.store.resumeTask(held.id))
        try await c.pause(taskID: held.id)
        let current = try #require(try await c.store.resumeTask(held.id))
        let stale = try await c.store.beginTurn(old.task, ticket: old.ticket, agentName: agent.name)
        #expect(!stale)
        #expect(try await c.store.task(held.id)?.dispatchedAt == nil)
        let fresh = try await c.store.beginTurn(current.task, ticket: current.ticket, agentName: agent.name)
        #expect(fresh)
        let duplicate = try await c.store.beginTurn(current.task, ticket: current.ticket, agentName: agent.name)
        #expect(!duplicate)
        await c.shutdown()
    }

    @Test func rapidResumesKeepOnlyTheLastPlaceInLine() {
        var queue = TurnQueue()
        _ = queue.enqueue(TurnTicket(id: "first", transition: 1))
        for i in 2...10_000 {
            _ = queue.enqueue(TurnTicket(id: "waiting", transition: Int64(i)))
            if i == 500 { _ = queue.enqueue(TurnTicket(id: "other", transition: 501)) }
        }
        // A delayed callback for an older admission must not displace a newer one.
        _ = queue.enqueue(TurnTicket(id: "waiting", transition: 2))
        let drained = [queue.advance(), queue.advance(), queue.advance()]
        #expect(drained == [TurnTicket(id: "other", transition: 501),
                            TurnTicket(id: "waiting", transition: 10_000), nil])
    }
}
