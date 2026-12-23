import Foundation
import Testing
@testable import ShadowCodeKit

/// SC-080: approving never silently replaces what was saved after the request was made.
@Suite struct ChangedFileTests {
    /// Agents that each ask to write one file when told "write <file> <text>".
    static let writing: ScriptedSession.Behaviour = { session, message in
        let parts = message.split(separator: " ", maxSplits: 2).map(String.init)
        try await session.edit(parts[1], to: parts[2])
        await session.finish()
    }

    /// Approves like the app does. Returns the warning, if that is what came back.
    func approve(_ c: Coordinator, _ card: ApprovalRequest, despite: NewerChanges? = nil) async throws -> NewerChanges? {
        do { try await c.decide(approvalID: card.id, optionID: "allow", despite: despite); return nil } catch let changed as NewerChanges { return changed }
    }

    func state(_ c: Coordinator, _ card: ApprovalRequest) async throws -> ApprovalState? {
        try await c.approvals().first { $0.id == card.id }?.state
    }

    /// One agent, one file, one open card to replace it.
    func proposal(_ name: String = "notes.md", base: String? = "one\n") async throws -> (ScriptedRoom, TaskRecord, ApprovalRequest) {
        let room = try await ScriptedRoom([ScriptedAdapter(behaviour: Self.writing)])
        if let base { try base.write(to: room.file(name), atomically: true, encoding: .utf8) }
        let task = try await room.send("write \(name) proposed")
        let card = try #require(try await room.coordinator.card(for: task.id))
        return (room, task, card)
    }

    @Test func anUnchangedFileIsApprovedWithNoExtraStep() async throws {
        for base in ["one\n", nil] {
            let (room, task, card) = try await proposal(base: base)
            #expect(try await approve(room.coordinator, card) == nil)
            #expect(try await room.coordinator.ended(task.id)?.state == .succeeded)
            #expect(room.text("notes.md") == "proposed")
            await room.coordinator.shutdown()
        }
    }

    enum Edit: CaseIterable { case changed, rewrittenTheSame, deleted, created, replacedByAFolder, linkMoved }

    @Test(arguments: Edit.allCases) func aChangeAfterTheProposalIsNotReplacedSilently(edit: Edit) async throws {
        let room = try await ScriptedRoom([ScriptedAdapter(behaviour: Self.writing)])
        let c = room.coordinator, file = room.file("notes.md")
        func write(_ text: String, _ name: String = "notes.md") throws { try text.write(to: room.file(name), atomically: true, encoding: .utf8) }
        if edit == .linkMoved {
            try write("one\n", "first.md"); try write("one\n", "second.md")
            try FileManager.default.createSymbolicLink(at: file, withDestinationURL: room.file("first.md"))
        } else if edit != .created {
            try write("one\n")
        }
        let task = try await room.send("write notes.md proposed")
        let card = try #require(try await c.card(for: task.id))
        switch edit {
        case .changed: try write("by hand\n")
        case .created: try write("by hand\n")
        case .rewrittenTheSame: try write("one\n")
        case .deleted: try FileManager.default.removeItem(at: file)
        case .replacedByAFolder:
            try FileManager.default.removeItem(at: file)
            try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        case .linkMoved:
            try FileManager.default.removeItem(at: file)
            try FileManager.default.createSymbolicLink(at: file, withDestinationURL: room.file("second.md"))
        }
        let warning = try await approve(c, card)
        let expected: NewerChanges.Change? = switch edit {
        case .changed, .linkMoved: .changed
        case .created: .created
        case .deleted: .deleted
        case .replacedByAFolder: .unchecked
        // The same bytes: nothing can be lost.
        case .rewrittenTheSame: nil
        }
        #expect(warning?.files == expected.map { [NewerChanges.File(name: "notes.md", change: $0)] })
        if expected != nil {
            #expect(try await state(c, card) == .pending)
            #expect(room.text("notes.md") != "proposed")
            #expect(try await c.tasks().first?.state == .awaitingApproval)
            // Denying needs no check.
            try await c.decide(approvalID: card.id, optionID: "deny")
            #expect(try await c.ended(task.id) != nil)
            #expect(room.text("notes.md") != "proposed")
        }
        await c.shutdown()
    }

