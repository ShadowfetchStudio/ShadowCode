import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct ParticipantTests {
    @Test func composerCannotSendToAnotherRoomAfterSelectionChanges() async throws {
        let root = try appTestScratch.get().appending(path: "destination-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")),
                                secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: c, settings: MemorySettings())
        await model.start()
        let workspace = try await c.addWorkspace(name: "Local", folder: project)
        let agent = AgentRecord(kind: .hermes, name: "First", executablePath: "/fixture", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await c.store.save(agent)
        let first = try await c.createRoom(workspaceID: workspace.id, title: "A", agentIDs: [agent.id])
        let other = try await c.createRoom(workspaceID: workspace.id, title: "B", agentIDs: [agent.id])
        for room in [first, other] { try await c.setPaused(true, roomID: room.id) }
        await model.reloadAll()
        model.selection = .room(other.id)
        let draft = Draft(roomID: first.id, body: "Only for A")
        #expect(await model.submit(draft, attachmentList: "", quickChat: false)?.value == false)
        #expect(model.error?.unsentText == draft.body)
        model.error = nil
        // The disappearing composer skips autosave while Send owns its text.
        // A blocked send must leave it in the originating room for review.
        #expect(try await c.draft(roomID: first.id)?.body == draft.body)
        #expect(try await c.draft(roomID: other.id) == nil)
        model.quickChatRoomID = other.id
        let quick = Draft(roomID: first.id, body: "Quick chat stays separate")
        #expect(await model.submit(quick, attachmentList: "", quickChat: true)?.value == false)
        #expect(model.error?.unsentText == quick.body)
        model.error = nil
        #expect(try await c.draft(roomID: first.id)?.body == draft.body)
        for room in [first, other] { #expect(try await c.messages(roomID: room.id).isEmpty) }
        model.selection = .room(first.id)
        #expect(await model.submit(draft, attachmentList: "", quickChat: false)?.value == true)
        #expect(try await c.draft(roomID: first.id) == nil)
        #expect(try await c.messages(roomID: first.id).count == 1)
        #expect(try await c.messages(roomID: other.id).isEmpty)
        // The user can start typing the same words again while Send is awaiting storage.
        let newer = Draft(roomID: first.id, body: draft.body, updatedAt: draft.updatedAt.addingTimeInterval(1))
        model.stageDraft(newer)
        #expect(await model.submit(draft, attachmentList: "", quickChat: false)?.value == true)
        try await model.prepareToQuit()
        #expect(try await c.draft(roomID: first.id)?.body == newer.body)
        await model.shutdown()
    }

    @Test func pendingSendSurvivesSwitchingRoomsWithoutSubmittingTheNextDraft() async throws {
        let root = try appTestScratch.get().appending(path: "room-send-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")),
                                secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: c, settings: MemorySettings())
        await model.start()
        let workspace = try await c.addWorkspace(name: "Local", folder: project)
        let agent = AgentRecord(kind: .hermes, name: "First", executablePath: "/fixture", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await c.store.save(agent)
        let a = try await c.createRoom(workspaceID: workspace.id, title: "A", agentIDs: [agent.id])
        let b = try await c.createRoom(workspaceID: workspace.id, title: "B", agentIDs: [agent.id])
        try await c.setPaused(true, roomID: a.id)
        await model.reloadAll()
        model.selection = .room(a.id)
        var original = Draft(roomID: a.id, body: "Send this once")
        original.updatedAt = model.stageDraft(original)
        let writer = try SQLiteConnection(path: c.paths.database.path)
        try writer.execute("BEGIN IMMEDIATE")
        defer { if writer.hasOpenTransaction { try? writer.execute("ROLLBACK") } }
        let delivery = try #require(model.submit(original, attachmentList: "", quickChat: false))
        #expect(model.submission(in: a.id)?.revision == original.updatedAt)
        #expect(model.submit(original, attachmentList: "", quickChat: false) == nil)
        let deadline = ContinuousClock.now + .seconds(3)
        while model.submission(in: a.id)?.delayed != true, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(model.submission(in: a.id)?.delayed == true)
        model.selection = .room(b.id)
        #expect(model.submission(in: b.id) == nil)
        #expect(model.submission(in: a.id, quickChat: true) == nil)
        model.selection = .room(a.id)
        #expect(try await model.roomDraft(a.id) == nil)
        let newer = Draft(roomID: a.id, body: "Hold this for review", updatedAt: original.updatedAt.addingTimeInterval(1))
        model.stageDraft(newer)
        #expect(try await model.roomDraft(a.id)?.body == newer.body)
        #expect(model.submit(newer, attachmentList: "", quickChat: false) == nil)
        let quit = Task { await model.settleSubmissions() }
        try await Task.sleep(for: .milliseconds(40))
        try writer.execute("ROLLBACK")
        #expect(await quit.value)
        #expect(await delivery.value)
        #expect(model.submission(in: a.id) == nil)
        try await model.prepareToQuit()
        #expect(try await c.draft(roomID: a.id)?.body == newer.body)
        #expect(try await c.messages(roomID: a.id).map(\.body) == [original.body])
        #expect(try await c.tasks(roomID: a.id).map(\.objective) == [original.body])
        #expect(try await c.tasks(roomID: b.id).isEmpty)
        #expect(model.error == nil)
        await model.shutdown()
    }

    @Test func failedSendOffersOriginalTextWithoutReplacingNextDraft() async throws {
        let root = try appTestScratch.get().appending(path: "failed-send-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")),
                                secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: c, settings: MemorySettings())
        await model.start()
        let workspace = try await c.addWorkspace(name: "Local", folder: project)
        let room = try await c.createRoom(workspaceID: workspace.id, title: "Test", agentIDs: [])
        await model.reloadAll()
        model.selection = .room(room.id)
        let first = Draft(roomID: room.id, body: "One delivery 🦉")
        let next = Draft(roomID: room.id, body: "Keep this draft 🌲", updatedAt: first.updatedAt.addingTimeInterval(1))
        model.stageDraft(next)
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.execute("""
            CREATE TRIGGER block_first BEFORE INSERT ON drafts WHEN NEW.body = 'One delivery 🦉'
            BEGIN SELECT RAISE(ABORT, 'retry write'); END;
            """)
        let failed = try #require(model.submit(first, attachmentList: "", quickChat: false))
        #expect(await model.settleSubmissions() == false)
        #expect(await failed.value == false)
        #expect(await model.settleSubmissions() == false)
        let alert = try #require(model.error)
        #expect(alert.unsentText == first.body)
        #expect(alert.message == "Message not sent")
        #expect(alert.nextStep?.contains("retry write") == true)
        #expect(alert.nextStep?.contains(first.body) == false)
        model.error = nil
        #expect(await model.settleSubmissions())
        try await model.prepareToQuit()
        #expect(try await c.draft(roomID: room.id)?.body == next.body)
        #expect(try await c.messages(roomID: room.id).isEmpty)
        #expect(try await c.tasks(roomID: room.id).isEmpty)
        await model.shutdown()
    }

    @Test func rejectedRecipientLeavesOriginalRecoverableBesideNewDraft() async throws {
        let root = try appTestScratch.get().appending(path: "rejected-mention-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")),
                                secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let workspace = try await c.addWorkspace(name: "Local", folder: project)
        let agents = ["Leaving", "Staying"].map {
            AgentRecord(kind: .hermes, name: $0, executablePath: "/fixture", modelID: nil, state: .connected,
                        lastCheckAt: nil, lastCheckSummary: "")
        }
        for agent in agents { try await c.store.save(agent) }
        let room = try await c.createRoom(workspaceID: workspace.id, title: "Review", agentIDs: agents.map(\.id))
        try await c.setPaused(true, roomID: room.id)
        let model = AppModel(coordinator: c, settings: MemorySettings())
        await model.start()
        model.selection = .room(room.id)
        model.quickChatRoomID = room.id
        let original = Draft(roomID: room.id, body: "Only for the first agent", mentions: [agents[0].id])
        try await c.setParticipant(false, agentID: agents[0].id, roomID: room.id)
        let delivery = try #require(model.submit(original, attachmentList: "", quickChat: false))
        // Keep typing before the older attempt returns to the main actor.
        let next = Draft(roomID: room.id, body: "New thought", updatedAt: original.updatedAt.addingTimeInterval(1))
        model.stageDraft(next)
        #expect(await delivery.value == false)
        try await model.flushDraft(room.id)
        #expect(try await c.draft(roomID: room.id)?.body == next.body)
        #expect(model.error?.unsentText == original.body)
        #expect(model.error?.nextStep?.contains("selected agent left") == true)
        #expect(await model.settleSubmissions() == false)
        model.error = nil
        let quick = Draft(roomID: room.id, body: "Private follow-up", mentions: original.mentions)
        #expect(await model.submit(quick, attachmentList: "", quickChat: true)?.value == false)
        #expect(model.error?.unsentText == quick.body)
        #expect(model.error?.nextStep?.hasPrefix("Quick Chat") == true)
        #expect(await model.settleSubmissions() == false)
        model.error = nil
        #expect(await model.settleSubmissions())
        #expect(try await c.draft(roomID: room.id)?.body == next.body)
        #expect(try await c.messages(roomID: room.id).isEmpty)
        #expect(try await c.tasks(roomID: room.id).isEmpty)
        await model.shutdown()
    }

    @Test func simultaneousFailedSendsStayRecoverableUntilBothAreReviewed() async throws {
        let root = try appTestScratch.get().appending(path: "failed-pair-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")),
                                secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: c, settings: MemorySettings())
        await model.start()
        let workspace = try await c.addWorkspace(name: "Local", folder: project)
        let a = try await c.createRoom(workspaceID: workspace.id, title: "Notes", agentIDs: [])
        let b = try await c.createRoom(workspaceID: workspace.id, title: "Plan", agentIDs: [])
        await model.reloadAll()
        let writer = try SQLiteConnection(path: c.paths.database.path)
        try writer.execute("""
            CREATE TRIGGER refuse_both BEFORE INSERT ON drafts WHEN NEW.body LIKE 'Original %'
            BEGIN SELECT RAISE(ABORT, 'cannot save'); END;
            """)
        try writer.execute("BEGIN IMMEDIATE")
        defer { if writer.hasOpenTransaction { try? writer.execute("ROLLBACK") } }
        var tasks: [Task<Bool, Never>] = []
        for room in [a, b] {
            model.selection = .room(room.id)
            let message = Draft(roomID: room.id, body: "Original \(room.title)")
            tasks.append(try #require(model.submit(message, attachmentList: "", quickChat: false)))
            let deadline = ContinuousClock.now + .seconds(2)
            while model.submission(in: room.id)?.delayed != true, ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(10))
            }
            try #require(model.submission(in: room.id)?.delayed == true)
            model.stageDraft(Draft(roomID: room.id, body: "New \(room.title)"))
        }
        try writer.execute("ROLLBACK")
        for task in tasks { #expect(await task.value == false) }
        // An unrelated error must not displace either copy action.
        model.error = UserFacingError(message: "Refresh failed", nextStep: nil)
        var recovered = Set<String>()
        for _ in tasks {
            #expect(await model.settleSubmissions() == false)
            if let text = model.error?.unsentText {
                recovered.insert(text)
                let title = text == "Original Notes" ? a.title : b.title
                #expect(model.error?.nextStep?.hasPrefix(title) == true)
                #expect(model.error?.nextStep?.contains(text) == false)
            }
            model.error = nil
        }
        #expect(recovered == ["Original Notes", "Original Plan"])
        #expect(model.error?.message == "Refresh failed")
        model.error = nil
        #expect(model.error == nil)
        #expect(await model.settleSubmissions())
        try await model.prepareToQuit()
        for room in [a, b] {
            #expect(try await c.draft(roomID: room.id)?.body == "New \(room.title)")
            #expect(try await c.messages(roomID: room.id).isEmpty)
        }
        await model.shutdown()
    }

    @Test func quitRequiresBothDraftsToBeDurableAndCanRetryAFailedWrite() async throws {
        let root = try appTestScratch.get().appending(path: "pending-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")),
                                secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: c, settings: MemorySettings())
        await model.start()
        let w = try await c.addWorkspace(name: "Local", folder: project)
        let a = try await c.createRoom(workspaceID: w.id, title: "First", agentIDs: [])
        let b = try await c.createRoom(workspaceID: w.id, title: "Second", agentIDs: [])
        let db = try SQLiteConnection(path: c.paths.database.path)
        try db.execute("""
            CREATE TRIGGER refuse_draft BEFORE INSERT ON drafts WHEN NEW.body = 'First draft'
            BEGIN SELECT RAISE(ABORT, 'retry draft'); END;
            """)
        model.stageDraft(Draft(roomID: a.id, body: "First draft"))
        model.stageDraft(Draft(roomID: b.id, body: "Second draft"))
        await #expect(throws: ShadowError.self) { try await model.prepareToQuit() }
        #expect(try await c.draft(roomID: a.id) == nil)
        #expect(try await model.roomDraft(a.id)?.body == "First draft")
        #expect(try await model.roomDraft(b.id)?.body == "Second draft")
        try db.execute("DROP TRIGGER refuse_draft")
        try await model.prepareToQuit()
        #expect(try await c.draft(roomID: a.id)?.body == "First draft")
        #expect(try await c.draft(roomID: b.id)?.body == "Second draft")
        model.stageDraft(Draft(roomID: a.id, body: ""))
        try await model.prepareToQuit()
        #expect(try await c.draft(roomID: a.id) == nil)
        #expect(try await c.draft(roomID: b.id)?.body == "Second draft")
        #expect(try await c.tasks().isEmpty)
        await model.shutdown()
    }

    @Test func twoParticipantChangesBeforeTheViewReloadsBothPersist() async throws {
        let root = try appTestScratch.get().appending(path: "participants-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let coordinator = try Coordinator(paths: AppPaths(root: root.appending(path: "data")),
                                          secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let w = try await coordinator.addWorkspace(name: "Local", folder: project)
        let room = try await coordinator.createRoom(workspaceID: w.id, title: "Unassigned", agentIDs: [])
        let model = AppModel(coordinator: coordinator, settings: MemorySettings())
        await model.start()
        let agents = ["A", "B"].map {
            AgentRecord(kind: .hermes, name: $0, executablePath: "/bin/true", modelID: nil, state: .connected,
                        lastCheckAt: nil, lastCheckSummary: "")
        }
        for agent in agents { try await coordinator.store.save(agent) }
        await model.reloadAll()
        model.selection = .room(room.id)
        for agent in agents { model.setParticipant(true, agentID: agent.id, roomID: room.id) }
        for _ in 0..<100 where model.currentRoom?.agentIDs.count != 2 && model.error == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(model.error == nil)
        let saved = try #require(try await coordinator.room(room.id))
        #expect(Set(saved.agentIDs) == Set(agents.map(\.id)))
        #expect(saved.revision == room.revision + 2)
        try await coordinator.setParticipant(true, agentID: agents[0].id, roomID: room.id)
        #expect(try await coordinator.room(room.id)?.revision == saved.revision)
        var renamed = saved
        renamed.title = "Keep this title"
        try await coordinator.updateRoom(renamed)
        try await coordinator.setParticipant(false, agentID: agents[1].id, roomID: room.id)
        let final = try #require(try await coordinator.room(room.id))
        #expect(final.title == renamed.title && final.agentIDs == [agents[0].id])
        await #expect(throws: ShadowError.self) { try await coordinator.updateRoom(saved) }
        await #expect(throws: ShadowError.self) {
            try await coordinator.setParticipant(true, agentID: "missing", roomID: room.id)
        }
        await model.shutdown()
    }

    @Test func changingRoomsHidesThePreviousTranscriptBeforeTheNextRead() async throws {
        let root = try appTestScratch.get().appending(path: "selection-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")),
                                secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: c, settings: MemorySettings())
        await model.start()
        let workspace = try await c.addWorkspace(name: "Local", folder: project)
        let agent = AgentRecord(kind: .hermes, name: "Reviewer", executablePath: "/fixture", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await c.store.save(agent)
        let a = try await c.createRoom(workspaceID: workspace.id, title: "A", agentIDs: [agent.id])
        let b = try await c.createRoom(workspaceID: workspace.id, title: "B", agentIDs: [agent.id])
        for room in [a, b] {
            try await c.setPaused(true, roomID: room.id)
            try await c.send(room.title, roomID: room.id)
        }
        await model.reloadAll()
        model.selection = .room(a.id)
        model.quickChatRoomID = nil
        await model.loadRoom(a.id)
        await model.loadQuickChat()
        #expect(model.messages.map(\.body) == ["A"])
        #expect(model.quickChatMessages.map(\.body) == ["A"])
        model.findMatchID = model.messages.first?.id
        model.selection = .room(b.id)
        // MainActor has not yielded yet. Even a slow or failed read must not relabel A as B.
        #expect(model.messages.isEmpty)
        #expect(model.quickChatMessages.isEmpty)
        #expect(model.roomTasks.isEmpty)
        #expect(model.findMatchID == nil)
        await model.loadQuickChat()
        #expect(model.quickChatMessages.map(\.body) == ["B"])
        model.quickChatRoomID = a.id
        #expect(model.quickChatMessages.isEmpty)
        await model.loadQuickChat()
        #expect(model.quickChatMessages.map(\.body) == ["A"])
        // A pinned chat should stay put while the main window changes rooms in a burst.
        for i in 1...96 {
            let room = i.isMultiple(of: 2) ? b : a
            model.selection = .room(room.id)
            try await c.send("Item \(i)", roomID: room.id)
        }
        let deadline = ContinuousClock.now + .seconds(5)
        while (model.allTasks.count != 98 || model.roomTasks.count != 49 || model.messages.last?.body != "Item 96"),
              ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(model.roomTasks.count == 49)
        #expect(model.roomTasks.allSatisfy { $0.roomID == b.id })
        #expect(model.allTasks.count == 98)
        #expect(model.messages.last?.body == "Item 96")
        #expect(model.messages.allSatisfy { $0.roomID == b.id })
        #expect(model.quickChatMessages.allSatisfy { $0.roomID == a.id })
        await model.shutdown()
    }
}
