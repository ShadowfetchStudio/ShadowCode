import Darwin
import Foundation
import Testing
@testable import ShadowCodeKit

/// UI milestone 1.5b engine behaviour: activity center, Inbox attention, memory review,
/// session recovery and the resource monitor.
@Suite(.serialized) struct ActivityCenterTests {
    let base = CoordinatorTests()

    @Test func theAgentsPlanIsStoredAndIsTheOnlySourceOfProgress() async throws {
        let setup = try await base.make()
        let task = try #require(try await setup.coordinator.send("hello", roomID: setup.room.id).first)
        #expect(try await eventually { try await base.state(setup, task.id) == .succeeded })
        let stored = try #require(try await setup.coordinator.tasks(roomID: setup.room.id).first { $0.id == task.id })
        #expect(stored.plan.map(\.text) == ["Read the message", "Reply"])
        #expect(stored.reportedProgress?.done == 1)
        #expect(stored.reportedProgress?.total == 2)
        // A task whose agent reported no plan has no progress figure at all.
        let edit = try #require(try await setup.coordinator.send("EDIT x.txt", roomID: setup.room.id).first)
        #expect(try await eventually { try await base.state(setup, edit.id) == .awaitingApproval })
        let waiting = try #require(try await setup.coordinator.tasks(roomID: setup.room.id).first { $0.id == edit.id })
        #expect(waiting.reportedProgress == nil)
        try await setup.coordinator.stop(taskID: edit.id)
        await setup.coordinator.shutdown()
    }

