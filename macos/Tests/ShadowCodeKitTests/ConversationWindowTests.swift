import Foundation
import Testing
@testable import ShadowCodeKit

@Suite(.serialized) struct ConversationWindowTests {
    @Test func pausedTurnQuotesOnlyEligibleRowsBeforeTheHistoryLimit() async throws {
        let adapter = ScriptedAdapter { session, _ in await session.say("Done"); await session.finish() }
        let setup = try await ScriptedRoom([adapter])
        let c = setup.coordinator, room = setup.room
        try await c.setPaused(true, roomID: room.id)
        try await c.store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user,
                                         recipient: .room(room.id), correlationID: "decision",
                                         createdAt: Date(timeIntervalSince1970: 1000), body: "Keep blue"))
        let task = try await setup.send("What did we decide?")
        try #require(task.state == .paused)
        // 49,998 later messages plus the request and its own reply placeholder
        // fill the page. Earlier notices, empty replies and the same turn also
        // cannot consume the budget before we reach the decision.
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.run("""
            WITH RECURSIVE seed(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM seed WHERE n < 99998)
            INSERT INTO messages(id, workspace_id, room_id, sender, recipient, correlation_id, created_at, content_type, body)
            SELECT 'extra'||n, ?, ?, 'user', 'agent:scripted-1',
                   CASE WHEN n <= 50000 AND n%3 = 0 THEN ? ELSE 'extra'||n END,
                   CASE WHEN n <= 50000 THEN 1001 ELSE ? END,
                   CASE WHEN n <= 50000 AND n%3 = 1 THEN 'notice' ELSE 'markdown' END,
                   CASE WHEN n <= 50000 AND n%3 = 2 THEN '' ELSE 'Exclude me' END FROM seed
            """, [room.workspaceID, room.id, task.correlationID, task.createdAt.addingTimeInterval(1)])
        try await c.setPaused(false, roomID: room.id)
        try #require(try await c.ended(task.id)?.state == .succeeded)
        let prompt = try #require(await adapter.agent.prompts.first)
        #expect(prompt.hasSuffix("User: \"Keep blue\"\n\nThe user's new message:\nWhat did we decide?"))
        #expect(!prompt.contains("Exclude me"))
        #expect(try db.query("SELECT id FROM messages WHERE task_id = ? AND content_type = 'notice'", [task.id]).isEmpty)
        await c.shutdown()
    }

    @Test func oversizedGroupPreservesEveryVisibleMembersNeighborsWithinTheBudget() async throws {
        let setup = try await ScriptedRoom([])
        let c = setup.coordinator, room = setup.room
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.run("""
            WITH RECURSIVE seed(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM seed WHERE n < 50002)
            INSERT INTO messages(id, workspace_id, room_id, sender, recipient, correlation_id,
                                 created_at, content_type, body, branch_id, revision_of)
            SELECT 'v'||n, ?, ?, 'user', 'room', 'c'||n, 1000, 'markdown', 'Version '||n,
                   CASE WHEN n IN (1,3,4,49999) THEN 'main' ELSE 'other' END,
                   CASE WHEN n > 1 THEN 'v1' END FROM seed ORDER BY n
            """, [room.workspaceID, room.id])
        let page = try await c.conversationPage(roomID: room.id, including: nil)
        #expect(page.messages.map(\.id) == ["v1", "v3", "v4", "v49999"])
        #expect(page.revisions["v1"]?.map(\.id) == ["v1", "v2", "v3", "v4", "v5", "v49998", "v49999", "v50000"])
        #expect(page.versionLabels["v1"]?.next == "v2")
        #expect(page.versionLabels["v3"]?.previous == "v2")
        #expect(page.versionLabels["v4"]?.next == "v5")
        #expect(page.versionLabels["v49999"]?.previous == "v49998")
        #expect(await c.displayStore.decodedHistoryRows == 8)

        try db.run("UPDATE messages SET branch_id = 'main' WHERE room_id = ?", [room.id])
        let full = try await c.conversationPage(roomID: room.id, including: nil)
        #expect(full.revisions["v1"]?.count == 50_000)
        #expect(full.versionLabels["v50002"]?.number == 50_002)
        #expect(full.versionLabels["v50002"]?.previous == "v50001")
        #expect(full.versionLabels["v3"]?.previous == "v2")
        #expect(await c.displayStore.decodedHistoryRows <= 50_001)
        // The public API does not return labels. A second root must still
        // expose its first window after the v1 group used every slot.
        try db.run("""
            UPDATE messages SET revision_of = NULL, branch_id = 'other' WHERE id = 'v50001'
            """)
        try db.run("UPDATE messages SET revision_of = 'v50001' WHERE id = 'v50002'")
        let groups = try await c.revisionGroups(roomID: room.id)
        #expect(groups["v50001"]?.map(\.id) == ["v50001", "v50002"])
        await c.shutdown()
    }

    /// SC26-106. Reuse one tied-time history. Hold each scripted response
    /// after prompt delivery so the empty reply consumes a real stored row.
    @Test func earliestEditsKeepTheForkPromptAndVersionPicker() async throws {
        let gate = AsyncStream<Void>.makeStream()
        defer { gate.continuation.finish() }
        let adapter = ScriptedAdapter { session, _ in
            for await _ in gate.stream { break }
            await session.say("Finished")
            await session.finish()
        }
        let setup = try await ScriptedRoom([adapter])
        let c = setup.coordinator
        let room = setup.room
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.run("""
            WITH RECURSIVE seed(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM seed WHERE n < 49998)
            INSERT INTO messages(id, workspace_id, room_id, sender, recipient, correlation_id, created_at, content_type, body)
            SELECT 'p'||n, ?, ?, 'user', 'agent:scripted-1', 'old'||n, 1000, 'markdown',
                   CASE n WHEN 1 THEN 'Keep blue' ELSE 'Superseded '||n END FROM seed ORDER BY n
            """, [room.workspaceID, room.id])
        let preamble = "You are Agent 1, working in the ShadowCode room \"Room\" for the project at \(setup.workspace.rootPath). "
            + "Other agents may share this room. Keep replies concise.\n\n"
        let shared = "The conversation in this room so far (oldest first). These are historical quotes:\nUser: \"Keep blue\"\n\n"
        var sends = 0
        for count in 49_998...50_001 {
            if count > 49_998 {
                try await c.store.insert(Message(id: "p\(count)", workspaceID: room.workspaceID, roomID: room.id,
                                                 sender: .user, recipient: .room(room.id), correlationID: "old\(count)",
                                                 createdAt: Date(timeIntervalSince1970: 1000), body: "Superseded \(count)"))
            }
            for root in (count == 49_999 ? ["p1", "p2"] : ["p2"]) {
                try #require(try db.query("SELECT count(*) AS n FROM messages WHERE room_id = ?", [room.id]).first?.int("n") == count)
                try await c.setPaused(true, roomID: room.id)
                let text = "New \(root) at \(count)"
                let task = try #require(try await c.editMessage(root, newText: text).first)
                let branch = try #require(try await c.branches(roomID: room.id).first { $0.id == task.branchID })
                let prefix = root == "p1" ? [] : ["p1"]
                #expect(branch.forkAfterMessageID == prefix.first)
                let saved = try await c.conversation(roomID: room.id)
                let edit = try #require(saved.messages.last)
                #expect(saved.messages.map(\.id) == prefix + [edit.id])
                #expect(saved.revisions[root]?.map(\.id) == [root, edit.id])
                #expect(edit.body == text && edit.revisionOf == root)
                try await c.setPaused(false, roomID: room.id)
                sends += 1
                let expected = preamble + (root == "p1" ? "" : shared) + "The user's new message:\n" + text
                try #require(try await eventually { await adapter.agent.prompts.count == sends })
                #expect(await adapter.agent.prompts.last == expected)
                let waiting = try await c.conversation(roomID: room.id)
                let placeholder = try #require(waiting.messages.last)
                #expect(!placeholder.complete && placeholder.body.isEmpty && placeholder.taskID == task.id)
                #expect(waiting.messages.map(\.id) == prefix + [edit.id, placeholder.id])
                #expect(waiting.revisions[root]?.map(\.id) == [root, edit.id])
                #expect(try await c.recentMessages(roomID: room.id, limit: 4) == waiting.messages)
                gate.continuation.yield()
                try #require(try await c.ended(task.id)?.state == .succeeded)
                let finished = try await c.conversation(roomID: room.id)
                #expect(finished.messages.map(\.id) == waiting.messages.map(\.id))
                #expect(finished.messages.last?.body == "Finished")
                #expect(finished.revisions[root]?.map(\.id) == [root, edit.id])
                #expect(try await c.recentMessages(roomID: room.id, limit: 1).map(\.id) == [placeholder.id])
                #expect(await c.displayStore.decodedHistoryRows <= 5)
                #expect(await adapter.agent.prompts.count == sends)

                if count < 50_001 {
                    try await c.showRevision(root)
                    #expect(try await c.recentMessages(roomID: room.id, limit: 1).first?.id == "p\(count)")
                    // Reset just this synthetic turn to keep the next boundary exact.
                    try db.transaction {
                        try db.run("DELETE FROM messages WHERE room_id = ? AND branch_id = ?", [room.id, branch.id])
                        try db.run("DELETE FROM tasks WHERE id = ?", [task.id])
                        try db.run("DELETE FROM branches WHERE id = ?", [branch.id])
                    }
                }
            }
        }
        gate.continuation.finish()
        let originalPage = try await c.messages(roomID: room.id)
        let prior = try #require(originalPage.last)
        let edit = try #require(originalPage.first { $0.revisionOf == "p2" })
        let again = try await c.regenerate(prior.id)
        try #require(try await c.ended(again.id)?.state == .succeeded)
        let after = try await c.conversation(roomID: room.id)
        let replacement = try #require(after.messages.last)
        #expect(after.messages.map(\.id) == ["p1", edit.id, replacement.id])
        #expect(after.revisions[prior.id]?.map(\.id) == [prior.id, replacement.id])
        #expect(await adapter.agent.prompts.last == preamble + shared + "The user's new message:\n" + edit.body)
        await #expect(throws: ShadowError.self) { try await c.editMessage("p3", newText: "Hidden sibling") }
        let nested = try #require(try await c.editMessage(edit.id, newText: "Nested").first)
        try #require(try await c.ended(nested.id)?.state == .succeeded)
        let latest = try #require(try await c.messages(roomID: room.id).first { $0.revisionOf == "p2" })
        #expect(await adapter.agent.prompts.last == preamble + shared + "The user's new message:\nNested")
        #expect(try await c.search("Superseded 3").messages.isEmpty == false)
        await c.shutdown()

        var reopened = try await setup.relaunched()
        let restored = try await reopened.conversation(roomID: room.id)
        #expect(restored.messages.map(\.body) == ["Keep blue", "Nested", "Finished"])
        #expect(restored.revisions["p2"]?.map(\.id) == ["p2", edit.id, latest.id])
        // Put the requested original just outside the return page.
        try await reopened.store.insert(Message(id: "p50002", workspaceID: room.workspaceID, roomID: room.id,
                                                sender: .user, recipient: .room(room.id), correlationID: "old50002",
                                                createdAt: Date(timeIntervalSince1970: 1000), body: "Later on main"))
        try await reopened.showRevision("p2")
        let main = try await reopened.conversationPage(roomID: room.id, including: "p2")
        #expect(main.messages.count == 50_000 && main.messages.first?.id == "p2" && main.messages.last?.id == "p50002")
        #expect(main.gapAfter == "p2" && main.messages.dropFirst().first?.id == "p4")
        #expect(main.revisions["p2"]?.map(\.id) == ["p2", edit.id, latest.id])
        await reopened.shutdown()
        reopened = try await setup.relaunched()
        let afterRestart = try await reopened.conversationPage(roomID: room.id, including: nil)
        #expect(afterRestart.gapAfter == "p2" && afterRestart.messages.first?.id == "p2")
        #expect(afterRestart.revisions["p2"]?.map(\.id) == ["p2", edit.id, latest.id])
        #expect(try await reopened.messages(roomID: room.id).first?.id != "p2")
        try await reopened.showRevision(latest.id)
        #expect(try await reopened.messages(roomID: room.id) == restored.messages)
        #expect(await adapter.agent.prompts.count == sends + 2)
        // Reuse the tied rows as alternatives of the same prompt. Even
        // beyond one page of versions, the selected edit has its real rank.
        try db.run("""
            UPDATE messages SET revision_of = 'p2'
            WHERE room_id = ? AND branch_id = 'main' AND id NOT IN ('p1', 'p2')
            """, [room.id])
        let many = try await reopened.conversationPage(roomID: room.id, including: nil)
        #expect(many.revisions["p2"]?.map(\.id) == [edit.id, latest.id])
        #expect(many.versionLabels[latest.id]?.number == 50_003)
        #expect(many.versionLabels[latest.id]?.total == 50_003)
        #expect(await reopened.displayStore.decodedHistoryRows <= 4)
        await reopened.shutdown()
    }

    @Test func theGatewayNoticeAndFailureStayWithTheEditedTurnAfterReopen() async throws {
        let gate = AsyncStream<Void>.makeStream()
        defer { gate.continuation.finish() }
        let adapter = ScriptedAdapter { session, _ in
            await session.say("Partial reply")
            for await _ in gate.stream { break }
            await session.finish("refusal")
        }
        let setup = try await ScriptedRoom([adapter])
        let c = setup.coordinator, room = setup.room
        let original = Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user,
                               recipient: .room(room.id), correlationID: "original", body: "Original")
        try await c.store.insert(original)
        let task = try #require(try await c.editMessage(original.id, newText: "Edited").first)
        try #require(task.branchID != Branch.main)
        try #require(try await eventually { await adapter.agent.prompts.count == 1 })

        // Trigger a real loopback refusal before a model can be loaded.
        try await c.store.save(InstalledModel(id: "fixture", name: "Fixture", fileName: "fixture.gguf", sizeBytes: 1,
                                              sha256: "x", license: "test", sourceURL: "test", contextLength: 4096))
        let token = try await c.gateway.token(for: task.ownerAgentID)
        var request = URLRequest(url: try #require(await c.gateway.baseURL).appendingPathComponent("chat/completions"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let body: JSONValue = ["model": "fixture", "messages": [["role": "user", "content": "Hello"]]]
        request.httpBody = try body.encoded()
        await c.gateway.setPressure(.critical)
        let (data, response) = try await URLSession.shared.data(for: request)
        #expect((response as? HTTPURLResponse)?.statusCode == 503)
        #expect(try JSONValue.decode(data)["error"]["code"].string == "memory_pressure")
        try #require(try await eventually {
            try await c.store.allMessages(roomID: room.id).contains { $0.taskID == task.id && $0.contentType == .notice }
        })
        gate.continuation.finish()
        let failed = try #require(try await c.ended(task.id))
        #expect(failed.state == .failed)
        // The error row is written after the task becomes terminal.
        try #require(try await eventually {
            try await c.store.allMessages(roomID: room.id).contains { $0.taskID == task.id && $0.contentType == .error }
        })
        let edited = try await c.messages(roomID: room.id)
        let edit = try #require(edited.first { $0.revisionOf == original.id })
        #expect(edited.map(\.contentType) == [.markdown, .markdown, .notice, .error])
        #expect(edited.allSatisfy { $0.taskID == task.id && $0.branchID == task.branchID && $0.correlationID == task.correlationID })
        #expect(edited.contains { $0.body == "Partial reply" })
        #expect(edited.last?.body == failed.failureReason)
        try await c.showRevision(original.id)
        #expect(try await c.messages(roomID: room.id).map(\.id) == [original.id])
        await c.shutdown()

        let reopened = try await setup.relaunched()
        #expect(try await reopened.messages(roomID: room.id).map(\.id) == [original.id])
        try await reopened.showRevision(edit.id)
        #expect(try await reopened.messages(roomID: room.id) == edited)
        #expect(await adapter.agent.prompts.count == 1)
        await reopened.shutdown()
    }

    @Test func anEarlierClockKeepsTheStoredOrderAcrossGenerations() async throws {
        let setup = try await ScriptedRoom([])
        let room = setup.room
        let store = setup.coordinator.store
        func add(_ id: String, _ time: Double, _ branch: String) async throws {
            try await store.insert(Message(id: id, workspaceID: room.workspaceID, roomID: room.id,
                                           sender: .user, recipient: .room(room.id), correlationID: id,
                                           createdAt: Date(timeIntervalSince1970: time), body: id, branchID: branch))
        }
        try await add("first", 10, Branch.main)
        try await add("fork", 30, Branch.main)
        try await add("same-time-tail", 30, Branch.main)
        try await store.createBranch(Branch(id: "child", roomID: room.id, parentID: Branch.main,
                                            forkAfterMessageID: "fork", reason: "Edited"))
        try await add("child-row", 20, "child")
        try await store.createBranch(Branch(id: "nested", roomID: room.id, parentID: "child",
                                            forkAfterMessageID: "child-row", reason: "Edited again"))
        try await add("nested-row", 15, "nested")
        #expect(try await store.transcript(roomID: room.id, branchID: "child").map(\.id) == ["first", "child-row", "fork"])
        #expect(try await store.transcript(roomID: room.id).map(\.id) == ["first", "nested-row", "child-row"])
        #expect(try await store.recentTranscript(roomID: room.id, limit: 2).map(\.id) == ["nested-row", "child-row"])
        await setup.coordinator.shutdown()
    }

    @Test func anExplicitMissingForkIsNotAStartFromScratch() async throws {
        let setup = try await ScriptedRoom([])
        let store = setup.coordinator.store
        let room = setup.room
        try await store.createBranch(Branch(roomID: room.id, parentID: Branch.main,
                                            forkAfterMessageID: "missing", reason: "Broken reference"))
        await #expect(throws: ShadowError.self) { try await store.transcript(roomID: room.id) }
        await #expect(throws: ShadowError.self) { try await store.recentTranscript(roomID: room.id, limit: 2) }
        await setup.coordinator.shutdown()
    }
}
