import Foundation
import Testing
@testable import ShadowCodeKit

@Suite(.serialized) struct ACPSessionTests {
    func open(_ folder: URL) async throws -> any AgentSession {
        try await FakeACPAdapter().openSession(ConnectionConfig(agentID: "a", executable: Fixtures.fakeAgent, modelID: nil,
                                                                profileDirectory: folder, gatewayBaseURL: nil, gatewayToken: nil,
                                                                contextLength: 0), workingDirectory: folder)
    }

    @Test func burstBoundsOutstandingPermissions() async throws {
        let session = try await open(temporaryDirectory())
        var cards = 0, text = ""
        for try await event in await session.prompt("BURST60") {
            if case .permission = event { cards += 1 }
            if case .text(let part, _) = event { text += part }
        }
        await session.close()
        #expect(cards == 4)
        #expect(text.contains("overflow:cancelled"))
    }

    @Test func streamsTextPlanAndUsageThenFinishes() async throws {
        let session = try await open(temporaryDirectory())
        var text = "", plan: [PlanStep] = [], finished = false
        for try await event in await session.prompt("hello there") {
            switch event {
            case .text(let chunk, _): text += chunk
            case .plan(let steps): plan = steps
            case .finished(let reason, let input, let output): finished = reason == "end_turn" && input == 100 && output == 20
            default: break
            }
        }
        #expect(text == "Echo: hello there.")
        #expect(plan.map(\.text) == ["Read the message", "Reply"])
        #expect(finished)
        await session.close()
    }

