import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct RoomLifecycleTests {
    func make() async throws -> (Coordinator, Workspace, AgentRecord, URL) {
        let root = temporaryDirectory()
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try Data("print(1)\n".utf8).write(to: project.appendingPathComponent("main.py"))
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: [:])
        let workspace = try await coordinator.addWorkspace(name: "P", folder: project)
        let agent = AgentRecord(kind: .hermes, name: "Hermes", executablePath: "/bin/true", modelID: nil, state: .connected,
                                lastCheckAt: nil, lastCheckSummary: "")
        try await coordinator.store.save(agent)
        return (coordinator, workspace, agent, project)
    }

    @Test func createValidatesAndKeepsPurposeInstructionsAndLimits() async throws {
        let (c, w, agent, _) = try await make()
        await #expect(throws: ShadowError.self) { try await c.createRoom(workspaceID: w.id, title: "  ", agentIDs: []) }
        await #expect(throws: ShadowError.self) { try await c.createRoom(workspaceID: "nope", title: "R", agentIDs: []) }
        await #expect(throws: ShadowError.self) {
            try await c.createRoom(workspaceID: w.id, title: "R", agentIDs: [], budget: Budget(maxTurns: 0, maxTokens: 5000, deadlineSeconds: 60))
        }
        #expect(try await c.rooms().isEmpty) // failures leave nothing behind
        let room = try await c.createRoom(workspaceID: w.id, title: " Review ", agentIDs: [agent.id, "unknown"],
                                          objective: "Find bugs", instructions: "Quote lines",
                                          budget: Budget(maxTurns: 5, maxTokens: 20_000, deadlineSeconds: 120))
        let stored = try #require(try await c.room(room.id))
        #expect(stored.title == "Review")
        #expect(stored.agentIDs == [agent.id])
        #expect(stored.objective == "Find bugs" && stored.instructions == "Quote lines")
        #expect(stored.budget?.maxTurns == 5)
    }

    @Test func concurrentParticipantChangesAreIdempotentAndKeepOtherChoices() async throws {
        let (c, w, original, project) = try await make()
        defer { try? FileManager.default.removeItem(at: project.deletingLastPathComponent()) }
        let room = try await c.createRoom(workspaceID: w.id, title: "Group", agentIDs: [original.id])
        let agents = (0..<16).map {
            AgentRecord(kind: .hermes, name: "Local \($0)", executablePath: "/bin/true", modelID: nil,
                        state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        }
        for agent in agents { try await c.store.save(agent) }
        for include in [true, false] {
            try await withThrowingTaskGroup(of: Void.self) { tasks in
                for agent in agents + agents {
                    tasks.addTask { try await c.setParticipant(include, agentID: agent.id, roomID: room.id) }
                }
                try await tasks.waitForAll()
            }
            let saved = try #require(try await c.room(room.id))
            #expect(saved.agentIDs.first == original.id)
            #expect(saved.agentIDs.count == (include ? 17 : 1))
            #expect(saved.revision == (include ? 16 : 32))
        }
        try await c.removeAgent(agents[0].id)
        await #expect(throws: ShadowError.self) {
            try await c.setParticipant(true, agentID: agents[0].id, roomID: room.id)
        }
        await c.shutdown()
    }

    @Test func editsFromStaleDataAreRefused() async throws {
        let (c, w, _, _) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "A", agentIDs: [])
        var first = try #require(try await c.room(room.id))
        var second = first
        first.title = "B"
        let saved = try await c.updateRoom(first)
        #expect(saved.title == "B" && saved.revision == first.revision + 1)
        second.title = "C"
        await #expect(throws: ShadowError.self) { try await c.updateRoom(second) }
        #expect(try await c.room(room.id)?.title == "B")
    }

    @Test func pinnedRoomsComeFirstInUserOrderThenRecentActivity() async throws {
        let (c, w, _, _) = try await make()
        let a = try await c.createRoom(workspaceID: w.id, title: "A", agentIDs: [])
        let b = try await c.createRoom(workspaceID: w.id, title: "B", agentIDs: [])
        let d = try await c.createRoom(workspaceID: w.id, title: "D", agentIDs: [])
        try await c.store.insert(Message(workspaceID: w.id, roomID: a.id, sender: .user, recipient: .room(a.id), correlationID: "x",
                                         createdAt: .now.addingTimeInterval(60), body: "latest"))
        #expect(Room.sidebarOrder(try await c.rooms()).map(\.title) == ["A", "D", "B"])
        try await c.setPinned(true, roomID: b.id)
        try await c.setPinned(true, roomID: d.id)
        #expect(Room.sidebarOrder(try await c.rooms()).map(\.title) == ["B", "D", "A"])
        try await c.reorderPinned([d.id, b.id])
        #expect(Room.sidebarOrder(try await c.rooms()).map(\.title) == ["D", "B", "A"])
        try await c.setPinned(false, roomID: d.id)
        #expect(Room.sidebarOrder(try await c.rooms()).map(\.title) == ["B", "A", "D"])
    }

    @Test func duplicateCopiesSetupNotConversation() async throws {
        let (c, w, agent, _) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "Setup", agentIDs: [agent.id], objective: "O", instructions: "I")
        try await c.store.insert(Message(workspaceID: w.id, roomID: room.id, sender: .user, recipient: .room(room.id), correlationID: "x", body: "hi"))
        try await c.saveDraft(Draft(roomID: room.id, body: "unsent"))
        let copy = try await c.duplicateRoom(room.id, includeAgents: false)
        #expect(copy.title == "Setup copy" && copy.objective == "O" && copy.instructions == "I" && copy.agentIDs.isEmpty)
        #expect(try await c.messages(roomID: copy.id).isEmpty)
        #expect(try await c.draft(roomID: copy.id) == nil)
        let second = try await c.duplicateRoom(room.id, includeAgents: true)
        #expect(second.title == "Setup copy 2" && second.agentIDs == [agent.id])
    }

    @Test func archiveIsRefusedWhileWorkIsQueuedAndRestoreBringsItBack() async throws {
        let (c, w, agent, _) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "R", agentIDs: [agent.id])
        let task = TaskRecord(workspaceID: w.id, roomID: room.id, ownerAgentID: agent.id, correlationID: "c", objective: "x")
        try await c.store.createTask(task, message: nil)
        await #expect(throws: ShadowError.self) { try await c.setArchived(true, roomID: room.id) }
        try await c.store.transition(task.id, to: .cancelled, reason: "test")
        try await c.setPinned(true, roomID: room.id)
        try await c.setArchived(true, roomID: room.id)
        let archived = try #require(try await c.room(room.id))
        #expect(archived.isArchived && !archived.isPinned)
        // An archived room accepts no new messages.
        await #expect(throws: ShadowError.self) { try await c.send("hello", roomID: room.id) }
        try await c.setArchived(false, roomID: room.id)
        #expect(try await c.room(room.id)?.isArchived == false)
    }

    @Test func deleteHidesAtOnceCanBeUndoneAndPurgesWithoutTouchingFiles() async throws {
        let (c, w, agent, project) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "R", agentIDs: [agent.id])
        try await c.store.insert(Message(workspaceID: w.id, roomID: room.id, sender: .user, recipient: .room(room.id), correlationID: "x", body: "hi"))
        let paused = TaskRecord(workspaceID: w.id, roomID: room.id, ownerAgentID: agent.id, correlationID: "c", objective: "x", state: .queued)
        try await c.store.createTask(paused, message: nil)
        let contents = try await c.roomContents(room.id)
        #expect(contents.messages == 1 && contents.tasks == 1 && contents.queuedTasks == 1)

        try await c.deleteRoom(room.id)
        #expect(try await c.rooms().isEmpty)
        #expect(try await c.store.task(paused.id)?.state == .cancelled) // never left to start later
        #expect(try await c.undoDeleteRoom(room.id))
        #expect(try await c.rooms().map(\.id) == [room.id])
        #expect(try await c.messages(roomID: room.id).count == 1)

        try await c.deleteRoom(room.id)
        await c.purgeDeletedRooms(everything: true)
        #expect(try await c.undoDeleteRoom(room.id) == false)
        #expect(try await c.messages(roomID: room.id).isEmpty)
        #expect(try await c.tasks(roomID: room.id).isEmpty)
        #expect(FileManager.default.fileExists(atPath: project.appendingPathComponent("main.py").path))
    }

    // CX04: the confirmation counts each state separately. Undo restores the history, never the queue.
    @Test(arguments: [(0, 2), (2, 0), (1, 2)])
    func undoKeepsUnsentTasksCancelled(queued: Int, paused: Int) async throws {
        let (c, w, agent, _) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "Held", agentIDs: [agent.id])
        try await c.saveDraft(Draft(roomID: room.id, body: "unsent"))
        var ids: Set<String> = []
        for index in 0..<(queued + paused) {
            let task = TaskRecord(workspaceID: w.id, roomID: room.id, ownerAgentID: agent.id,
                                  correlationID: "turn-\(index)", objective: "wait", state: index < queued ? .queued : .paused)
            try await c.store.createTask(task, message: nil)
            ids.insert(task.id)
        }
        let contents = try await c.roomContents(room.id)
        #expect(contents == RoomContents(messages: 0, tasks: ids.count, activeTasks: 0, queuedTasks: queued, pausedTasks: paused))
        try await c.deleteRoom(room.id)
        #expect(try await c.store.openTasks(roomID: room.id).isEmpty)
        try #require(try await c.undoDeleteRoom(room.id))
        #expect(try await c.draft(roomID: room.id)?.body == "unsent")
        let restored = try await c.tasks(roomID: room.id)
        #expect(Set(restored.map(\.id)) == ids)
        #expect(restored.allSatisfy { $0.state == .cancelled && $0.dispatchedAt == nil })
        #expect(try await c.store.openTasks(roomID: room.id).isEmpty)
        await c.shutdown()
    }

    // CX03: one launch purges all pending deletions, even those younger than the live Undo window.
    @Test func restartingEndsRoomUndoButPreservesOtherDraftsAndFiles() async throws {
        let (c, w, _, project) = try await make()
        let kept = try await c.createRoom(workspaceID: w.id, title: "Keep", agentIDs: [])
        try await c.saveDraft(Draft(roomID: kept.id, body: "keep this"))
        let ages = [0, 5, 29, 30, 31]
        var deleted: [String] = []
        for age in ages {
            let room = try await c.createRoom(workspaceID: w.id, title: "Remove \(age)", agentIDs: [])
            try await c.saveDraft(Draft(roomID: room.id, body: room.title))
            try await c.store.insert(Message(workspaceID: w.id, roomID: room.id, sender: .user,
                                             recipient: .room(room.id), correlationID: room.id, body: "history"))
            try await c.deleteRoom(room.id)
            deleted.append(room.id)
        }
        await c.shutdown()
        // Set persisted ages on the closed fixture instead of sleeping through real deadlines.
        do {
            let db = try SQLiteConnection(path: c.paths.database.path)
            let now = Date.now
            for (id, age) in zip(deleted, ages) {
                let changed = try db.run("UPDATE rooms SET deleted_at = ? WHERE id = ? AND deleted_at IS NOT NULL",
                                         [now.addingTimeInterval(-Double(age)), id])
                try #require(changed == 1)
            }
        }
        let next = try Coordinator(paths: c.paths, secrets: MemorySecretStore(), home: c.home, llamaServer: nil, adapters: [:])
        for id in deleted {
            #expect(try await next.store.draft(roomID: id) != nil)
            #expect(try await next.store.messages(roomID: id).count == 1)
        }
        let report = try await next.bootstrap { _ in }
        #expect(!report.uncleanExit)
        for id in deleted {
            #expect(try await !next.undoDeleteRoom(id))
            #expect(try await next.store.draft(roomID: id) == nil)
            #expect(try await next.store.messages(roomID: id).isEmpty)
        }
        #expect(try await next.rooms().map(\.id) == [kept.id])
        #expect(try await next.draft(roomID: kept.id)?.body == "keep this")
        #expect(try Data(contentsOf: project.appendingPathComponent("main.py")) == Data("print(1)\n".utf8))
        await next.shutdown()
    }

    @Test func aRejectedLongMessageKeepsItsUnsentDraft() async throws {
        let (c, w, agent, _) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "Draft", agentIDs: [agent.id])
        let long = String(repeating: "x", count: Limits.messageCharacters) + "🦉"
        let draft = Draft(roomID: room.id, body: long, mentions: [agent.id])
        await #expect(throws: ShadowError.self) {
            try await c.sendDraft(draft, attachmentList: "", quickChat: false)
        }
        let restored = try await c.draft(roomID: room.id)
        let complete = restored?.body == long && restored?.mentions == [agent.id]
        #expect(complete)
        #expect(try await c.messages(roomID: room.id).isEmpty)
        #expect(try await c.tasks(roomID: room.id).isEmpty)
        await c.shutdown()
    }

    @Test func aFullStorePreservesTheDraftAndAllowsOneExplicitRetry() async throws {
        let (c, workspace, agent, _) = try await make()
        let room = try await c.createRoom(workspaceID: workspace.id, title: "Draft", agentIDs: [agent.id])
        try await c.setPaused(true, roomID: room.id)
        let draft = Draft(roomID: room.id, body: "Keep these changes 🌲", mentions: [agent.id])
        try await c.saveDraft(draft)
        let limit = try await c.store.stopGrowthOnTaskInsert()
        do {
            _ = try await c.sendDraft(draft, attachmentList: "", quickChat: false)
            Issue.record("A write beyond the database limit unexpectedly succeeded")
        } catch let error as ShadowError {
            #expect(error.localizedDescription.localizedCaseInsensitiveContains("full"))
            #expect(error.nextStep?.contains("Free space") == true)
        }
        try await c.store.restoreCapacity(limit)
        let saved = try #require(try await c.draft(roomID: room.id))
        #expect(saved.body == draft.body && saved.mentions == draft.mentions)
        #expect(try await c.messages(roomID: room.id).isEmpty)
        #expect(try await c.tasks(roomID: room.id).isEmpty)
        let sent = try await c.sendDraft(saved, attachmentList: "", quickChat: false)
        try #require(sent.count == 1)
        #expect(sent[0].state == .paused && sent[0].dispatchedAt == nil)
        #expect(try await c.draft(roomID: room.id) == nil)
        let url = c.store.url
        await c.shutdown()
        let reopened = try Store(url: url)
        let tasks = try await reopened.tasks(roomID: room.id)
        #expect(tasks.map(\.id) == [sent[0].id])
        let messages = try await reopened.messages(roomID: room.id)
        #expect(messages.map(\.body) == [draft.body])
        #expect(messages.first?.taskID == sent[0].id)
    }

    @Test func savedTextPreservesEveryUTF8Byte() async throws {
        let (c, w, agent, _) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "Draft", agentIDs: [agent.id])
        let text = "one 🦉\u{0}two 🌳"
        let draft = Draft(roomID: room.id, body: text)
        await #expect(throws: ShadowError.self) {
            try await c.sendDraft(draft, attachmentList: "", quickChat: false)
        }
        #expect(try await c.draft(roomID: room.id)?.body == text)
        #expect(try await c.messages(roomID: room.id).isEmpty)
        #expect(try await c.tasks(roomID: room.id).isEmpty)
        await c.shutdown()
    }

    @Test func olderAutosaveOrClearCannotOverwriteANewerDraft() async throws {
        let (c, w, agent, _) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "Draft", agentIDs: [agent.id])
        let now = Date.now
        try await c.saveDraft(Draft(roomID: room.id, body: "Next", updatedAt: now))
        for previous in ["Previous", ""] {
            try await c.saveDraft(Draft(roomID: room.id, body: previous, updatedAt: now.addingTimeInterval(-1)))
            #expect(try await c.draft(roomID: room.id)?.body == "Next")
        }
        try await c.saveDraft(Draft(roomID: room.id, body: " ", updatedAt: now.addingTimeInterval(1)))
        try await c.saveDraft(Draft(roomID: room.id, body: "Previous", updatedAt: now))
        #expect(try await c.draft(roomID: room.id) == nil)
        try await c.saveDraft(Draft(roomID: room.id, body: "Write again", updatedAt: now.addingTimeInterval(2)))
        #expect(try await c.draft(roomID: room.id)?.body == "Write again")
        await c.shutdown()
    }

    @Test func draftsAreKeptPerRoomAndClearedWhenEmpty() async throws {
        let (c, w, agent, _) = try await make()
        let a = try await c.createRoom(workspaceID: w.id, title: "A", agentIDs: [agent.id])
        let b = try await c.createRoom(workspaceID: w.id, title: "B", agentIDs: [])
        try await c.saveDraft(Draft(roomID: a.id, body: "for A @Hermes", mentions: [agent.id]))
        try await c.saveDraft(Draft(roomID: b.id, body: "for B"))
        #expect(try await c.draft(roomID: a.id)?.mentions == [agent.id])
        #expect(try await c.draft(roomID: b.id)?.body == "for B")
        try await c.saveDraft(Draft(roomID: a.id, body: "  "))
        #expect(try await c.draft(roomID: a.id) == nil)
    }

    @Test func templatesIncludeBuiltInsAndSavedOnes() async throws {
        let (c, w, _, _) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "R", agentIDs: [], objective: "Ship 3.0", instructions: "Be brief")
        let template = try await c.saveTemplate(name: "Release", from: room.id)
        let all = try await c.roomTemplates()
        #expect(all.filter(\.builtIn).count == RoomTemplate.builtIns.count)
        #expect(all.last?.id == template.id && all.last?.objective == "Ship 3.0" && all.last?.instructions == "Be brief")
        await #expect(throws: ShadowError.self) { try await c.deleteTemplate(RoomTemplate.builtIns[0].id) }
        try await c.deleteTemplate(template.id)
        #expect(try await c.roomTemplates().count == RoomTemplate.builtIns.count)
    }

    @Test func exportKeepsSendersAndContainsOnlyTheConversation() async throws {
        let (c, w, agent, _) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "Export me", agentIDs: [agent.id], objective: "Purpose")
        try await c.store.insert(Message(workspaceID: w.id, roomID: room.id, sender: .user, recipient: .room(room.id), correlationID: "x",
                                         createdAt: Date(timeIntervalSince1970: 1_000), body: "Question?"))
        try await c.store.insert(Message(workspaceID: w.id, roomID: room.id, sender: .agent(agent.id), recipient: .user, correlationID: "x",
                                         createdAt: Date(timeIntervalSince1970: 2_000), body: "Answer."))
        try await c.removeAgent(agent.id)
        let markdown = String(decoding: try await c.exportRoom(room.id, format: .markdown), as: UTF8.self)
        #expect(markdown.hasPrefix("# Export me"))
        #expect(markdown.contains("**Purpose:** Purpose"))
        #expect(markdown.contains("### You · 1970-01-01T00:16:40Z\n\nQuestion?"))
        #expect(markdown.contains("### Hermes (removed) · 1970-01-01T00:33:20Z\n\nAnswer."))
        let data = try await c.exportRoom(room.id, format: .json)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let messages = try #require(json?["messages"] as? [[String: Any]])
        #expect(json?["format"] as? String == "shadowcode.room.v1")
        #expect(messages.map { $0["sender"] as? String } == ["You", "Hermes"])
        #expect(messages.last?["senderRemoved"] as? Bool == true)
        #expect(Set(json?.keys.map { $0 } ?? []) == ["format", "title", "project", "objective", "instructions", "exportedAt", "messages"])
    }

    @Test func projectedExportMatchesThePublicFormatByteForByte() async throws {
        let (c, w, agent, _) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "Notes", agentIDs: [agent.id], instructions: "Keep links")
        let now = Date(timeIntervalSince1970: 2_000)
        for party in [Party.system, .user, .agent(agent.id)] {
            let message = Message(workspaceID: w.id, roomID: room.id, sender: party, recipient: .room(room.id),
                                  correlationID: "same", createdAt: now, contentType: .error, body: "First\n🦉",
                                  artifactLinks: ["omitted.pdf"], complete: false, mentions: [agent.id])
            try await c.store.insert(message)
        }
        try await c.removeAgent(agent.id)
        let directory = Dictionary(uniqueKeysWithValues: try await c.store.agentDirectory().map { ($0.id, $0) })
        let original = try await c.store.messages(roomID: room.id)
        let (saved, project, entries) = try await Store(reading: c.store).exportSnapshot(room.id)
        for format in RoomExportFormat.allCases {
            let expected = try RoomExporter.export(room: saved, project: project, messages: original, agents: directory,
                                                    format: format, now: now)
            let output = try RoomExporter.encode(room: saved, project: project, messages: entries, format: format, now: now)
            #expect(output == expected)
            #expect(!String(decoding: output, as: UTF8.self).contains("omitted.pdf"))
        }
        await c.shutdown()
    }

    /// The display history has a limit. A file presented as the whole room must
    /// also include the oldest row, even when every timestamp is identical.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_BENCH"] == "1"))
    func exportBeyondOneHundredThousandKeepsEveryMessageInOrder() async throws {
        let (c, w, _, _) = try await make()
        let room = try await c.createRoom(workspaceID: w.id, title: "Full history", agentIDs: [])
        try await c.store.insert(Message(workspaceID: w.id, roomID: room.id, sender: .user, recipient: .room(room.id),
                                         correlationID: "tie", body: "Row 1 🌲"))
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.execute("""
            WITH RECURSIVE seq(n) AS (SELECT 2 UNION ALL SELECT n+1 FROM seq WHERE n < 100001)
            INSERT INTO messages(id, workspace_id, room_id, sender, recipient, correlation_id, created_at, content_type, body)
            SELECT 'bulk-'||n, workspace_id, room_id, sender, recipient, correlation_id, created_at, content_type, 'Row '||n||' 🌲'
            FROM messages, seq WHERE body='Row 1 🌲' ORDER BY n
            """)
        try #require(try db.query("SELECT count(*) AS n FROM messages").first?.int("n") == 100_001)

        struct Document: Decodable {
            struct Row: Decodable { let body: String }
            let messages: [Row]
        }
        let file = try await c.exportRoom(room.id, format: .json)
        let output = try JSONDecoder().decode(Document.self, from: file)
        #expect(output.messages.first?.body == "Row 1 🌲")
        #expect(output.messages.last?.body == "Row 100001 🌲")
        #expect(output.messages.count == 100_001)
        let ordered = output.messages.enumerated().allSatisfy { $0.element.body == "Row \($0.offset + 1) 🌲" }
        #expect(ordered)
        await c.shutdown()
    }
}

extension Store {
    /// Make a task insert run out of pages in the middle of admission. Only
    /// this temporary database is limited. The test never fills the disk.
    fileprivate func stopGrowthOnTaskInsert() throws -> Int {
        let limit = try #require(try db.query("PRAGMA max_page_count").first?.int("max_page_count"))
        try db.execute("""
            CREATE TEMP TRIGGER test_capacity AFTER INSERT ON main.tasks
            BEGIN
                INSERT INTO settings(key, value) VALUES('test.capacity', zeroblob(262144));
            END;
            """)
        let pages = try #require(try db.query("PRAGMA page_count").first?.int("page_count"))
        let applied = try #require(try db.query("PRAGMA max_page_count = \(pages)").first?.int("max_page_count"))
        try #require(applied == pages)
        return limit
    }

    fileprivate func restoreCapacity(_ limit: Int) throws {
        #expect(!db.hasOpenTransaction)
        try db.execute("PRAGMA max_page_count = \(limit)")
        try db.execute("DROP TRIGGER temp.test_capacity")
        #expect(try db.query("SELECT 1 FROM settings WHERE key = 'test.capacity'").isEmpty)
        #expect(try db.query("PRAGMA foreign_key_check").isEmpty)
    }
}