    /// The case in the register: two agents, one file, and a change by hand in between.
    @Test func aSecondAgentsEditDoesNotReplaceTheFirst() async throws {
        let room = try await ScriptedRoom([ScriptedAdapter(behaviour: Self.writing), ScriptedAdapter(kind: .opencode, behaviour: Self.writing)])
        let c = room.coordinator
        try "one\n".write(to: room.file("notes.md"), atomically: true, encoding: .utf8)
        let first = try await c.send("write notes.md first", roomID: room.room.id, mentions: [room.agents[0].id])[0]
        let second = try await c.send("write notes.md second", roomID: room.room.id, mentions: [room.agents[1].id])[0]
        let cards = (try #require(try await c.card(for: first.id)), try #require(try await c.card(for: second.id)))
        #expect(try await approve(c, cards.0) == nil)
        #expect(try await c.ended(first.id)?.state == .succeeded)
        #expect(room.text("notes.md") == "first")
        let warning = try #require(try await approve(c, cards.1))
        #expect(warning.files == [.init(name: "notes.md", change: .changed)])
        #expect(room.text("notes.md") == "first")
        #expect(try await state(c, cards.1) == .pending)
        #expect(try await approve(c, cards.1, despite: warning) == nil)
        #expect(try await c.ended(second.id)?.state == .succeeded)
        #expect(room.text("notes.md") == "second")
        await c.shutdown()
    }

    /// The first approval has been given but its agent has not saved yet.
    @Test(arguments: [true, false]) func aSecondApprovalWarnsWhileTheFirstIsStillBeingCarriedOut(together: Bool) async throws {
        let hold = Hold()
        let slow = ScriptedAdapter { session, _ in
            guard await session.ask(.edit(session.folder.appendingPathComponent("new.md"), old: nil, new: "first")) == "allow" else { return }
            await hold.wait()
            try Data("first".utf8).write(to: session.folder.appendingPathComponent("new.md"))
            await session.finish()
        }
        let room = try await ScriptedRoom([slow, ScriptedAdapter(kind: .opencode, behaviour: Self.writing)])
        let c = room.coordinator
        let first = try await c.send("go", roomID: room.room.id, mentions: [room.agents[0].id])[0]
        let second = try await c.send("write new.md second", roomID: room.room.id, mentions: [room.agents[1].id])[0]
        let cards = (try #require(try await c.card(for: first.id)), try #require(try await c.card(for: second.id)))
        if together {
            async let a = approve(c, cards.0)
            async let b = approve(c, cards.1)
            let warnings = try await [a, b].compactMap(\.self)
            #expect(warnings.count == 1, "one of them has to wait")
            #expect(warnings.first?.files == [.init(name: "new.md", change: .unfinished)])
        } else {
            #expect(try await approve(c, cards.0) == nil)
            let warning = try #require(try await approve(c, cards.1))
            #expect(warning.files == [.init(name: "new.md", change: .unfinished)])
            #expect(room.text("new.md") == nil)
            // It is saved between the warning and the second choice: that is a new state.
            await hold.release()
            #expect(try await c.ended(first.id)?.state == .succeeded)
            let again = try #require(try await approve(c, cards.1, despite: warning))
            #expect(again.files == [.init(name: "new.md", change: .created)])
            #expect(room.text("new.md") == "first")
        }
        await hold.release()
        await c.shutdown()
    }

    @Test func approveAnywayCountsOnlyForWhatTheWarningSaid() async throws {
        let (room, task, card) = try await proposal()
        let c = room.coordinator
        try "by hand".write(to: room.file("notes.md"), atomically: true, encoding: .utf8)
        let warning = try #require(try await approve(c, card))
        // Asking again without the second choice warns again.
        #expect(try await approve(c, card) == warning)
        try "by hand, again".write(to: room.file("notes.md"), atomically: true, encoding: .utf8)
        let newer = try #require(try await approve(c, card, despite: warning))
        #expect(newer != warning)
        #expect(room.text("notes.md") == "by hand, again")
        #expect(try await state(c, card) == .pending)
        #expect(try await approve(c, card, despite: newer) == nil)
        #expect(try await c.ended(task.id)?.state == .succeeded)
        #expect(room.text("notes.md") == "proposed")
        await c.shutdown()
    }

    @Test func aWarningForOneRequestDoesNotApproveAnother() async throws {
        let room = try await ScriptedRoom([ScriptedAdapter(behaviour: Self.writing), ScriptedAdapter(kind: .opencode, behaviour: Self.writing)])
        let c = room.coordinator
        try "one\n".write(to: room.file("notes.md"), atomically: true, encoding: .utf8)
        var cards: [ApprovalRequest] = []
        for agent in room.agents {
            let task = try await c.send("write notes.md \(agent.name)", roomID: room.room.id, mentions: [agent.id])[0]
            cards.append(try #require(try await c.card(for: task.id)))
        }
        try "by hand".write(to: room.file("notes.md"), atomically: true, encoding: .utf8)
        let warning = try #require(try await approve(c, cards[0]))
        #expect(try await approve(c, cards[1], despite: warning) != nil)
        #expect(room.text("notes.md") == "by hand")
        await c.shutdown()
    }

    @Test func stopDuringTheWarningEndsTheTaskAndWritesNothing() async throws {
        let (room, task, card) = try await proposal()
        let c = room.coordinator
        try "by hand".write(to: room.file("notes.md"), atomically: true, encoding: .utf8)
        let warning = try #require(try await approve(c, card))
        try await c.stop(taskID: task.id)
        await #expect(throws: ShadowError.self) { try await c.decide(approvalID: card.id, optionID: "allow", despite: warning) }
        #expect(try await c.ended(task.id)?.state == .cancelled)
        #expect(try await state(c, card) == .expired)
        #expect(room.text("notes.md") == "by hand")
        await c.shutdown()
    }

    /// The file is different because a conflict review is saving this very edit. Approving anyway
    /// could not work, so the person hears the real reason.
    @Test func anEditThatAReviewIsSavingGivesTheRealReason() async throws {
        let (room, _, card) = try await proposal()
        let c = room.coordinator
        let record = ResolvedEditConflict(conflictID: "review", roomID: room.room.id, path: room.file("notes.md").path,
                                          firstAgentName: "One", secondAgentName: "Two", choice: .keepFirst,
                                          beforeResolutionText: "one\n", afterResolutionText: "reviewed")
        try await c.store.beginConflictResolution(record, approvalIDs: [card.id])
        try "reviewed".write(to: room.file("notes.md"), atomically: true, encoding: .utf8)
        await #expect(throws: ShadowError.self) { try await c.decide(approvalID: card.id, optionID: "allow") }
        #expect(try await state(c, card) == .pending)
        // The save failed and let go of the request: now the file is what matters.
        try await c.store.discardConflictResolution(record.id)
        #expect(try await approve(c, card)?.files.map(\.change) == [.changed])
        #expect(room.text("notes.md") == "reviewed")
        await c.shutdown()
    }

    /// Four edits of one file in one turn, each proposed after the last was saved.
    @Test func anAgentsOwnEarlierEditsGiveNoWarning() async throws {
        let adapter = ScriptedAdapter { session, _ in
            for step in 1...4 { try await session.edit("notes.md", to: "step \(step)") }
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        for round in 1...5 {
            let task = try await room.send("go \(round)")
            for step in 1...4 {
                let card = try #require(try await c.card(for: task.id))
                #expect(try await approve(c, card) == nil, "round \(round), step \(step)")
                #expect(try await eventually { try await state(c, card) != .pending })
            }
            #expect(try await c.ended(task.id)?.state == .succeeded)
            #expect(room.text("notes.md") == "step 4")
        }
        await c.shutdown()
    }

    /// An agent can ask two things at once. The second card opens only after the first is answered,
    /// so its file can change before the card exists.
    @Test(arguments: [true, false]) func aChangeWhileTheRequestWaitedForItsCardIsNoticed(deleted: Bool) async throws {
        let adapter = ScriptedAdapter { session, _ in
            let b = session.folder.appendingPathComponent("b.md")
            async let first = session.ask(.edit(session.folder.appendingPathComponent("a.md"), old: nil, new: "a"))
            async let second = session.ask(.edit(b, old: "one\n", new: "proposed"))
            _ = await first
            if await second == "allow" { try Data("proposed".utf8).write(to: b) }
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        try "one\n".write(to: room.file("b.md"), atomically: true, encoding: .utf8)
        try "one\n".write(to: room.file("a.md"), atomically: true, encoding: .utf8)
        let task = try await room.send("go")
        let first = try #require(try await c.card(for: task.id))
        // Both requests are on their way; change the file of the one that has no card yet.
        try await Task.sleep(for: .milliseconds(200))
        let waiting = first.diffs[0].path.hasSuffix("a.md") ? "b.md" : "a.md"
        if deleted, waiting == "b.md" { try FileManager.default.removeItem(at: room.file(waiting)) } else {
            try "by hand".write(to: room.file(waiting), atomically: true, encoding: .utf8)
        }
        try await c.decide(approvalID: first.id, optionID: "deny")
        #expect(try await eventually { try await c.card(for: task.id)?.id != first.id })
        let second = try #require(try await c.card(for: task.id))
        let warning = try #require(try await approve(c, second))
        #expect(warning.files.map(\.name) == [waiting])
        #expect(room.text(waiting) != "proposed")
        await c.shutdown()
    }

    /// A folder, a pipe, a file over the limit and one without permission are never taken as unchanged.
    @Test(arguments: ["folder", "pipe", "large", "locked"]) func whatCannotBeCheckedAlwaysAsks(kind: String) async throws {
        // The usual script reads the file first, which a pipe would never answer.
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in
            _ = await session.ask(.edit(session.folder.appendingPathComponent("thing"), old: "x", new: "y"))
            await session.finish()
        }])
        let c = room.coordinator, file = room.file("thing")
        switch kind {
        case "folder": try FileManager.default.createDirectory(at: file, withIntermediateDirectories: false)
        case "pipe": #expect(mkfifo(file.path, 0o600) == 0)
        case "large":
            // Sparse: it takes no space on the disk.
            _ = FileManager.default.createFile(atPath: file.path, contents: nil)
            #expect(truncate(file.path, off_t(FileState.sizeLimit) + 1) == 0)
        default:
            try "secret".write(to: file, atomically: true, encoding: .utf8)
            #expect(chmod(file.path, 0) == 0)
        }
        let task = try await room.send("go")
        let card = try #require(try await c.card(for: task.id))
        let warning = try #require(try await approve(c, card))
        #expect(warning.files == [.init(name: "thing", change: .unchecked)])
        #expect(try await approve(c, card, despite: warning) == nil)
        #expect(try await c.ended(task.id)?.state == .succeeded)
        await c.shutdown()
    }

    /// Where a file is moved to is written as well, so it counts although the card has no diff for it.
    @Test func theTargetOfAMoveAndAPathWithAnAtSignAreCheckedToo() async throws {
        let folder = temporaryDirectory("names"), scope = PathGuard(root: folder)
        let patch = OpenClawToolPreview.ask(requestID: "r", tool: "apply_patch", params: ["input": .string(
            "*** Begin Patch\n*** Update File: a.txt\n*** Move to: sub/b.txt\n@@\n-old\n+new\n*** End Patch")], workspace: scope)
        #expect(await NotedFiles.note(patch, in: scope).names.map(scope.resolve) == [scope.resolve("a.txt"), scope.resolve("sub/b.txt")])
        let edit = try #require(ChangePreview.complete([FileDiff(path: "a.txt", oldText: "a", newText: "b", insideWorkspace: true)], kind: "edit",
                                                       input: ["path": "a.txt"], locations: ["c.txt"], files: CardFiles(scope)))
        #expect(edit.alsoNames.map(scope.resolve) == [scope.resolve("c.txt")])
        var ask = PermissionAsk.edit(folder.appendingPathComponent("@notes.md"), old: "a", new: "b")
        ask.alsoNames = ["moved.md"]
        let noted = await NotedFiles.note(ask, in: scope)
        #expect(noted.names.count == 3 && noted.names.contains("notes.md"))
        try "new".write(to: folder.appendingPathComponent("moved.md"), atomically: true, encoding: .utf8)
        let now = await FileState.read(noted.names, in: scope).mapValues(\.state)
        #expect(noted.newerChanges("x", now: now, approved: [:])?.files.contains(.init(name: "moved.md", change: .created)) == true)
    }