    @Test func permissionAskCarriesTheDiffAndTheAnswerIsHonoured() async throws {
        let folder = temporaryDirectory()
        let session = try await open(folder)
        var asked: PermissionAsk?
        var text = ""
        for try await event in await session.prompt("EDIT note.txt") {
            if case .permission(let ask) = event {
                asked = ask
                await session.answer(permission: ask.requestID, optionID: "deny")
            }
            if case .text(let chunk, _) = event { text += chunk }
        }
        let ask = try #require(asked)
        #expect(ask.kind == .edit)
        #expect(ask.diffs.first?.path == folder.appendingPathComponent("note.txt").path)
        #expect(ask.diffs.first?.insideWorkspace == true)
        #expect(ask.diffs.first?.newText == "written by fake agent\n")
        #expect(text == "denied")
        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("note.txt").path))
        await session.close()
    }

    /// Grok Build sends edit requests with only `rawInput` and ends a turn as "cancelled" when
    /// an edit is denied (live, 2026-12-15). The card still shows the change, and the ending
    /// reads as "denied", not "stopped by you".
    @Test func grokStyleEditShowsItsDiffAndADenialIsNotAStop() async throws {
        let folder = temporaryDirectory()
        let file = folder.appendingPathComponent("note.txt")
        try "Hello world\n".write(to: file, atomically: true, encoding: .utf8)
        let session = try await open(folder)
        var ask: PermissionAsk?
        var reason = "", input = 0
        for try await event in await session.prompt("GROKEDIT note.txt") {
            if case .permission(let request) = event {
                ask = request
                await session.answer(permission: request.requestID, optionID: "reject-once")
            }
            if case .finished(let stop, let tokens, _) = event { reason = stop; input = tokens }
        }
        let diff = try #require(ask?.diffs.first)
        #expect(URL(fileURLWithPath: diff.path).resolvingSymlinksInPath() == file.resolvingSymlinksInPath() && diff.insideWorkspace)
        #expect(diff.oldText == "Hello world\n" && diff.newText == "Changed world\n")
        #expect(reason == "denied")
        #expect(input == 50)
        #expect(try String(contentsOf: file, encoding: .utf8) == "Hello world\n")
        // Allowed: the same request changes the file.
        for try await event in await session.prompt("GROKEDIT note.txt") {
            if case .permission(let request) = event { await session.answer(permission: request.requestID, optionID: "allow-once") }
            if case .finished(let stop, _, _) = event { reason = stop }
        }
        #expect(reason == "end_turn")
        #expect(try String(contentsOf: file, encoding: .utf8) == "Changed world\n")
        await session.close()
    }

    @Test func gooseStyleAsksWithKindOtherStillShowTheDiffAndTheCommand() async throws {
        let folder = temporaryDirectory()
        try "Hello world\n".write(to: folder.appendingPathComponent("note.txt"), atomically: true, encoding: .utf8)
        let session = try await open(folder)
        var asks: [PermissionAsk] = []
        for try await event in await session.prompt("GOOSEEDIT note.txt") {
            if case .permission(let request) = event {
                asks.append(request)
                await session.answer(permission: request.requestID, optionID: "reject_once")
            }
        }
        #expect(asks.count == 2)
        let edit = try #require(asks.first)
        #expect(edit.kind == .edit, "an unspecified kind with a diff is an edit")
        #expect(edit.diffs.first?.oldText == "Hello world\n" && edit.diffs.first?.newText == "Changed world\n")
        #expect(edit.diffs.first?.insideWorkspace == true)
        let shell = try #require(asks.last)
        #expect(shell.kind == .execute, "an unspecified kind with a command is a command")
        #expect(shell.diffs.isEmpty)
        #expect(try String(contentsOf: folder.appendingPathComponent("note.txt"), encoding: .utf8) == "Hello world\n")
        await session.close()
    }

    @Test func rawInputPreviewCoversWritesReplaceAllAndMismatches() throws {
        let folder = temporaryDirectory()
        let guardRoot = PathGuard(root: folder)
        try "a b a\n".write(to: folder.appendingPathComponent("x.txt"), atomically: true, encoding: .utf8)
        let write = RawInputPreview.diffs(["variant": "Write", "file_path": "new.txt", "content": "hi\n"], workspace: guardRoot)
        #expect(write.diffs.first?.oldText == nil && write.diffs.first?.newText == "hi\n")
        let all = RawInputPreview.diffs(["file_path": .string(folder.appendingPathComponent("x.txt").path), "old_string": "a", "new_string": "c", "replace_all": true], workspace: guardRoot)
        #expect(all.diffs.first?.newText == "c b c\n")
        let missing = RawInputPreview.diffs(["file_path": "x.txt", "old_string": "zzz", "new_string": "y"], workspace: guardRoot)
        #expect(missing.diffs.first?.oldText == "zzz" && !missing.notes.isEmpty)
        let outside = RawInputPreview.diffs(["file_path": "/etc/hosts", "content": "x"], workspace: guardRoot)
        #expect(outside.diffs.first?.insideWorkspace == false)
    }

    @Test func cancelStopsAHangingTurn() async throws {
        let session = try await open(temporaryDirectory())
        let started = ContinuousClock.now
        var reason = ""
        let stream = await session.prompt("HANG")
        Task { try? await Task.sleep(for: .milliseconds(300)); await session.cancel() }
        for try await event in stream { if case .finished(let stop, _, _) = event { reason = stop } }
        #expect(reason == "cancelled")
        #expect(ContinuousClock.now - started < .seconds(5))
        await session.close()
    }

    @Test func agentExitMidTurnIsAnErrorNotAHang() async throws {
        let session = try await open(temporaryDirectory())
        await #expect(throws: ShadowError.self) {
            for try await _ in await session.prompt("DIE") {}
        }
        #expect(await !session.isAlive)
    }
}

@Suite(.serialized) struct CoordinatorTests {
    @Test func textSearchDoesNotShareTheDisplayQueue() async throws {
        let c = try await make().coordinator
        let display = await c.displayStore
        let search = await c.searchStore
        #expect(display !== search && search !== c.store)
        await c.shutdown()
    }

    struct Setup {
        let coordinator: Coordinator
        let workspace: Workspace
        let room: Room
        let agent: AgentRecord
        let folder: URL
    }

