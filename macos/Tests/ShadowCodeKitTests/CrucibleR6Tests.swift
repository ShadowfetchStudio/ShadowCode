import Foundation
import Testing
@testable import ShadowCodeKit

/// Crucible Round 6 regression, failure-injection, contention and conflict-resolution suites.

// MARK: - 1. Multi-Agent Interruption, Offline Recovery & Idempotent Retry (Destruction + Certification)

@Suite(.serialized) struct MultiAgentRecoveryTests {
    /// A second synthetic adapter kind so two independent agents can run in the same room.
    struct SecondFakeAdapter: AgentAdapter {
        let kind: AgentKind
        let role = ConnectionRole.agent
        let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .plans, .usage]
        let profile = AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none, locality: .local)

        func detect(home: URL) async -> Detection { Detection(state: .ready, executable: Fixtures.fakeAgent) }
        func explanation() -> AdapterExplanation {
            AdapterExplanation(whatItIs: "fixture", whatShadowCodeDoes: [], whatItCanDo: [], whatItCannotDo: [], costNote: "")
        }
        func check(_ config: ConnectionConfig) async -> HealthCheck { await ConnectionCheck.run(adapter: self, config: config) }
        func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
            let spec = LaunchSpec(executable: Fixtures.fakeAgent, environment: LaunchSpec.baseEnvironment(home: NSHomeDirectory()),
                                  workingDirectory: workingDirectory, grace: 1)
            return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory, stderrLog: nil, knownSecrets: [])
        }
    }

    @Test func interruptedAgentPreservesOtherAgentOfflineAndRetriesExactlyOnceWithoutDuplicatingToolAction() async throws {
        let dir = temporaryDirectory()
        let project = dir.appendingPathComponent("workspace")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let dataDir = dir.appendingPathComponent("data")
        let secrets = MemorySecretStore()
        let adapters: [AgentKind: any AgentAdapter] = [
            .hermes: FakeACPAdapter(),
            .opencode: SecondFakeAdapter(kind: .opencode)
        ]

        let coordinator = try Coordinator(paths: AppPaths(root: dataDir), secrets: secrets, home: dir, llamaServer: nil, adapters: adapters)
        _ = try await coordinator.bootstrap()

        let ws = try await coordinator.addWorkspace(name: "MultiAgentRepo", folder: project)
        let ok = HealthCheck(outcome: .passed, summary: "ok", steps: [], reply: "ok", duration: .zero)
        let alpha = try await coordinator.connect(kind: .hermes, name: "Alpha", executable: Fixtures.fakeAgent, modelID: nil, agentID: "agent-alpha", check: ok)
        let beta = try await coordinator.connect(kind: .opencode, name: "Beta", executable: Fixtures.fakeAgent, modelID: nil, agentID: "agent-beta", check: ok)
        let room = try await coordinator.createRoom(workspaceID: ws.id, title: "Shared Room", agentIDs: [alpha.id, beta.id])

        // 1. Alpha starts an edit that gets approved, then we simulate a second task where Alpha dies mid-response
        //    while Beta finishes its independent task cleanly.
        let betaTasks = try await coordinator.send("@Beta summarize the repository", roomID: room.id, mentions: [beta.id])
        let alphaDieTasks = try await coordinator.send("@Alpha DIE mid response", roomID: room.id, mentions: [alpha.id])
        let betaTask = try #require(betaTasks.first)
        let alphaTask = try #require(alphaDieTasks.first)

        let settled = try await eventually(.seconds(10)) {
            let b = try await coordinator.store.task(betaTask.id)
            let a = try await coordinator.store.task(alphaTask.id)
            return b?.state == .succeeded && a?.state == .failed
        }
        #expect(settled, "Expected Beta to succeed and Alpha to fail after mid-response crash")

        // Record an approved file edit on Alpha's interrupted task to simulate a tool action that already completed
        // before interruption (ensuring retry does not duplicate it).
        let targetFile = project.appendingPathComponent("report.txt")
        let priorDiff = FileDiff(path: targetFile.path, oldText: nil, newText: "written by fake agent\n", insideWorkspace: true)
        let priorApproval = ApprovalRequest(
            id: newID(), taskID: alphaTask.id, agentID: alpha.id, roomID: room.id,
            kind: .edit, title: "write_file: report.txt", detail: "",
            diffs: [priorDiff],
            options: [ApprovalOption(id: "allow", kind: "allow_once", name: "Allow once"),
                      ApprovalOption(id: "deny", kind: "reject_once", name: "Deny")],
            state: .approved, createdAt: .now, decidedAt: .now, decision: "allow")
        // Persist prior approved action directly via store helper.
        let editTask = try await coordinator.send("@Alpha EDIT report.txt", roomID: room.id, mentions: [alpha.id]).first!
        let approvalArrived = try await eventually(.seconds(10)) {
            try await coordinator.approvals(roomID: room.id, pendingOnly: true).contains { $0.taskID == editTask.id }
        }
        #expect(approvalArrived)
        let pending = try #require(try await coordinator.approvals(roomID: room.id, pendingOnly: true).first { $0.taskID == editTask.id })
        let allowOpt = try #require(pending.options.first { $0.allows })
        try await coordinator.decide(approvalID: pending.id, optionID: allowOpt.id)
        let editDone = try await eventually(.seconds(10)) {
            try await coordinator.store.task(editTask.id)?.state == .succeeded
        }
        #expect(editDone)
        #expect((try? String(contentsOf: targetFile, encoding: .utf8)) == "written by fake agent\n")

        // Now mark editTask's objective as interrupted after restart by creating an interrupted task with the approved edit
        // and simulating an offline restart (shutdown + brand-new Coordinator on the same SQLite DB).
        await coordinator.shutdown()

        // Offline restart: brand-new Coordinator reading the same database with no live network/model.
        let offlineCoordinator = try Coordinator(paths: AppPaths(root: dataDir), secrets: secrets, home: dir, llamaServer: nil, adapters: adapters)
        _ = try await offlineCoordinator.bootstrap()
        defer { Task { await offlineCoordinator.shutdown() } }

        // Verify Beta's completed result is 100% preserved offline.
        let restoredBeta = try #require(try await offlineCoordinator.store.task(betaTask.id))
        #expect(restoredBeta.state == .succeeded)
        let restoredMessages = try await offlineCoordinator.messages(roomID: room.id)
        #expect(restoredMessages.contains { $0.taskID == betaTask.id && $0.body.contains("Echo:") && $0.complete })

        // Verify Alpha's partial reply from the crash is preserved and its task is marked failed/interrupted.
        let restoredAlpha = try #require(try await offlineCoordinator.store.task(alphaTask.id))
        #expect(restoredAlpha.state == .failed)
        #expect(restoredMessages.contains { $0.taskID == alphaTask.id && $0.body.contains("about to exit") })

        // Verify idempotent retry: retrying `editTask` (which already approved `EDIT report.txt`) twice concurrently
        // spawns EXACTLY ONE retry task AND automatically blocks the duplicate `EDIT report.txt` approval!
        // First, overwrite report.txt to verify the retried agent does NOT overwrite it again.
        try "preserved-after-first-edit\n".write(to: targetFile, atomically: true, encoding: .utf8)

        async let r1 = offlineCoordinator.retry(taskID: editTask.id)
        async let r2 = offlineCoordinator.retry(taskID: editTask.id)
        let retry1 = try await r1
        let retry2 = try await r2
        #expect(retry1.id == retry2.id, "Concurrent retries of the same task must return the exact same retry task")

        // Wait for the single retry to complete.
        let retryFinished = try await eventually(.seconds(10)) {
            try await offlineCoordinator.store.task(retry1.id)?.state.isTerminal == true
        }
        #expect(retryFinished)

        // Long-lived rooms can have more than one page of subsequent jobs.
        for index in 0..<205 {
            let later = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: alpha.id,
                                   correlationID: "later-\(index)", objective: "Other work", dependencies: [editTask.id], state: .succeeded)
            try await offlineCoordinator.store.createTask(later, message: nil)
        }
        let retained = try await offlineCoordinator.store.existingRetry(for: editTask.id, roomID: room.id, agentID: alpha.id)
        #expect(retained?.id == retry1.id)

        // Calling retry a third time after it succeeded must STILL return the same retry task (exactly one retry).
        let retry3 = try await offlineCoordinator.retry(taskID: editTask.id)
        #expect(retry3.id == retry1.id)

        // Verify no duplicate tool action occurred: file was NOT overwritten and activity logged the skip!
        #expect(try String(contentsOf: targetFile, encoding: .utf8) == "preserved-after-first-edit\n")
        let activity = try await offlineCoordinator.activityLog()
        #expect(activity.contains { $0.text.contains("Skipped duplicate action already completed before interruption") })
        _ = priorApproval // silence unused warning
    }
}

