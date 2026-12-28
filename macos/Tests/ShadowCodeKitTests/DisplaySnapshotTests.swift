import Foundation
import Testing
@testable import ShadowCodeKit

extension StoreTests {
    /// Keep a transaction open across observations only in this fixture. A display
    /// refresh should see committed state without waiting for a writer to finish.
    @Test func roomRefreshReadsOnlyCommittedHistoryAndTasks() async throws {
        let home = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: home.appendingPathComponent("data")),
                                secrets: MemorySecretStore(), home: home, llamaServer: nil)
        let w = Workspace(name: "Project", rootPath: home.path)
        var room = Room(workspaceID: w.id, title: "Queue")
        let agent = AgentRecord(kind: .hermes, name: "Fixture", executablePath: "/bin/true", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await seed(c.store, w, &room, agent)
        let task = TaskRecord(workspaceID: w.id, roomID: room.id, ownerAgentID: agent.id,
                              correlationID: "one", objective: "queued")
        try await c.store.createTask(task, message: nil)
        try await c.store.beginFixtureWrite()
        try await c.store.stagePause()
        #expect(try await c.store.shortTasks(roomID: nil) == nil)
        #expect(try await c.store.shortTasks(roomID: room.id) == nil)
        #expect(try await c.tasks().first?.state == .queued)
        #expect(try await c.tasks(roomID: room.id).first?.state == .queued)
        let message = Message(workspaceID: w.id, roomID: room.id, sender: .user, recipient: .room(room.id),
                              correlationID: "one", body: "pending")
        try await c.store.insert(message)
        #expect(try await c.messages(roomID: room.id).isEmpty)
        #expect(try await c.conversation(roomID: room.id).messages.isEmpty)
        try await c.store.endFixtureWrite(commit: true)
        #expect(try await c.tasks().first?.state == .paused)
        #expect(try await c.messages(roomID: room.id).map(\.id) == [message.id])
        try await c.store.beginFixtureWrite()
        try await c.store.setMessagePinned(true, messageID: message.id)
        #expect(try await c.conversation(roomID: room.id).messages.first?.pinnedAt == nil)
        try await c.store.endFixtureWrite(commit: false)
        #expect(try await c.messages(roomID: room.id).first?.pinnedAt == nil)
    }

    @Test func memoryExportReadsCommittedSelectionAndReviewState() async throws {
        let home = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: home.appendingPathComponent("data")),
                                secrets: MemorySecretStore(), home: home, llamaServer: nil, adapters: [:])
        let w = Workspace(name: "Project", rootPath: home.path)
        try await c.store.insert(w)
        let chosen = MemoryRecord(workspaceID: w.id, kind: .observation, title: "Draft", body: "Committed",
                                  source: "You", reviewState: .needsReview)
        _ = try await c.store.save(chosen)
        _ = try await c.store.save(MemoryRecord(workspaceID: w.id, kind: .observation, title: "Other", body: "Excluded",
                                                source: "You", reviewState: .needsReview))
        try await c.store.beginFixtureWrite()
        try await c.store.stageMemoryReview()
        let selected = try JSONValue.decode(try await c.exportMemories(workspaceID: w.id, ids: [chosen.id], format: .json))
        #expect(selected["project"].string == "Project")
        #expect(selected["records"][0]["body"].string == "Committed")
        #expect(selected["records"][0]["reviewState"].string == chosen.reviewState.rawValue)
        #expect(selected["records"].array?.count == 1)
        try await c.store.endFixtureWrite(commit: true)
        let all = try await c.exportMemories(workspaceID: w.id, ids: nil, format: .markdown)
        let text = String(decoding: all, as: UTF8.self)
        #expect(text.contains("Reviewed text"))
        #expect(text.contains("Excluded"))
        #expect(text.contains("State: Approved"))
        let empty = try await c.exportMemories(workspaceID: w.id, ids: [], format: .markdown)
        #expect(!String(decoding: empty, as: UTF8.self).contains("## "))
        await c.shutdown()
    }

    @Test func failedNestedDraftSavePreservesOtherChangesOnCommit() async throws {
        let (store, workspace, initial, agent, url) = try makeStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var room = initial
        try await seed(store, workspace, &room, agent)
        let db = try SQLiteConnection(path: url.path)
        try db.execute("""
            CREATE TRIGGER no_file BEFORE INSERT ON draft_attachments
            BEGIN SELECT RAISE(ABORT, 'cannot save file list'); END
            """)
        let first = Draft(roomID: room.id, body: "Keep me", updatedAt: Date(timeIntervalSince1970: 123))
        let next = Draft(roomID: room.id, body: "Partial", attachments: ["file.txt"],
                         updatedAt: first.updatedAt.addingTimeInterval(1))
        try await store.beginFixtureWrite()
        #expect(try await store.saveDraft(first))
        await #expect(throws: ShadowError.self) { try await store.saveDraft(next) }
        #expect(try await store.draft(roomID: room.id) == first)
        try await store.endFixtureWrite(commit: true)
        let reader = try Store(reading: store)
        #expect(try await reader.draft(roomID: room.id) == first)
    }

    @Test func readOnlyExportAndDraftSeeCommittedRoomWhileWriterIsBusy() async throws {
        let home = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: home.appendingPathComponent("data")),
                                secrets: MemorySecretStore(), home: home, llamaServer: nil, adapters: [:])
        let w = Workspace(name: "Project", rootPath: home.path)
        var room = Room(workspaceID: w.id, title: "Reading")
        let agent = AgentRecord(kind: .hermes, name: "Fixture", executablePath: "/bin/true", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await seed(c.store, w, &room, agent)
        let saved = Draft(roomID: room.id, body: "Saved", mentions: [agent.id])
        _ = try await c.saveDraft(saved)
        let text = "Visible after commit 🦉"
        let message = Message(workspaceID: w.id, roomID: room.id, sender: .user, recipient: .room(room.id),
                              correlationID: "one", body: text)
        let late = Draft(roomID: room.id, body: "Still writing", updatedAt: saved.updatedAt.addingTimeInterval(1))
        try await c.store.beginFixtureWrite()
        try await c.store.insert(message)
        _ = try await c.store.saveDraft(late)
        #expect(try await c.draft(roomID: room.id)?.body == saved.body)
        #expect(try await c.draft(roomID: room.id)?.mentions == saved.mentions)
        let before = try await c.exportRoom(room.id, format: .markdown)
        #expect(!String(decoding: before, as: UTF8.self).contains(text))
        try await c.store.endFixtureWrite(commit: true)
        #expect(try await c.draft(roomID: room.id)?.body == late.body)
        let after = try await c.exportRoom(room.id, format: .markdown)
        #expect(String(decoding: after, as: UTF8.self).contains(text))
        try await c.store.beginFixtureWrite()
        _ = try await c.store.saveDraft(Draft(roomID: room.id, body: "", updatedAt: late.updatedAt.addingTimeInterval(1)))
        #expect(try await c.draft(roomID: room.id)?.body == late.body)
        try await c.store.endFixtureWrite(commit: false)
        #expect(try await c.draft(roomID: room.id)?.body == late.body)
        await c.shutdown()
    }

    /// SC-105: a long search must not hold up a save, so it reads on the display connection.
    @Test func searchReadsMessagesBesideTheWriter() async throws {
        let home = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: home.appendingPathComponent("data")),
                                secrets: MemorySecretStore(), home: home, llamaServer: nil, adapters: [:])
        let w = Workspace(name: "Project", rootPath: home.path)
        var room = Room(workspaceID: w.id, title: "Search")
        let agent = AgentRecord(kind: .hermes, name: "Fixture", executablePath: "/bin/true", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await seed(c.store, w, &room, agent)
        let message = Message(workspaceID: w.id, roomID: room.id, sender: .user, recipient: .room(room.id),
                              correlationID: "one", body: "Ein Schlüssel and a key")
        try await c.store.beginFixtureWrite()
        try await c.store.insert(message)
        for word in ["schlüssel", "a key"] { #expect(try await c.search(word).messages.isEmpty, "\(word)") }
        try await c.store.endFixtureWrite(commit: true)
        for word in ["schlüssel", "a key"] { #expect(try await c.search(word).messages.map(\.id) == [message.id], "\(word)") }
        await c.shutdown()
    }

    /// Pin the display connection across calls in the fixture only. A normal
    /// transcript read occupies its actor until the whole history is decoded.
    /// A separate composer reader can see later commits immediately.
    @Test func draftDoesNotShareALongDisplaySnapshot() async throws {
        let home = temporaryDirectory()
        let c = try Coordinator(paths: AppPaths(root: home.appendingPathComponent("data")),
                                secrets: MemorySecretStore(), home: home, llamaServer: nil, adapters: [:])
        let w = Workspace(name: "Project", rootPath: home.path)
        var room = Room(workspaceID: w.id, title: "Draft")
        let agent = AgentRecord(kind: .hermes, name: "Fixture", executablePath: "/bin/true", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await seed(c.store, w, &room, agent)
        let earlier = Draft(roomID: room.id, body: "Earlier")
        let later = Draft(roomID: room.id, body: "Latest 🌲", mentions: [agent.id],
                          updatedAt: earlier.updatedAt.addingTimeInterval(1))
        _ = try await c.saveDraft(earlier)
        let display = await c.displayStore
        try await display.beginFixtureRead()
        #expect(try await display.draft(roomID: room.id)?.body == earlier.body)
        _ = try await c.saveDraft(later)
        #expect(try await display.draft(roomID: room.id)?.body == earlier.body)
        let fresh = try await c.draft(roomID: room.id)
        #expect(fresh?.body == later.body)
        #expect(fresh?.mentions == later.mentions)
        try await display.endFixtureRead()
        #expect(try await display.draft(roomID: room.id)?.body == later.body)
        await c.shutdown()
    }

    @Test func snapshotStaysConsistentWhileAnotherConnectionCommits() throws {
        let url = temporaryDirectory().appendingPathComponent("snapshot.sqlite")
        let writer = try SQLiteConnection(path: url.path)
        try writer.execute("CREATE TABLE versions (number INTEGER)")
        try writer.execute("INSERT INTO versions VALUES (1)")
        let reader = try SQLiteConnection(path: url.path, readOnly: true)
        func version() throws -> Int? { try reader.query("SELECT number FROM versions").first?.int("number") }
        try reader.transaction(readOnly: true) {
            #expect(try version() == 1)
            try writer.execute("UPDATE versions SET number = 2")
            #expect(try version() == 1)
        }
        #expect(try version() == 2)
    }

    @Test func shortAndLongViewsKeepTiedTimestampsAndCustomFields() async throws {
        let (writer, w, initial, agent, _) = try makeStore()
        var room = initial
        try await seed(writer, w, &room, agent)
        let time = Date(timeIntervalSince1970: 1234)
        let messages = (0...512).map { i in
            Message(workspaceID: w.id, roomID: room.id, sender: .user, recipient: .room(room.id),
                    correlationID: "same", createdAt: time, body: "Turn \(i)",
                    artifactLinks: i == 512 ? ["notes.txt"] : [], mentions: i == 512 ? [agent.id] : [])
        }
        try await writer.seedTranscript(Array(messages.dropLast()))
        #expect(try await !writer.needsSnapshot(historyIn: room.id))
        #expect(try await writer.messages(roomID: room.id, limit: 2) == Array(messages[510...511]))
        try await writer.insert(messages[512])
        #expect(try await writer.needsSnapshot(historyIn: room.id))
        let display = try Store(reading: writer)
        #expect(try await display.messages(roomID: room.id, limit: 2) == Array(messages.suffix(2)))
        #expect(try await display.allMessages(roomID: room.id) == messages)
        #expect(try await display.transcript(roomID: room.id) == messages)
        #expect(try await display.messages(roomID: room.id, limit: 0).isEmpty)
    }

    @Test func inboxAndRoomCardsShowOnlyCommittedDecisions() async throws {
        let fixture = try await EditConflictTests().persistenceFixture()
        let c = fixture.coordinator
        let id = fixture.conflict.first.approvalID
        let before = try await c.approvals()
        try #require(before.count == 2)
        try await c.store.beginFixtureWrite()
        try await c.store.stageDenial(of: id)
        let writer = try await c.store.approvals(pendingOnly: true)
        let inbox = try await c.approvals()
        let cards = try await c.approvals(roomID: fixture.roomID, pendingOnly: true)
        try await c.store.endFixtureWrite(commit: false)
        #expect(writer == before.filter { $0.id != id })
        #expect(inbox == before)
        #expect(cards == before)
        #expect(try await c.approvals(pendingOnly: true) == before)

        try await c.decide(approvalID: id, optionID: "deny")
        let history = try await c.approvals(roomID: fixture.roomID)
        #expect(history.map(\.id) == before.map(\.id))
        #expect(history.first { $0.id == id }?.state == .denied)
        #expect(try await c.approvals(pendingOnly: true) == writer)
        #expect(try await c.approvals(roomID: "unrelated").isEmpty)
        await c.shutdown()
    }

    @Test func reviewSeesCommittedApprovalsAndResolutionRechecksTheWriter() async throws {
        let fixture = try await EditConflictTests().persistenceFixture()
        let c = fixture.coordinator
        let id = fixture.conflict.first.approvalID
        try await c.store.beginFixtureWrite()
        try await c.store.stageDenial(of: id)
        let during = try await c.detectEditConflicts(roomID: fixture.roomID)
        try await c.store.endFixtureWrite(commit: false)
        #expect(during == [fixture.conflict])
        #expect(try await c.detectEditConflicts(roomID: fixture.roomID) == [fixture.conflict])

        let display = await c.displayStore
        try await display.beginFixtureRead()
        let earlier = try await display.approvals(roomID: fixture.roomID, pendingOnly: true)
        #expect(earlier.count == 2)
        try await c.store.decide(approvalID: id, optionID: "deny", approved: false)
        #expect(try await display.approvals(roomID: fixture.roomID, pendingOnly: true) == earlier)
        do {
            _ = try await c.resolveEditConflict(fixture.conflict, choice: .keepFirst)
            Issue.record("A rejected edit was still accepted for publication")
        } catch ShadowError.denied(let reason) {
            #expect(reason.contains("out of date"))
        }
        try await display.endFixtureRead()
        #expect(try await c.detectEditConflicts(roomID: fixture.roomID).isEmpty)
        #expect(try await c.undoableConflictResolutions().isEmpty)
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == fixture.base)
        await c.shutdown()
    }

    @Test func toolLogNeverPublishesAPartialStatusChange() async throws {
        let setup = try await CoordinatorTests().make(paused: true)
        let c = setup.coordinator
        let room = setup.room.id
        let task = try #require(try await c.send("Preview", roomID: room).first)
        try await c.store.recordToolCall(taskID: task.id, roomID: room, callID: "read",
                                         title: "Read 🌲", kind: "read", status: "running")
        let saved = try await c.toolCalls(roomID: room)
        #expect(saved.map(\.status) == ["running"])

        try await c.store.beginFixtureWrite()
        try await c.store.recordToolCall(taskID: task.id, roomID: room, callID: "read",
                                         title: nil, kind: nil, status: "completed")
        try await c.store.recordToolCall(taskID: task.id, roomID: room, callID: "write",
                                         title: "Save", kind: "edit", status: "pending")
        let during = try await c.toolCalls(roomID: room)
        try await c.store.endFixtureWrite(commit: true)
        #expect(during == saved)
        let after = try await c.toolCalls(roomID: room)
        #expect(after.map(\.title) == ["Read 🌲", "Save"])
        #expect(after.map(\.status) == ["completed", "pending"])
        #expect(after.first?.id == saved.first?.id)
        #expect(try await c.store.toolCalls(taskID: task.id) == after)

        try await c.store.beginFixtureWrite()
        try await c.store.recordToolCall(taskID: task.id, roomID: room, callID: "write",
                                         title: nil, kind: nil, status: "failed")
        let transient = try await c.toolCalls(roomID: room)
        try await c.store.endFixtureWrite(commit: false)
        #expect(transient == after)
        #expect(try await c.toolCalls(roomID: room) == after)
        await c.shutdown()
    }

    @Test func longToolLogChangesReaderWithoutMixingReplies() async throws {
        let setup = try await CoordinatorTests().make(paused: true)
        let c = setup.coordinator
        let room = setup.room.id
        let first = try #require(try await c.send("One", roomID: room).first)
        let second = try #require(try await c.send("Two", roomID: room).first)
        for i in 0..<512 {
            try await c.store.recordToolCall(taskID: i.isMultiple(of: 2) ? first.id : second.id,
                                             roomID: room, callID: String(i / 2),
                                             title: "Read \(i)", kind: "read", status: "completed")
        }
        let initial = try await c.toolCalls(roomID: room)
        #expect(initial.count == 512)
        #expect(try await c.store.shortToolLog(roomID: room) == initial)
        let reader = await c.displayStore
        try await reader.beginFixtureRead()
        let pinned = try await reader.toolCalls(roomID: room)
        try await c.store.recordToolCall(taskID: second.id, roomID: room, callID: "last",
                                         title: "Summary", kind: "report", status: "running")
        let during = try await c.toolCalls(roomID: room)
        try await reader.endFixtureRead()
        #expect(pinned == initial)
        #expect(during.count == 512)
        #expect(try await c.store.shortToolLog(roomID: room) == nil)
        let final = try await c.toolCalls(roomID: room)
        #expect(final.count == 513)
        #expect(final.dropLast().elementsEqual(initial))
        #expect(final.last?.callID == "last")
        #expect(final.last?.taskID == second.id)
        #expect(try await c.store.toolCalls(taskID: first.id) == final.filter { $0.taskID == first.id })
        #expect(try await c.store.toolCalls(taskID: second.id) == final.filter { $0.taskID == second.id })
        #expect(try await c.toolCalls(roomID: "another room").isEmpty)
        await c.shutdown()
    }

    /// A background room can cross the display threshold even when the
    /// selected room has only one new task. Hold the display snapshot open
    /// to make the reader choice observable without a timing threshold.
    @Test func aSmallRoomReadsNewTasksBesideALargePinnedBackgroundRoom() async throws {
        let setup = try await CoordinatorTests().make(paused: true)
        let c = setup.coordinator
        let first = setup.room
        let second = try await c.createRoom(workspaceID: first.workspaceID, title: "Selected", agentIDs: [setup.agent.id])
        try await c.setPaused(true, roomID: second.id)
        for i in 0...512 {
            let task = TaskRecord(workspaceID: first.workspaceID, roomID: first.id, ownerAgentID: setup.agent.id,
                                  correlationID: "background", objective: "Waiting \(i)", state: .paused)
            try await c.store.createTask(task, message: nil)
        }
        let display = await c.displayStore
        try #require(display !== c.store)
        try await display.beginFixtureRead()
        let original = try await display.openTasks(roomID: second.id, includeHistory: true)
        let sent = try await c.send("Second only", roomID: second.id)
        let added = try #require(sent.first)
        #expect(sent.count == 1 && added.state == .paused && added.dispatchedAt == nil)
        let selected = try await c.tasks(roomID: second.id)
        let pinned = try await display.openTasks(roomID: second.id, includeHistory: true)
        let global = try await c.tasks()
        try await display.endFixtureRead()
        #expect(original.isEmpty && pinned.isEmpty)
        #expect(selected.map(\.id) == [added.id])
        #expect(global.count == 513 && global.allSatisfy { $0.roomID == first.id })
        #expect(try await c.tasks().count == 514)
        #expect(try await c.tasks(roomID: second.id).map(\.id) == [added.id])
        await c.shutdown()
    }

    /// The global list has caught up while the other room is visible.
    /// Keep the long reader on its earlier snapshot through the switch back.
    @Test func returningToAPausedBurstDoesNotWaitForALongDisplayRead() async throws {
        let setup = try await CoordinatorTests().make(paused: true)
        let c = setup.coordinator
        let first = setup.room.id
        let second = try await c.createRoom(workspaceID: setup.workspace.id, title: "Other", agentIDs: [setup.agent.id])
        try await c.setPaused(true, roomID: second.id)
        for i in 1...510 { _ = try await c.send("First \(i)", roomID: first) }
        try #require(try await c.tasks().count == 510)
        try #require(try await c.conversation(roomID: first).messages.count == 510)
        let reader = await c.displayStore
        try #require(reader !== c.store)
        try await reader.beginFixtureRead()
        let pinned = try await reader.openTasks(roomID: first, includeHistory: true)
        for i in 511...514 {
            _ = try await c.send("First \(i)", roomID: first)
            if i == 513 { _ = try await c.send("Second only", roomID: second.id) }
        }
        let global = try await c.tasks()
        let other = try await c.conversation(roomID: second.id)
        let otherTasks = try await c.tasks(roomID: second.id)
        let conversation: [Message]?
        do { conversation = try await c.conversation(roomID: first).messages }
        catch {
            Issue.record("Switch-back read reached the pinned display connection: \(error)")
            conversation = nil
        }
        let selected = try await c.tasks(roomID: first)
        let stillPinned = try await reader.openTasks(roomID: first, includeHistory: true)
        try await reader.endFixtureRead()
        #expect(pinned.count == 510 && stillPinned == pinned)
        #expect(global.count == 515)
        #expect(other.messages.map(\.body) == ["Second only"])
        #expect(otherTasks.count == 1 && otherTasks.first?.roomID == second.id)
        #expect(conversation?.map(\.body) == (1...514).map { "First \($0)" })
        #expect(selected.count == 514 && selected == global.filter { $0.roomID == first })
        let fresh = try Store(reading: c.store)
        #expect(try await fresh.openTasks(roomID: first, includeHistory: true) == selected)
        #expect(try await fresh.transcript(roomID: first) == conversation)
        await c.shutdown()
    }

    @Test func pausedReturnChecksMessageAndTaskChangesFromAnotherConnection() async throws {
        let setup = try await CoordinatorTests().make(paused: true)
        let c = setup.coordinator
        let id = setup.room.id
        // Open before the burst, while no idle WAL copy can be in flight.
        let other = try Store(url: c.store.url)
        for i in 1...511 { _ = try await c.send("Earlier \(i)", roomID: id) }
        try #require(try await c.conversation(roomID: id).messages.count == 511)
        _ = try await c.send("Earlier 512", roomID: id)
        let earlier = try await c.conversation(roomID: id)
        #expect(earlier.messages.count == 512)
        #expect(await c.store.decodedHistoryRows == 1)
        let first = try #require(earlier.messages.first)
        try #require(first.pinnedAt == nil)
        // One taskless reply sends the transcript, but not the queue, to
        // the long reader. Both connections have now seen the unpinned row.
        let reply = Message(workspaceID: setup.workspace.id, roomID: id, sender: .agent(setup.agent.id),
                            recipient: .user, correlationID: first.correlationID, body: "Answer")
        try await c.store.insert(reply)
        let displayed = try await c.conversation(roomID: id)
        try #require(displayed.messages.count == 513 && displayed.messages.first?.pinnedAt == nil)
        try await other.setMessagePinned(true, messageID: first.id)
        // The queue snapshot is newer than the writer's last conversation.
        try #require(try await c.tasks().count == 512)
        _ = try await c.send("Next", roomID: id)
        let global = try await c.tasks()
        try #require(global.count == 513)
        let returned = try #require(try await c.store.shortConversation(roomID: id))
        #expect(returned.messages.first?.pinnedAt != nil)
        #expect(try await other.transcript(roomID: id) == returned.messages)
        #expect(try await c.store.shortTasks(roomID: id) == global)
        let task = try #require(global.first)
        try await other.savePlan(taskID: task.id, steps: [PlanStep(id: 1, text: "Updated", status: "completed")])
        #expect(try await c.store.shortTasks(roomID: id) == nil)
        #expect(try await c.store.shortConversation(roomID: id) == nil)
        #expect(try await c.tasks(roomID: id).first?.plan.first?.text == "Updated")
        let fallback = try await c.conversation(roomID: id)
        #expect(fallback.messages.first?.pinnedAt != nil)
        #expect(fallback.messages == returned.messages)
        await c.shutdown()
    }

    @Test func pausedReturnKeepsLargeRepliesAndLongHistoriesOffTheWriter() async throws {
        let setup = try await CoordinatorTests().make(paused: true)
        let c = setup.coordinator
        let id = setup.room.id
        for i in 1...512 { _ = try await c.send("Earlier \(i)", roomID: id) }
        try #require(try await c.tasks().count == 512)
        _ = try await c.send("Next", roomID: id)
        // A pending addition is not a verified queue snapshot yet.
        #expect(try await c.store.shortTasks(roomID: id) == nil)
        try #require(try await c.tasks().count == 513)
        let history = try #require(try await c.store.shortConversation(roomID: id))
        let first = try #require(history.messages.first)
        try await c.store.beginFixtureWrite()
        #expect(try await c.store.shortConversation(roomID: id) == nil)
        #expect(try await c.store.shortTasks(roomID: id) == nil)
        try await c.store.endFixtureWrite(commit: false)
        let large = String(repeating: "🌲", count: 262_144)
        try await c.store.updateMessage(id: first.id, body: large, complete: true)
        #expect(try await c.store.shortConversation(roomID: id) == nil)
        #expect(try await c.conversation(roomID: id).messages.first?.body == large)
        try await c.store.updateMessage(id: first.id, body: first.body, complete: true)
        let replies = (1...512).map { i in
            Message(workspaceID: setup.workspace.id, roomID: id, sender: .agent(setup.agent.id),
                    recipient: .user, correlationID: "reply", body: "Answer \(i)")
        }
        try await c.store.seedTranscript(Array(replies.dropLast()))
        #expect(try await c.store.shortConversation(roomID: id)?.messages.count == 1_024)
        try await c.store.insert(replies[511])
        #expect(try await c.store.shortConversation(roomID: id) == nil)
        let full = try await c.conversation(roomID: id)
        #expect(full.messages.count == 1_025 && full.messages.last?.id == replies[511].id)
        #expect(full.messages.first?.body == first.body)
        await c.shutdown()
    }

    @Test func aPausedBurstExtendsTheLastSnapshotOnlyUntilAnotherWrite() async throws {
        let setup = try await CoordinatorTests().make(paused: true)
        let c = setup.coordinator
        let room = setup.room
        for i in 0..<512 {
            let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: setup.agent.id,
                                  correlationID: "prior", objective: "Earlier \(i)", state: .paused)
            try await c.store.createTask(task, message: nil)
        }
        let before = try await c.tasks()
        try #require(before.count == 512)
        let reader = await c.displayStore
        try await reader.beginFixtureRead()
        let pinned = try await reader.openTasks(includeHistory: true)
        let first = try await c.send("Next", roomID: room.id)
        let draft = Draft(roomID: room.id, body: "Last")
        let second = try await c.sendDraft(draft, attachmentList: "", quickChat: false)
        let observed = try await c.tasks()
        let stillPinned = try await reader.openTasks(includeHistory: true)
        try await reader.endFixtureRead()
        #expect(pinned == before && stillPinned == before)
        #expect(observed.map(\.id) == (second + first + before).map(\.id))
        let persisted = try await reader.openTasks(includeHistory: true)
        #expect(observed.elementsEqual(persisted))
        let repeated = try await c.tasks()
        #expect(repeated.elementsEqual(persisted))
        let changed = try #require(before.last)
        try await c.store.savePlan(taskID: changed.id, steps: [PlanStep(id: 1, text: "Changed", status: "completed")])
        _ = try await c.send("After the edit", roomID: room.id)
        #expect(try await c.store.shortTasks(roomID: nil) == nil)
        let latest = try await c.tasks()
        #expect(latest.count == 515 && latest.last?.plan.first?.text == "Changed")
        await c.shutdown()
    }

    @Test func pausedSnapshotsRespectTiesRollbackAndOtherConnections() async throws {
        let setup = try await CoordinatorTests().make(paused: true)
        let c = setup.coordinator
        let room = try #require(try await c.room(setup.room.id))
        let time = Date(timeIntervalSince1970: 1234)
        func task(_ name: String, _ date: Date) -> TaskRecord {
            TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: setup.agent.id,
                       correlationID: name, objective: name, createdAt: date)
        }
        let first = task("First", time)
        let second = task("Second", time)
        let older = task("Older", time.addingTimeInterval(-1))
        _ = try await c.store.commitTurn([first], message: nil, in: room, branch: nil)
        #expect(try await c.tasks().map(\.id) == [first.id])
        _ = try await c.store.commitTurn([second], message: nil, in: room, branch: nil)
        #expect(try await c.tasks().map(\.id) == [second.id, first.id])
        _ = try await c.store.commitTurn([older], message: nil, in: room, branch: nil)
        let ordered = try await c.tasks()
        #expect(ordered.map(\.id) == [second.id, first.id, older.id])
        try await c.store.beginFixtureWrite()
        try await c.store.savePlan(taskID: first.id, steps: [PlanStep(id: 1, text: "Uncommitted", status: "completed")])
        let during = try await c.tasks()
        try await c.store.endFixtureWrite(commit: false)
        #expect(during == ordered)
        #expect(try await c.tasks() == ordered)
        let other = try Store(url: c.store.url)
        try await other.savePlan(taskID: first.id, steps: [PlanStep(id: 2, text: "Saved", status: "completed")])
        let refreshed = try await c.tasks()
        #expect(refreshed.map(\.id) == ordered.map(\.id))
        #expect(refreshed.first { $0.id == first.id }?.plan.first?.text == "Saved")
        try await c.store.changeOlderTaskOnInsert()
        _ = try await c.send("After trigger", roomID: room.id)
        let changed = try await c.tasks()
        #expect(changed.first { $0.id == first.id }?.objective == "Revised")
        try await c.store.deleteRoom(room.id)
        #expect(try await c.tasks().isEmpty)
        await c.shutdown()
    }

    @Test func largeTaskListsSwitchReadersWithoutDroppingLiveWork() async throws {
        let setup = try await CoordinatorTests().make(paused: true)
        let c = setup.coordinator
        let room = setup.room
        let custom = Budget(maxTurns: 4, maxTokens: 3072, deadlineSeconds: 125)
        let time = Date(timeIntervalSince1970: 1234)
        let tasks = (0...512).map { i in
            TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: setup.agent.id,
                       correlationID: "queue", objective: "Waiting \(i)", dependencies: i == 512 ? ["earlier"] : [],
                       budget: i == 512 ? custom : .standard, createdAt: time)
        }
        for task in tasks.dropLast() { try await c.store.createTask(task, message: nil) }
        #expect(try await !c.store.needsSnapshot(historyIn: nil))
        #expect(try await c.store.shortTasks(roomID: room.id)?.count == 512)
        #expect(try await c.store.shortTasks(roomID: nil)?.count == 512)
        #expect(try await c.tasks().map(\.id) == tasks.dropLast().reversed().map(\.id))
        try await c.store.createTask(tasks[512], message: nil)
        #expect(try await c.store.needsSnapshot(historyIn: nil))
        #expect(try await c.store.shortTasks(roomID: room.id) == nil)
        #expect(try await c.store.shortTasks(roomID: nil) == nil)
        #expect(try await !c.store.needsSnapshot(historyIn: room.id))
        let global = try await c.tasks()
        #expect(global.map(\.id) == tasks.reversed().map(\.id))
        #expect(global.first?.budget == custom)
        #expect(global.first?.dependencies == ["earlier"])
        #expect(try await c.tasks(roomID: room.id) == global)
        await c.shutdown()
    }

    @Test func budgetPrecedenceAndRefreshSurviveFastAdmission() async throws {
        let setup = try await CoordinatorTests().make(paused: true)
        let c = setup.coordinator
        let id = setup.room.id
        try await c.store.setSetting("budget.max_turns", "3")
        try await c.store.setSetting("budget.max_tokens", "2090")
        try await c.store.setSetting("budget.deadline_seconds", "120")
        let standing = Budget(maxTurns: 3, maxTokens: 2090, deadlineSeconds: 120)
        #expect(try await c.send("standing", roomID: id).first?.budget == standing)
        try await c.store.setSetting("budget.max_turns", "invalid")
        #expect(try await c.send("changed", roomID: id).first?.budget.maxTurns == Budget.standard.maxTurns)
        var room = try #require(try await c.room(id))
        room.budget = Budget(maxTurns: 5, maxTokens: 8000, deadlineSeconds: 240)
        let updated = try await c.updateRoom(room)
        let turn = try #require(try await c.send("room", roomID: id).first)
        #expect(turn.budget == updated.budget)
        #expect(try await c.send("explicit", roomID: id, budget: .standard).first?.budget == .standard)
        let display = try Store(reading: c.store)
        #expect(try await display.task(turn.id)?.budget == updated.budget)
        #expect(try await display.openTasks(roomID: id).count == 4)
        await c.shutdown()
    }

    @Test func displayHandleCannotCreateOrChangeDatabase() async throws {
        let (writer, _, _, _, url) = try makeStore()
        let missing = url.deletingLastPathComponent().appendingPathComponent("missing.sqlite")
        #expect(throws: ShadowError.self) {
            _ = try SQLiteConnection(path: missing.path, readOnly: true)
        }
        #expect(!FileManager.default.fileExists(atPath: missing.path))

        let display = try Store(reading: writer)
        try await writer.setSetting("snapshot", "committed")
        await #expect(throws: ShadowError.self) {
            try await display.setSetting("snapshot", "replaced")
        }
        #expect(try await display.setting("snapshot") == "committed")
        #expect(try await writer.setting("snapshot") == "committed")
    }

    @Test func addingAnEditAfterAPlainTranscriptRebuildsTheVersionPicker() async throws {
        let (writer, workspace, initial, agent, _) = try makeStore()
        var room = initial
        try await seed(writer, workspace, &room, agent)
        let reader = try Store(reading: writer)
        let time = Date(timeIntervalSince1970: 1000)
        func message(_ body: String, branch: String = Branch.main, revision: String? = nil) -> Message {
            Message(workspaceID: workspace.id, roomID: room.id, sender: .user, recipient: .room(room.id),
                    correlationID: "one", createdAt: time, body: body, branchID: branch, revisionOf: revision)
        }
        let original = message("Original")
        let unrelated = message("Same correlation")
        try await writer.insert(original)
        try await writer.insert(unrelated)
        let plain = try await reader.conversation(roomID: room.id)
        #expect(plain.messages == [original, unrelated])
        #expect(plain.revisions.isEmpty)

        // A message outside the active branch stays hidden even if its branch
        // record is unavailable. The version picker still shows both edits.
        let alternate = message("Another version", branch: "not-active", revision: original.id)
        let last = message("Newest", revision: original.id)
        try await writer.insert(alternate)
        try await writer.insert(last)
        let updated = try await reader.conversation(roomID: room.id)
        #expect(updated.messages == [original, unrelated, last])
        #expect(updated.revisions == [original.id: [original, alternate, last]])
        #expect(plain.messages == [original, unrelated])
    }
}

private extension Store {
    func seedTranscript(_ messages: [Message]) throws {
        try db.transaction {
            for message in messages { try insert(message) }
        }
    }

    func stageMemoryReview() throws {
        try db.execute("UPDATE memory_records SET body = 'Reviewed text', review_state = 'reviewed' WHERE title = 'Draft'")
    }
    func stageDenial(of id: String) throws {
        try db.run("UPDATE approvals SET state = 'denied' WHERE id = ?", [id])
    }
    func changeOlderTaskOnInsert() throws {
        try db.execute("""
            CREATE TEMP TRIGGER revise_prior_task AFTER INSERT ON tasks BEGIN
                UPDATE tasks SET objective = 'Revised' WHERE objective = 'First';
            END
            """)
    }
    func stagePause() throws { try db.execute("UPDATE tasks SET state = 'paused'") }
    func beginFixtureRead() throws { try db.execute("BEGIN DEFERRED") }
    func endFixtureRead() throws { try db.execute("ROLLBACK") }
    func beginFixtureWrite() throws { try db.execute("BEGIN IMMEDIATE") }
    func endFixtureWrite(commit: Bool) throws { try db.execute(commit ? "COMMIT" : "ROLLBACK") }
}