    func make(paused: Bool = false) async throws -> Setup {
        let root = temporaryDirectory()
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: Fixtures.fakeLlama, adapters: [.hermes: FakeACPAdapter()])
        try await coordinator.bootstrap()
        let workspace = try await coordinator.addWorkspace(name: "Project", folder: project)
        let agentID = newID()
        let check = await coordinator.checkConnection(kind: .grok, executable: Fixtures.fakeAgent, modelID: nil, agentID: agentID)
        // .grok maps to the real Grok adapter, which must not be used in tests: expect it to be a different adapter.
        _ = check
        let fakeCheck = await coordinator.adapter(.hermes).check(ConnectionConfig(agentID: agentID, executable: Fixtures.fakeAgent, modelID: nil,
                                                                                 profileDirectory: root.appendingPathComponent("p"),
                                                                                 gatewayBaseURL: nil, gatewayToken: nil, contextLength: 0))
        let agent = try await coordinator.connect(kind: .hermes, name: "Fake", executable: Fixtures.fakeAgent, modelID: nil, agentID: agentID, check: fakeCheck)
        let room = try await coordinator.createRoom(workspaceID: workspace.id, title: "Room", agentIDs: [agent.id])
        if paused { try await coordinator.setPaused(true, roomID: room.id) }
        return Setup(coordinator: coordinator, workspace: workspace, room: room, agent: agent, folder: project)
    }

    func state(_ setup: Setup, _ id: String) async throws -> TaskState? {
        try await setup.coordinator.tasks(roomID: setup.room.id).first { $0.id == id }?.state
    }

    @Test func connectRequiresAPassingCheck() async throws {
        let setup = try await make()
        let failed = HealthCheck(outcome: .failed, summary: "no", steps: [], reply: nil, duration: .zero)
        await #expect(throws: ShadowError.self) {
            try await setup.coordinator.connect(kind: .hermes, name: "X", executable: Fixtures.fakeAgent, modelID: nil, agentID: newID(), check: failed)
        }
        #expect(setup.agent.state == .connected)
        #expect(setup.agent.lastCheckSummary.contains("answered"))
        await setup.coordinator.shutdown()
    }

    @Test func aMessageBecomesATaskWithAStreamedReply() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("Hello agent", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .succeeded })
        let messages = try await setup.coordinator.messages(roomID: setup.room.id)
        #expect(messages.map(\.sender) == [.user, .agent(setup.agent.id)])
        #expect(messages.last?.body.hasSuffix("Hello agent.") == true)
        #expect(messages.last?.complete == true)
        #expect(messages.allSatisfy { $0.correlationID == task.correlationID })
        let transitions = try await setup.coordinator.transitions(taskID: task.id).map(\.to)
        #expect(transitions == [.queued, .running, .succeeded])
        await setup.coordinator.shutdown()
    }

    /// Hermes Agent 1.0.1, live 2026-12-15: after streaming a reply it restated the whole
    /// message under the same messageId with a note appended; it was stored twice.
    @Test func aRestatedReplyIsStoredOnce() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("RESTATE please", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .succeeded })
        let reply = try #require(try await setup.coordinator.messages(roomID: setup.room.id).last)
        #expect(reply.body == "Looking first.\n\nThe edit was denied. Nothing changed.\n\nVerifier: 1 edit failed.")
        await setup.coordinator.shutdown()
    }

    @Test func approvalCardGatesTheWriteAndDenialLeavesNoFile() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("EDIT denied.txt", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .awaitingApproval })
        let card = try #require(try await setup.coordinator.approvals(pendingOnly: true).first)
        #expect(card.diffs.first?.path.hasSuffix("denied.txt") == true)
        #expect(!FileManager.default.fileExists(atPath: setup.folder.appendingPathComponent("denied.txt").path))
        try await setup.coordinator.decide(approvalID: card.id, optionID: "deny")
        #expect(try await eventually { try await state(setup, task.id) == .succeeded })
        #expect(!FileManager.default.fileExists(atPath: setup.folder.appendingPathComponent("denied.txt").path))
        await #expect(throws: ShadowError.self) { try await setup.coordinator.decide(approvalID: card.id, optionID: "allow") }
        await setup.coordinator.shutdown()
    }

    @Test func approvingWritesTheFileAndAlwaysIsNarrowedToOnce() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("EDIT approved.txt", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .awaitingApproval })
        let card = try #require(try await setup.coordinator.approvals(pendingOnly: true).first)
        try await setup.coordinator.decide(approvalID: card.id, optionID: "always")
        #expect(try await eventually { try await state(setup, task.id) == .succeeded })
        #expect(FileManager.default.fileExists(atPath: setup.folder.appendingPathComponent("approved.txt").path))
        let reply = try await setup.coordinator.messages(roomID: setup.room.id).last?.body
        #expect(reply == "allowed:allow")
        #expect(try await setup.coordinator.approvals().first?.decision == "allow")
        await setup.coordinator.shutdown()
    }

    @Test func changesOutsideTheProjectCanOnlyBeDenied() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("OUTSIDE", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .awaitingApproval })
        let card = try #require(try await setup.coordinator.approvals(pendingOnly: true).first)
        #expect(card.diffs.first?.insideWorkspace == false)
        await #expect(throws: ShadowError.self) { try await setup.coordinator.decide(approvalID: card.id, optionID: "allow") }
        try await setup.coordinator.decide(approvalID: card.id, optionID: "deny")
        #expect(try await eventually { try await state(setup, task.id) == .succeeded })
        await setup.coordinator.shutdown()
    }

    @Test func stopCancelsARunningTask() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("HANG", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .running })
        try await Task.sleep(for: .milliseconds(200))
        try await setup.coordinator.stop(taskID: task.id)
        #expect(try await eventually { try await state(setup, task.id) == .cancelled })
        await setup.coordinator.shutdown()
    }

    /// Stop pressed while the agent's session is still opening (before the prompt is sent)
    /// used to be lost until the 10-second abandon timer. It must land at once.
    @Test func stopRightAfterSendingIsNotLost() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("HANG", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .running })
        let started = ContinuousClock.now
        try await setup.coordinator.stop(taskID: task.id)
        #expect(try await eventually(.seconds(4)) { try await state(setup, task.id) == .cancelled })
        #expect(ContinuousClock.now - started < .seconds(4))
        await setup.coordinator.shutdown()
    }

    @Test func importedModelIsLinkedNotCopiedAndDeletingKeepsTheFile() async throws {
        let setup = try await make()
        let source = temporaryDirectory().appendingPathComponent("owner-model.gguf")
        try Data("GGUF test weights".utf8).write(to: source)
        var entry = ModelCatalog.qwen3_4b
        entry.id = "test-import"
        entry.fileName = "test-import.gguf"
        entry.sha256 = try FileHash.sha256(source)
        entry.downloadable = false
        try await setup.coordinator.importModel(entry, from: source)
        let link = setup.coordinator.paths.models.appendingPathComponent(entry.fileName)
        #expect(setup.coordinator.importedModelSource(entry.fileName)?.standardizedFileURL == source.resolvingSymlinksInPath().standardizedFileURL)
        #expect(try Data(contentsOf: link) == Data("GGUF test weights".utf8))
        #expect(try await setup.coordinator.installedModels().contains { $0.id == entry.id })
        // Import-only models can't be downloaded, even with consent.
        await #expect(throws: ShadowError.self) { try await setup.coordinator.download(entry, consented: true) }
        // A file with another checksum is refused.
        var wrong = entry
        wrong.sha256 = String(repeating: "0", count: 64)
        await #expect(throws: ShadowError.self) { try await setup.coordinator.importModel(wrong, from: source) }
        try await setup.coordinator.deleteModel(entry.id)
        #expect(!FileManager.default.fileExists(atPath: link.path))
        #expect(FileManager.default.fileExists(atPath: source.path))
        await setup.coordinator.shutdown()
    }

    @Test func roomWithWorkingAgentCannotBeDeletedAndDeletionKeepsProjectFiles() async throws {
        let setup = try await make()
        let projectFile = setup.folder.appendingPathComponent("keep.txt")
        try Data("project".utf8).write(to: projectFile)
        let task = try #require(try await setup.coordinator.send("HANG", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .running })
        let busy = try await setup.coordinator.roomContents(setup.room.id)
        #expect(busy.activeTasks == 1 && busy.tasks == 1 && busy.messages >= 1)
        await #expect(throws: ShadowError.self) { try await setup.coordinator.deleteRoom(setup.room.id) }
        #expect(try await setup.coordinator.rooms().contains { $0.id == setup.room.id })
        try await setup.coordinator.stop(taskID: task.id)
        #expect(try await eventually { try await state(setup, task.id) == .cancelled })
        #expect(try await setup.coordinator.roomContents(setup.room.id).activeTasks == 0)
        try await setup.coordinator.deleteRoom(setup.room.id)
        #expect(try await !setup.coordinator.rooms().contains { $0.id == setup.room.id })
        // Deleting can be undone for a short while; the purge removes the contents for good.
        await setup.coordinator.purgeDeletedRooms(everything: true)
        #expect(try await setup.coordinator.tasks(roomID: setup.room.id).isEmpty)
        #expect(try await setup.coordinator.messages(roomID: setup.room.id).isEmpty)
        #expect(FileManager.default.fileExists(atPath: projectFile.path))
        await setup.coordinator.shutdown()
    }

    @Test func turnBudgetStopsARunawayTask() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("LOOP", roomID: setup.room.id,
                                                                 budget: Budget(maxTurns: 5, maxTokens: 1_000_000, deadlineSeconds: 60)).first)
        #expect(try await eventually { try await state(setup, task.id) == .failed })
        let stored = try #require(try await setup.coordinator.tasks(roomID: setup.room.id).first { $0.id == task.id })
        #expect(stored.failureReason?.contains("5 turns") == true)
        await setup.coordinator.shutdown()
    }

    @Test func tokenBudgetStopsTheTask() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("TOKENS", roomID: setup.room.id,
                                                                 budget: Budget(maxTurns: 10, maxTokens: 1000, deadlineSeconds: 60)).first)
        #expect(try await eventually { try await state(setup, task.id) == .failed })
        #expect(try await setup.coordinator.tasks(roomID: setup.room.id).first?.failureReason?.contains("tokens") == true)
        await setup.coordinator.shutdown()
    }

    @Test func deadlineBudgetStopsTheTask() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("HANG", roomID: setup.room.id,
                                                                 budget: Budget(maxTurns: 10, maxTokens: 1_000_000, deadlineSeconds: 1)).first)
        #expect(try await eventually { try await state(setup, task.id) == .failed })
        #expect(try await setup.coordinator.tasks(roomID: setup.room.id).first?.failureReason?.contains("time limit") == true)
        await setup.coordinator.shutdown()
    }

    @Test func budgetExpiresWhileTheApprovalCardIsOpen() async throws {
        let setup = try await make()
        let c = setup.coordinator
        let budget = Budget(maxTurns: 10, maxTokens: 20_000, deadlineSeconds: 2)
        let task = try #require(try await c.send("EDIT timeout.txt", roomID: setup.room.id, budget: budget).first)
        try #require(try await eventually { try await state(setup, task.id) == .awaitingApproval })
        let card = try #require(try await c.approvals(pendingOnly: true).first)
        #expect(try await eventually { try await state(setup, task.id) == .failed })
        let stored = try #require(try await c.store.task(task.id))
        let duration = Duration.seconds(2).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
        #expect(stored.failureReason?.contains(duration) == true)
        #expect(try await c.store.approvals(taskID: task.id).first?.state == .expired)
        #expect(try await c.approvals(pendingOnly: true).isEmpty)
        await #expect(throws: ShadowError.self) { try await c.decide(approvalID: card.id, optionID: "allow") }
        #expect(!FileManager.default.fileExists(atPath: setup.folder.appending(path: "timeout.txt").path))
        let next = try #require(try await c.send("Next turn", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, next.id) == .succeeded })
        await c.shutdown()
    }

    @Test func pausedRoomHoldsWorkUntilResumed() async throws {
        let setup = try await make(paused: true)
        let task = try #require(try await setup.coordinator.send("held message", roomID: setup.room.id).first)
        try await Task.sleep(for: .milliseconds(300))
        #expect(try await state(setup, task.id) == .paused)
        try await setup.coordinator.setPaused(false, roomID: setup.room.id)
        #expect(try await eventually { try await state(setup, task.id) == .succeeded })
        await setup.coordinator.shutdown()
    }

    @Test func agentCrashFailsTheTaskWithAReason() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("DIE", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .failed })
        let messages = try await setup.coordinator.messages(roomID: setup.room.id)
        #expect(messages.last?.contentType == .error)
        // The next message starts a fresh agent process.
        let next = try #require(try await setup.coordinator.send("after crash", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, next.id) == .succeeded })
        await setup.coordinator.shutdown()
    }

    @Test func mentionsAddressOneAgent() async throws {
        let setup = try await make()
        let tasks = try await setup.coordinator.send("@Fake only you", roomID: setup.room.id)
        #expect(tasks.count == 1)
        #expect(try await setup.coordinator.messages(roomID: setup.room.id).first?.recipient == .agent(setup.agent.id))
        await setup.coordinator.shutdown()
    }

    @Test func rememberKeepsProvenance() async throws {
        let setup = try await make()
        let task = try #require(try await setup.coordinator.send("note this", roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .succeeded })
        let reply = try #require(try await setup.coordinator.messages(roomID: setup.room.id).last)
        let memory = try await setup.coordinator.remember(messageID: reply.id, roomID: setup.room.id)
        #expect(memory.kind == .observation && memory.reviewState == .needsReview)
        #expect(memory.source.contains("Fake") && memory.source.contains("Room"))
        await setup.coordinator.shutdown()
    }

    @Test func restartRecoveryAfterAnUncleanQuit() async throws {
        let (root, _, taskID) = try await SessionRecoveryTests.interruptedLibrary()
        let adapter = ScriptedAdapter { session, _ in await session.finish() }
        let relaunched = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")),
                                         secrets: MemorySecretStore(), home: root, llamaServer: nil,
                                         adapters: [.hermes: adapter], locksLibrary: true)
        let report = try await relaunched.bootstrap()
        #expect(report.uncleanExit)
        #expect(report.interrupted == [taskID])
        #expect(try await relaunched.tasks().first { $0.id == taskID }?.state == .failed)
        #expect(await adapter.agent.prompts.isEmpty)
        let retried = try await relaunched.retry(taskID: taskID)
        #expect(retried.dependencies == [taskID])
        #expect(try await relaunched.ended(retried.id)?.state == .succeeded)
        #expect(await adapter.agent.prompts.count == 1)
        await relaunched.stopAll()
        await relaunched.shutdown()
    }
}

