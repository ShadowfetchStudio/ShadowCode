import Foundation
import Testing
@testable import ShadowCodeKit

/// The parts of the coordinator that the adapters and the interface build on.
@Suite(.serialized, .timeLimit(.minutes(2))) struct CoordinatorHandoffTests {
    static let passed = ScriptedRoom.passed

    // MARK: Withdrawn questions (SC-070, SC-023)

    @Test func aWithdrawnQuestionTakesItsCardDownAndIsNeverRecordedAsApproved() async throws {
        let adapter = ScriptedAdapter { session, _ in
            var ask = PermissionAsk.command("ls")
            ask.requestID = "7"
            let answer = await session.ask(ask)
            await session.say("answer:\(answer ?? "none")")
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let task = try await room.send("Go")
        let card = try #require(try await c.card(for: task.id))
        let session = try #require(await adapter.agent.sessions.first)
        await session.withdraw("7")
        #expect(try await c.ended(task.id)?.state == .succeeded)
        #expect(try await c.store.approvals(taskID: task.id).map(\.state) == [.expired])
        await #expect(throws: ShadowError.self) { try await c.decide(approvalID: card.id, optionID: "allow") }
        #expect(await session.answers == ["deny"], "the agent is answered once")
        await c.shutdown()
    }

    @Test func aWithdrawalAfterTheAnswerChangesNothing() async throws {
        let adapter = ScriptedAdapter { session, _ in
            for id in ["1", "2"] {
                var ask = PermissionAsk.command("echo \(id)")
                ask.requestID = id
                _ = await session.ask(ask)
                await session.withdraw(id)
            }
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let task = try await room.send("Go")
        for _ in 0..<2 {
            let card = try #require(try await c.card(for: task.id))
            try await c.decide(approvalID: card.id, optionID: "allow")
        }
        #expect(try await c.ended(task.id)?.state == .succeeded)
        #expect(try await c.store.approvals(taskID: task.id).map(\.state) == [.approved, .approved])
        await c.shutdown()
    }

    /// SC-108: the library refuses to save just as a card expires or is withdrawn. The agent is still told no.
    @Test(arguments: [true, false])
    func anEndedCardThatCannotBeSavedStillAnswersTheAgent(expires: Bool) async throws {
        let more = AsyncStream<Void>.makeStream()
        let adapter = ScriptedAdapter { session, _ in
            var ask = PermissionAsk.command("ls"); ask.requestID = "7"
            _ = await session.ask(ask)
            for await _ in more.stream { break }
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        if expires { await c.setApprovalExpiryOverride(.seconds(2)) }
        let task = try await room.send("Go")
        let card = try #require(try await c.card(for: task.id))
        let session = try #require(await adapter.agent.sessions.first)
        try await c.store.setWritesFail(true)
        if !expires { await session.withdraw("7") }
        #expect(try await eventually { await session.answers == ["deny"] })
        try await c.store.setWritesFail(false)
        await #expect(throws: ShadowError.self) { try await c.decide(approvalID: card.id, optionID: "allow") }
        more.continuation.yield()
        #expect(try await c.ended(task.id)?.state == .succeeded)
        #expect(try await c.store.approvals(taskID: task.id).map(\.state) == [.expired])
        #expect(await session.answers == ["deny"])
        await c.shutdown()
    }

    /// SC-108: the library recovers at once and the person keeps pressing Approve.
    @Test func aRequestTheAgentWasRefusedIsNeverRecordedAsApproved() async throws {
        let adapter = ScriptedAdapter { session, _ in
            var ask = PermissionAsk.command("ls"); ask.requestID = "7"
            _ = await session.ask(ask)
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        for round in 0..<40 {
            let task = try await room.send("Go")
            let card = try #require(try await c.card(for: task.id))
            let session = try #require(await adapter.agent.sessions.first)
            try await c.store.setWritesFail(true)
            let approve = Task {
                while !Task.isCancelled {
                    if (try? await c.decide(approvalID: card.id, optionID: "allow")) != nil { return true }
                    await Task.yield()
                }
                return false
            }
            let withdraw = Task { round.isMultiple(of: 2) ? await session.withdraw("7") : await c.expire(card.id) }
            try await Task.sleep(for: .microseconds(round * 20))
            try await c.store.setWritesFail(false)
            await withdraw.value
            #expect(try await c.ended(task.id)?.state == .succeeded)
            approve.cancel()
            let approved = await approve.value
            let heard = await session.answers.last == "allow"
            let recorded = try await c.store.approvals(taskID: task.id).map(\.state) == [.approved]
            #expect(recorded == heard && approved == heard, "round \(round): recorded \(recorded), told \(approved), agent heard \(heard)")
        }
        await c.shutdown()
    }

    /// SC-108: the next question comes before the last one's end could be saved.
    @Test func aQuestionRightAfterAnUnsavedEndingStillGetsItsCard() async throws {
        let more = AsyncStream<Void>.makeStream()
        let adapter = ScriptedAdapter { session, _ in
            var ask = PermissionAsk.command("ls"); ask.requestID = "7"
            _ = await session.ask(ask)
            for await _ in more.stream { break }
            _ = await session.ask(.command("make"))
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let task = try await room.send("Go")
        let first = try #require(try await c.card(for: task.id))
        let session = try #require(await adapter.agent.sessions.first)
        try await c.store.setWritesFail(true)
        await session.withdraw("7")
        #expect(try await eventually { await session.answers == ["deny"] })
        // Long enough for the pause between two tries to be well over the time the next card needs.
        try await Task.sleep(for: .milliseconds(2_200))
        try await c.store.setWritesFail(false)
        more.continuation.yield()
        var second: ApprovalRequest?
        _ = try await eventually(.seconds(3)) {
            second = try await c.store.approvals(taskID: task.id).first { $0.state == .pending && $0.id != first.id }
            return second != nil
        }
        let card = try #require(second, "the second question was refused without a card")
        #expect(try await c.store.task(task.id)?.state == .awaitingApproval)
        try await c.decide(approvalID: card.id, optionID: "allow")
        #expect(try await c.ended(task.id)?.state == .succeeded)
        #expect(Set(try await c.store.approvals(taskID: task.id).map(\.state)) == [.expired, .approved])
        #expect(await session.answers == ["deny", "allow"])
        await c.shutdown()
    }

    /// Request IDs are unique only inside one agent's session.
    @Test func aWithdrawalOnlyReachesItsOwnSessionsCard() async throws {
        let first = ScriptedAdapter { session, _ in
            var ask = PermissionAsk.command("ls"); ask.requestID = "1"
            _ = await session.ask(ask); await session.finish()
        }
        let second = ScriptedAdapter(kind: .opencode, behaviour: first.behaviour)
        let room = try await ScriptedRoom([first, second])
        let c = room.coordinator
        let tasks = try await c.send("Go", roomID: room.room.id)
        for task in tasks { _ = try #require(try await c.card(for: task.id)) }
        await first.agent.sessions[0].withdraw("1")
        let mine = try #require(tasks.first { $0.ownerAgentID == room.agents[0].id })
        let other = try #require(tasks.first { $0.ownerAgentID == room.agents[1].id })
        #expect(try await c.ended(mine.id) != nil)
        #expect(try await c.store.approvals(taskID: other.id).map(\.state) == [.pending])
        await c.shutdown()
    }

    @Test func aQuestionWithdrawnBeforeItsCardOpensShowsNoCard() async throws {
        let adapter = ScriptedAdapter { session, _ in
            var ask = PermissionAsk.command("ls"); ask.requestID = "early"
            await session.withdraw("early")
            let answer = await session.ask(ask)
            await session.say("answer:\(answer ?? "none")")
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let task = try await room.send("Go")
        #expect(try await room.coordinator.ended(task.id)?.resultSummary == "answer:deny")
        #expect(try await room.coordinator.store.approvals(taskID: task.id).isEmpty)
        await room.coordinator.shutdown()
    }

    // MARK: Live text (SC-020)

    @Test func theLiveTextIsShownOnlyWhileTheCardWaitsAndNeverStored() async throws {
        let command = "BUILD_TOKEN=$(./scripts/anything.sh) make"
        let adapter = ScriptedAdapter { session, _ in
            var ask = PermissionAsk.command(Redactor.redact(command))
            ask.liveDetail = LiveDetail(text: "$ " + command)
            ask.title = command
            _ = await session.ask(ask)
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let task = try await room.send("Go")
        let card = try #require(try await c.card(for: task.id))
        #expect(card.detail.contains(Redactor.placeholder) && !card.detail.contains("anything.sh"))
        let live = await c.liveApproval(card)
        #expect(live.detail == LiveDetail(text: "$ " + command) && live.denyOnlyReason == nil)
        #expect(live.title == command && !card.title.contains("anything.sh"))
        try await c.decide(approvalID: card.id, optionID: "allow")
        _ = try await c.ended(task.id)
        #expect(await c.liveApproval(card).detail == nil)
        #expect(await c.liveApproval(card).title == nil)
        #expect(try await c.activityLog().allSatisfy { !$0.text.contains("anything.sh") })
        for suffix in ["", "-wal"] {
            let data = (try? Data(contentsOf: URL(fileURLWithPath: c.paths.database.path + suffix))) ?? Data()
            #expect(data.range(of: Data("anything.sh".utf8)) == nil)
        }
        await c.shutdown()
    }

    @Test(arguments: [true, false])
    func aCommandThatCannotBeShownInFullCanOnlyBeDenied(cut: Bool) async throws {
        let adapter = ScriptedAdapter { session, _ in
            var ask = PermissionAsk.command(cut ? "echo long" : "BUILD_TOKEN=\(Redactor.placeholder) make")
            if cut { ask.liveDetail = LiveDetail(text: "$ echo lo", isComplete: false) }
            _ = await session.ask(ask)
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let task = try await room.send("Go")
        let card = try #require(try await c.card(for: task.id))
        #expect(await c.liveApproval(card).denyOnlyReason != nil)
        await #expect(throws: ShadowError.self) { try await c.decide(approvalID: card.id, optionID: "allow") }
        #expect(try await c.store.pendingApproval(card.id) != nil)
        try await c.decide(approvalID: card.id, optionID: "deny")
        #expect(try await c.ended(task.id) != nil)
        await c.shutdown()
    }

    // MARK: SC-066

    @Test func aStandingPermissionIsNeverSent() async throws {
        let options = [ApprovalOption(id: "always", kind: "allow_always", name: "Always"),
                       ApprovalOption(id: "deny", kind: "reject_once", name: "Deny")]
        let adapter = ScriptedAdapter { session, _ in
            _ = await session.ask(.command("ls", options: options))
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let task = try await room.send("Go")
        let card = try #require(try await c.card(for: task.id))
        #expect(await c.liveApproval(card).denyOnlyReason?.contains("standing permission") == true)
        await #expect(throws: ShadowError.self) { try await c.decide(approvalID: card.id, optionID: "always") }
        #expect(await adapter.agent.sessions[0].answers.isEmpty)
        try await c.decide(approvalID: card.id, optionID: "deny")
        #expect(try await c.ended(task.id) != nil)
        #expect(await adapter.agent.sessions[0].answers == ["deny"])
        await c.shutdown()
    }

    // MARK: Agent state and Check Again (SC-039)

    /// An agent whose program is a real file the test can move, found again by `detect`.
    private struct MovableAdapter: AgentAdapter {
        let inner = ScriptedAdapter { session, text in
            await session.say(text.contains(ConnectionCheck.phrase) ? ConnectionCheck.phrase : "ok")
            await session.finish()
        }
        let found: URL
        var kind: AgentKind { inner.kind }
        var role: ConnectionRole { inner.role }
        var capabilities: AdapterCapabilities { inner.capabilities }
        var profile: AdapterProfile { inner.profile }
        func detect(home: URL) async -> Detection {
            FileManager.default.isExecutableFile(atPath: found.path) ? Detection(state: .ready, executable: found) : Detection(state: .notInstalled)
        }
        func explanation() -> AdapterExplanation { inner.explanation() }
        func check(_ config: ConnectionConfig) async -> HealthCheck { await ConnectionCheck.run(adapter: self, config: config) }
        func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
            guard FileManager.default.isExecutableFile(atPath: config.executable.path) else {
                throw ShadowError.unavailable(reason: "agent isn't installed at \(config.executable.path).", nextStep: nil)
            }
            return try await inner.openSession(config, workingDirectory: workingDirectory)
        }
    }

    @Test func anAgentWhoseProgramMovedNeedsAttentionUntilCheckAgainFindsIt() async throws {
        let root = temporaryDirectory()
        let old = root.appendingPathComponent("bin/agent"), new = root.appendingPathComponent("elsewhere/agent")
        for url in [old, new] { try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true) }
        try Data("#!/bin/sh\n".utf8).write(to: old)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: old.path)
        let c = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(), home: root,
                                llamaServer: nil, adapters: [.hermes: MovableAdapter(found: new)])
        _ = try await c.bootstrap()
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let workspace = try await c.addWorkspace(name: "P", folder: project)
        var agent = try await c.connect(kind: .hermes, name: "Ada", executable: old, modelID: nil, agentID: "ada", check: Self.passed)
        agent.role = "Reviewer"
        agent = try await c.updateAgent(agent)
        let connected = agent.lastCheckAt
        let room = try await c.createRoom(workspaceID: workspace.id, title: "R", agentIDs: [agent.id])
        try FileManager.default.moveItem(at: old, to: root.appendingPathComponent("bin/gone"))

        let failed = try #require(try await c.ended(try await c.send("Hello", roomID: room.id)[0].id))
        #expect(failed.state == .failed && failed.failureReason?.contains("Check Again") == true, "\(failed.failureReason ?? "none")")
        var stored = try #require(try await c.agents().first)
        #expect(stored.state == .needsAttention && stored.lastCheckSummary.contains(old.path) && stored.lastCheckAt == connected)

        // Still missing: the check fails, says so and keeps everything else.
        #expect(try await c.checkAgent(agent.id).outcome == .failed)
        stored = try #require(try await c.agents().first)
        #expect(stored.state == .needsAttention && stored.executablePath == old.path && stored.lastCheckAt == connected)

        try FileManager.default.moveItem(at: root.appendingPathComponent("bin/gone"), to: new)
        #expect(try await c.checkAgent(agent.id).outcome == .passed)
        stored = try #require(try await c.agents().first)
        #expect(stored.state == .connected && stored.executablePath == new.path && stored.role == "Reviewer" && stored.name == "Ada")
        #expect(try await c.ended(try await c.send("Hello", roomID: room.id)[0].id)?.state == .succeeded)
        await c.shutdown()
    }

    @Test func aWorkingAgentIsNotChecked() async throws {
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in await session.untilCancelled(); await session.finish("cancelled") }])
        let task = try await room.send("Work")
        try #require(try await eventually { try await room.coordinator.store.task(task.id)?.state == .running })
        await #expect(throws: ShadowError.self) { try await room.coordinator.checkAgent(room.agents[0].id) }
        #expect(try await room.coordinator.store.task(task.id)?.state == .running)
        await room.coordinator.shutdown()
    }

    // MARK: Removal (SC-068, SC-040)

    @Test func removingAnAgentDeletesItsFolderOnlyWhenAsked() async throws {
        let scripted = ScriptedAdapter { session, _ in await session.finish() }
        let room = try await ScriptedRoom([scripted, ScriptedAdapter(kind: .opencode, behaviour: scripted.behaviour)])
        let c = room.coordinator
        for agent in room.agents {
            try FileManager.default.createDirectory(at: c.paths.agentProfile(agent.id), withIntermediateDirectories: true)
            try Data("private".utf8).write(to: c.paths.agentProfile(agent.id).appendingPathComponent("state"))
        }
        try await c.removeAgent(room.agents[0].id)
        #expect(FileManager.default.fileExists(atPath: c.paths.agentProfile(room.agents[0].id).path))
        try await c.removeAgent(room.agents[1].id, deletingFolder: true)
        #expect(!FileManager.default.fileExists(atPath: c.paths.agentProfile(room.agents[1].id).path))
        #expect(FileManager.default.fileExists(atPath: c.paths.agents.path))
        #expect(FileManager.default.fileExists(atPath: c.paths.agentProfile(room.agents[0].id).path))
        await c.shutdown()
    }

    @Test func removingAProjectKeepsItsFolderAndIsRefusedDuringWork() async throws {
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in await session.untilCancelled(); await session.finish("cancelled") }])
        let c = room.coordinator
        try Data("mine".utf8).write(to: room.file("keep.txt"))
        _ = try await c.saveMemory(MemoryRecord(workspaceID: room.workspace.id, agentID: nil, kind: .observation, title: "Note", body: "Body",
                                                source: "Test", confidence: .medium, reviewState: .needsReview))
        let task = try await room.send("Work")
        try #require(try await eventually { try await c.store.task(task.id)?.state == .running })
        #expect(try await c.workspaceContents(room.workspace.id) == .init(rooms: 1, memories: 1, activeTasks: 1))
        await #expect(throws: ShadowError.self) { try await c.removeWorkspace(room.workspace.id) }
        #expect(try await c.workspaces().count == 1)
        try await c.stop(taskID: task.id)
        #expect(try await c.ended(task.id)?.state == .cancelled)
        try await c.removeWorkspace(room.workspace.id)
        #expect(try await c.workspaces().isEmpty)
        #expect(try await c.rooms().isEmpty)
        #expect(try await c.memories(workspaceID: room.workspace.id).isEmpty)
        #expect(room.text("keep.txt") == "mine")
        await c.shutdown()
    }
}
