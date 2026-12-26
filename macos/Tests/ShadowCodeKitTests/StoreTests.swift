import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct StoreTests {
    func makeStore() throws -> (Store, Workspace, Room, AgentRecord, URL) {
        let folder = temporaryDirectory()
        let url = folder.appendingPathComponent("db.sqlite")
        let store = try Store(url: url)
        return (store, Workspace(name: "W", rootPath: folder.path), Room(workspaceID: "", title: "R"),
                AgentRecord(kind: .hermes, name: "Hermes", executablePath: "/bin/true", modelID: nil, state: .connected,
                            lastCheckAt: nil, lastCheckSummary: ""), url)
    }

    func seed(_ store: Store, _ workspace: Workspace, _ room: inout Room, _ agent: AgentRecord) async throws {
        try await store.insert(workspace)
        try await store.save(agent)
        room.workspaceID = workspace.id
        room.agentIDs = [agent.id]
        try await store.save(room)
    }

    @Test func quittingSavesLiveTextAndRejectsALatePartialWrite() async throws {
        let (writer, workspace, initial, agent, _) = try makeStore()
        var room = initial
        try await seed(writer, workspace, &room, agent)
        let partial = Message(workspaceID: workspace.id, roomID: room.id, sender: .agent(agent.id),
                              recipient: .user, correlationID: "streaming", body: "First", complete: false)
        let completed = Message(workspaceID: workspace.id, roomID: room.id, sender: .agent(agent.id),
                                recipient: .user, correlationID: "done", body: "Finished")
        try await writer.insert(partial)
        try await writer.insert(completed)
        let reader = try Store(reading: writer)
        _ = try await reader.conversation(roomID: room.id)
        let replies = [partial.id: "First and last", completed.id: "Old"]
        _ = try await writer.settleInterruptedWork(quitting: true, replies: replies)
        try await writer.updateMessage(id: partial.id, body: "First", complete: false)
        let rows = try await reader.conversation(roomID: room.id).messages
        #expect(rows.map(\.body) == ["First and last", "Finished"])
        #expect(rows.map(\.complete) == [true, true])
    }

    @Test func conversationRefreshReadsOnlyChangedMessages() async throws {
        let (writer, workspace, initial, agent, _) = try makeStore()
        var room = initial
        try await seed(writer, workspace, &room, agent)
        let reader = try Store(reading: writer)
        for n in 0..<5 {
            try await writer.insert(Message(workspaceID: workspace.id, roomID: room.id, sender: .user,
                                            recipient: .room(room.id), correlationID: "test", body: String(n)))
            let result = try await reader.conversation(roomID: room.id)
            #expect(result.messages.count == n + 1)
            #expect(await reader.decodedHistoryRows == 1)
        }
        let first = try await reader.conversation(roomID: room.id).messages[0]
        #expect(await reader.decodedHistoryRows == 0)
        try await writer.updateMessage(id: first.id, body: "new", complete: true)
        try await writer.setMessagePinned(true, messageID: first.id)
        let changed = try await reader.conversation(roomID: room.id).messages[0]
        #expect(changed.body == "new" && changed.pinnedAt != nil)
        #expect(await reader.decodedHistoryRows == 1)
        try await writer.deleteRoom(room.id)
        #expect(try await reader.conversation(roomID: room.id).messages.isEmpty)
    }

    @Test func composedAndSplitVowelSignsMatchBothWays() async throws {
        let (store, workspace, initial, agent, _) = try makeStore()
        var room = initial
        try await seed(store, workspace, &room, agent)
        for word in ["ಕೋಣ", "කෝප"] {
            let forms = [word.precomposedStringWithCanonicalMapping, word.decomposedStringWithCanonicalMapping]
            #expect(Array(forms[0].utf8) != Array(forms[1].utf8))
            for form in forms {
                try await store.insert(Message(workspaceID: workspace.id, roomID: room.id, sender: .user,
                                               recipient: .room(room.id), correlationID: "text", body: form))
            }
            for form in forms {
                #expect(try await store.searchMessages(form).count == 2)
            }
        }
    }

    @Test func migratesOnceAndRefusesNewerSchemas() async throws {
        let (store, _, _, _, url) = try makeStore()
        #expect(try await store.schemaVersion() == Store.migrations.count)
        _ = try Store(url: url) // reopening does not re-run migrations
        let connection = try SQLiteConnection(path: url.path)
        try connection.execute("PRAGMA user_version = 99")
        #expect(throws: ShadowError.self) { _ = try Store(url: url) }
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        #expect((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o600)
    }

    @Test func openingAnOlderMessageIndexPreservesEditsAndSkipsOrdinaryTurns() async throws {
        let (store, workspace, initial, agent, url) = try makeStore()
        var room = initial
        try await seed(store, workspace, &room, agent)
        let date = Date(timeIntervalSince1970: 42)
        func message(_ text: String, editing id: String? = nil) -> Message {
            Message(workspaceID: workspace.id, roomID: room.id, sender: .user, recipient: .room(room.id),
                    correlationID: "fixture", createdAt: date, body: text, revisionOf: id)
        }
        let original = message("First")
        let edit = message("Second", editing: original.id)
        let another = message("Unrelated")
        for item in [original, edit, another] { try await store.insert(item) }
        let version = try await store.schemaVersion()
        let db = try SQLiteConnection(path: url.path)
        try db.execute("DROP INDEX IF EXISTS message_edits")
        try db.execute("CREATE INDEX IF NOT EXISTS messages_revision ON messages(revision_of)")
        #expect(try await store.revisions(of: original.id).map(\.id) == [original.id, edit.id])

        // A failed index build must leave the older store readable and eligible for retry.
        try db.execute("CREATE TABLE message_edits (value TEXT)")
        let deferred = try Store(url: url)
        #expect(try await deferred.revisions(of: original.id).map(\.id) == [original.id, edit.id])
        #expect(try db.query("PRAGMA index_list(messages)").contains { $0.string("name") == "messages_revision" })
        try db.execute("DROP TABLE message_edits")

        let reopened = try Store(url: url)
        let indexes = try db.query("PRAGMA index_list(messages)")
        #expect(indexes.contains { $0.string("name") == "message_edits" && $0.bool("partial") })
        #expect(!indexes.contains { $0.string("name") == "messages_revision" })
        #expect(try await reopened.schemaVersion() == version)
        let final = message("Third", editing: original.id)
        try await reopened.insert(final)
        let again = try Store(url: url)
        #expect(try await again.revisions(of: original.id).map(\.id) == [original.id, edit.id, final.id])
        #expect(try await again.revisions(of: another.id).map(\.id) == [another.id])
        #expect(try await again.allMessages(roomID: room.id).map(\.id) == [original.id, edit.id, another.id, final.id])
        #expect(try db.query("PRAGMA integrity_check").first?.string("integrity_check") == "ok")
    }

    @Test func taskCreationStoresMessageTaskAndTransitionTogether() async throws {
        var (store, workspace, room, agent, _) = try makeStore()
        try await seed(store, workspace, &room, agent)
        let task = TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: agent.id, correlationID: "c1", objective: "Do it")
        let message = Message(workspaceID: workspace.id, roomID: room.id, sender: .user, recipient: .agent(agent.id), correlationID: "c1", body: "Do it", taskID: task.id)
        try await store.createTask(task, message: message)
        #expect(try await store.messages(roomID: room.id).map(\.body) == ["Do it"])
        #expect(try await store.transitions(taskID: task.id).map(\.to) == [.queued])
        // A failing transaction leaves nothing behind: same IDs again violate the primary key.
        await #expect(throws: ShadowError.self) { try await store.createTask(task, message: Message(workspaceID: workspace.id, roomID: room.id, sender: .user, recipient: .user, correlationID: "c2", body: "second")) }
        #expect(try await store.messages(roomID: room.id).count == 1)
    }

    @Test func illegalTransitionsAreRefused() async throws {
        var (store, workspace, room, agent, _) = try makeStore()
        try await seed(store, workspace, &room, agent)
        let task = TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: agent.id, correlationID: "c", objective: "x")
        try await store.createTask(task, message: nil)
        try await store.transition(task.id, to: .running, reason: "go", dispatch: true)
        try await store.transition(task.id, to: .succeeded, reason: "done", resultSummary: "ok")
        await #expect(throws: ShadowError.self) { try await store.transition(task.id, to: .running, reason: "again") }
        let stored = try #require(try await store.task(task.id))
        #expect(stored.state == .succeeded)
        #expect(stored.dispatchedAt != nil)
        #expect(stored.finishedAt != nil)
        #expect(try await store.transitions(taskID: task.id).map(\.to) == [.queued, .running, .succeeded])
    }

    @Test func restartRecoveryNeverResendsDispatchedWork() async throws {
        var (store, workspace, room, agent, url) = try makeStore()
        try await seed(store, workspace, &room, agent)
        func make(_ objective: String) -> TaskRecord {
            TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: agent.id, correlationID: objective, objective: objective)
        }
        let unsent = make("unsent"), running = make("running"), waiting = make("waiting"), done = make("done")
        for task in [unsent, running, waiting, done] { try await store.createTask(task, message: nil) }
        try await store.transition(running.id, to: .running, reason: "sent", dispatch: true)
        try await store.transition(waiting.id, to: .running, reason: "sent", dispatch: true)
        try await store.openApproval(ApprovalRequest(id: "a1", taskID: waiting.id, agentID: agent.id, roomID: room.id, kind: .edit,
                                                     title: "write", detail: "", diffs: [], options: [], state: .pending, createdAt: .now))
        try await store.transition(done.id, to: .running, reason: "sent", dispatch: true)
        try await store.transition(done.id, to: .succeeded, reason: "ok")
        try await store.insert(Message(workspaceID: workspace.id, roomID: room.id, sender: .agent(agent.id), recipient: .user,
                                       correlationID: "running", body: "partial", complete: false))

        // Simulate a crash: open the same file in a new store and recover.
        let reopened = try Store(url: url)
        let report = try await reopened.recoverAfterRestart()
        #expect(Set(report.interrupted) == [running.id, waiting.id])
        #expect(report.held == [unsent.id])
        #expect(report.expiredApprovals == ["a1"])
        #expect(try await reopened.task(running.id)?.state == .failed)
        #expect(try await reopened.task(running.id)?.failureReason?.contains("not retried") == true)
        #expect(try await reopened.task(waiting.id)?.state == .failed)
        #expect(try await reopened.task(unsent.id)?.state == .paused)
        #expect(try await reopened.task(done.id)?.state == .succeeded)
        #expect(try await reopened.approvals(pendingOnly: true).isEmpty)
        #expect(try await reopened.messages(roomID: room.id).allSatisfy(\.complete))
        // A second recovery changes nothing.
        #expect(try await reopened.recoverAfterRestart() == Store.RecoveryReport())
    }

    @Test func repeatedApprovalReadsKeepRedactingChangedTitles() async throws {
        let (store, workspace, initial, agent, url) = try makeStore()
        var room = initial
        try await seed(store, workspace, &room, agent)
        let task = TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: agent.id, correlationID: "fixture", objective: "test")
        try await store.createTask(task, message: nil)
        try await store.transition(task.id, to: .running, reason: "go", dispatch: true)
        try await store.openApproval(ApprovalRequest(id: "a", taskID: task.id, agentID: agent.id, roomID: room.id, kind: .edit,
                                                     title: "write", detail: "", diffs: [], options: [], state: .pending, createdAt: .now))
        for _ in 0..<2 { #expect(try await store.approvals().first?.title == "write") }
        let db = try SQLiteConnection(path: url.path)
        let unsafeTitle = "Authorization: Bearer " + String(repeating: "x", count: 32)
        try db.run("UPDATE approvals SET title = ? WHERE id = 'a'", [unsafeTitle])
        for _ in 0..<2 {
            let title = try #require(try await store.approvals().first?.title)
            #expect(title == Redactor.redact(unsafeTitle) && title != unsafeTitle)
        }
    }

    @Test func approvalsAreDecidedOnceAndMoveTheTask() async throws {
        var (store, workspace, room, agent, _) = try makeStore()
        try await seed(store, workspace, &room, agent)
        let task = TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: agent.id, correlationID: "c", objective: "x")
        try await store.createTask(task, message: nil)
        try await store.transition(task.id, to: .running, reason: "go", dispatch: true)
        let approval = ApprovalRequest(id: "a", taskID: task.id, agentID: agent.id, roomID: room.id, kind: .edit, title: "write",
                                       detail: "", diffs: [FileDiff(path: "a.txt", oldText: nil, newText: "x", insideWorkspace: true)],
                                       options: [ApprovalOption(id: "allow", kind: "allow_once", name: "Allow")], state: .pending, createdAt: .now)
        try await store.openApproval(approval)
        #expect(try await store.task(task.id)?.state == .awaitingApproval)
        let decided = try await store.decide(approvalID: "a", optionID: "allow", approved: true)
        #expect(decided.state == .approved)
        #expect(try await store.task(task.id)?.state == .running)
        await #expect(throws: ShadowError.self) { try await store.decide(approvalID: "a", optionID: "allow", approved: true) }
        #expect(try await store.approvals(roomID: room.id).first?.diffs.first?.path == "a.txt")
    }

    @Test func memoryRecordsKeepProvenanceAndCanBeEditedAndDeleted() async throws {
        var (store, workspace, room, agent, _) = try makeStore()
        try await seed(store, workspace, &room, agent)
        var record = MemoryRecord(workspaceID: workspace.id, kind: .observation, title: "Build", body: "Uses SwiftPM",
                                  source: "Hermes in R", confidence: .low)
        try await store.save(record)
        record.kind = .userApproved
        record.reviewState = .reviewed
        record.body = "Uses SwiftPM 6"
        try await store.save(record)
        let stored = try #require(try await store.memories(workspaceID: workspace.id).first)
        #expect(stored.kind == .userApproved && stored.reviewState == .reviewed && stored.body == "Uses SwiftPM 6")
        #expect(stored.source == "Hermes in R")
        try await store.deleteMemory(record.id)
        #expect(try await store.memories(workspaceID: workspace.id).isEmpty)
    }

    @Test func activityIsRedactedBeforeItIsStored() async throws {
        let (store, _, _, _, _) = try makeStore()
        try await store.log("test", "used key sk-ant-abcdefghijklmnopqrstuvwxyz")
        #expect(try await store.activity().first?.text == "used key [redacted]")
    }

    @Test func deletingARoomCascades() async throws {
        var (store, workspace, room, agent, _) = try makeStore()
        try await seed(store, workspace, &room, agent)
        try await store.createTask(TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: agent.id, correlationID: "c", objective: "x"),
                                   message: Message(workspaceID: workspace.id, roomID: room.id, sender: .user, recipient: .user, correlationID: "c", body: "x"))
        try await store.deleteRoom(room.id)
        #expect(try await store.tasks().isEmpty)
        #expect(try await store.messages(roomID: room.id).isEmpty)
    }
}

extension StoreTests {
    @Test func openingAStoreWithoutTheLookupIndexPreservesQueuedHistory() async throws {
        let (store, workspace, original, agent, url) = try makeStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var room = original
        try await seed(store, workspace, &room, agent)
        let task = TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: agent.id,
                              correlationID: "history", objective: "Pending")
        try await store.createTask(task, message: nil)
        let connection = try SQLiteConnection(path: url.path)
        try connection.execute("DROP INDEX transitions_by_task")
        let version = try await store.schemaVersion()
        let reopened = try Store(url: url)
        #expect(try await reopened.schemaVersion() == version)
        #expect(try await reopened.task(task.id)?.state == .queued)
        #expect(try await reopened.transitions(taskID: task.id).count == 1)
        let columns = try SQLiteConnection(path: url.path).query("PRAGMA index_info(transitions_by_task)")
        #expect(columns.compactMap { $0.string("name") } == ["task_id"])
    }
}