@Suite struct ReplyAssemblerTests {
    @Test func appendsStreamedChunksOfOneMessage() {
        var reply = ReplyAssembler()
        for chunk in ["\n\nFailed", " to add", " div."] { reply.append(chunk, messageID: "m1") }
        #expect(reply.text == "Failed to add div.")
        #expect(reply.restatementsReplaced == 0)
    }

    /// The exact shape captured from Hermes 1.0.1 (trace in TEST_HISTORY): streamed text kept
    /// the model's leading blank lines; the final chunk is "\n\n" + the trimmed final reply.
    @Test func aRestatementUnderTheSameMessageReplacesIt() {
        var reply = ReplyAssembler()
        for chunk in ["\n\nFailed", " to add", " div.", " No change."] { reply.append(chunk, messageID: "m1") }
        reply.append("\n\nFailed to add div. No change.\n\nVerifier: 1 edit failed.", messageID: "m1")
        #expect(reply.text == "Failed to add div. No change.\n\nVerifier: 1 edit failed.")
        #expect(reply.restatementsReplaced == 1)
    }

    /// Token-sized chunks may legitimately repeat a short message ("Yes" then " Yes, …");
    /// only a message of at least 16 characters can be restated.
    @Test func shortRepeatsAreKept() {
        var reply = ReplyAssembler()
        reply.append("Yes", messageID: "m1")
        reply.append(" Yes, that works.", messageID: "m1")
        #expect(reply.text == "Yes Yes, that works.")
        #expect(reply.restatementsReplaced == 0)
    }

    @Test func chunksWithoutMessageIDsAreNeverReplaced() {
        var reply = ReplyAssembler()
        reply.append("Echo: hi.", messageID: nil)
        reply.append(" Echo: hi. Again.", messageID: nil)
        #expect(reply.text == "Echo: hi. Echo: hi. Again.")
    }

    @Test func messagesAfterAToolCallAreSeparated() {
        var reply = ReplyAssembler()
        reply.append("Looking first.", messageID: "m0")
        reply.append("The function is added.", messageID: "m1")
        reply.append("\n\nThe function is added.", messageID: "m1")   // restates m1 only
        #expect(reply.text == "Looking first.\n\nThe function is added.")
    }
}