// MARK: - 2. Multi-Agent Overlapping Edit Conflict Detection, Resolution & Surgical Undo (Refinement)

@Suite(.serialized) struct EditConflictTests {
    @Test func everyPairOfLocalAndProposedLinesPreservesIndependentEdits() throws {
        let lines = (0..<32).map { "entry \($0)" }
        let base = lines.joined(separator: "\n")
        for first in lines.indices {
            var changed = lines
            changed[first] = "agent"
            let proposed = changed.joined(separator: "\n")
            for second in lines.indices {
                var current = lines
                current[second] = "editor"
                let disk = current.joined(separator: "\n")
                if first == second {
                    #expect(throws: ShadowError.self) {
                        try EditConflictMerge.requireDisjoint(base: base, proposed: proposed, disk: disk)
                    }
                } else {
                    try EditConflictMerge.requireDisjoint(base: base, proposed: proposed, disk: disk)
                    current[first] = "agent"
                    let merged = EditConflictMerge.threeWay(base: base, preferred: proposed, secondary: disk)
                    #expect(merged == current.joined(separator: "\n"))
                    try EditConflictMerge.requireDisjoint(base: proposed, proposed: base, disk: merged)
                    #expect(EditConflictMerge.threeWay(base: proposed, preferred: base, secondary: merged) == disk)
                }
            }
        }
    }

    @Test func refusesLossyReconstructionOfLocalBytes() throws {
        let base = "café\nline two\n"
        let proposed = "café\nchanged\n"
        for disk in ["café\nline two", "cafe\u{301}\nline two\n"] {
            #expect(throws: ShadowError.self) {
                try EditConflictMerge.requireDisjoint(base: base, proposed: proposed, disk: disk)
            }
        }
        try EditConflictMerge.requireDisjoint(base: base, proposed: proposed, disk: "tea\nline two\n")
    }


    @Test func overlappingEditsDetectBothAuthorsResolvePreservingUnrelatedEditsAndUndoCleanly() async throws {
        let dir = temporaryDirectory()
        let project = dir.appendingPathComponent("repo")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let sharedFile = project.appendingPathComponent("config.txt")

        let baseText = """
        line 1: header
        line 2: user-editable
        line 3: shared setting
        line 4: footer
        line 5: tail
        """ + "\n"
        try baseText.write(to: sharedFile, atomically: true, encoding: .utf8)

        // Agent A edits line 3 (conflict) AND line 5 (unrelated non-conflicting edit).
        let agentAText = """
        line 1: header
        line 2: user-editable
        line 3: setting from Alpha
        line 4: footer
        line 5: tail from Alpha
        """ + "\n"

        // Agent B edits line 3 (conflict) AND line 1 (unrelated non-conflicting edit).
        let agentBText = """
        line 1: header from Beta
        line 2: user-editable
        line 3: setting from Beta
        line 4: footer
        line 5: tail
        """ + "\n"

        let coordinator = try Coordinator(paths: AppPaths(root: dir.appendingPathComponent("data")),
                                          secrets: MemorySecretStore(), home: dir, llamaServer: nil, adapters: [:])
        _ = try await coordinator.bootstrap()
        defer { Task { await coordinator.shutdown() } }

        let ws = try await coordinator.addWorkspace(name: "ConflictRepo", folder: project)
        let ok = HealthCheck(outcome: .passed, summary: "ok", steps: [], reply: "ok", duration: .zero)
        let alpha = try await coordinator.connect(kind: .hermes, name: "Alpha", executable: Fixtures.fakeAgent, modelID: nil, agentID: "a1", check: ok)
        let beta = try await coordinator.connect(kind: .opencode, name: "Beta", executable: Fixtures.fakeAgent, modelID: nil, agentID: "b1", check: ok)
        let room = try await coordinator.createRoom(workspaceID: ws.id, title: "Conflict Room", agentIDs: [alpha.id, beta.id])

        // Create two tasks and open two pending approvals with overlapping diffs on sharedFile.
        let taskA = TaskRecord(workspaceID: ws.id, roomID: room.id, ownerAgentID: alpha.id, correlationID: "c1", objective: "Edit config A", state: .running)
        let taskB = TaskRecord(workspaceID: ws.id, roomID: room.id, ownerAgentID: beta.id, correlationID: "c2", objective: "Edit config B", state: .running)
        try await coordinator.store.createTask(taskA, message: nil)
        try await coordinator.store.createTask(taskB, message: nil)

        let options = [ApprovalOption(id: "allow", kind: "allow_once", name: "Allow"),
                       ApprovalOption(id: "deny", kind: "reject_once", name: "Deny")]
        let approvalA = ApprovalRequest(id: "app-a", taskID: taskA.id, agentID: alpha.id, roomID: room.id, kind: .edit,
                                        title: "Edit config.txt (Alpha)", detail: "",
                                        diffs: [FileDiff(path: sharedFile.path, oldText: baseText, newText: agentAText, insideWorkspace: true)],
                                        options: options, state: .pending, createdAt: .now)
        let approvalB = ApprovalRequest(id: "app-b", taskID: taskB.id, agentID: beta.id, roomID: room.id, kind: .edit,
                                        title: "Edit config.txt (Beta)", detail: "",
                                        diffs: [FileDiff(path: sharedFile.path, oldText: baseText, newText: agentBText, insideWorkspace: true)],
                                        options: options, state: .pending, createdAt: .now.addingTimeInterval(1))
        try await coordinator.store.openApproval(approvalA)
        try await coordinator.store.openApproval(approvalB)

        // 1. Detect conflict and verify VoiceOver attribution names BOTH authors and line 3.
        let conflicts = try await coordinator.detectEditConflicts(roomID: room.id)
        #expect(conflicts.count == 1)
        let conflict = try #require(conflicts.first)
        #expect(conflict.overlappingLines == 3...3)
        #expect(conflict.accessibilitySummary.contains("Alpha"))
        #expect(conflict.accessibilitySummary.contains("Beta"))
        #expect(conflict.accessibilitySummary.contains("config.txt"))

        // Invalid text and manual edits inside a disputed range must survive.
        let opaque = Data([0xff, 0x00, 0xfe])
        try opaque.write(to: sharedFile)
        await #expect(throws: (any Error).self) {
            try await coordinator.resolveEditConflict(conflict, choice: .keepFirst)
        }
        #expect(try Data(contentsOf: sharedFile) == opaque)
        let manual = baseText.replacingOccurrences(of: "shared setting", with: "local edit")
        try manual.write(to: sharedFile, atomically: true, encoding: .utf8)
        await #expect(throws: (any Error).self) {
            try await coordinator.resolveEditConflict(conflict, choice: .keepFirst)
        }
        #expect(try String(contentsOf: sharedFile, encoding: .utf8) == manual)
        #expect(try await coordinator.approvals(roomID: room.id, pendingOnly: true).count == 2)
        try baseText.write(to: sharedFile, atomically: true, encoding: .utf8)

        // 2. Resolve choosing Alpha (.keepFirst): line 3 is Alpha's, line 1 preserves Beta's unrelated edit,
        //    and line 5 preserves Alpha's unrelated edit.
        let resolved = try await coordinator.resolveEditConflict(conflict, choice: .keepFirst)
        let afterResolve = try String(contentsOf: sharedFile, encoding: .utf8)
        #expect(afterResolve.contains("line 1: header from Beta"))
        #expect(afterResolve.contains("line 3: setting from Alpha"))
        #expect(afterResolve.contains("line 5: tail from Alpha"))
        // Pending approvals for the conflict must now be closed so neither agent overwrites the merge.
        let remainingPending = try await coordinator.approvals(roomID: room.id, pendingOnly: true)
        #expect(remainingPending.isEmpty)

        // An unsuccessful Undo must leave both the bytes and the undo record intact.
        let overwritten = afterResolve.replacingOccurrences(of: "setting from Alpha", with: "new local edit")
        try overwritten.write(to: sharedFile, atomically: true, encoding: .utf8)
        await #expect(throws: (any Error).self) {
            try await coordinator.undoEditConflictResolution(resolved.id)
        }
        #expect(try String(contentsOf: sharedFile, encoding: .utf8) == overwritten)
        try FileManager.default.removeItem(at: sharedFile)
        await #expect(throws: (any Error).self) {
            try await coordinator.undoEditConflictResolution(resolved.id)
        }
        #expect(!FileManager.default.fileExists(atPath: sharedFile.path))

        // 3. Simulate an unrelated edit on line 2 after resolution, then UNDO the conflict resolution.
        //    Undo must revert the conflict resolution while preserving the unrelated line 2 edit!
        let withUnrelatedEdit = afterResolve.replacingOccurrences(of: "line 2: user-editable", with: "line 2: UNRELATED-USER-EDIT")
        try withUnrelatedEdit.write(to: sharedFile, atomically: true, encoding: .utf8)

        let afterUndo = try await coordinator.undoEditConflictResolution(resolved.id)
        #expect(afterUndo.contains("line 2: UNRELATED-USER-EDIT"), "Undo must preserve unrelated edits made elsewhere in the file")
        #expect(afterUndo.contains("line 3: shared setting"), "Undo must revert the conflict-resolved line to its pre-resolution state")
        #expect(try String(contentsOf: sharedFile, encoding: .utf8) == afterUndo)

        // A second window may still have the original review open after Undo.
        await #expect(throws: (any Error).self) {
            try await coordinator.resolveEditConflict(conflict, choice: .keepSecond)
        }
        #expect(try String(contentsOf: sharedFile, encoding: .utf8) == afterUndo)
    }

    @Test func resolvingConflictOutsideWorkspaceIsDenied() async throws {
        let dir = temporaryDirectory()
        let project = dir.appendingPathComponent("repo")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let outsidePath = dir.appendingPathComponent("outside.txt").path

        let coordinator = try Coordinator(paths: AppPaths(root: dir.appendingPathComponent("data")),
                                          secrets: MemorySecretStore(), home: dir, llamaServer: nil, adapters: [:])
        _ = try await coordinator.bootstrap()
        defer { Task { await coordinator.shutdown() } }

        let ws = try await coordinator.addWorkspace(name: "Repo", folder: project)
        let room = try await coordinator.createRoom(workspaceID: ws.id, title: "Room", agentIDs: [])
        let fakeDiff = FileDiff(path: outsidePath, oldText: "a\n", newText: "b\n", insideWorkspace: false)
        let conflict = EditConflict(
            id: "c", roomID: room.id, path: outsidePath, baseText: "a\n",
            first: .init(approvalID: "1", taskID: "t1", agentID: "a", agentName: "A", diff: fakeDiff, changedLineRange: 1...1),
            second: .init(approvalID: "2", taskID: "t2", agentID: "b", agentName: "B", diff: fakeDiff, changedLineRange: 1...1),
            overlappingLines: 1...1, hunks: [.conflicting(id: 0, baseRange: 0..<1, baseLines: ["a"], firstLines: ["b"], secondLines: ["c"])])

        await #expect(throws: ShadowError.self) {
            _ = try await coordinator.resolveEditConflict(conflict, choice: .keepFirst)
        }
        #expect(!FileManager.default.fileExists(atPath: outsidePath))
    }

    /// A disposable project with two pending, overlapping agent edits on `config.txt`.
    struct PersistenceFixture {
        let dir: URL
        let file: URL
        let base: String
        let coordinator: Coordinator
        let roomID: String
        let conflict: EditConflict
    }

    func persistenceFixture(_ name: String = #function, approved: Bool = false) async throws -> PersistenceFixture {
        let dir = temporaryDirectory(name)
        let project = dir.appendingPathComponent("repo")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let file = project.appendingPathComponent("config.txt")
        let base = "header\nkeep\nshared\nfooter\ntail\n"
        try base.write(to: file, atomically: true, encoding: .utf8)
        let coordinator = try Coordinator(paths: AppPaths(root: dir.appendingPathComponent("data")),
                                          secrets: MemorySecretStore(), home: dir, llamaServer: nil, adapters: [:])
        _ = try await coordinator.bootstrap()
        let ws = try await coordinator.addWorkspace(name: "Disposable", folder: project)
        let ok = HealthCheck(outcome: .passed, summary: "ok", steps: [], reply: "ok", duration: .zero)
        let alpha = try await coordinator.connect(kind: .hermes, name: "Alpha", executable: Fixtures.fakeAgent, modelID: nil, agentID: "p1", check: ok)
        let beta = try await coordinator.connect(kind: .opencode, name: "Beta", executable: Fixtures.fakeAgent, modelID: nil, agentID: "p2", check: ok)
        let room = try await coordinator.createRoom(workspaceID: ws.id, title: "Persistence", agentIDs: [alpha.id, beta.id])
        let options = [ApprovalOption(id: "allow", kind: "allow_once", name: "Allow"),
                       ApprovalOption(id: "deny", kind: "reject_once", name: "Deny")]
        for (index, (agent, text)) in [(alpha, "header\nkeep\nAlpha\nfooter\ntail from Alpha\n"),
                                       (beta, "header from Beta\nkeep\nBeta\nfooter\ntail\n")].enumerated() {
            let task = TaskRecord(workspaceID: ws.id, roomID: room.id, ownerAgentID: agent.id, correlationID: "p\(index)",
                                  objective: "Edit config", state: .running)
            try await coordinator.store.createTask(task, message: nil)
            try await coordinator.store.openApproval(ApprovalRequest(
                id: "persist-\(index)", taskID: task.id, agentID: agent.id, roomID: room.id, kind: .edit, title: "Edit config.txt",
                detail: "", diffs: [FileDiff(path: file.path, oldText: base, newText: text, insideWorkspace: true)],
                options: options, state: approved ? .approved : .pending, createdAt: .now.addingTimeInterval(Double(index))))
        }
        let conflict = try #require(try await coordinator.detectEditConflicts(roomID: room.id).first)
        return PersistenceFixture(dir: dir, file: file, base: base, coordinator: coordinator, roomID: room.id, conflict: conflict)
    }

    /// Pause between recording the save and replacing the file. Another
    /// window must not release an agent to apply one of the same edits.
    @Test func reviewAndApprovalCannotBothClaimAPendingEdit() async throws {
        let fixture = try await persistenceFixture()
        let c = fixture.coordinator
        let store = c.store
        let edit = fixture.conflict
        let ids = [edit.first.approvalID, edit.second.approvalID]
        let record = ResolvedEditConflict(conflictID: edit.id, roomID: fixture.roomID, path: edit.path,
                                          firstAgentName: "Alpha", secondAgentName: "Beta", choice: .keepBoth,
                                          beforeResolutionText: fixture.base, afterResolutionText: edit.resolvedText(for: .keepBoth))
        try await store.beginConflictResolution(record, approvalIDs: ids)
        do {
            try await c.decide(approvalID: ids[0], optionID: "allow")
            Issue.record("A second window released the edit while the file was being saved")
        } catch ShadowError.conflict {}
        let other = ResolvedEditConflict(conflictID: "another-file", roomID: fixture.roomID, path: "other.txt",
                                         firstAgentName: "Alpha", secondAgentName: "Beta", choice: .keepFirst,
                                         beforeResolutionText: "base", afterResolutionText: "first")
        do {
            try await store.beginConflictResolution(other, approvalIDs: [ids[0]])
            Issue.record("A second review claimed the same request")
            try await store.discardConflictResolution(other.id)
        } catch ShadowError.conflict {}
        #expect(try await store.approvals(pendingOnly: true).count == 2)
        #expect(try await store.conflictResolutions(state: .applying).map(\.id) == [record.id])

        // A failed save releases both requests. Reverse the order and make
        // a denial win after the preview but before recording the save.
        try await store.discardConflictResolution(record.id)
        try await c.decide(approvalID: ids[1], optionID: "deny")
        do {
            try await store.beginConflictResolution(record, approvalIDs: ids)
            Issue.record("A stale review reserved a denied edit")
        } catch ShadowError.denied {}
        #expect(try await store.conflictResolutions(state: .applying).isEmpty)
        #expect(try await store.approvals(pendingOnly: true).map(\.id) == [ids[0]])
        #expect(try await c.undoableConflictResolutions().isEmpty)
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == fixture.base)
        await c.shutdown()
    }

    @Test func aNewerProposalDuringComparisonRequiresAFreshReview() async throws {
        let fixture = try await persistenceFixture()
        let c = fixture.coordinator
        let store = c.store
        let old = fixture.conflict
        let review = try await store.editReview(roomID: fixture.roomID)
        let ids = [old.first.approvalID, old.second.approvalID]
        let room = try #require(try await store.room(fixture.roomID))
        let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: old.first.agentID,
                              correlationID: "replacement", objective: "New draft", state: .running)
        try await store.createTask(task, message: nil)
        var diff = old.first.diff
        diff.newText = fixture.base.replacingOccurrences(of: "shared", with: "Latest")
        try await store.openApproval(ApprovalRequest(
            id: "replacement", taskID: task.id, agentID: old.first.agentID, roomID: room.id, kind: .edit,
            title: "Updated edit", detail: "", diffs: [diff], options: [.init(id: "deny", kind: "reject_once", name: "Deny")],
            state: .pending, createdAt: .now.addingTimeInterval(5)))
        #expect(try await store.pendingApproval(ids[0]) != nil)
        #expect(try await store.pendingApproval(ids[1]) != nil)
        #expect(await review.conflicts(at: old.path) == [old])
        let record = ResolvedEditConflict(conflictID: old.id, roomID: room.id, path: old.path,
                                          firstAgentName: "Alpha", secondAgentName: "Beta", choice: .keepBoth,
                                          beforeResolutionText: fixture.base, afterResolutionText: old.resolvedText(for: .keepBoth))
        do {
            try await store.beginConflictResolution(record, approvalIDs: ids, reviewing: review)
            Issue.record("An earlier proposal displaced a newer one")
        } catch ShadowError.denied {}
        #expect(try await store.conflictResolutions(state: .applying).isEmpty)
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == fixture.base)
        let updated = try #require(try await c.detectEditConflicts(roomID: room.id).first)
        #expect(updated.second.approvalID == "replacement")
        try await c.decide(approvalID: "replacement", optionID: "deny")
        #expect(try await store.pendingApproval("replacement") == nil)
        #expect(try await c.detectEditConflicts(roomID: room.id) == [old])
        let saved = try await c.resolveEditConflict(old, choice: .keepFirst)
        #expect(try await c.undoEditConflictResolution(saved.id) == fixture.base)
        await c.shutdown()
    }

    @Test func approvedConflictDoesNotReturnAfterRelaunch() async throws {
        let fixture = try await persistenceFixture(approved: true)
        let record = try await fixture.coordinator.resolveEditConflict(fixture.conflict, choice: .keepSecond)
        let relaunched = try Coordinator(paths: fixture.coordinator.paths, secrets: MemorySecretStore(), home: fixture.dir,
                                         llamaServer: nil, adapters: [:])
        _ = try await relaunched.bootstrap()
        #expect(try await relaunched.detectEditConflicts(roomID: fixture.roomID).isEmpty)
        await #expect(throws: (any Error).self) {
            try await relaunched.resolveEditConflict(fixture.conflict, choice: .keepFirst)
        }
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == record.afterResolutionText)
        #expect(try await relaunched.undoEditConflictResolution(record.id) == fixture.base)
        #expect(try await relaunched.detectEditConflicts(roomID: fixture.roomID).count == 1)
    }

    /// Round 12: another editor saves the file after the final comparison and before the
    /// replacement. Its bytes must survive, no decision may be recorded and the review stays open.
    /// Retrying merges with the editor's change, and after a relaunch the bytes on disk, the
    /// decision history and the Undo on offer all agree.
    @Test func externalSaveDuringPublicationSurvivesAndRelaunchAgrees() async throws {
        let fixture = try await persistenceFixture()
        let external = fixture.base.replacingOccurrences(of: "keep\n", with: "keep (saved by another editor)\n")
        await fixture.coordinator.setBeforeConflictFileReplace { url in
            try? Data(external.utf8).write(to: url, options: .atomic)
        }
        await #expect(throws: (any Error).self) {
            try await fixture.coordinator.resolveEditConflict(fixture.conflict, choice: .keepFirst)
        }
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == external, "the other editor's save was overwritten")
        #expect(try await fixture.coordinator.undoableConflictResolutions().isEmpty, "Undo offered for a decision that never reached the disk")
        let reader = try SQLiteConnection(path: fixture.coordinator.paths.database.path)
        #expect(try reader.query("SELECT COUNT(*) AS n FROM conflict_resolutions").first?.int("n") == 0)
        #expect(try await fixture.coordinator.approvals(roomID: fixture.roomID, pendingOnly: true).count == 2)
        #expect(try await fixture.coordinator.detectEditConflicts(roomID: fixture.roomID) == [fixture.conflict])
        await fixture.coordinator.setBeforeConflictFileReplace(nil)

        let record = try await fixture.coordinator.resolveEditConflict(fixture.conflict, choice: .keepFirst)
        #expect(record.afterResolutionText.contains("saved by another editor"))
        let relaunched = try Coordinator(paths: fixture.coordinator.paths, secrets: MemorySecretStore(), home: fixture.dir,
                                         llamaServer: nil, adapters: [:])
        _ = try await relaunched.bootstrap()
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == record.afterResolutionText)
        #expect(try await relaunched.undoableConflictResolutions().map(\.id) == [record.id])
        #expect(try await relaunched.detectEditConflicts(roomID: fixture.roomID).isEmpty)
        #expect(try await relaunched.undoEditConflictResolution(record.id) == external)
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == external)
        await relaunched.shutdown()
        await fixture.coordinator.shutdown()
    }

    /// Round 12: the same race during Undo. The other editor's save survives, the resolution
    /// stays recorded and undoable, and after a relaunch Undo merges around the saved line.
    @Test func externalSaveDuringUndoSurvivesAndUndoStaysAvailable() async throws {
        let fixture = try await persistenceFixture()
        let record = try await fixture.coordinator.resolveEditConflict(fixture.conflict, choice: .keepSecond)
        let external = record.afterResolutionText.replacingOccurrences(of: "keep\n", with: "keep (saved by another editor)\n")
        #expect(external != record.afterResolutionText)
        await fixture.coordinator.setBeforeConflictFileReplace { url in
            try? Data(external.utf8).write(to: url, options: .atomic)
        }
        await #expect(throws: (any Error).self) {
            try await fixture.coordinator.undoEditConflictResolution(record.id)
        }
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == external, "the other editor's save was overwritten")
        #expect(try await fixture.coordinator.undoableConflictResolutions().map(\.id) == [record.id])
        await fixture.coordinator.setBeforeConflictFileReplace(nil)

        let relaunched = try Coordinator(paths: fixture.coordinator.paths, secrets: MemorySecretStore(), home: fixture.dir,
                                         llamaServer: nil, adapters: [:])
        _ = try await relaunched.bootstrap()
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == external)
        #expect(try await relaunched.undoableConflictResolutions().map(\.id) == [record.id])
        #expect(try await relaunched.detectEditConflicts(roomID: fixture.roomID).isEmpty)
        let restored = try await relaunched.undoEditConflictResolution(record.id)
        #expect(restored == fixture.base.replacingOccurrences(of: "keep\n", with: "keep (saved by another editor)\n"))
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == restored)
        await relaunched.shutdown()
        await fixture.coordinator.shutdown()
    }

    /// Opens one more overlapping pair on a new file in the fixture's room and resolves it.
    func resolveAnotherConflict(_ fixture: PersistenceFixture, index: Int) async throws -> ResolvedEditConflict {
        let coordinator = fixture.coordinator
        let room = try #require(try await coordinator.store.room(fixture.roomID))
        let file = fixture.file.deletingLastPathComponent().appendingPathComponent(String(format: "file-%03d.txt", index))
        try fixture.base.write(to: file, atomically: true, encoding: .utf8)
        let options = [ApprovalOption(id: "allow", kind: "allow_once", name: "Allow"),
                       ApprovalOption(id: "deny", kind: "reject_once", name: "Deny")]
        for (side, (agentID, line)) in [("p1", "Alpha"), ("p2", "Beta")].enumerated() {
            let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: agentID, correlationID: "g\(index)-\(side)",
                                  objective: "Edit \(file.lastPathComponent)", state: .running)
            try await coordinator.store.createTask(task, message: nil)
            try await coordinator.store.openApproval(ApprovalRequest(
                id: "g\(index)-\(side)", taskID: task.id, agentID: agentID, roomID: room.id, kind: .edit, title: "Edit",
                detail: "", diffs: [FileDiff(path: file.path, oldText: fixture.base,
                                             newText: fixture.base.replacingOccurrences(of: "shared", with: line), insideWorkspace: true)],
                options: options, state: .pending, createdAt: .now.addingTimeInterval(Double(index * 2 + side))))
        }
        let conflict = try #require(try await coordinator.detectEditConflicts(roomID: room.id).first { $0.fileName == file.lastPathComponent })
        return try await coordinator.resolveEditConflict(conflict, choice: .keepFirst)
    }

    /// Round 12: `conflict_resolutions` kept the full before and after text of every decision
    /// forever, although only the newest 20 can be undone. The text must stop growing once the
    /// Undo list is full, Undo must still work for the rows it keeps, and older decisions must
    /// stay closed after a relaunch.
    @Test func conflictJournalStopsGrowingAndKeepsUndoForTheNewest() async throws {
        let fixture = try await persistenceFixture()
        // A measurement must not leave a second writer open across relaunch.
        func readRows(_ sql: String) throws -> [SQLRow] {
            try SQLiteConnection(path: fixture.coordinator.paths.database.path, readOnly: true).query(sql)
        }
        func textBytes() throws -> Int {
            try readRows("SELECT COALESCE(SUM(length(before_text) + length(after_text)), 0) AS n FROM conflict_resolutions")
                .first?.int("n") ?? -1
        }
        var records: [ResolvedEditConflict] = []
        var sizes: [Int: Int] = [:]
        for index in 0..<45 {
            records.append(try await resolveAnotherConflict(fixture, index: index))
            if [20, 30, 45].contains(records.count) { sizes[records.count] = try textBytes() }
        }
        print("R12 journal text bytes after 20/30/45 resolutions: \(sizes[20] ?? -1)/\(sizes[30] ?? -1)/\(sizes[45] ?? -1)")
        #expect(sizes[20] == sizes[30] && sizes[30] == sizes[45], "journal text keeps growing: \(sizes)")
        let newest = Array(records.suffix(Coordinator.conflictUndoLimit).reversed()).map(\.id)
        #expect(try await fixture.coordinator.undoableConflictResolutions().map(\.id) == newest)

        await fixture.coordinator.shutdown()
        let relaunched = try Coordinator(paths: fixture.coordinator.paths, secrets: MemorySecretStore(), home: fixture.dir,
                                         llamaServer: nil, adapters: [:])
        _ = try await relaunched.bootstrap()
        #expect(try textBytes() == sizes[45])
        #expect(try await relaunched.detectEditConflicts(roomID: fixture.roomID).isEmpty, "a compacted decision reopened its review")
        await #expect(throws: (any Error).self) { try await relaunched.undoEditConflictResolution(records[0].id) }
        let oldestKept = records[45 - Coordinator.conflictUndoLimit]
        #expect(try await relaunched.undoEditConflictResolution(oldestKept.id) == fixture.base)
        #expect(try await relaunched.undoEditConflictResolution(records[44].id) == fixture.base)
        let states = try readRows("SELECT state, COUNT(*) AS n FROM conflict_resolutions GROUP BY state")
            .reduce(into: [String: Int]()) { $0[$1.string("state") ?? ""] = $1.int("n") }
        #expect(states == ["applied": 18, "undone": 2, "settled": 25], "states: \(states)")
        // Deleting the room removes its decisions with it.
        try await relaunched.store.deleteRoom(fixture.roomID)
        #expect(try readRows("SELECT COUNT(*) AS n FROM conflict_resolutions").first?.int("n") == 0)
        await relaunched.shutdown()
    }

    /// Round 12: a journal written by an earlier build (more than 20 rows with full text) is
    /// compacted at the next launch without reopening any review.
    @Test func earlierUnboundedJournalIsCompactedAtLaunch() async throws {
        let fixture = try await persistenceFixture()
        let store = fixture.coordinator.store
        for index in 0..<30 {
            let record = ResolvedEditConflict(conflictID: "legacy-\(index)", roomID: fixture.roomID, path: fixture.file.path,
                                              firstAgentName: "Alpha", secondAgentName: "Beta", choice: .keepFirst,
                                              beforeResolutionText: String(repeating: "b", count: 1_000),
                                              afterResolutionText: String(repeating: "a", count: 1_000),
                                              resolvedAt: Date(timeIntervalSince1970: 1_000 + Double(index)))
            try await store.beginConflictResolution(record, approvalIDs: [])
            try await store.markConflictResolutionApplied(record.id)
        }
        // A measurement must not leave a second writer open across relaunch.
        func readRows(_ sql: String) throws -> [SQLRow] {
            try SQLiteConnection(path: fixture.coordinator.paths.database.path, readOnly: true).query(sql)
        }
        let withText = "SELECT COUNT(*) AS n FROM conflict_resolutions WHERE length(before_text) + length(after_text) > 0"
        #expect(try readRows(withText).first?.int("n") == 30)
        await fixture.coordinator.shutdown()
        let relaunched = try Coordinator(paths: fixture.coordinator.paths, secrets: MemorySecretStore(), home: fixture.dir,
                                         llamaServer: nil, adapters: [:])
        _ = try await relaunched.bootstrap()
        #expect(try readRows(withText).first?.int("n") == Coordinator.conflictUndoLimit)
        let active = try await relaunched.store.activeConflictIDs(roomID: fixture.roomID)
        #expect((0..<30).allSatisfy { active.contains("legacy-\($0)") })
        #expect(try await relaunched.undoableConflictResolutions().count == Coordinator.conflictUndoLimit)
        await relaunched.shutdown()
    }

    /// Round 10: the database refuses to close the approvals after the file was replaced.
    /// The resolution must fail as a whole: the file, the open review and the Undo history agree.
    @Test func resolutionWhosePersistenceFailsLeavesFileReviewAndUndoInAgreement() async throws {
        let fixture = try await persistenceFixture()
        let coordinator = fixture.coordinator
        let injector = try SQLiteConnection(path: coordinator.paths.database.path)
        try injector.execute("""
            CREATE TRIGGER r10_fail_approvals BEFORE UPDATE ON approvals
            BEGIN SELECT RAISE(ABORT, 'injected persistence failure'); END;
            """)

        await #expect(throws: (any Error).self) {
            try await coordinator.resolveEditConflict(fixture.conflict, choice: .keepFirst)
        }
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == fixture.base,
                "A resolution that could not be recorded must not stay on disk")
        #expect(try await coordinator.approvals(roomID: fixture.roomID, pendingOnly: true).count == 2)
        #expect(try await coordinator.detectEditConflicts(roomID: fixture.roomID) == [fixture.conflict])

        // Once the database accepts writes again, the same review resolves normally.
        try injector.execute("DROP TRIGGER r10_fail_approvals")
        let resolved = try await coordinator.resolveEditConflict(fixture.conflict, choice: .keepFirst)
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == resolved.afterResolutionText)
        #expect(try await coordinator.approvals(roomID: fixture.roomID, pendingOnly: true).isEmpty)
        #expect(try await coordinator.undoEditConflictResolution(resolved.id) == fixture.base)
        await coordinator.shutdown()
    }

    /// Round 10: the app stops right after a successful replacement. On relaunch the review is
    /// closed and Undo still reverts the change exactly once.
    @Test func relaunchAfterSuccessfulReplacementKeepsUndoForTheFileOnDisk() async throws {
        let fixture = try await persistenceFixture()
        let resolved = try await fixture.coordinator.resolveEditConflict(fixture.conflict, choice: .keepSecond)
        let afterResolve = try String(contentsOf: fixture.file, encoding: .utf8)
        #expect(afterResolve == resolved.afterResolutionText)

        // No shutdown: a new coordinator on the same data is what the next launch sees after a crash.
        let relaunched = try Coordinator(paths: fixture.coordinator.paths, secrets: MemorySecretStore(), home: fixture.dir,
                                         llamaServer: nil, adapters: [:])
        _ = try await relaunched.bootstrap()
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == afterResolve)
        #expect(try await relaunched.detectEditConflicts(roomID: fixture.roomID).isEmpty)
        let undone = try? await relaunched.undoEditConflictResolution(resolved.id)
        #expect(undone == fixture.base, "Undo must survive a relaunch while the resolved bytes are on disk")
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == fixture.base)
        await #expect(throws: (any Error).self) {
            try await relaunched.undoEditConflictResolution(resolved.id)
        }
        await relaunched.shutdown()
        await fixture.coordinator.shutdown()
    }

    /// Round 10: a journal entry left `applying` by a stop between the database and the disk.
    /// Relaunch keeps it undoable when the new bytes landed and drops it when they did not.
    @Test func relaunchSettlesResolutionsInterruptedBetweenJournalAndFile() async throws {
        let fixture = try await persistenceFixture()
        let store = fixture.coordinator.store
        let landed = ResolvedEditConflict(conflictID: fixture.conflict.id, roomID: fixture.roomID, path: fixture.file.path,
                                          firstAgentName: "Alpha", secondAgentName: "Beta", choice: .keepBoth,
                                          beforeResolutionText: fixture.base,
                                          afterResolutionText: fixture.conflict.resolvedText(for: .keepBoth))
        let otherFile = fixture.file.deletingLastPathComponent().appendingPathComponent("other.txt")
        try "untouched\n".write(to: otherFile, atomically: true, encoding: .utf8)
        let neverWritten = ResolvedEditConflict(conflictID: "other", roomID: fixture.roomID, path: otherFile.path,
                                                firstAgentName: "Alpha", secondAgentName: "Beta", choice: .keepFirst,
                                                beforeResolutionText: "untouched\n", afterResolutionText: "changed\n")
        try await store.beginConflictResolution(landed, approvalIDs: [fixture.conflict.first.approvalID, fixture.conflict.second.approvalID])
        try await store.beginConflictResolution(neverWritten, approvalIDs: [])
        try Data(landed.afterResolutionText.utf8).write(to: fixture.file, options: .atomic)
        #expect(try await fixture.coordinator.undoableConflictResolutions().isEmpty)

        let relaunched = try Coordinator(paths: fixture.coordinator.paths, secrets: MemorySecretStore(), home: fixture.dir,
                                         llamaServer: nil, adapters: [:])
        _ = try await relaunched.bootstrap()
        #expect(try await relaunched.undoableConflictResolutions().map(\.id) == [landed.id])
        #expect(try await relaunched.store.conflictResolutions(state: .applying).isEmpty)
        #expect(try await relaunched.detectEditConflicts(roomID: fixture.roomID).isEmpty)
        #expect(try await relaunched.undoEditConflictResolution(landed.id) == fixture.base)
        #expect(try String(contentsOf: fixture.file, encoding: .utf8) == fixture.base)
        #expect(try String(contentsOf: otherFile, encoding: .utf8) == "untouched\n")
        #expect(try await relaunched.undoableConflictResolutions().isEmpty)
        await relaunched.shutdown()
        await fixture.coordinator.shutdown()
    }
}

