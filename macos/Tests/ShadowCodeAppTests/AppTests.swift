import AppKit
import Foundation
import SwiftUI
import Synchronization
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// Foundation can ignore TMPDIR on macOS. Give this run a private root
/// on the configured volume and remove only that root at normal exit.
let appTestScratch: Result<URL, Error> = Result {
    // SC-138: record the exit caller on success too, so that an early exit can be compared.
    // Never turn a missing test summary into a pass.
    AppExitProbe.install()
    atexit {
        AppExitProbe.mark("atexit")
        let thread = Thread.isMainThread ? "main" : "worker"
        let trace = Thread.callStackSymbols.prefix(24).joined(separator: "\n")
        FileHandle.standardError.write(Data("App test runner exit on \(thread)\n\(trace)\n".utf8))
    }
    let base = ProcessInfo.processInfo.environment["TMPDIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? FileManager.default.temporaryDirectory
    let root = base.resolvingSymlinksInPath().appendingPathComponent("sc-app-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false,
                                            attributes: [.posixPermissions: 0o700])
    if ProcessInfo.processInfo.environment["SHADOWCODE_KEEP_TEST_FOLDERS"] == nil {
        atexit(removeAppTestScratch)
    }
    return root
}

private func removeAppTestScratch() {
    if let root = try? appTestScratch.get() { try? FileManager.default.removeItem(at: root) }
}

@MainActor @Suite(.serialized) struct ShutdownTests {
    @Test func shutdownForgetsOnlyUnconnectedSetupAndRejectsLateChecks() async throws {
        let (model, _) = try await AppModelTests().makeModel()
        let c = model.coordinator
        model.showOnboarding = true
        let onboarding = try #require(model.onboarding)
        onboarding.setUpGrokBot(try #require(AgentDirectory.entry("grokbot")))
        model.setUpGrokBot()
        let direct = try #require(model.grokBotSetup)
        let nested = try #require(onboarding.grokBotSetup)
        // The test coordinator uses an in-memory secret store. No probe is started.
        for setup in [direct, nested] {
            setup.webhook = "https://example.invalid/routines/trigger"
            setup.key = "fake-routine-key"
            try await c.saveGrokBotRoutine(agentID: setup.agentID, webhook: setup.webhook, key: setup.key)
            try #require(await c.hasKey(GrokBotAdapter.keyAccount(setup.agentID)))
        }
        await model.shutdown()
        for setup in [direct, nested] {
            #expect(!setup.canTest && setup.key.isEmpty && setup.webhook.isEmpty)
            #expect(!(await c.hasKey(GrokBotAdapter.keyAccount(setup.agentID))))
            #expect(try await c.setting(GrokBotAdapter.webhookSetting(setup.agentID)) == nil)
        }
        await #expect(throws: ShadowError.self) {
            try await c.saveGrokBotRoutine(agentID: direct.agentID, webhook: "https://example.invalid/late",
                                          key: "fake-routine-key")
        }
        #expect(!(await c.hasKey(GrokBotAdapter.keyAccount(direct.agentID))))
    }

    @Test func closingDuringSetupReleasesThePresentationsAndResourceViewer() async throws {
        let (model, _) = try await AppModelTests().makeModel()
        model.showOnboarding = true
        model.setUpGrokBot()
        model.showResources("status", visible: true)
        let onboarding = { [weak screen = model.onboarding] in screen }
        let setup = { [weak screen = model.grokBotSetup] in screen }
        try #require(onboarding() != nil && setup() != nil && model.isMeasuringResources)
        await model.shutdown()
        #expect(!model.showOnboarding)
        #expect(onboarding() == nil)
        #expect(setup() == nil)
        #expect(!model.isMeasuringResources)
        model.showResources("late appearance", visible: true)
        #expect(!model.isMeasuringResources)
    }
}

/// View-model tests: the app model against a real coordinator with an isolated data folder,
/// an in-memory secret store and no agents (nothing is launched).
@MainActor @Suite(.serialized) struct AppModelTests {
    func makeModel(settings: MemorySettings = MemorySettings()) async throws -> (AppModel, URL) {
        let root = try appTestScratch.get()
            .appendingPathComponent("sc-app-tests-\(UUID().uuidString.prefix(8))")
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: coordinator, settings: settings)
        await model.start()
        return (model, project)
    }

    @Test func temporarilyHidingPanelsPreservesRoomPreferences() async throws {
        let settings = MemorySettings()
        let (model, project) = try await makeModel(settings: settings)
        model.openProject(project)
        try #require(await eventually { model.currentRoom != nil })
        let room = try #require(model.currentRoom)
        for visible in [true, false] {
            model.sidebarVisible = visible
            model.inspectorVisible = visible
            model.presentationMode = true
            #expect(!model.sidebarVisible && !model.inspectorVisible && !model.canToggleInspector)
            model.sidebarVisible = !visible
            model.inspectorVisible = !visible
            model.presentationMode = false
            #expect(model.sidebarVisible == visible && model.inspectorVisible == visible)
            model.selection = .activity
            #expect(!model.canToggleInspector && !model.inspectorVisible)
            model.inspectorVisible = !visible
            model.selection = .room(room.id)
            #expect(model.canToggleInspector && model.inspectorVisible == visible)
            #expect(settings.bool(forKey: "inspector.visible") == visible)
        }
        await model.shutdown()
    }

    @Test func waitingTurnsDoNotInvalidateUnchangedRoomActions() async throws {
        let (model, _) = try await makeModel()
        #expect(!model.activeTaskInRoom)
        let first = TaskRecord(workspaceID: "w", roomID: "r", ownerAgentID: "a",
                               correlationID: "g", objective: "Review", state: .awaitingApproval)
        model.roomTasks = [first]
        #expect(model.activeTaskInRoom)
        let changed = Mutex(false)
        withObservationTracking {
            _ = model.activeTaskInRoom
        } onChange: { changed.withLock { $0 = true } }
        let next = TaskRecord(workspaceID: "w", roomID: "r", ownerAgentID: "a",
                              correlationID: "h", objective: "Next", state: .queued)
        model.roomTasks.insert(next, at: 0)
        model.roomTasks[1].state = .cancelled
        #expect(model.activeTaskInRoom)
        model.roomTasks[0].state = .running
        #expect(!changed.withLock { $0 })
        model.roomTasks[0].state = .succeeded
        #expect(changed.withLock { $0 })
        #expect(!model.activeTaskInRoom)
        for state in TaskState.allCases {
            model.roomTasks[0].state = state
            #expect(model.activeTaskInRoom == (state.isActive || state == .queued))
        }
        model.roomTasks = [first]
        model.selection = .activity
        #expect(!model.activeTaskInRoom)
        await model.shutdown()
    }

    @Test func queuedWorkDoesNotRedrawUnchangedSidebarIndicators() async throws {
        let (model, _) = try await makeModel()
        let changed = Mutex(false)
        withObservationTracking {
            _ = model.inboxCount
            _ = model.statusLine
        } onChange: { changed.withLock { $0 = true } }
        var task = TaskRecord(workspaceID: "w", roomID: "r", ownerAgentID: "a",
                              correlationID: "g", objective: "Prepare review", state: .queued)
        model.allTasks = [task]
        #expect(!changed.withLock { $0 })
        #expect(model.inboxCount == 0)
        task.state = .running
        model.allTasks = [task]
        #expect(changed.withLock { $0 })
        #expect(model.statusLine.text.contains("1 agent working"))
        let sibling = TaskRecord(workspaceID: "w", roomID: "other", ownerAgentID: "a",
                                 correlationID: "h", objective: "Review", state: .running)
        model.allTasks.append(sibling)
        #expect(model.statusLine.text.contains("1 agent working"))
        model.allTasks[0].state = .failed
        #expect(model.attentionTasks.map(\.id) == [task.id])
        #expect(model.inboxCount == 1)
        model.allTasks[0].attentionClearedAt = .now
        #expect(model.inboxCount == 0)
        model.allTasks = []
        #expect(!model.statusLine.text.contains("working"))
        await model.shutdown()
    }

    func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<100 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return condition()
    }

    @Test func firstLaunchShowsWelcomeWithNothingSelected() async throws {
        let (model, _) = try await makeModel()
        #expect(model.ready)
        #expect(model.selection == nil)
        #expect(model.startupFailure == nil)
        await model.shutdown()
    }

    @Test func cancellingBeforeDownloadsStartSkipsSetupAndPermitsRetry() async throws {
        let (model, project) = try await makeModel()
        // A file URL fails validation locally if a cancelled attempt reaches the downloader.
        let fixture = project.appending(path: "fixture")
        var entry = ModelCatalog.qwen3_4b
        entry.downloadURL = fixture
        var release = try #require(RuntimeInstall.release(for: .opencode))
        release.url = fixture
        let events = try await model.coordinator.activityLog()
        for _ in 0..<2 {
            model.download(entry)
            model.installRuntime(release) { _ in Issue.record("Cancelled runtime was installed") }
            #expect(model.canCancelDownload(entry))
            #expect(model.runtimeInstalls[release.kind]?.canCancel == true)
            // Stay on the main actor through both clicks. Neither task has run yet.
            model.cancelDownload(entry)
            model.cancelRuntimeInstall(release.kind)
            #expect(await eventually {
                model.downloads[entry.id]?.phase == .cancelled && model.runtimeInstalls[release.kind] == nil
            })
            #expect(!model.canCancelDownload(entry))
            #expect(model.error == nil)
        }
        #expect(try await model.coordinator.activityLog() == events)
        model.download(entry)
        model.installRuntime(release) { _ in Issue.record("Fixture was installed") }
        #expect(await eventually {
            if case .failed = model.downloads[entry.id]?.phase { return model.runtimeInstalls[release.kind]?.failure != nil }
            return false
        })
        await model.shutdown()
    }

    @Test func cancelIsAvailableOnlyForRemoteVerification() async throws {
        let (model, project) = try await makeModel()
        let entry = ModelCatalog.qwen3_4b
        let verifying = DownloadProgress(modelID: entry.id, phase: .verifying, received: 0, total: entry.sizeBytes)
        model.downloads[entry.id] = verifying
        #expect(!model.canCancelDownload(entry))
        let release = try #require(RuntimeInstall.release(for: .opencode))
        var state = RuntimeInstallState(release: release, archive: nil, step: .verifying, failure: nil)
        #expect(state.canCancel)
        state.step = .unpacking
        #expect(!state.canCancel)
        state.step = .verifying
        state.archive = project.appending(path: "archive")
        #expect(!state.canCancel)
        await model.shutdown()
    }

    @Test func directoryChoiceIsLocalToOnePresentation() async throws {
        let (model, _) = try await makeModel()
        model.addFromDirectory(.hermes)
        #expect(model.showAddAgent && model.requestedAgent == .hermes)
        model.showAddAgent = false
        model.showAddAgent = true
        #expect(model.requestedAgent == nil)
        model.showAddAgent = false
        model.addFromDirectory(.grokBot)
        #expect(!model.showAddAgent && model.grokBotSetup != nil)
        #expect(model.agents.isEmpty)
        await model.shutdown()
    }

    @Test func choosingBeforeDiscoveryFinishesUsesOnlyTheMatchingResult() {
        var choice = AgentDiscovery()
        choice.select(.hermes)
        #expect(choice.detection == nil && !choice.canProbe)
        let detected = URL(fileURLWithPath: "/fixture/hermes")
        choice.record(Detection(state: .ready, executable: detected), for: .hermes)
        #expect(choice.canProbe && choice.executable == detected)
        choice.select(.opencode)
        choice.record(Detection(state: .notInstalled), for: .hermes)
        #expect(choice.detection == nil && !choice.canProbe)
        choice.record(Detection(state: .unsupported("Unavailable"), executable: detected), for: .opencode)
        #expect(!choice.canProbe)
    }

    @Test func directoryWaitsForTheAdapterAndStillFindsOtherCommands() async throws {
        let folder = try appTestScratch.get().appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        let supported = try #require(AgentDirectory.entries.first { $0.id == "hermes" })
        let other = try #require(AgentDirectory.entries.first { $0.id == "openhands" })
        for entry in [supported, other] {
            let file = folder.appendingPathComponent(entry.id)
            try Data().write(to: file)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        }
        let locator = AgentLocator(home: folder, path: folder.path)
        let found = await locator.locateWithoutAdapters([supported, other])
        #expect(found == [other.id: folder.appendingPathComponent(other.id)])
        #expect(DirectoryCard(entry: supported, found: nil).status.0 == "Looking…")
        #expect(DirectoryCard(entry: supported, found: false).status.0 == "Not installed")
    }

    @Test func manuallyLocatedCopiesNeedTheirOwnConnectionChecks() {
        let file = URL(fileURLWithPath: "/fixture/selected")
        let other = URL(fileURLWithPath: "/fixture/other")
        let passed = HealthCheck(outcome: .passed, summary: "Fixture", steps: [], reply: nil, duration: .zero)
        var choice = AgentDiscovery()
        choice.select(.hermes)
        choice.record(Detection(state: .notInstalled), for: .hermes)
        #expect(!choice.canProbe)
        choice.locate(file)
        #expect(choice.canProbe && choice.executable == file)
        choice.probe = passed
        choice.reply = passed
        choice.record(Detection(state: .ready, executable: other), for: .hermes)
        #expect(choice.executable == file && choice.reply == passed)
        choice.locate(other)
        #expect(choice.canProbe && choice.executable == other)
        #expect(choice.probe == nil && choice.reply == nil)
        choice.select(.opencode)
        #expect(choice.manualCopy == nil && choice.executable == nil)
        choice.select(.hermes)
        choice.probe = passed
        choice.reply = passed
        choice.record(Detection(state: .ready, executable: file), for: .hermes)
        #expect(choice.executable == file && choice.probe == nil && choice.reply == nil)
    }

    @Test func inboxCatchesUpAcrossABurstAndKeepsNewRequestsInOtherRooms() async throws {
        let (model, project) = try await makeModel()
        let c = model.coordinator
        let workspace = try await c.addWorkspace(name: "Local", folder: project)
        let agent = AgentRecord(kind: .hermes, name: "Fixture", executablePath: "/fixture", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await c.store.save(agent)
        let first = try await c.createRoom(workspaceID: workspace.id, title: "Edits", agentIDs: [agent.id])
        let second = try await c.createRoom(workspaceID: workspace.id, title: "Notes", agentIDs: [agent.id])
        let base = String(repeating: "A line for review\n", count: 400)
        func request(_ index: Int, in room: Room) async throws {
            let id = "inbox-\(index)"
            let task = TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: agent.id,
                                  correlationID: id, objective: id, state: .running)
            try await c.store.createTask(task, message: nil)
            let edit = FileDiff(path: project.appending(path: id).path, oldText: base,
                                newText: base + id, insideWorkspace: true)
            try await c.store.openApproval(ApprovalRequest(
                id: id, taskID: task.id, agentID: agent.id, roomID: room.id, kind: .edit, title: id, detail: "",
                diffs: [edit], options: [.init(id: "deny", kind: "reject_once", name: "Deny")],
                state: .pending, createdAt: Date(timeIntervalSince1970: Double(100 + index))))
        }
        for i in 0..<12 { try await request(i, in: first) }
        await model.reloadAll()
        try #require(model.pendingApprovals.count == 12)
        model.selection = .room(first.id)
        let reload = Task { await model.reloadAll() }
        for i in 0..<12 {
            if i == 4 { model.selection = .room(second.id) }
            if i == 8 { try await request(12, in: second) }
            try await c.decide(approvalID: "inbox-\(i)", optionID: "deny")
        }
        await reload.value
        let committed = try await c.approvals()
        #expect(committed.filter { $0.state == .denied }.count == 12)
        #expect(await eventually { model.approvals == committed && model.pendingApprovals.map(\.id) == ["inbox-12"] })
        model.selection = nil
        try await c.decide(approvalID: "inbox-12", optionID: "deny")
        #expect(await eventually { model.pendingApprovals.isEmpty && model.approvals.allSatisfy { $0.state == .denied } })
        #expect(model.error == nil && model.editConflicts.isEmpty)
        await model.shutdown()
    }

    @Test func denyingAnEditRefreshesTheSelectedReviewAcrossRoomSwitches() async throws {
        let (model, project) = try await makeModel()
        let c = model.coordinator
        let workspace = try await c.addWorkspace(name: "Local", folder: project)
        let authors = [AgentKind.hermes, .opencode].map {
            AgentRecord(kind: $0, name: $0.rawValue, executablePath: "/fixture", modelID: nil,
                        state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        }
        for author in authors { try await c.store.save(author) }
        let room = try await c.createRoom(workspaceID: workspace.id, title: "Edits", agentIDs: authors.map(\.id))
        let other = try await c.createRoom(workspaceID: workspace.id, title: "Notes", agentIDs: [authors[0].id])
        let file = project.appendingPathComponent("notes.md")
        let base = "Original\n"
        try base.write(to: file, atomically: true, encoding: .utf8)
        for (index, author) in authors.enumerated() {
            let id = "edit-\(index)"
            let task = TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: author.id,
                                  correlationID: id, objective: "Write notes", state: .running)
            try await c.store.createTask(task, message: nil)
            let edit = FileDiff(path: file.path, oldText: base, newText: "\(author.name)\n", insideWorkspace: true)
            try await c.store.openApproval(ApprovalRequest(
                id: id, taskID: task.id, agentID: author.id, roomID: room.id, kind: .edit, title: id, detail: "",
                diffs: [edit], options: [.init(id: "deny", kind: "reject_once", name: "Deny")],
                state: .pending, createdAt: .now.addingTimeInterval(Double(index))))
        }
        await model.reloadAll()
        model.selection = .room(room.id)
        try #require(await eventually { model.editConflicts.count == 1 && model.pendingApprovals.count == 2 })
        let review = try #require(model.editConflicts.first)
        #expect([review.first.agentID, review.second.agentID] == authors.map(\.id))
        model.selection = .room(other.id)
        #expect(model.editConflicts.isEmpty)
        model.selection = .room(room.id)
        try #require(await eventually { model.editConflicts == [review] })
        // No explicit reload. The pending card and the separate comparison must both catch up.
        try await c.decide(approvalID: "edit-0", optionID: "deny")
        #expect(await eventually { model.pendingApprovals.map(\.id) == ["edit-1"] && model.editConflicts.isEmpty })
        try await c.decide(approvalID: "edit-1", optionID: "deny")
        model.selection = .room(other.id)
        #expect(await eventually { model.pendingApprovals.isEmpty })
        #expect(model.editConflicts.isEmpty)
        model.selection = .room(room.id)
        await model.loadRoom(room.id)
        #expect(model.editConflicts.isEmpty && model.error == nil)
        #expect(try String(contentsOf: file, encoding: .utf8) == base)
        #expect(try await c.undoableConflictResolutions().isEmpty)
        await model.shutdown()
    }

    @Test func aBurstCatchesUpAfterSwitchingRoomsWithoutAnExplicitReload() async throws {
        let (model, project) = try await makeModel()
        let c = model.coordinator
        let workspace = try await c.addWorkspace(name: "Local", folder: project)
        let agent = AgentRecord(kind: .hermes, name: "Fixture", executablePath: "/fixture", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await c.store.save(agent)
        let first = try await c.createRoom(workspaceID: workspace.id, title: "First", agentIDs: [agent.id])
        let second = try await c.createRoom(workspaceID: workspace.id, title: "Second", agentIDs: [agent.id])
        for room in [first, second] { try await c.setPaused(true, roomID: room.id) }
        await model.reloadAll()
        model.selection = .room(first.id)

        // Cross both display thresholds. Keep publishing in the background room
        // after switching, including the very last event in the burst.
        for i in 1...514 {
            if i == 512 { model.selection = .room(second.id) }
            _ = try await c.send("First \(i)", roomID: first.id)
            if i == 513 { _ = try await c.send("Second only", roomID: second.id) }
        }
        let start = ContinuousClock.now
        var firstGlobal: Duration?
        var firstSelected: Duration?
        let caughtUp = await eventually {
            if firstGlobal == nil && model.allTasks.count == 515 { firstGlobal = start.duration(to: .now) }
            if firstSelected == nil && model.roomTasks.count == 1 { firstSelected = start.duration(to: .now) }
            return model.allTasks.count == 515 && model.roomTasks.count == 1 &&
                model.messages.map(\.body) == ["Second only"]
        }
        print("ROOM-BURST global=\(String(describing: firstGlobal)) selected=\(String(describing: firstSelected))")
        if !caughtUp {
            // Freeze the failing observation before any more actor hops.
            let global = model.allTasks.filter { $0.roomID == second.id }.count
            print("ROOM-BURST selected=\(model.currentRoom?.id == second.id) loaded=\(model.loadedRoomID == second.id) " +
                  "messages=\(model.messages.count) room=\(model.roomTasks.count) all=\(model.allTasks.count) " +
                  "matching=\(global) error=\(model.error != nil)")
        }
        #expect(caughtUp)
        #expect(model.roomTasks.first?.roomID == second.id)
        #expect(model.allTasks.allSatisfy { $0.state == .paused && $0.dispatchedAt == nil })
        let returning = ContinuousClock.now
        model.selection = .room(first.id)
        let returned = await eventually { model.roomTasks.count == 514 && model.messages.count == 514 }
        print("ROOM-BURST return=\(returning.duration(to: .now)) selected=\(model.currentRoom?.id == first.id) " +
              "loaded=\(model.loadedRoomID == first.id) messages=\(model.messages.count) room=\(model.roomTasks.count) " +
              "matching=\(model.allTasks.filter { $0.roomID == first.id }.count) error=\(model.error != nil)")
        #expect(returned)
        #expect(model.loadedRoomID == first.id)
        #expect(model.roomTasks.map(\.id) == model.allTasks.filter { $0.roomID == first.id }.map(\.id))
        #expect(model.messages.map(\.body) == (1...514).map { "First \($0)" })
        #expect(model.error == nil)
        await model.shutdown()
    }

    @Test func openingAFolderCreatesAProjectAndARoomAndSelectsIt() async throws {
        let (model, project) = try await makeModel()
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        #expect(model.workspaces.map(\.name) == ["project"])
        #expect(model.currentRoom?.title == "project")
        // Opening the same folder again goes back to its room instead of adding another.
        model.selection = .agents
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        #expect(model.workspaces.count == 1 && model.rooms.count == 1)
        await model.shutdown()
    }

    /// SC-103: a folder belongs to one project, with or without rooms.
    @Test func openingAKnownFolderKeepsItsProjectAndItsMemories() async throws {
        let (model, project) = try await makeModel()
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        let first = try #require(model.currentRoom)
        try await model.coordinator.saveMemory(MemoryRecord(workspaceID: first.workspaceID, kind: .observation, title: "Kept", body: "Body", source: "You"))
        model.deleteRoom(first)
        #expect(await eventually { model.selection == nil && model.rooms.isEmpty })
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        #expect(model.workspaces.map(\.id) == [first.workspaceID])
        #expect(model.currentRoom?.workspaceID == first.workspaceID)
        #expect(try await model.coordinator.memories(workspaceID: first.workspaceID).map(\.title) == ["Kept"])
        // First setup looks for it too.
        let setup = OnboardingModel(app: model)
        await setup.createRoom(folder: project)
        #expect(setup.failure == nil)
        #expect(model.workspaces.map(\.id) == [first.workspaceID])
        #expect(model.rooms.count == 2 && model.rooms.allSatisfy { $0.workspaceID == first.workspaceID })
        await model.shutdown()
    }

    /// CPO-C9: the same folder through a link or with other capitals, and after only its capitals changed.
    @Test func aKnownFolderIsFoundHoweverItsPathIsWritten() async throws {
        let (model, project) = try await makeModel()
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        let room = try #require(model.currentRoom)
        try await model.coordinator.saveMemory(MemoryRecord(workspaceID: room.workspaceID, kind: .observation, title: "Kept", body: "Body", source: "You"))
        let link = project.deletingLastPathComponent().appendingPathComponent("link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: project)
        let capitals = project.deletingLastPathComponent().appendingPathComponent("PROJECT")
        let ignoresCase = FileManager.default.fileExists(atPath: capitals.path)
        func check(_ folder: URL, _ how: String) async throws {
            model.selection = .agents
            model.openProject(folder)
            #expect(await eventually { model.currentRoom != nil })
            #expect(model.currentRoom?.id == room.id && model.workspaces.count == 1, "\(how)")
            #expect(try await model.project(for: folder).id == room.workspaceID, "\(how)")
        }
        try await check(link, "through a link")
        if ignoresCase {
            try await check(capitals, "with other capitals")
            try FileManager.default.moveItem(at: project, to: capitals)
            try await check(capitals, "renamed to other capitals")
        }
        // A different folder with the same name is another project.
        let other = project.deletingLastPathComponent().appendingPathComponent("elsewhere/project")
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        #expect(try await model.project(for: other).id != room.workspaceID)
        await model.shutdown()
    }

    /// CPO-C10: a link that leads to another folder later must not bring the first folder's memories along.
    @Test func aLinkThatLeadsElsewhereKeepsProjectsApart() async throws {
        let (model, project) = try await makeModel()
        let one = project.appendingPathComponent("one"), two = project.appendingPathComponent("two"), link = project.appendingPathComponent("link")
        for folder in [one, two] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        func point(at folder: URL) throws {
            try? FileManager.default.removeItem(at: link)
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folder)
        }
        try point(at: one)
        let first = try await model.project(for: link), second = try await model.project(for: two)
        #expect(first.id != second.id && first.rootPath == one.standardizedFileURL.path)
        try point(at: two)
        #expect(try await model.project(for: two).id == second.id)
        #expect(try await model.project(for: link).id == second.id)
        #expect(try await model.project(for: one).id == first.id)
        // Earlier versions kept the link. The project that has the folder's own path still wins.
        let old = Workspace(name: "old", rootPath: link.path, createdAt: .now.addingTimeInterval(-60))
        try await model.coordinator.store.insert(old)
        try await model.coordinator.saveMemory(MemoryRecord(workspaceID: old.id, kind: .observation, title: "Kept", body: "Body", source: "You"))
        #expect(try await model.project(for: two).id == second.id)
        await model.shutdown()
    }

    /// Two opens at the same moment, such as from the Finder and the open panel, share one project.
    @Test func openingAFolderTwiceAtOnceMakesOneProject() async throws {
        let (model, project) = try await makeModel()
        for round in 0..<5 {
            let folder = project.appendingPathComponent("folder-\(round)")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            async let first = model.project(for: folder)
            async let second = model.project(for: folder)
            #expect(try await first.id == second.id)
            #expect(try await model.coordinator.workspaces().count == round + 1)
        }
        await model.shutdown()
    }

    /// Earlier versions could add a folder twice. The project with its memories is the one that opens.
    @Test func ofTwoProjectsForAFolderTheOneWithMemoriesIsUsed() async throws {
        let (model, project) = try await makeModel()
        let empty = Workspace(name: "project", rootPath: project.path, createdAt: .now.addingTimeInterval(-60)), full = Workspace(name: "project", rootPath: project.path)
        for workspace in [empty, full] { try await model.coordinator.store.insert(workspace) }
        try await model.coordinator.saveMemory(MemoryRecord(workspaceID: full.id, kind: .observation, title: "Kept", body: "Body", source: "You"))
        #expect(try await model.project(for: project).id == full.id)
        await model.shutdown()
    }

    @Test func openingAKnownFolderSkipsArchivedRooms() async throws {
        let (model, project) = try await makeModel()
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        let archived = try #require(model.currentRoom)
        model.setArchived(true, room: archived)
        #expect(await eventually { model.rooms.first?.isArchived == true && model.selection == nil })
        // Nothing but an archived room: a new one in the same project.
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        let active = try #require(model.currentRoom)
        #expect(active.id != archived.id && active.workspaceID == archived.workspaceID)
        // Both: the active one, although the archived one is older.
        model.selection = .agents
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        #expect(model.currentRoom?.id == active.id)
        #expect(model.workspaces.count == 1 && model.rooms.count == 2)
        await model.shutdown()
    }

    @Test func deletingTheSelectedRoomClearsTheSelection() async throws {
        let (model, project) = try await makeModel()
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        let room = try #require(model.currentRoom)
        let contents = try await model.coordinator.roomContents(room.id)
        #expect(contents == RoomContents(messages: 0, tasks: 0, activeTasks: 0))
        model.deleteRoom(room)
        #expect(await eventually { model.selection == nil && model.rooms.isEmpty })
        #expect(FileManager.default.fileExists(atPath: project.path))
        await model.shutdown()
    }

    @Test func anUnknownModelFileIsRefusedWithANextStep() async throws {
        let (model, project) = try await makeModel()
        let file = project.appendingPathComponent("random.gguf")
        try Data("not a model".utf8).write(to: file)
        model.importModelFile(file)
        #expect(model.error?.message.contains("doesn't know this model") == true)
        #expect(model.error?.nextStep != nil)
        #expect(model.installedModels.isEmpty)
        await model.shutdown()
    }

    @Test func pauseHoldsTheRoom() async throws {
        let (model, project) = try await makeModel()
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        model.togglePause()
        #expect(await eventually { model.currentRoom?.paused == true })
        model.togglePause()
        #expect(await eventually { model.currentRoom?.paused == false })
        await model.shutdown()
    }
}