    /// A refusal says what to do next, not only what went wrong.
    @Test func refusalsSayWhatToDoNext() async throws {
        let setup = try await base.make()
        let coordinator = setup.coordinator
        let missing = setup.folder.appendingPathComponent("missing"), text = setup.folder.appendingPathComponent("notes.txt")
        try Data("not a picture".utf8).write(to: text)
        let task = try #require(try await coordinator.send("EDIT x.txt", roomID: setup.room.id).first)
        #expect(try await eventually { try await base.state(setup, task.id) == .awaitingApproval })
        func refusal(_ next: String, _ action: () async throws -> Void) async {
            do { try await action(); Issue.record("“\(next)” was not refused") } catch { #expect(error.localizedDescription.contains(next)) }
        }
        await refusal("Open Memory again") { _ = try await coordinator.reviewMemory("gone", approve: true) }
        await refusal("Open the room again") { try await coordinator.showRevision("gone") }
        await refusal("Open the room again") { try await coordinator.showTaskVersion("gone") }
        await refusal("Open the file in your editor") { _ = try await coordinator.undoEditConflictResolution("gone") }
        await refusal("or stop it first") { _ = try await coordinator.retry(taskID: task.id) }
        await refusal("Choose another copy, or download it") { try await coordinator.importModel(ModelCatalog.qwen3_4b, from: text) }
        await refusal("Choose a PNG, JPEG or HEIC file") { _ = try await coordinator.setAvatar(agentID: setup.agent.id, from: text) }
        for check in [await coordinator.probeConnection(kind: .hermes, executable: missing, agentID: "a"),
                      await coordinator.checkConnection(kind: .hermes, executable: missing, modelID: nil, agentID: "a")] {
            #expect(check.outcome == .failed && check.summary.contains("Choose another file, or install"), "\(check.summary)")
        }
        try await coordinator.stop(taskID: task.id)
        await coordinator.shutdown()
    }

    @Test func waitingForApprovalKeepsLaterTurnsUnsent() async throws {
        let setup = try await base.make()
        let coordinator = setup.coordinator
        let first = try #require(try await coordinator.send("EDIT first.txt", roomID: setup.room.id).first)
        try #require(try await eventually { try await base.state(setup, first.id) == .awaitingApproval })
        let second = try #require(try await coordinator.send("second", roomID: setup.room.id).first)
        let third = try #require(try await coordinator.send("third", roomID: setup.room.id).first)
        try await Task.sleep(for: .milliseconds(300))
        let waiting = try await coordinator.tasks(roomID: setup.room.id).filter { $0.id != first.id }
        #expect(waiting.count == 2)
        #expect(waiting.allSatisfy { $0.state == .queued && $0.dispatchedAt == nil })
        try await coordinator.stop(taskID: first.id)
        #expect(try await eventually { try await base.state(setup, third.id) == .succeeded })
        let tasks = try await coordinator.tasks(roomID: setup.room.id)
        let two = try #require(tasks.first { $0.id == second.id })
        let three = try #require(tasks.first { $0.id == third.id })
        #expect(two.state == .succeeded)
        #expect(try #require(two.finishedAt) <= #require(three.dispatchedAt))
        await coordinator.shutdown()
    }

    /// A long queue behind a busy agent: held, stopped and resumed turns mid-queue, then a
    /// quit with work still waiting. Order holds, nothing is sent twice and nothing sticks.
    @Test func longQueueKeepsOrderThroughPauseStopAndQuit() async throws {
        let setup = try await base.make()
        let coordinator = setup.coordinator
        let first = try #require(try await coordinator.send("EDIT first.txt", roomID: setup.room.id).first)
        try #require(try await eventually { try await base.state(setup, first.id) == .awaitingApproval })
        var queue: [TaskRecord] = []
        for index in 1...30 {
            queue.append(try #require(try await coordinator.send("turn \(index)", roomID: setup.room.id).first))
        }
        let paused = [queue[2], queue[8], queue[14], queue[29]].map(\.id)
        let stopped = [queue[0], queue[4], queue[11], queue[19]].map(\.id)
        for id in paused { try await coordinator.pause(taskID: id) }
        for id in stopped { try await coordinator.stop(taskID: id) }
        let before = try await coordinator.tasks(roomID: setup.room.id).filter { $0.id != first.id }
        #expect(before.allSatisfy { $0.dispatchedAt == nil })
        try await coordinator.stop(taskID: first.id)
        let runnable = queue.map(\.id).filter { !paused.contains($0) && !stopped.contains($0) }
        let settled = try await eventually(.seconds(120)) {
            let tasks = try await coordinator.tasks(roomID: setup.room.id)
            return runnable.allSatisfy { id in tasks.first { $0.id == id }?.state == .succeeded }
        }
        #expect(settled, "every unpaused, unstopped turn should finish")
        var tasks = try await coordinator.tasks(roomID: setup.room.id)
        func record(_ id: String) -> TaskRecord? { tasks.first { $0.id == id } }
        for (earlier, later) in zip(runnable, runnable.dropFirst()) {
            let done = try #require(record(earlier)?.finishedAt)
            let sent = try #require(record(later)?.dispatchedAt)
            #expect(done <= sent, "turns must run one at a time in the order they were sent")
        }
        for id in paused { #expect(record(id)?.state == .paused && record(id)?.dispatchedAt == nil) }
        for id in stopped { #expect(record(id)?.state == .cancelled && record(id)?.dispatchedAt == nil) }
        // Resumed turns join the back of the queue in the order they were resumed.
        try await coordinator.resume(taskID: paused[1])
        try await coordinator.resume(taskID: paused[0])
        #expect(try await eventually(.seconds(60)) { try await base.state(setup, paused[0]) == .succeeded })
        tasks = try await coordinator.tasks(roomID: setup.room.id)
        #expect(try #require(record(paused[1])?.finishedAt) <= #require(record(paused[0])?.dispatchedAt))

        // Quit while a turn runs and ten more wait: the waiting ones are held, never sent.
        let hang = try #require(try await coordinator.send("HANG", roomID: setup.room.id).first)
        #expect(try await eventually { try await base.state(setup, hang.id) == .running })
        var waiting: [String] = []
        for index in 1...10 {
            waiting.append(try #require(try await coordinator.send("after quit \(index)", roomID: setup.room.id).first).id)
        }
        await coordinator.shutdown()
        let afterQuit = try await coordinator.tasks(roomID: setup.room.id)
        let snapshot = waiting.map { id in afterQuit.first { $0.id == id } }
        #expect(snapshot.allSatisfy { $0?.state == .paused && $0?.dispatchedAt == nil })
        #expect(afterQuit.first { $0.id == hang.id }?.state == .failed)
        #expect(afterQuit.filter { !$0.state.isTerminal && $0.state != .paused }.isEmpty, "no turn may stay active after quit")
        try await Task.sleep(for: .milliseconds(500))
        let later = try await coordinator.tasks(roomID: setup.room.id)
        #expect(waiting.allSatisfy { id in later.first { $0.id == id }?.dispatchedAt == nil })
    }

    @Test func onlyUnsentWorkCanBePaused() async throws {
        let setup = try await base.make()
        let hang = try #require(try await setup.coordinator.send("HANG", roomID: setup.room.id).first)
        #expect(try await eventually { try await base.state(setup, hang.id) == .running })
        await #expect(throws: ShadowError.self) { try await setup.coordinator.pause(taskID: hang.id) }
        // The agent is busy, so the next message waits its turn and can be held.
        let next = try #require(try await setup.coordinator.send("after that", roomID: setup.room.id).first)
        #expect(try await base.state(setup, next.id) == .queued)
        try await setup.coordinator.pause(taskID: next.id)
        #expect(try await base.state(setup, next.id) == .paused)
        try await setup.coordinator.stop(taskID: hang.id)
        #expect(try await eventually { try await base.state(setup, hang.id) == .cancelled })
        try await Task.sleep(for: .milliseconds(300))
        #expect(try await base.state(setup, next.id) == .paused)
        try await setup.coordinator.resume(taskID: next.id)
        #expect(try await eventually { try await base.state(setup, next.id) == .succeeded })
        await setup.coordinator.shutdown()
    }

    @Test func failuresNeedAttentionUntilDismissedOrRetried() async throws {
        let setup = try await base.make()
        let first = try #require(try await setup.coordinator.send("DIE", roomID: setup.room.id).first)
        #expect(try await eventually { try await base.state(setup, first.id) == .failed })
        var tasks = try await setup.coordinator.tasks(roomID: setup.room.id)
        #expect(tasks.first { $0.id == first.id }?.needsAttention == true)
        try await setup.coordinator.dismissAttention(taskID: first.id)
        tasks = try await setup.coordinator.tasks(roomID: setup.room.id)
        #expect(tasks.first { $0.id == first.id }?.needsAttention == false)

        let second = try #require(try await setup.coordinator.send("DIE again", roomID: setup.room.id).first)
        #expect(try await eventually { try await base.state(setup, second.id) == .failed })
        _ = try await setup.coordinator.retry(taskID: second.id)
        tasks = try await setup.coordinator.tasks(roomID: setup.room.id)
        #expect(tasks.first { $0.id == second.id }?.needsAttention == false)
        await setup.coordinator.shutdown()
    }
}

@Suite(.serialized) struct SessionRecoveryTests {
    let base = CoordinatorTests()

    @Test func quittingRecordsWorkInProgressAndTheNextLaunchIsClean() async throws {
        let setup = try await base.make()
        let hang = try #require(try await setup.coordinator.send("HANG", roomID: setup.room.id).first)
        #expect(try await eventually { try await base.state(setup, hang.id) == .running })
        try await setup.coordinator.setPaused(true, roomID: setup.room.id)
        let unsent = try #require(try await setup.coordinator.send("later", roomID: setup.room.id).first)
        await setup.coordinator.shutdown()

        let reopened = try Coordinator(paths: setup.coordinator.paths, secrets: MemorySecretStore(), home: setup.coordinator.home,
                                       llamaServer: Fixtures.fakeLlama, adapters: [.hermes: FakeACPAdapter()])
        let report = try await reopened.bootstrap()
        #expect(report.uncleanExit == false)
        #expect(report.interrupted.isEmpty)
        let tasks = try await reopened.tasks(roomID: setup.room.id)
        let stopped = try #require(tasks.first { $0.id == hang.id })
        #expect(stopped.state == .failed)
        #expect(stopped.failureReason?.contains("ShadowCode quit") == true)
        #expect(stopped.needsAttention)
        #expect(tasks.first { $0.id == unsent.id }?.state == .paused)
        await reopened.shutdown()
    }

    static func interruptedLibrary() async throws -> (URL, String, String) {
        // A live "crashed" coordinator can still be writing its first reply.
        // Let the OS release the real library lock and database descriptors.
        let result = try await #require(processExitsWith: .exitCode(73), observing: [\.standardOutputContent]) {
            do {
                let root = temporaryDirectory("sessionCrash")
                let room = try await ScriptedRoom([ScriptedAdapter { session, _ in
                    await session.say("Before the crash")
                    await session.untilCancelled()
                }], root: root, locksLibrary: true)
                // CX03: keep an independent room eligible for Undo during the abrupt exit.
                let deleted = Room(id: "deleted-before-exit", workspaceID: room.workspace.id, title: "Removed")
                try await room.coordinator.store.save(deleted)
                try await room.coordinator.saveDraft(Draft(roomID: deleted.id, body: "unsent"))
                try await room.coordinator.deleteRoom(deleted.id)
                let task = try await room.send("Work")
                guard try await eventually(.seconds(10), {
                    try await room.coordinator.store.allMessages(roomID: room.room.id).contains {
                        $0.taskID == task.id && $0.body == "Before the crash" && !$0.complete
                    }
                }) else { Darwin._exit(74) }
                let receipt = "SESSION-CRASH \(root.lastPathComponent) \(room.room.id) \(task.id)\n"
                try FileHandle.standardOutput.write(contentsOf: Data(receipt.utf8))
                withExtendedLifetime(room) { Darwin._exit(73) }
            } catch {
                Darwin._exit(75)
            }
        }
        let lines = String(decoding: result.standardOutputContent, as: UTF8.self)
            .split(separator: "\n").filter { $0.hasPrefix("SESSION-CRASH ") }
        try #require(lines.count == 1)
        let fields = lines[0].split(separator: " ").map(String.init)
        try #require(fields.count == 4)
        try #require(fields[1].range(of: #"^sc-tests-sessionCrash-[A-F0-9]{8}$"#, options: .regularExpression) != nil)
        let root = kitTestScratch.resolvingSymlinksInPath().appendingPathComponent(fields[1], isDirectory: true)
        try #require(root.resolvingSymlinksInPath().path == root.path)
        registerTestFolder(root)
        let roomID = fields[2], taskID = fields[3]
        return (root, roomID, taskID)
    }

    @Test func anUnexpectedExitIsReportedAndInterruptedWorkIsNotResent() async throws {
        let (root, roomID, taskID) = try await Self.interruptedLibrary()
        let adapter = ScriptedAdapter { _, _ in Issue.record("Interrupted work was submitted again") }
        let reopened = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")),
                                       secrets: MemorySecretStore(), home: root, llamaServer: nil,
                                       adapters: [.hermes: adapter], locksLibrary: true)
        let deletedID = "deleted-before-exit"
        #expect(try await reopened.store.draft(roomID: deletedID)?.body == "unsent")
        let report = try await reopened.bootstrap()
        #expect(report.uncleanExit)
        #expect(try await !reopened.undoDeleteRoom(deletedID))
        #expect(try await reopened.store.draft(roomID: deletedID) == nil)
        #expect(report.interrupted == [taskID])
        #expect(try await reopened.tasks(roomID: roomID).first { $0.id == taskID }?.state == .failed)
        let replies = try await reopened.messages(roomID: roomID).filter { $0.taskID == taskID && $0.body == "Before the crash" }
        #expect(replies.count == 1)
        #expect(replies.first?.complete == true)
        #expect(await adapter.agent.prompts.isEmpty)
        await reopened.shutdown()
    }
}

@Suite(.serialized) struct MemoryReviewTests {
    let base = CoordinatorTests()

    @Test func aProposedLessonStaysAwaitingReviewUntilTheUserApprovesIt() async throws {
        let setup = try await base.make()
        let task = try #require(try await setup.coordinator.send("Use one inference engine", roomID: setup.room.id).first)
        #expect(try await eventually { try await base.state(setup, task.id) == .succeeded })
        let reply = try #require(try await setup.coordinator.messages(roomID: setup.room.id).last)
        let proposed = try await setup.coordinator.remember(messageID: reply.id, roomID: setup.room.id)
        #expect(proposed.reviewState == .needsReview)
        #expect(proposed.reviewState.label == "Awaiting review")
        #expect(proposed.agentID == setup.agent.id)
        #expect(proposed.sourceMessageID == reply.id)
        #expect(proposed.sourceRoomID == setup.room.id)
        #expect(proposed.sourceTaskID == task.id)
        #expect(!proposed.isTrusted)

        // An edit can't approve it: review state changes only through reviewMemory.
        var edited = proposed
        edited.body = "Use a single shared inference engine."
        edited.reviewState = .reviewed
        let saved = try await setup.coordinator.saveMemory(edited)
        #expect(saved.reviewState == .needsReview)
        #expect(saved.version == 2)

        let approved = try await setup.coordinator.reviewMemory(proposed.id, approve: true)
        #expect(approved.isTrusted)
        #expect(approved.reviewedAt != nil)
        let versions = try await setup.coordinator.memoryVersions(proposed.id)
        #expect(versions.map(\.version) == [3, 2, 1])
        #expect(versions.map(\.change) == ["Approved by you", "Edited", "Proposed from a message"])
        #expect(versions.last?.body != versions.first?.body)

        let rejected = try await setup.coordinator.reviewMemory(proposed.id, approve: false)
        #expect(rejected.reviewState == .rejected)
        #expect(!rejected.isTrusted)
        await setup.coordinator.shutdown()
    }

    @Test func exportsCarryStateAndSource() throws {
        var approved = MemoryRecord(workspaceID: "w", kind: .userApproved, title: "Shared engine", body: "One gateway.",
                                    source: "You", reviewState: .reviewed)
        approved.version = 2
        let awaiting = MemoryRecord(workspaceID: "w", kind: .observation, title: "Maybe cache", body: "Try a cache.",
                                    source: "Hermes in “Room”", reviewState: .needsReview)
        let markdown = String(decoding: try MemoryExporter.export([approved, awaiting], projectName: "Demo", format: .markdown), as: UTF8.self)
        #expect(markdown.contains("## Shared engine"))
        #expect(markdown.contains("- State: Approved"))
        #expect(markdown.contains("- State: Awaiting review"))
        #expect(markdown.contains("- Source: Hermes in “Room”"))
        let json = try JSONValue.decode(try MemoryExporter.export([approved], projectName: "Demo", format: .json))
        #expect(json["format"].string == "shadowcode.memory.v1")
        #expect(json["records"][0]["reviewState"].string == "reviewed")
        #expect(json["records"][0]["version"].int == 2)
    }
}

@Suite(.serialized) struct ResourceMonitorTests {
    @Test func metricsAreParsedAndSpeedIsTokensOverGenerationTime() throws {
        let text = """
        # HELP llamacpp:tokens_predicted_total Number of generation tokens processed.
        # TYPE llamacpp:tokens_predicted_total counter
        llamacpp:tokens_predicted_total 1200
        llamacpp:tokens_predicted_seconds_total 30.5
        llamacpp:requests_processing 1
        llamacpp:requests_deferred 0
        """
        let earlier = try #require(ServerMetrics.parse(text))
        #expect(earlier.tokensPredicted == 1200)
        #expect(earlier.requestsProcessing == 1)
        var later = earlier
        later.tokensPredicted += 400
        later.predictedSeconds += 10
        #expect(ServerMetrics.speed(from: earlier, to: later) == 40)
        #expect(ServerMetrics.speed(from: later, to: later) == nil)
        #expect(ServerMetrics.parse("llamacpp:requests_processing 0") == nil)
    }

    @Test func systemFiguresAreMeasured() {
        #expect(SystemMemory.totalBytes == Int64(ProcessInfo.processInfo.physicalMemory))
        let free = SystemMemory.freePercent
        #expect(free != nil && (0...100).contains(free!))
        #expect(SystemMemory.ownFootprint > 1_000_000)
        #expect(SystemMemory.tree(getpid()).first == getpid())
    }

    @Test func theLoadedModelsMetricsGiveTheGenerationSpeed() async throws {
        let harness = try await GatewayTests().makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let body: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "hi"]]]
        let gateway = GatewayTests()
        _ = try await URLSession.shared.data(for: gateway.request(harness, path: "chat/completions", body: body))
        let first = try #require(await harness.provider.metrics())
        _ = try await URLSession.shared.data(for: gateway.request(harness, path: "chat/completions", body: body))
        let second = try #require(await harness.provider.metrics())
        // The fake server counts 20 tokens in 0.5 s per completion.
        #expect(ServerMetrics.speed(from: first, to: second) == 40)
        #expect(await harness.provider.residentBytes() ?? 0 > 0)
        #expect(await harness.provider.loadedModelID == "fake-model")
    }

    @Test func aCoordinatorSnapshotAddsUp() async throws {
        let setup = try await CoordinatorTests().make()
        let snapshot = await setup.coordinator.resourceSnapshot()
        #expect(snapshot.totalBytes > 0)
        #expect(snapshot.availableBytes <= snapshot.totalBytes)
        #expect(snapshot.appBytes > 0)
        #expect(snapshot.modelBytes == nil)
        #expect(snapshot.loadedModels == 0)
        #expect(snapshot.otherBytes + snapshot.appBytes + snapshot.agentBytes <= max(snapshot.usedBytes, snapshot.appBytes + snapshot.agentBytes))
        await setup.coordinator.shutdown()
    }
}