// MARK: - 3. Credential Isolation Under Storage Denial (Reconstruction)

final class DeniableSecretStore: SecretStore, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: String] = [:]
    private var denyWritesFlag = true

    var denyWrites: Bool {
        get { lock.withLock { denyWritesFlag } }
        set { lock.withLock { denyWritesFlag = newValue } }
    }

    func read(_ account: String) throws -> String? {
        lock.withLock { values[account] }
    }

    func write(_ value: String, for account: String) throws {
        try lock.withLock {
            if denyWritesFlag {
                throw ShadowError.unavailable(reason: "The Keychain refused the request: user interaction is not allowed.",
                                              nextStep: "Unlock your login keychain in Keychain Access, then try again.")
            }
            values[account] = value
        }
    }

    func delete(_ account: String) throws {
        _ = lock.withLock { values.removeValue(forKey: account) }
    }
}

@Suite(.serialized) struct CredentialIsolationTests {
    @Test func storageDenialLeaksNoSecretLeavesNoFalseConnectedStateAndRetrySucceedsWhenUnlocked() async throws {
        let dir = temporaryDirectory()
        let dataDir = dir.appendingPathComponent("data")
        let secrets = DeniableSecretStore()
        secrets.denyWrites = true

        let coordinator = try Coordinator(paths: AppPaths(root: dataDir), secrets: secrets, home: dir, llamaServer: nil,
                                          adapters: [.hermes: FakeACPAdapter()])
        _ = try await coordinator.bootstrap()
        defer { Task { await coordinator.shutdown() } }

        // 1. Denied write during Grok Bot routine setup must throw and leave zero secret in settings/activity/files.
        let syntheticSecret = "synthetic-denied-credential-99887766"
        await #expect(throws: ShadowError.self) {
            try await coordinator.saveGrokBotRoutine(agentID: "grok-1", webhook: "https://example.invalid/hook", key: syntheticSecret)
        }
        #expect(try await coordinator.setting(GrokBotAdapter.webhookSetting("grok-1")) == nil)
        #expect(try await coordinator.agents().isEmpty, "No agent should be marked connected after storage denial")