@Suite struct RoomDeletionTextTests {
    @Test func namesWhatIsDeletedAndThatProjectFilesStay() {
        let text = RoomDeletionText.message(title: "Docs", contents: RoomContents(messages: 12, tasks: 1, activeTasks: 0))
        #expect(text.contains("12 messages"))
        #expect(text.contains("1 task"))
        #expect(text.contains("not touched"))
        #expect(text.hasPrefix("You can undo for 30 seconds or until ShadowCode quits, whichever comes first."))
        #expect(text.contains("After a restart, this can't be undone."))
        #expect(text.contains("any unsent draft"))
        #expect(!text.contains("cancels"))
        #expect(text.contains("If work is queued or paused before you delete, it stays cancelled even after Undo."))
    }

    /// SC-102 / R07-02: warn about possible retained data even for an empty, unverified candidate.
    @MainActor @Test func deletionsNameTheLibraryCopiesThatStay() async throws {
        let (model, _) = try await AppModelTests().makeModel()
        let paths = model.coordinator.paths
        let room = RoomContents(messages: 2, tasks: 1, activeTasks: 0), project = Coordinator.WorkspaceContents(rooms: 1, memories: 1)
        func texts() -> [String] {
            let copies = LibraryCopyText.exist(paths)
            return [RoomDeletionText.message(title: "Docs", contents: room, copies: copies), ProjectRemovalText.message(project, copies: copies),
                    MemoryDeletionText.message(copies: copies)]
        }
        for text in texts() { #expect(!text.contains("library copies"), "no candidates: \(text)") }
        try Data().write(to: URL(fileURLWithPath: paths.database.path + ".backup-v8-20261220-080000-000"))
        for text in texts() {
            #expect(text.contains("Any library copies in ShadowCode's data folder stay there"), "\(text)")
            #expect(text.contains("may still contain the deleted information"), "\(text)")
            #expect(!text.contains("ShadowCode made") && !text.contains("before an update"), "\(text)")
            #expect(!text.contains("removed from this Mac"), "\(text)")
        }
        let working = RoomDeletionText.message(title: "Docs", contents: RoomContents(messages: 2, tasks: 1, activeTasks: 1), copies: true)
        #expect(!working.contains("library copies") && !working.contains("undo"), "nothing is deleted yet")
        #expect(working.contains("Stop the work first"))
        await model.shutdown()
    }

    @Test func namesApprovalsAndWaitingTasks() {
        let text = RoomDeletionText.message(title: "Docs", contents: RoomContents(messages: 2, tasks: 3, activeTasks: 0, queuedTasks: 2, approvals: 4))
        #expect(text.contains("4 approval records"))
        #expect(text.contains("cancels 2 queued tasks immediately"))
        #expect(!text.contains("paused task"))
        #expect(text.contains("Undo leaves this work cancelled"))
    }

    @Test func pausedWorkStaysCancelledEvenWhenNothingIsQueued() {
        let paused = RoomContents(messages: 1, tasks: 2, activeTasks: 0, pausedTasks: 2)
        let text = RoomDeletionText.message(title: "Docs", contents: paused)
        #expect(text.contains("cancels 2 paused tasks immediately"))
        #expect(!text.contains("queued task"))
        #expect(text.contains("Undo leaves this work cancelled"))
    }

    @Test func mixedWorkNamesBothCountsBeforeDeletion() {
        let mixed = RoomContents(messages: 2, tasks: 3, activeTasks: 0, queuedTasks: 1, pausedTasks: 2)
        let text = RoomDeletionText.message(title: "Docs", contents: mixed)
        #expect(text.contains("3 tasks"))
        #expect(text.contains("1 queued task") && !text.contains("1 queued tasks"))
        #expect(text.contains("2 paused tasks"))
        #expect(text.contains("Undo leaves this work cancelled"))
    }
}

@Suite struct MentionQueryTests {
    @Test func findsTheMentionEndingAtTheCaret() throws {
        let found = try #require(MentionQuery.find(in: "ask @her about it", caret: 8))
        #expect(found.query == "her")
        #expect(found.range == NSRange(location: 4, length: 4))
        #expect(MentionQuery.find(in: "mail me@example", caret: 15) == nil) // not after a space
        #expect(MentionQuery.find(in: "@a b", caret: 4) == nil) // the caret is past a space
        #expect(try #require(MentionQuery.find(in: "@", caret: 1)).query.isEmpty)
        // UTF-16 offsets, as NSTextView reports them.
        let emoji = try #require(MentionQuery.find(in: "👋 @Fa", caret: ("👋 @Fa" as NSString).length))
        #expect(emoji.query == "Fa" && emoji.range.location == 3)
    }

