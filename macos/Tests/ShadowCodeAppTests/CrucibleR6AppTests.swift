import AppKit
import Foundation
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// Crucible Round 6 & Product Excellence Round 6 end-to-end app-model workflow and visual checks.
@MainActor @Suite(.serialized) struct CrucibleR6AppTests {
    nonisolated static let fakeAgent = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Fixtures/fake_acp_agent.py")

    struct AppFakeAdapter: AgentAdapter {
        let kind: AgentKind
        let role = ConnectionRole.agent
        let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .plans, .usage]
        let profile = AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none, locality: .local)
        func detect(home: URL) async -> Detection { Detection(state: .ready, executable: CrucibleR6AppTests.fakeAgent) }
        func explanation() -> AdapterExplanation {
            AdapterExplanation(whatItIs: "fixture", whatShadowCodeDoes: [], whatItCanDo: [], whatItCannotDo: [], costNote: "")
        }
        func check(_ config: ConnectionConfig) async -> HealthCheck { await ConnectionCheck.run(adapter: self, config: config) }
        func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
            let spec = LaunchSpec(executable: CrucibleR6AppTests.fakeAgent, environment: LaunchSpec.baseEnvironment(home: NSHomeDirectory()),
                                  workingDirectory: workingDirectory, grace: 1)
            return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory, stderrLog: nil, knownSecrets: [])
        }
    }

    @Test func fiveProductExcellenceWorkflowsNewAndReturningUser() async throws {
        let root = try appTestScratch.get()
            .appendingPathComponent("sc-r6-pe-\(UUID().uuidString.prefix(8))")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appendingPathComponent("FlagshipProject")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let dataDir = root.appendingPathComponent("data")
        let secrets = MemorySecretStore()
        let adapters: [AgentKind: any AgentAdapter] = [
            .hermes: AppFakeAdapter(kind: .hermes),
            .opencode: AppFakeAdapter(kind: .opencode)
        ]

        // --- NEW USER PASS ---
        let coordinator = try Coordinator(paths: AppPaths(root: dataDir), secrets: secrets, home: root, llamaServer: nil, adapters: adapters)
        let settings = MemorySettings()
        let model = AppModel(coordinator: coordinator, settings: settings)
        await model.start()

        let clock = ContinuousClock()

        // Job 1 (New): Start an isolated workspace
        let j1Start = clock.now
        model.openProject(project)
        for _ in 0..<100 where model.currentRoom == nil { try await Task.sleep(for: .milliseconds(20)) }
        let room = try #require(model.currentRoom)
        let j1New = clock.now - j1Start

        // Job 2 (New): Connect permitted test agents
        let j2Start = clock.now
        let checkA = await coordinator.checkConnection(kind: .hermes, executable: Self.fakeAgent, modelID: nil, agentID: "pe-alpha")
        #expect(checkA.outcome == .passed)
        let alpha = try await coordinator.connect(kind: .hermes, name: "Alpha", executable: Self.fakeAgent, modelID: nil, agentID: "pe-alpha", check: checkA)
        let checkB = await coordinator.checkConnection(kind: .opencode, executable: Self.fakeAgent, modelID: nil, agentID: "pe-beta")
        #expect(checkB.outcome == .passed)
        let beta = try await coordinator.connect(kind: .opencode, name: "Beta", executable: Self.fakeAgent, modelID: nil, agentID: "pe-beta", check: checkB)
        model.setRoomAgents(room, agentIDs: [alpha.id, beta.id])
        for _ in 0..<100 where (model.currentRoom?.agentIDs.count ?? 0) < 2 { try await Task.sleep(for: .milliseconds(20)) }
        let j2New = clock.now - j2Start

        let first = try await runJobs(coordinator, model, room, project, alpha, beta, phase: "new")

        await model.shutdown()

        // --- RETURNING USER PASS (relaunch against existing profile) ---
        let rStart = clock.now
        let returningCoord = try Coordinator(paths: AppPaths(root: dataDir), secrets: secrets, home: root, llamaServer: nil, adapters: adapters)
        let returningModel = AppModel(coordinator: returningCoord, settings: settings)
        await returningModel.start()
        let rLaunch = clock.now - rStart
        #expect(returningModel.workspaces.count == 1)
        #expect(returningModel.agents.count == 2)
        #expect(returningModel.currentRoom?.id == room.id)
        #expect(returningModel.roomTasks.first(where: { $0.id == first.good })?.state == .succeeded)
        #expect(returningModel.roomTasks.first(where: { $0.id == first.failed })?.state == .failed)

        // Verify persisted results before retrying the same deliberately broken agent.
        // A second crash must remain isolated from the successful sibling task.
        #expect(returningModel.roomTasks.first(where: { $0.id == first.taskA })?.state == .succeeded)
        #expect(returningModel.roomTasks.first(where: { $0.id == first.taskB })?.state == .succeeded)
        #expect(try String(contentsOf: first.file, encoding: .utf8) == first.afterUndo)
        #expect(try await returningCoord.approvals(roomID: room.id, pendingOnly: true).isEmpty)
        // The resolution was undone before quitting, so the relaunch offers no Undo for it.
        #expect(returningModel.lastConflictResolution == nil)
        let retryStart = clock.now
        async let left = returningCoord.retry(taskID: first.failed)
        async let right = returningCoord.retry(taskID: first.failed)
        let (retry, duplicate) = try await (left, right)
        #expect(retry.id == duplicate.id && retry.id != first.failed)
        for _ in 0..<250 {
            if returningModel.roomTasks.first(where: { $0.id == retry.id })?.state == .failed { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(returningModel.roomTasks.first(where: { $0.id == retry.id })?.state == .failed)
        #expect(returningModel.roomTasks.first(where: { $0.id == first.good })?.state == .succeeded)
        #expect(returningModel.roomTasks.filter { $0.dependencies.contains(first.failed) }.count == 1)
        print("RETURNING interrupted_retry=\(clock.now - retryStart)")

        let reconnect = clock.now
        let resumedRoom = try #require(returningModel.currentRoom)
        #expect(Set(resumedRoom.agentIDs) == [alpha.id, beta.id])
        let restoredA = try #require(returningModel.agents.first { $0.id == alpha.id })
        let restoredB = try #require(returningModel.agents.first { $0.id == beta.id })
        for agent in [restoredA, restoredB] {
            let check = await returningCoord.checkConnection(kind: agent.kind, executable: Self.fakeAgent,
                                                             modelID: nil, agentID: agent.id)
            #expect(check.outcome == .passed)
        }
        let checked = clock.now - reconnect
        // Require new successful work from the agent that crashed, not just restored history.
        let second = try await runJobs(returningCoord, returningModel, resumedRoom, project,
                                       restoredA, restoredB, phase: "returning")
        #expect(first.taskA != second.taskA && first.taskB != second.taskB)
        #expect(try String(contentsOf: first.file, encoding: .utf8) == first.afterUndo)
        #expect(returningModel.roomTasks.first(where: { $0.id == first.good })?.state == .succeeded)
        #expect(try await returningCoord.approvals(roomID: room.id, pendingOnly: true).isEmpty)
        await returningModel.shutdown()

        print("PE_TIMINGS new_j1=\(j1New) new_j2=\(j2New) new_j3=\(first.j3) new_j4=\(first.j4) new_j5=\(first.j5) returning_relaunch=\(rLaunch)")
        print("PE_RETURNING j1=\(rLaunch) j2=\(checked) j3=\(second.j3) j4=\(second.j4) j5=\(second.j5)")
    }

    private struct Outcomes {
        let taskA, taskB, good, failed: String
        let file: URL
        let afterUndo: String
        let j3, j4, j5: Duration
    }

    private func runJobs(_ coordinator: Coordinator, _ model: AppModel, _ room: Room, _ project: URL,
                         _ alpha: AgentRecord, _ beta: AgentRecord, phase: String) async throws -> Outcomes {
        let clock = ContinuousClock()
        // Job 3: Give two agents distinct tasks
        let j3Start = clock.now
        let tA = try await coordinator.send("@Alpha draft release notes", roomID: room.id, mentions: [alpha.id]).first!
        let tB = try await coordinator.send("@Beta audit tests", roomID: room.id, mentions: [beta.id]).first!
        for _ in 0..<250 {
            let aDone = model.roomTasks.first(where: { $0.id == tA.id })?.state == .succeeded
            let bDone = model.roomTasks.first(where: { $0.id == tB.id })?.state == .succeeded
            if aDone && bDone { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(model.roomTasks.first(where: { $0.id == tA.id })?.state == .succeeded)
        #expect(model.roomTasks.first(where: { $0.id == tB.id })?.state == .succeeded)
        let j3 = clock.now - j3Start

        // Job 4: Review and resolve competing overlapping edits + undo preserving unrelated edits
        let j4Start = clock.now
        let sharedFile = project.appendingPathComponent("notes-\(phase).md")
        let base = "header\nkeep-me\nshared line\nfooter\n"
        try base.write(to: sharedFile, atomically: true, encoding: .utf8)
        let diffA = FileDiff(path: sharedFile.path, oldText: base, newText: "header\nkeep-me\nAlpha line\nfooter\n", insideWorkspace: true)
        let diffB = FileDiff(path: sharedFile.path, oldText: base, newText: "header\nkeep-me\nBeta line\nfooter\n", insideWorkspace: true)
        let opts = [ApprovalOption(id: "allow", kind: "allow_once", name: "Allow"), ApprovalOption(id: "deny", kind: "reject_once", name: "Deny")]
        let ctA = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: alpha.id, correlationID: "cA-\(phase)", objective: "Edit notes", state: .running)
        let ctB = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: beta.id, correlationID: "cB-\(phase)", objective: "Edit notes", state: .running)
        try await coordinator.store.createTask(ctA, message: nil)
        try await coordinator.store.createTask(ctB, message: nil)
        try await coordinator.store.openApproval(ApprovalRequest(id: "pe-app-a-\(phase)", taskID: ctA.id, agentID: alpha.id, roomID: room.id, kind: .edit, title: "Alpha edit", detail: "", diffs: [diffA], options: opts, state: .pending, createdAt: .now))
        try await coordinator.store.openApproval(ApprovalRequest(id: "pe-app-b-\(phase)", taskID: ctB.id, agentID: beta.id, roomID: room.id, kind: .edit, title: "Beta edit", detail: "", diffs: [diffB], options: opts, state: .pending, createdAt: .now.addingTimeInterval(1)))
        await model.reloadAll()
        let conflict = try #require(model.editConflicts.first)
        #expect(conflict.accessibilitySummary.contains("Alpha") && conflict.accessibilitySummary.contains("Beta"))

        // Render ConflictResolutionSheet offscreen in light & dark mode at compact & normal widths to verify visual integrity.
        for (schemeName, scheme) in [("light", ColorScheme.light), ("dark", ColorScheme.dark)] {
            let sheet = ConflictResolutionSheet(conflict: conflict)
                .environment(model)
                .preferredColorScheme(scheme)
            let renderer = ImageRenderer(content: sheet)
            for width in [540.0, 720.0] {
                renderer.proposedSize = .init(width: width, height: 560)
                #expect(renderer.nsImage != nil, "Conflict review failed at \(width) in \(schemeName)")
            }
        }

        model.resolveConflict(conflict, choice: .keepSecond)
        for _ in 0..<100 where model.lastConflictResolution == nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(try String(contentsOf: sharedFile, encoding: .utf8).contains("Beta line"))

        // Unrelated edit on line 2 + Undo
        let edited = (try String(contentsOf: sharedFile, encoding: .utf8)).replacingOccurrences(of: "keep-me", with: "USER-KEPT")
        try edited.write(to: sharedFile, atomically: true, encoding: .utf8)
        model.undoLastConflictResolution()
        for _ in 0..<100 where model.lastConflictResolution != nil { try await Task.sleep(for: .milliseconds(20)) }
        let afterUndo = try String(contentsOf: sharedFile, encoding: .utf8)
        #expect(afterUndo.contains("USER-KEPT") && afterUndo.contains("shared line"))
        let j4 = clock.now - j4Start

        // Job 5: Interrupt one task while second finishes, then retry without losing the other result
        let j5Start = clock.now
        let goodTask = try await coordinator.send("@Beta keep working", roomID: room.id, mentions: [beta.id]).first!
        let failTask = try await coordinator.send("@Alpha DIE now", roomID: room.id, mentions: [alpha.id]).first!
        for _ in 0..<250 {
            let g = model.roomTasks.first(where: { $0.id == goodTask.id })?.state == .succeeded
            let f = model.roomTasks.first(where: { $0.id == failTask.id })?.state == .failed
            if g && f { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(model.roomTasks.first(where: { $0.id == goodTask.id })?.state == .succeeded)
        #expect(model.roomTasks.first(where: { $0.id == failTask.id })?.state == .failed)
        let j5 = clock.now - j5Start

        return Outcomes(taskA: tA.id, taskB: tB.id, good: goodTask.id, failed: failTask.id,
                        file: sharedFile, afterUndo: afterUndo, j3: j3, j4: j4, j5: j5)
    }
}