        // 2. Denied write during local gateway token issuance must fail cleanly without caching or connecting.
        await #expect(throws: ShadowError.self) {
            _ = try await coordinator.gateway.token(for: "local-agent-1")
        }

        // Verify the synthetic secret does NOT appear anywhere in activity logs or the SQLite database file.
        let activityText = (try await coordinator.activityLog()).map(\.text).joined(separator: "\n")
        #expect(!activityText.contains(syntheticSecret))
        let dbBytes = try Data(contentsOf: coordinator.paths.database)
        #expect(dbBytes.range(of: Data(syntheticSecret.utf8)) == nil, "Credential must never be written to SQLite")

        // 3. Once Keychain storage is unlocked, retry succeeds cleanly and stores only in SecretStore.
        secrets.denyWrites = false
        try await coordinator.saveGrokBotRoutine(agentID: "grok-1", webhook: "https://example.invalid/hook", key: syntheticSecret)
        #expect(try secrets.read(GrokBotAdapter.keyAccount("grok-1")) == syntheticSecret)
        let token = try await coordinator.gateway.token(for: "local-agent-1")
        #expect(token.hasPrefix("sc-local-"))
        let dbBytesAfter = try Data(contentsOf: coordinator.paths.database)
        #expect(dbBytesAfter.range(of: Data(syntheticSecret.utf8)) == nil)
        #expect(dbBytesAfter.range(of: Data(token.utf8)) == nil)
    }
}