    /// A link that was inside the project when the card was made, and now leads out of it.
    @Test func aLinkThatNowLeadsOutsideIsRefused() async throws {
        let (room, _, card) = try await proposal()
        let c = room.coordinator, outside = room.root.appendingPathComponent("private.md")
        try "private".write(to: outside, atomically: true, encoding: .utf8)
        try FileManager.default.removeItem(at: room.file("notes.md"))
        try FileManager.default.createSymbolicLink(at: room.file("notes.md"), withDestinationURL: outside)
        await #expect(throws: ShadowError.self) { try await c.decide(approvalID: card.id, optionID: "allow") }
        #expect(try await state(c, card) == .pending)
        #expect(try String(contentsOf: outside, encoding: .utf8) == "private")
        await c.shutdown()
    }

    /// What was noted lives in memory only. That is enough because no card outlives its launch.
    @Test func noCardCanBeApprovedAfterARelaunch() async throws {
        let (room, _, card) = try await proposal()
        let next = try await room.relaunched()
        #expect(try await next.approvals().first { $0.id == card.id }?.state == .expired)
        await #expect(throws: ShadowError.self) { try await next.decide(approvalID: card.id, optionID: "allow") }
        #expect(room.text("notes.md") == "one\n")
        await next.shutdown()
        await room.coordinator.shutdown()
    }
}

/// Lets a scripted agent wait until the test says so.
private actor Hold {
    private var open = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    func wait() async { if !open { await withCheckedContinuation { waiters.append($0) } } }
    func release() { open = true; for waiter in waiters { waiter.resume() }; waiters = [] }
}