    @Test func droppedMentionsAreNotSent() {
        let a = AgentRecord(kind: .hermes, name: "Fake", executablePath: "/x", modelID: nil, state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        let b = AgentRecord(kind: .hermes, name: "Other", executablePath: "/x", modelID: nil, state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        #expect(MentionQuery.stillMentioned([a.id, b.id], in: "hi @fake", agents: [a, b]) == [a.id])
    }

    @Test func selectedMentionCannotExpandToANamePrefix() {
        let names = ["A", "Ada", "Ada Two"]
        let people = names.map { AgentRecord(kind: .hermes, name: $0, executablePath: "/fixture",
                                             modelID: nil, state: .connected, lastCheckAt: nil, lastCheckSummary: "") }
        let all = people.map(\.id)
        #expect(MentionQuery.stillMentioned(all, in: "hi @Ada Two", agents: people) == [all[2]])
        #expect(MentionQuery.stillMentioned(all, in: "@Ada3", agents: people).isEmpty)
    }

    @Test func refusesWhileAgentsWork() {
        let text = RoomDeletionText.message(title: "Docs", contents: RoomContents(messages: 3, tasks: 2, activeTasks: 2))
        #expect(text.contains("2 agents are working"))
        #expect(text.contains("Stop the work first"))
    }
}

@Suite struct AppIconTests {
    @Test func iconRendersAtEverySizeOfTheIconSet() throws {
        for size in [16, 32, 64, 128, 256, 512, 1024] {
            let image = try #require(AppIconArt.render(size: size))
            #expect(image.width == size && image.height == size)
        }
    }

    @Test func agentBadgeMastersAreOriginalSVG() {
        for kind in AgentKind.allCases {
            let svg = AgentArtExport.svg(kind, compact: false)
            #expect(svg.hasPrefix("<svg"))
            #expect(svg.contains("not an official logo"))
            #expect(svg.contains("<path d=\"M"))
        }
    }
}

@MainActor @Suite struct OfficialAgentArtTests {
    @Test func hermesAndOpenClawUseTheirOfficialIconsAndTheRestKeepConceptArt() throws {
        for kind in [AgentKind.hermes, .openclaw] {
            let light = try #require(OfficialAgentArt.image(kind, dark: false))
            let dark = try #require(OfficialAgentArt.image(kind, dark: true))
            #expect(light.size.width > 0 && dark.size.width > 0)
            // Vector masters, not bitmaps: they stay sharp at 24, 32, 40 and 72 pt.
            #expect(light.representations.contains { !($0 is NSBitmapImageRep) })
        }
        for kind in [AgentKind.muse, .dot, .grok] {
            #expect(OfficialAgentArt.image(kind, dark: false) == nil)
        }
    }

    @Test func avatarsRenderAtTheKitSizes() throws {
        for kind in AgentKind.allCases {
            for size in [24.0, 32, 40, 72] {
                let renderer = ImageRenderer(content: AgentAvatar(kind, size: size))
                renderer.scale = 2
                let image = try #require(renderer.cgImage)
                #expect(image.width == Int(size * 2))
            }
        }
    }

    /// macOS 15 asks a view in a stack or a list for its number of rows by following the types of
    /// its content. Two views that contain each other never end, and the app crashes. Newer
    /// versions of macOS survive it, so the types are checked too.
    @Test func avatarsAndLogosDoNotContainEachOther() throws {
        let avatar = String(reflecting: AgentAvatar.Body.self), logo = String(reflecting: DirectoryLogo.Body.self)
        let tile = String(reflecting: DirectoryTile.Body.self)
        #expect(avatar.contains("DirectoryTile") && logo.contains("DirectoryTile") && logo.contains("AgentAvatar"))
        #expect(!avatar.contains("DirectoryLogo"))
        #expect(!tile.contains("AgentAvatar") && !tile.contains("DirectoryLogo"))
        let renderer = ImageRenderer(content: HStack {
            ForEach(AgentKind.allCases) { AgentAvatar($0, size: 16) }
            ForEach(AgentDirectory.entries) { DirectoryLogo($0, size: 16) }
        })
        #expect(renderer.cgImage != nil)
    }
}

@Suite struct SenderLabelTests {
    @Test func removedAgentsKeepTheirNameAndPicture() {
        var hermes = AgentRecord(id: "h", kind: .hermes, name: "Hermes Research", executablePath: "/x", modelID: nil,
                                 state: .disconnected, lastCheckAt: nil, lastCheckSummary: "", avatarRef: "Avatars/h.png")
        hermes.removedAt = .now
        let label = SenderLabel(.agent("h"), directory: ["h": hermes])
        #expect(label.name == "Hermes Research")
        #expect(label.agent?.avatarRef == "Avatars/h.png")
        #expect(label.removed)
        // Only an ID with no record at all (deleted before tombstones existed) falls back.
        #expect(SenderLabel(.agent("gone"), directory: [:]).name == "Removed agent")
        #expect(SenderLabel(.user, directory: [:]).name == "You")
        #expect(SenderLabel(.system, directory: [:]).name == "ShadowCode")
    }
}

enum AppExitProbe {
    private static let enabled = ProcessInfo.processInfo.environment["SHADOWCODE_EXIT_TRACE"] == "1"

    static func mark(_ phase: @autoclosure () -> String, stack: Bool = false) {
        guard enabled else { return }
        let tick = DispatchTime.now().uptimeNanoseconds
        let thread = Thread.isMainThread ? "main" : "worker"
        let frames = stack ? Thread.callStackSymbols.prefix(24).joined(separator: "\n") + "\n" : ""
        FileHandle.standardError.write(Data("SC138 \(tick) \(thread) \(phase())\n\(frames)".utf8))
    }

    static func install() {
        guard enabled else { return }
        // Registered once by appTestScratch, for the lifetime of this test worker.
        _ = NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification,
                                                    object: nil, queue: nil) { _ in
            mark("will-terminate", stack: true)
        }
        mark("installed")
    }
}