// MARK: - 4. Gateway Matched-Wave Contention & Settled Memory (Acceleration)

@Suite(.serialized) struct GatewayAccelerationTests {
    static var openFiles: Int { (try? FileManager.default.contentsOfDirectory(atPath: "/dev/fd").count) ?? -1 }

    @Test func matchedWavesWithSlowAndAbandonedClientsKeepBoundedLatencyAndFlatResources() async throws {
        let base = GatewayTests()
        let harness = try await base.makeHarness(maxWaiting: 12)
        defer { Task { await harness.gateway.stop() } }

        let clients = try await StressGatewayTests.clients(6, gateway: harness.gateway)

        func runMatchedWave(label: String) async throws -> (served: Int, wrong: Int, p50Ms: Double, p95Ms: Double, footprintMB: Double, files: Int) {
            let outcome = await StressGatewayTests.storm(base: base, harness: harness, clients: clients, perAgent: 15, repeatable: true)
            // Also measure 10 healthy requests sequentially right after the storm burst to confirm bounded latency.
            var latenciesMs: [Double] = []
            let clock = ContinuousClock()
            let checkSession = URLSession(configuration: .ephemeral)
            defer { checkSession.invalidateAndCancel() }
            for i in 0..<10 {
                let t0 = clock.now
                let reqBody: JSONValue = ["model": "fake-model", "stream": false,
                                          "messages": [["role": "user", "content": .string("wave-\(label)-\(i)")]]]
                let req = base.request(harness, path: "chat/completions", body: reqBody,
                                       token: clients[i % clients.count].token)
                let (body, response) = try await checkSession.data(for: req)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                let ms = (clock.now - t0).seconds * 1000
                latenciesMs.append(ms)
                #expect(status == 200)
                let reply = (try? JSONValue.decode(body)["choices"][0]["message"]["content"].string) ?? ""
                #expect(reply.contains("fake reply"))
            }
            #expect(outcome.other.isEmpty)
            latenciesMs.sort()
            let p50 = latenciesMs[latenciesMs.count / 2]
            let p95 = latenciesMs[min(latenciesMs.count - 1, Int(Double(latenciesMs.count) * 0.95))]

            // Wait for quiescence (all connections closed, queue drained).
            let drained = try await eventually(.seconds(15)) {
                let open = await harness.gateway.openConnections
                let stats = await harness.gateway.stats
                return open == 0 && stats.active == 0 && stats.waiting == 0
            }
            #expect(drained, "\(label): connections or queue did not drain")
            try await Task.sleep(for: .milliseconds(300))
            let footprintMB = Double(SystemMemory.ownFootprint) / 1_048_576
            let files = Self.openFiles
            print(String(format: "ACCEL %@ served=%d wrong=%d p50=%.1fms p95=%.1fms footprintMB=%.1f files=%d",
                         label, outcome.ok + 10, outcome.wrong.count, p50, p95, footprintMB, files))
            return (outcome.ok + 10, outcome.wrong.count, p50, p95, footprintMB, files)
        }

        let wave1 = try await runMatchedWave(label: "wave1")
        let wave2 = try await runMatchedWave(label: "wave2")

        #expect(wave1.wrong == 0 && wave2.wrong == 0)
        #expect(wave1.served > 0 && wave2.served > 0)
        #expect(wave2.files <= wave1.files + 4, "File descriptors grew between matched waves: \(wave1.files) -> \(wave2.files)")
        for wave in [wave1, wave2] {
            #expect(wave.p95Ms < 2000, "Healthy client p95 latency exceeded bound: \(wave.p95Ms) ms")
        }
    }
}
