import Darwin
import Foundation

/// Changes the UI should reflect. The UI re-reads what it shows through the coordinator.
public enum CoordinatorEvent: Sendable, Equatable {
    case workspacesChanged
    case roomsChanged
    case agentsChanged
    case messagesChanged(roomID: String)
    case streaming(roomID: String, messageID: String, body: String)
    case tasksChanged(roomID: String)
    /// A slow listener missed distinct room updates. Reconcile the visible
    /// conversation, Quick Chat and global task list from current snapshots.
    case roomSnapshotsChanged
    case approvalsChanged
    case plan(roomID: String, agentID: String, steps: [PlanStep])
    case toolCalls(roomID: String)
    case sessionsChanged
    case memoryChanged(workspaceID: String)
    /// At least one project invalidation was displaced. Re-read the project on screen.
    case memorySnapshotChanged
    case modelsChanged
    case modelStatus(ProviderStatus)
    case download(DownloadProgress)
    case activity
    case recovered(Store.RecoveryReport)
    /// The shared model slot changed: who holds it, who waits, memory pressure.
    case modelQueue(ModelQueueSnapshot)
    /// How a task ended couldn't be saved yet; ShadowCode keeps trying. The text is for the person.
    case notSaved(String)
}

/// The workspace coordinator (blueprint layer 2). It owns rooms, tasks, approvals,
/// budgets and agent sessions, and is the only thing that talks to the store, the
/// gateway and the adapters. The UI calls it and listens to `events()`.
public actor Coordinator {
    public nonisolated let paths: AppPaths
    public nonisolated let store: Store

    // Keep large display reads off the actor admitting turns. If a
    // second handle cannot be opened, the writer can still serve the view.
    // Errors reading the snapshot itself always propagate to the caller.
    private(set) lazy var displayStore = (try? Store(reading: store)) ?? store

    // Full text scans must not monopolize the display connection.
    private var cachedSearchStore: Store?
    var searchStore: Store {
        if let cachedSearchStore { return cachedSearchStore }
        let reader = (try? Store(reading: store)) ?? displayStore
        cachedSearchStore = reader
        return reader
    }

    // Restoring a short draft should not queue behind a long transcript.
    // Small rooms use the writer for display, so only the draft reader opens.
    private var cachedDraftStore: Store?
    private var draftStore: Store {
        if let cachedDraftStore { return cachedDraftStore }
        let reader = (try? Store(reading: store)) ?? displayStore
        cachedDraftStore = reader
        return reader
    }

    private func display(historyIn roomID: String? = nil) async throws -> Store {
        try await store.needsSnapshot(historyIn: roomID) ? displayStore : store
    }

    public let gateway: InferenceGateway
    /// T3 Code through its official MCP endpoint (read-only in this stage).
    public nonisolated let bridge: ShadowBridge
    private let provider: LlamaServerProvider
    nonisolated let secrets: SecretStore
    private let downloader = ModelDownloader()
    private let adapters: [AgentKind: any AgentAdapter]
    /// ShadowCode's own tools for agents (D31) and the tokens of the sessions that have them.
    private let actionToolbox: ActionToolbox
    private let actionBroker = ActionBroker()
    private var subscribers: [UUID: CoordinatorUpdates] = [:]
    /// Sessions inherit permissions when launched. Compare their actual grant
    /// before reuse, including after an edit during an earlier turn.
    private struct CachedSession {
        let session: any AgentSession
        let agent: AgentRecord
        let branchID: String
        let allowCommands: Bool
    }
    private var sessions: [String: CachedSession] = [:]
    /// Idle sessions close by elapsed time, asleep or not.
    private let deadlines = DeadlineScheduler()
    /// A task's time limit counts working time: it stands still while the Mac sleeps.
    private var waitForWorkLimit: @Sendable (Duration) async throws -> Void = { [scheduler = ClockScheduler(clock: SuspendingClock())] limit in
        try await scheduler.sleep(until: scheduler.clock.now.advanced(by: limit))
    }
    /// Tests only: another clock for the time limit.
    func setWaitForWorkLimit(_ wait: @escaping @Sendable (Duration) async throws -> Void) { waitForWorkLimit = wait }
    private var sessionIdle: [String: Task<Void, Never>] = [:]
    // A session accepts one prompt at a time. The first item owns the session.
    // Subsequent items stay durably queued until that turn has fully unwound.
    private var turnsBySession: [String: TurnQueue] = [:]
    private var starting = false
    private var startupDrain: CheckedContinuation<Void, Never>?
    var isDrainingStartup: Bool { startupDrain != nil }
    private var shuttingDown = false
    private var sessionChanges = 0
    private var profileUsers: [String: Int] = [:]
    private var profileCleanup: [String: Task<Void, Never>] = [:]
    private var deferredCleanup: [String: AgentKind] = [:]
    private var deletingProfiles: Set<String> = []
    private var connectingLocalAgents: Set<String> = []
    private var routineWrites: Set<String> = []
    private var cancelChecks: [UUID: @Sendable () -> Void] = [:]
    private var sessionDrains: [CheckedContinuation<Void, Never>] = []
    func waitingForProfileCleanup(_ id: String) -> Bool {
        profileCleanup[id] != nil && profileUsers[id] != nil
    }
    var isDrainingSessions: Bool { !sessionDrains.isEmpty }
    private var shutdownFinished = false
    private var shutdownWaiters: [CheckedContinuation<Void, Never>] = []
    // Streaming is displayed more often than it is written. Keep only the
    // latest body for each live turn until its final save or the quit transaction.
    private var liveReplies: [String: String] = [:]
    private var revisingRooms: Set<String> = []
    private var runs: [String: Task<Void, Never>] = [:]
    private var approvalWaiters: [String: CheckedContinuation<String?, Never>] = [:]
    /// Open cards by the agent's request id, so a request the agent withdraws can be taken down.
    private var approvalsByAsk: [String: String] = [:]
    private var activeSessionForTask: [String: any AgentSession] = [:]
    /// Why a running task was told to end before its agent finished.
    private enum EndCause {
        case stopped
        case limit(String)
    }
    /// The one end request of each running task, recorded before anything else happens. The first
    /// cause wins. From then on nothing is sent, approved or passed on for that task.
    private var endRequests: [String: EndCause] = [:]
    /// One per running turn. Closed in the same step as its end is recorded.
    private(set) var answerGates: [String: AnswerGate] = [:]
    private var endFallbacks: [String: Task<Void, Never>] = [:]
    /// Tasks currently in the middle of `retry(taskID:)` so concurrent clicks coalesce into one retry.
    private var inFlightRetries: [String: Task<TaskRecord, Error>] = [:]
    private let log = Log("coordinator")
    public nonisolated let home: URL
    /// Held for as long as this coordinator has the library open.
    private var libraryLock: LibraryLock?
    private var observers: [Task<Void, Never>] = []
    private var pressureWatcher: MemoryPressureWatcher?
    /// When each (agent, kind) notice was last shown, so an agent retrying doesn't flood the room.
    private var lastNotice: [String: Date] = [:]

    /// The app passes `locksLibrary`, so a second copy can't open a library that is open (see
    /// `LibraryLock`). It is off by default for the tests that leave a coordinator behind and
    /// open its library again in the same process, to stand for a crash.
    public init(paths: AppPaths, secrets: SecretStore, home: URL = URL(fileURLWithPath: NSHomeDirectory()),
                llamaServer: URL? = HelperLocator.url("llama-server"),
                adapters: [AgentKind: any AgentAdapter]? = nil, actionToolbox: ActionToolbox = ActionToolbox(),
                locksLibrary: Bool = false) throws {
        // Before anything in the library is read or written.
        libraryLock = locksLibrary ? try LibraryLock.forWriting(paths.root) : nil
        try paths.prepare()
        self.paths = paths
        self.home = home
        self.secrets = secrets
        let lock = libraryLock
        store = try Store(url: paths.database) { $0.libraryLock = lock }
        provider = LlamaServerProvider(binary: llamaServer, logDirectory: paths.logs)
        gateway = InferenceGateway(provider: provider, store: store, secrets: secrets, modelsDirectory: paths.models)
        bridge = ShadowBridge(store: store, secrets: secrets)
        self.adapters = adapters ?? Dictionary(uniqueKeysWithValues: AgentKind.allCases.map { ($0, AdapterRegistry.adapter(for: $0, runtimes: paths.runtimes)) })
        self.actionToolbox = actionToolbox
    }

    // MARK: Lifecycle

    public func needsBackupWarning() async throws -> Bool { try await store.needsBackupWarning() }

    public func acknowledgeBackupWarning() async throws { try await store.acknowledgeBackupWarning() }

    /// Recovers interrupted work, then starts the gateway. Call once at launch.
    @discardableResult
    public func bootstrap() async throws -> Store.RecoveryReport {
        try await bootstrap { _ = try await $0.start() }
    }

    func bootstrap(startGateway: @Sendable (InferenceGateway) async throws -> Void) async throws -> Store.RecoveryReport {
        guard !shuttingDown, !starting else { throw ShadowError.cancelled }
        starting = true
        defer {
            starting = false
            startupDrain?.resume()
            startupDrain = nil
        }
        // A runtime set aside by an interrupted install comes back before an agent looks for it.
        let runtimes = paths.runtimes
        RuntimeInstall.restoreInterrupted(runtimes)
        Task.detached(priority: .utility) { RuntimeInstall.removeLeftovers(runtimes) }
        var report = try await store.recoverAfterRestart()
        try await reconcileConflictResolutions()
        // "running" is written at launch and cleared by `shutdown`; finding it set means the
        // last run ended some other way.
        report.uncleanExit = try await store.setting(Self.runningKey) == "1"
        try await store.setSetting(Self.runningKey, "1")
        if !report.interrupted.isEmpty || !report.held.isEmpty || report.uncleanExit {
            try await store.log("recovery", "Restart recovery\(report.uncleanExit ? " after an unexpected exit" : ""): \(report.interrupted.count) interrupted task(s) marked failed, \(report.held.count) unsent task(s) paused, \(report.expiredApprovals.count) approval(s) expired.")
        }
        await applyModelSettings()
        let agents = try await store.agents()
        await gateway.loadTokens(agentIDs: agents.map(\.id))
        for agent in agents { await gateway.setContextBudget(try await contextBudget(agentID: agent.id), for: agent.id) }
        await purgeDeletedRooms(everything: true)
        guard !shuttingDown else { throw ShadowError.cancelled }
        try await startGateway(gateway)
        guard !shuttingDown else { throw ShadowError.cancelled }
        let updates = await provider.statusUpdates()
        guard !shuttingDown else { throw ShadowError.cancelled }
        observers.append(Task { [weak self] in
            for await status in updates { await self?.emit(.modelStatus(status)) }
        })
        let queueUpdates = await gateway.queueUpdates()
        observers.append(Task { [weak self] in
            for await snapshot in queueUpdates { await self?.emit(.modelQueue(snapshot)) }
        })
        let notices = await gateway.notices()
        observers.append(Task { [weak self] in
            for await notice in notices { await self?.show(notice) }
        })
        let gateway = gateway
        pressureWatcher = MemoryPressureWatcher { level in Task { await gateway.setPressure(level) } }
        // Agents with ShadowCode's tools call them here (D31); each call becomes a card.
        let broker = actionBroker
        await gateway.setActionHandler { authorization, body in await broker.handle(authorization: authorization, body: body) }
        // OpenClaw's guard plugin asks here before file changes (see OpenClawAdapter).
        await gateway.setToolApprovalHandler { agentID, body in
            await OpenClawGuardBroker.shared.decide(agentID: agentID, body: body)
        }
        guard !shuttingDown else { throw ShadowError.cancelled }
        emit(.recovered(report))
        await bridge.start()
        guard !shuttingDown else { throw ShadowError.cancelled }
        return report
    }

    static let runningKey = "app.running"

    /// Stops every agent and the model runtime. Call on quit; returns when they are gone.
    /// Work in progress is recorded first: sent work as stopped (the agent may have acted, so
    /// it is never re-sent), unsent work as paused, so the next launch shows exactly what
    /// happened.
    public func shutdown(retrySaving: @Sendable () async -> Bool = { false }) async {
        if shuttingDown {
            if !shutdownFinished { await withCheckedContinuation { shutdownWaiters.append($0) } }
            return
        }
        shuttingDown = true
        for cancel in cancelChecks.values { cancel() }
        // A pending listener bind can finish after a premature stop. Keep
        // the library locked until startup can no longer publish services.
        if starting { await gateway.cancelPendingStart() }
        if starting { await withCheckedContinuation { startupDrain = $0 } }
        defer {
            shutdownFinished = true
            for waiter in shutdownWaiters { waiter.resume() }
            shutdownWaiters.removeAll()
        }
        for gate in answerGates.values { gate.close() }
        for observer in observers { observer.cancel() }
        observers.removeAll()
        for stream in subscribers.values { stream.finish() }
        subscribers.removeAll()
        turnsBySession.removeAll()
        await bridge.stop()
        // An admitted edit can still be recording its decision or rolling it back.
        // Let both the bytes and the journal settle before closing approval requests.
        if !resolvingConflicts.isEmpty || !undoingConflicts.isEmpty {
            await withCheckedContinuation { editDrains.append($0) }
        }
        var settled = await saveInterruptedWork()
        for waiter in approvalWaiters.values { waiter.resume(returning: nil) }
        approvalWaiters.removeAll()
        for task in runs.values { task.cancel() }
        for fallback in endFallbacks.values { fallback.cancel() }
        endFallbacks.removeAll()
        for idle in sessionIdle.values { idle.cancel() }
        sessionIdle.removeAll()
        pressureWatcher = nil
        downloader.invalidate()
        for entry in sessions.values { await entry.session.close() }
        sessions.removeAll()
        // A gateway can still be launching for a session that is not cached.
        // Stop those launches before waiting for openSession to return.
        await OpenClawRuntime.shared.stopAll()
        if sessionChanges > 0 {
            await withCheckedContinuation { sessionDrains.append($0) }
        }
        for agent in (try? await store.agents()) ?? [] {
            await adapter(agent.kind).cleanUp(profileDirectory: paths.agentProfile(agent.id))
        }
        // An adapter can finish opening after the first sweep. An unsaved
        // wizard profile is absent from the list of connected agents above.
        await OpenClawRuntime.shared.stopAll()
        await gateway.stop()
        await checkRetiredFiles(closing: true)
        // A person may leave the alert open indefinitely. Stop the agents
        // and helpers before asking, while retaining the latest reply bodies.
        while !settled {
            guard await retrySaving() else { break }
            settled = await saveInterruptedWork()
        }
        liveReplies.removeAll()
        if settled { try? await store.setSetting(Self.runningKey, "0") }
        // Release our own snapshots before asking SQLite for a clean close.
        cachedDraftStore = nil
        cachedSearchStore = nil
        displayStore = store
        // Cancelling a turn does not guarantee that its final save has finished.
        // Retire the old writer before another copy inspects the database logs.
        do {
            try await store.retireWriter()
        } catch {
            log.error("Could not retire the library writer", error.localizedDescription)
            return
        }
        libraryLock = nil
    }

    private func saveInterruptedWork() async -> Bool {
        do {
            _ = try await store.settleInterruptedWork(quitting: true, replies: liveReplies)
            return true
        } catch {
            log.error("Could not save interrupted tasks", error.localizedDescription)
            return false
        }
    }

    #if SHADOWCODE_ROOM_PROBE
    // UI notifications coalesce text over 33 ms, longer than some complete
    // fills. Timestamp the actual fixture chunks before coalescing them.
    private var probeStreamRoom: String?
    private var probeChunks: [ContinuousClock.Instant] = []

    package func observeProbeStream(in roomID: String) {
        probeStreamRoom = roomID
        probeChunks = []
    }

    package func probeStreamTimes() -> [ContinuousClock.Instant] { probeChunks }
    #endif

    /// Each listener receives its own invalidations. Re-read the current snapshot
    /// on a refresh, even if several changes arrived while handling the last one.
    public func events() -> AsyncStream<CoordinatorEvent> {
        guard !shuttingDown else { return AsyncStream { $0.finish() } }
        let id = UUID()
        let (stream, updates) = CoordinatorUpdates.makeStream { [weak self] in
            Task { await self?.unsubscribe(id) }
        }
        subscribers[id] = updates
        return stream
    }

    deinit {
        for stream in subscribers.values { stream.finish() }
        for observer in observers { observer.cancel() }
    }

    private func unsubscribe(_ id: UUID) { subscribers[id] = nil }

    private func emit(_ event: CoordinatorEvent) {
        for updates in subscribers.values {
            #if SHADOWCODE_ROOM_PROBE
            if let lost = updates.yield(event) { RoomTrace.dropped(lost) }
            #else
            updates.yield(event)
            #endif
        }
    }

    private func activity(_ kind: String, _ text: String, workspaceID: String? = nil, roomID: String? = nil,
                          taskID: String? = nil, agentID: String? = nil) async {
        _ = try? await store.log(kind, text, workspaceID: workspaceID, roomID: roomID, taskID: taskID, agentID: agentID)
        emit(.activity)
    }

    // MARK: Workspaces and rooms

    public func workspaces() async throws -> [Workspace] { try await store.workspaces() }

    /// The folder's project: the one it already has, or a new one.
    @discardableResult
    public func addWorkspace(name: String, folder: URL) async throws -> Workspace {
        try await addWorkspace(name: name, folder: folder, isAt: { $0.isAt($1) })
    }

    @discardableResult
    func addWorkspace(name: String, folder: URL, isAt: @escaping @Sendable (Workspace, URL) -> Bool) async throws -> Workspace {
        let clean = try Limits.name(name, field: "Workspace name")
        var isDirectory: ObjCBool = false
        guard folder.isFileURL, FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw ShadowError.invalidInput("Choose an existing folder.")
        }
        var result: (workspace: Workspace, added: Bool)?
        while result == nil {
            let all = try await store.workspaces()
            // The folder itself is kept, not a link to it, which can lead somewhere else later.
            let (matching, path) = await Task.detached { (Workspace.projects(of: folder, among: all, isAt: isAt), folder.resolvingSymlinksInPath().path) }.value
            result = try await store.workspace(at: path, name: clean, matching: matching, compared: Set(all.map(\.id)))
        }
        guard let (workspace, added) = result else { throw CancellationError() }
        guard added else { return workspace }
        await activity("workspace", "Added workspace \(clean)", workspaceID: workspace.id)
        emit(.workspacesChanged)
        return workspace
    }

    /// What removing a project deletes from ShadowCode, for the confirmation.
    public struct WorkspaceContents: Sendable, Equatable {
        public var rooms = 0
        public var memories = 0
        /// Agents working in the project now. It can't be removed until they stop.
        public var activeTasks = 0
    }

    public func workspaceContents(_ id: String) async throws -> WorkspaceContents {
        var contents = WorkspaceContents(memories: try await store.memories(workspaceID: id).count)
        for room in try await store.rooms(workspaceID: id) {
            contents.rooms += 1
            contents.activeTasks += try await store.roomContents(room.id).activeTasks
        }
        return contents
    }

    /// Removes a project with its rooms and memories. The project folder is never touched.
    /// Refused while an agent is working there.
    public func removeWorkspace(_ id: String) async throws {
        guard let workspace = try await store.workspace(id) else { return }
        guard try await workspaceContents(id).activeTasks == 0 else {
            throw ShadowError.unavailable(reason: "An agent is still working in this project.",
                                          nextStep: "Stop its work first (⌘.), then remove the project.")
        }
        for room in try await store.rooms(workspaceID: id) {
            for task in try await store.openTasks(roomID: room.id) where task.state == .queued || task.state == .paused {
                try await store.transition(task.id, to: .cancelled, reason: "The project was removed.")
            }
            await closeSessions(roomID: room.id)
        }
        try await store.deleteWorkspace(id)
        await activity("workspace", "Removed project \(workspace.name). Its folder was not changed.")
        emit(.workspacesChanged)
        emit(.roomsChanged)
    }

    public func rooms(workspaceID: String? = nil) async throws -> [Room] { try await store.rooms(workspaceID: workspaceID) }

    /// Creates a room. Only known agents are added; nothing is sent until the user writes.
    @discardableResult
    public func createRoom(workspaceID: String, title: String, agentIDs: [String], objective: String = "",
                           instructions: String = "", budget: Budget? = nil, starterPrompt: String? = nil) async throws -> Room {
        let clean = try Limits.name(title, field: "Room name")
        guard try await store.workspaces().contains(where: { $0.id == workspaceID }) else {
            throw ShadowError.invalidInput("Choose the project this room works in.")
        }
        let known = Set(try await store.agents().map(\.id))
        let room = Room(workspaceID: workspaceID, title: clean, agentIDs: agentIDs.filter(known.contains),
                        objective: try Limits.text(objective, field: "Purpose"), instructions: try Limits.text(instructions, field: "Instructions"),
                        budget: try budget.map(Limits.budget))
        try await store.save(room, starterPrompt: starterPrompt)
        await activity("room", "Created room \(clean)", workspaceID: workspaceID, roomID: room.id)
        emit(.roomsChanged)
        return room
    }

    /// Saves an edit (name, purpose, instructions, limits, participants). Refused if the room
    /// changed since it was read. Changes apply to future requests only; history is untouched.
    /// Agents taken out of the room have their session closed; their running task continues
    /// until it ends or is stopped.
    @discardableResult
    public func updateRoom(_ room: Room) async throws -> Room {
        var room = room
        room.title = try Limits.name(room.title, field: "Room name")
        room.objective = try Limits.text(room.objective, field: "Purpose")
        room.instructions = try Limits.text(room.instructions, field: "Instructions")
        room.budget = try room.budget.map(Limits.budget)
        let known = Set(try await store.agents().map(\.id))
        room.agentIDs = room.agentIDs.filter(known.contains)
        let previous = try await store.room(room.id)
        let saved = try await store.update(room)
        if let previous {
            for removed in Set(previous.agentIDs).subtracting(saved.agentIDs) { await closeSession(key: Self.key(room.id, removed)) }
            // New purpose or instructions reach agents through a fresh session preamble.
            if previous.objective != saved.objective || previous.instructions != saved.instructions { await closeSessions(roomID: room.id) }
        }
        emit(.roomsChanged)
        return saved
    }

    public func room(_ id: String) async throws -> Room? { try await store.room(id) }

    public func setParticipant(_ included: Bool, agentID: String, roomID: String) async throws {
        guard try await store.setParticipant(included, agentID: agentID, roomID: roomID) else { return }
        if !included { await closeSession(key: Self.key(roomID, agentID)) }
        emit(.roomsChanged)
    }

    public func setPinned(_ pinned: Bool, roomID: String) async throws {
        try await store.setPinned(pinned, roomID: roomID)
        emit(.roomsChanged)
    }

    public func reorderPinned(_ ids: [String]) async throws {
        try await store.reorderPinned(ids)
        emit(.roomsChanged)
    }

    /// A new room with the same project, purpose, instructions and limits (and, if asked,
    /// the same agents). Messages, tasks, approvals and drafts are not copied.
    @discardableResult
    public func duplicateRoom(_ id: String, includeAgents: Bool) async throws -> Room {
        guard let source = try await store.room(id) else { throw ShadowError.notFound("That room no longer exists.") }
        let title = Self.copyTitle(of: source.title, taken: Set(try await store.rooms().map(\.title)))
        return try await createRoom(workspaceID: source.workspaceID, title: title, agentIDs: includeAgents ? source.agentIDs : [],
                                    objective: source.objective, instructions: source.instructions, budget: source.budget)
    }

    /// "<title> copy", then "copy 2" and so on. The title is shortened to fit, never the number:
    /// cutting the number off would test one taken name forever.
    static func copyTitle(of title: String, taken: Set<String>) -> String {
        var n = 1
        while true {
            let suffix = n == 1 ? " copy" : " copy \(n)"
            let candidate = title.prefix(Limits.nameCharacters - suffix.count).trimmingCharacters(in: .whitespacesAndNewlines) + suffix
            if !taken.contains(candidate) { return candidate }
            n += 1
        }
    }

    /// Archiving keeps everything and hides the room. Refused while work is running or
    /// queued there, so nothing continues out of sight.
    public func setArchived(_ archived: Bool, roomID: String) async throws {
        if archived {
            let contents = try await store.roomContents(roomID)
            guard contents.activeTasks + contents.queuedTasks == 0 else {
                throw ShadowError.unavailable(reason: "Agents are still working in this room.",
                                              nextStep: "Stop its work first (⌘.), then archive the room.")
            }
            await closeSessions(roomID: roomID)
        }
        try await store.setArchived(archived, roomID: roomID)
        if let room = try await store.room(roomID) {
            await activity("room", "\(archived ? "Archived" : "Restored") room \(room.title)", workspaceID: room.workspaceID, roomID: roomID)
        }
        emit(.roomsChanged)
    }

    public func roomContents(_ id: String) async throws -> RoomContents { try await store.roomContents(id) }

    /// How long a deleted room can be brought back before it is removed for good.
    public static let deleteUndoWindow: Duration = .seconds(30)

    /// Deletes a room's conversation, tasks, approvals and draft (never project files, model
    /// weights or anything an agent keeps elsewhere). Refused while an agent is working in it.
    /// The room disappears at once and is purged after `deleteUndoWindow` (or at the next
    /// launch); `undoDeleteRoom` brings it back until then.
    public func deleteRoom(_ id: String) async throws {
        _ = try await deleteRoomForUndo(id)
    }

    public func deleteRoomForUndo(_ id: String) async throws -> (date: Date, end: ContinuousClock.Instant) {
        let marked = try await store.markForUndo(id)
        emit(.activity)
        emit(.roomsChanged)
        emit(.tasksChanged(roomID: id))
        await closeSessions(roomID: id)
        let end = await store.beginUndoWindow(id, window: Self.deleteUndoWindow)
        Task { [weak self] in
            try? await Task.sleep(until: end, clock: .continuous)
            await self?.purgeDeletedRooms()
        }
        return (marked.addingTimeInterval(Double(Self.deleteUndoWindow.components.seconds)), end)
    }

    @discardableResult
    public func undoDeleteRoom(_ id: String) async throws -> Bool {
        let restored = try await store.undoDelete(id)
        if restored { await activity("room", "Restored a deleted room", roomID: id); emit(.roomsChanged) }
        return restored
    }

    /// Removes rooms whose undo window has passed. `everything` (at launch) purges all of them.
    public func purgeDeletedRooms(everything: Bool = false) async {
        await purgeDeletedRooms(everything: everything, now: .now)
    }

    func purgeDeletedRooms(everything: Bool, now: Date) async {
        let cutoff = everything ? Date.distantFuture : now.addingTimeInterval(-Double(Self.deleteUndoWindow.components.seconds))
        do {
            let removed = try await store.purgeDeletedRooms(before: cutoff)
            guard !removed.isEmpty else { return }
            emit(.roomSnapshotsChanged)
            emit(.activity)
            emit(.approvalsChanged)
        } catch {
            emit(.notSaved("Some deleted rooms could not be removed from the library. Reopen ShadowCode to retry."))
        }
    }

    // MARK: Templates and drafts

    public func roomTemplates() async throws -> [RoomTemplate] { RoomTemplate.builtIns + (try await store.roomTemplates()) }

    @discardableResult
    public func saveTemplate(name: String, from roomID: String) async throws -> RoomTemplate {
        guard let room = try await store.room(roomID) else { throw ShadowError.notFound("That room no longer exists.") }
        let template = RoomTemplate(name: try Limits.name(name, field: "Template name"), objective: room.objective,
                                    instructions: room.instructions, budget: room.budget)
        try await store.save(template)
        return template
    }

    public func deleteTemplate(_ id: String) async throws {
        guard !RoomTemplate.builtIns.contains(where: { $0.id == id }) else { throw ShadowError.denied("Built-in templates can't be deleted.") }
        try await store.deleteTemplate(id)
    }

    /// Opening the editor needs the last committed draft, even while the writer
    /// is checkpointing. Pending keystrokes stay with the composer.
    public func draft(roomID: String) async throws -> Draft? { try await draftStore.draft(roomID: roomID) }

    public func latestDraftTime() async throws -> Double { try await store.latestDraftTime() }

    @discardableResult
    public func saveDraft(_ draft: Draft) async throws -> Bool {
        // The send limit applies to the final prompt. Preserve local text even
        // when the user still needs to shorten it before it can be sent.
        try await store.saveDraft(draft)
    }

    // MARK: Export

    /// The room's conversation as Markdown or JSON, for the user to save. Senders keep the
    /// names they had; nothing outside the conversation (keys, settings, agent files) is included.
    public nonisolated func exportRoom(_ id: String, format: RoomExportFormat) async throws -> Data {
        // Neither admission nor window refreshes should queue behind a large
        // export. This connection only lives for the duration of the snapshot.
        let (room, project, messages) = try await Store(reading: store).exportSnapshot(id)
        try Task.checkCancellation()
        return try RoomExporter.encode(room: room, project: project, messages: messages, format: format)
    }

    /// Pausing a room holds queued work; nothing new starts until it is resumed.
    /// Work already running continues until it finishes or is stopped.
    public func setPaused(_ paused: Bool, roomID: String) async throws {
        guard let (room, ready) = try await store.setRoomPaused(paused, roomID: roomID) else { return }
        for task in ready { start(task) }
        await activity("room", paused ? "Paused room \(room.title)" : "Resumed room \(room.title)", workspaceID: room.workspaceID, roomID: roomID)
        emit(.roomsChanged)
        emit(.tasksChanged(roomID: roomID))
    }

    // MARK: Agents

    public func agents() async throws -> [AgentRecord] { try await store.agents() }
    /// Current and removed agents, for showing who wrote what in history.
    public func agentDirectory() async throws -> [AgentRecord] { try await store.agentDirectory() }

    public nonisolated func adapter(_ kind: AgentKind) -> any AgentAdapter { adapters[kind] ?? UnsupportedAdapter(kind: kind) }

    public nonisolated func adapterExplanation(_ kind: AgentKind) -> AdapterExplanation { adapter(kind).explanation() }

    public func detect(_ kind: AgentKind) async -> Detection { await adapter(kind).detect(home: home) }

    private func commandsAllowed(for agent: AgentRecord?) async throws -> Bool {
        if agent?.autonomy == .readOnly { return false }
        if let override = agent?.allowCommands { return override }
        return try await store.setting("agents.allow_commands") == "1"
    }

    private func config(agentID: String, kind: AgentKind, executable: URL, modelID: String?) async throws -> ConnectionConfig {
        let selected = try await store.setting("local_model_id")
        let modelContext = try await store.installedModels().first { $0.id == (modelID ?? selected) }?.contextLength ?? 65_536
        // The agent's context budget, when set, is what it's told it has.
        let context = ContextBudget.effective(agentBudget: try await contextBudget(agentID: agentID), modelContext: modelContext)
        // The agent's own setting wins; otherwise Settings › Permissions. Read-only agents never run commands.
        let record = try await store.agent(agentID)
        let allowCommands = try await commandsAllowed(for: record)
        // Only saved agents get a durable key. Setup can end even after a successful reply.
        let needsKey = record != nil && adapter(kind).capabilities.contains(.localModel)
        let token = needsKey ? try await gateway.token(for: agentID) : nil
        // Grok Bot: its routine's webhook (settings) and key (Keychain), read per session.
        var credential: String?
        var endpoint: URL?
        if kind == .grokBot {
            credential = try secrets.read(GrokBotAdapter.keyAccount(agentID))
            endpoint = try await store.setting(GrokBotAdapter.webhookSetting(agentID)).flatMap(URL.init(string:))
        }
        return ConnectionConfig(agentID: agentID, executable: executable, modelID: modelID, profileDirectory: paths.agentProfile(agentID),
                                gatewayBaseURL: await gateway.baseURL, gatewayToken: token, contextLength: context,
                                allowCommands: allowCommands, home: home, credential: credential, endpoint: endpoint)
    }

    /// Grok Bot setup step 2: the routine's webhook URL and key, as the person pasted them.
    /// The key goes only to the Keychain; it is never logged or shown again. Call before
    /// `checkConnection(kind: .grokBot, ...)` with the same agent ID.
    public func saveGrokBotRoutine(agentID: String, webhook: String, key: String) async throws {
        guard !deletingProfiles.contains(agentID), routineWrites.insert(agentID).inserted else { throw ShadowError.cancelled }
        defer { routineWrites.remove(agentID) }
        // A retry must never replace the credentials of a saved connection.
        guard try await store.canDiscardRoutine(agentID) else {
            throw ShadowError.conflict("This setup can’t be reused. To change a saved key, open Agents.")
        }
        guard !shuttingDown, !Task.isCancelled else { throw ShadowError.cancelled }
        let url = try GrokBotWebhook.validate(webhook)
        try secrets.write(Self.routineKey(key), for: GrokBotAdapter.keyAccount(agentID))
        do {
            try await store.setSetting(GrokBotAdapter.webhookSetting(agentID), url.absoluteString)
        } catch {
            try? secrets.delete(GrokBotAdapter.keyAccount(agentID))
            throw error
        }
    }

    private static func routineKey(_ key: String) throws -> String {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 4_096, !trimmed.contains(where: \.isNewline) else {
            throw ShadowError.invalidInput("Paste the key Grok Bot showed with the webhook.")
        }
        return trimmed
    }

    /// Test a proposed key with the agent's existing routine. A refusal or a
    /// cancelled check must leave the saved key and room memberships alone.
    public func replaceRoutineKey(for id: String, with key: String) async throws {
        let proposed = try Self.routineKey(key)
        guard !shuttingDown, !Task.isCancelled, !deletingProfiles.contains(id),
              profileUsers[id] == nil else { throw ShadowError.cancelled }
        beginProfileUse(id)
        defer { endProfileUse(id) }
        guard let agent = try await store.agent(id), agent.kind == .grokBot else {
            throw ShadowError.notFound("Choose an existing Grok Bot connection.")
        }
        let busy = ShadowError.conflict("The connection is in use. Wait for work to finish and try again.")
        guard try await !isWorking(id) else { throw busy }
        let routine = adapter(.grokBot)
        var setup = try await config(agentID: id, kind: .grokBot, executable: URL(fileURLWithPath: agent.executablePath), modelID: nil)
        let saved = setup.credential
        setup.credential = proposed
        let check = await trackedCheck(agentID: id) { [setup] in await routine.check(setup) }
        guard !shuttingDown, !Task.isCancelled else { throw ShadowError.cancelled }
        guard check.outcome == .passed else {
            throw ShadowError.unavailable(reason: "The test failed. The saved key is unchanged.",
                                          nextStep: "Check the key and routine in Grok Bot and try again.")
        }
        guard try await !isWorking(id) else { throw busy }
        // A cached routine session retains the key it was opened with.
        await closeSessionsForAgent(id)
        let endpoint = try await store.setting(GrokBotAdapter.webhookSetting(id))
        guard let current = try await store.agent(id), current.kind == .grokBot,
              current.lastCheckAt == agent.lastCheckAt, current.executablePath == agent.executablePath,
              endpoint == setup.endpoint?.absoluteString, try await !isWorking(id),
              profileUsers[id] == 1, !sessions.values.contains(where: { $0.agent.id == id }),
              try secrets.read(GrokBotAdapter.keyAccount(id)) == saved else { throw busy }
        guard !shuttingDown, !Task.isCancelled else { throw ShadowError.cancelled }
        try secrets.write(proposed, for: GrokBotAdapter.keyAccount(id))
        // The credential is now committed. A status failure must never imply that
        // the old key is still in use or prompt the person to repeat the replacement.
        do {
            try await setConnection(agent, passed: true, summary: "Grok Bot accepted the replacement key.", checkedAt: .now)
        } catch {
            throw ShadowError.unavailable(reason: "The new key was saved, but the connection status could not be updated.",
                                          nextStep: "Check the connection again before sending work.")
        }
    }

    /// Forgets a Grok Bot setup that was never connected (the person cancelled).
    @discardableResult
    public func discardGrokBotRoutine(agentID: String) async -> String? {
        guard !routineWrites.contains(agentID), deletingProfiles.insert(agentID).inserted else { return nil }
        defer { deletingProfiles.remove(agentID) }
        do {
            // Never infer an abandoned setup from a failed lookup or an unfamiliar kind.
            guard try await store.canDiscardRoutine(agentID) else { return nil }
            let cleanup = AgentCleanup(id: agentID, abandonedSetup: true, items: [.routine, .webhook])
            // If the receipt cannot be written, still attempt each authorized deletion.
            do { try await store.rememberCleanup(cleanup) }
            catch { log.error("routine_cleanup_record_failed") }
            let unresolved = await cleanLocalItems(cleanup)
            if unresolved != nil { emit(.agentsChanged) }
            return unresolved?.message
        } catch {
            return "Couldn't verify cleanup of this Grok Bot setup. Check local storage and review the routine in Grok Bot."
        }
    }

    public func agentCleanupStatus() async throws -> AgentCleanupStatus { try await store.agentCleanupStatus() }

    public func pendingAgentCleanups() async throws -> [AgentCleanup] { try await agentCleanupStatus().pending }

    /// Retry only outstanding local deletions, never setup, session or folder operations.
    public func retryAgentCleanup(_ id: String) async throws {
        guard !shuttingDown, deletingProfiles.insert(id).inserted else { throw ShadowError.cancelled }
        sessionChanges += 1
        defer {
            deletingProfiles.remove(id)
            finishSessionChange()
            emit(.agentsChanged)
        }
        guard let pending = try await store.cleanupForRetry(id) else { return }
        if let unresolved = await cleanLocalItems(pending) {
            throw ShadowError.unavailable(reason: unresolved.message, nextStep: "Check local storage and Keychain access, then retry.")
        }
    }

    private func cleanLocalItems(_ pending: AgentCleanup) async -> AgentCleanup? {
        var unresolved = pending
        unresolved.items.removeAll()
        let id = pending.id
        for item in pending.items {
            do {
                switch item {
                case .gateway: try await gateway.revoke(agentID: id)
                case .budget: try await store.setSetting(Self.contextBudgetKey(id), nil)
                case .routine: try secrets.delete(GrokBotAdapter.keyAccount(id))
                case .webhook: try await store.setSetting(GrokBotAdapter.webhookSetting(id), nil)
                }
            } catch { unresolved.items.append(item) }
        }
        // If narrowing the receipt fails, the original remains safe to repeat.
        do { try await store.rememberCleanup(unresolved) } catch { return pending }
        return unresolved.items.isEmpty ? nil : unresolved
    }

    private static var cancelledCheck: HealthCheck {
        HealthCheck(outcome: .failed, summary: "Connection check cancelled.", steps: [], reply: nil, duration: .zero)
    }

    // Wizard checks can own a helper before there is a saved agent or room.
    // Register them before suspension and propagate both window and app cancellation.
    private func trackedCheck(agentID: String, _ operation: @escaping @Sendable () async -> HealthCheck) async -> HealthCheck {
        guard !shuttingDown, !Task.isCancelled, !deletingProfiles.contains(agentID),
              !connectingLocalAgents.contains(agentID) else { return Self.cancelledCheck }
        beginProfileUse(agentID)
        defer { endProfileUse(agentID) }
        if let cleanup = profileCleanup[agentID] { await cleanup.value }
        guard !shuttingDown, !Task.isCancelled else { return Self.cancelledCheck }
        let result = await cancellableCheck(operation)
        return shuttingDown || Task.isCancelled ? Self.cancelledCheck : result
    }

    // Looking for a replacement executable can itself run a version probe.
    // Give it the same quit and caller cancellation as a protocol handshake.
    private func cancellableCheck<T: Sendable>(_ operation: @escaping @Sendable () async -> T) async -> T {
        let id = UUID()
        let check = Task { await operation() }
        cancelChecks[id] = { check.cancel() }
        defer { cancelChecks[id] = nil }
        return await withTaskCancellationHandler {
            await check.value
        } onCancel: {
            check.cancel()
        }
    }

    private func runCheck(_ config: ConnectionConfig, kind: AgentKind, probe: Bool) async throws -> HealthCheck {
        let connection = adapter(kind)
        @Sendable func run(_ configuration: ConnectionConfig) async -> HealthCheck {
            guard !Task.isCancelled else { return Self.cancelledCheck }
            if probe { return await ConnectionCheck.probe(adapter: connection, config: configuration) }
            return await connection.check(configuration)
        }
        guard connection.capabilities.contains(.localModel), config.gatewayToken == nil else { return await run(config) }
        return try await gateway.withCheckToken(for: config.agentID) { token in
            var temporary = config
            temporary.gatewayToken = token
            return await run(temporary)
        }
    }

    /// Wizard step 3: is it there and does it speak the protocol? No model is used.
    public func probeConnection(kind: AgentKind, executable: URL, agentID: String) async -> HealthCheck {
        await trackedCheck(agentID: agentID) { await self.performProbeConnection(kind: kind, executable: executable, agentID: agentID) }
    }

    /// Setup checks the selected program before asking to use the account for a message.
    /// Track the attempt for cancellation without creating a saved agent folder.
    public func probeGrokSignIn(executable: URL, attempt: UUID) async -> HealthCheck {
        await trackedCheck(agentID: attempt.uuidString) {
            await self.performProbeConnection(kind: .grok, executable: executable, agentID: attempt.uuidString, temporary: true)
        }
    }

    private func performProbeConnection(kind: AgentKind, executable: URL, agentID: String, temporary: Bool = false) async -> HealthCheck {
        guard !shuttingDown, !Task.isCancelled else { return Self.cancelledCheck }
        guard FileManager.default.isExecutableFile(atPath: executable.path) else {
            return HealthCheck(outcome: .failed, summary: "\(executable.path) isn't a program ShadowCode can run. Choose another file, or install \(kind.displayName) again.", steps: [], reply: nil, duration: .zero)
        }
        do {
            let models = try await store.installedModels()
            let selected = try await store.setting("local_model_id")
            let configuration = try await config(agentID: agentID, kind: kind, executable: executable,
                                                 modelID: models.first { $0.id == selected }?.id ?? models.first?.id)
            guard !shuttingDown, !Task.isCancelled else { return Self.cancelledCheck }
            let result: HealthCheck
            if temporary {
                result = try await temporaryGrokProbe(configuration)
            } else {
                result = try await runCheck(configuration, kind: kind, probe: true)
            }
            guard !shuttingDown, !Task.isCancelled else { return Self.cancelledCheck }
            await activity("agent", "\(kind.displayName) handshake \(result.outcome == .passed ? "passed" : "failed: \(result.summary)")",
                           agentID: temporary ? nil : agentID)
            return result
        } catch {
            let safeError = Redactor.redact(error.localizedDescription)
            await activity("agent", "\(kind.displayName) handshake couldn't start: \(safeError)", agentID: temporary ? nil : agentID)
            return HealthCheck(outcome: .failed, summary: safeError, steps: [], reply: nil, duration: .zero)
        }
    }

    private func temporaryGrokProbe(_ configuration: ConnectionConfig) async throws -> HealthCheck {
        var probe = configuration
        let folder = paths.logs.appendingPathComponent(".grok-check-\(UUID())", isDirectory: true)
        let unavailable = ShadowError.storage("Couldn't create a temporary folder for the Grok check.")
        guard mkdir(folder.path, 0o700) == 0 else { throw unavailable }
        let directory = open(folder.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard directory >= 0 else {
            rmdir(folder.path)
            throw unavailable
        }
        defer {
            // The session has closed. Never sweep the directory or follow a replacement.
            var opened = stat(), current = stat(), file = stat()
            if fstat(directory, &opened) == 0, lstat(folder.path, &current) == 0,
               opened.st_dev == current.st_dev, opened.st_ino == current.st_ino {
                if fstatat(directory, "shadowcode-acp.log", &file, AT_SYMLINK_NOFOLLOW) == 0,
                   file.st_mode & S_IFMT == S_IFREG, file.st_nlink == 1 {
                    unlinkat(directory, "shadowcode-acp.log", 0)
                }
                unlinkat(directory, "check-workspace", AT_REMOVEDIR)
                if rmdir(folder.path) != 0 { log.error("grok_probe_cleanup_incomplete") }
            }
            Darwin.close(directory)
        }
        probe.profileDirectory = folder
        try Task.checkCancellation()
        return await ConnectionCheck.probe(adapter: adapter(.grok), config: probe)
    }

    /// Wizard step 5: a real test reply. A real round trip; the agent is saved only by `connect`
    /// with a check that passed.
    public func checkConnection(kind: AgentKind, executable: URL, modelID: String?, agentID: String) async -> HealthCheck {
        await trackedCheck(agentID: agentID) { await self.performCheckConnection(kind: kind, executable: executable, modelID: modelID, agentID: agentID) }
    }

    private func performCheckConnection(kind: AgentKind, executable: URL, modelID: String?, agentID: String) async -> HealthCheck {
        guard !shuttingDown, !Task.isCancelled else { return Self.cancelledCheck }
        // Grok Bot is an app reached through its webhook, not a program ShadowCode runs.
        guard adapter(kind).profile.transport == .rest || FileManager.default.isExecutableFile(atPath: executable.path) else {
            return HealthCheck(outcome: .failed, summary: "\(executable.path) isn't a program ShadowCode can run. Choose another file, or install \(kind.displayName) again.", steps: [], reply: nil, duration: .zero)
        }
        if adapter(kind).capabilities.contains(.localModel) {
            guard let modelID, ((try? await store.installedModels()) ?? []).contains(where: { $0.id == modelID }) else {
                return HealthCheck(outcome: .failed, summary: "Choose a local model first. Download one in Models.", steps: [], reply: nil, duration: .zero)
            }
        }
        do {
            let configuration = try await config(agentID: agentID, kind: kind, executable: executable, modelID: modelID)
            await activity("agent", "Checking the \(kind.displayName) connection", agentID: agentID)
            guard !shuttingDown, !Task.isCancelled else { return Self.cancelledCheck }
            let result = try await runCheck(configuration, kind: kind, probe: false)
            guard !shuttingDown, !Task.isCancelled else { return Self.cancelledCheck }
            await activity("agent", "\(kind.displayName) check \(result.outcome == .passed ? "passed" : "failed"): \(result.summary)", agentID: agentID)
            return result
        } catch {
            let safeError = Redactor.redact(error.localizedDescription)
            await activity("agent", "\(kind.displayName) check couldn't start: \(safeError)", agentID: agentID)
            return HealthCheck(outcome: .failed, summary: safeError, steps: [], reply: nil, duration: .zero)
        }
    }

    /// Step 4. Refuses unless `check` passed for this exact agent, program and model.
    @discardableResult
    public func connect(kind: AgentKind, name: String, executable: URL, modelID: String?, agentID: String,
                        check: HealthCheck) async throws -> AgentRecord {
        guard !shuttingDown, !Task.isCancelled, !deletingProfiles.contains(agentID) else { throw ShadowError.cancelled }
        guard kind != .grokBot || routineWrites.insert(agentID).inserted else { throw ShadowError.cancelled }
        defer { if kind == .grokBot { routineWrites.remove(agentID) } }
        guard check.outcome == .passed else {
            throw ShadowError.invalidInput("An agent is added only after its connection check passes.")
        }
        let record = AgentRecord(id: agentID, kind: kind, name: try Limits.name(name, field: "Agent name"),
                                 executablePath: executable.path, modelID: modelID, state: .connected, lastCheckAt: .now,
                                 lastCheckSummary: check.summary)
        if adapter(kind).capabilities.contains(.localModel) {
            try await saveLocalConnection(record)
        } else {
            try await store.save(record)
        }
        await activity("agent", "Connected \(record.name) (\(kind.displayName))", agentID: agentID)
        emit(.agentsChanged)
        return record
    }

    private func saveLocalConnection(_ record: AgentRecord) async throws {
        let id = record.id
        // A running OpenClaw helper can still be using a check's temporary key.
        // Close the gap in both directions while the durable key and agent are saved.
        guard profileUsers[id] == nil, profileCleanup[id] == nil, connectingLocalAgents.insert(id).inserted else {
            throw ShadowError.conflict("This connection is still in use. Wait for the check to finish and try again.")
        }
        beginProfileUse(id)
        defer {
            connectingLocalAgents.remove(id)
            endProfileUse(id)
        }
        let key = try await gateway.storedToken(for: id)
        do {
            guard !shuttingDown, !Task.isCancelled else { throw ShadowError.cancelled }
            try await store.save(record)
        } catch {
            if key.created { try await gateway.discardNewToken(key.token, for: id) }
            throw error
        }
    }

    /// Both choices revoke the connection. Keep the profile unless deletion was requested.
    public func removeAgent(_ id: String, deletingFolder: Bool = false) async throws {
        guard !shuttingDown, !deletingProfiles.contains(id) else { throw ShadowError.cancelled }
        // A pending opener could otherwise recreate the connection after removal,
        // even when the person chooses to keep the folder.
        guard try await !isWorking(id), !shuttingDown, profileUsers[id] == nil,
              profileCleanup[id] == nil, deletingProfiles.insert(id).inserted else {
            throw ShadowError.unavailable(reason: "This agent is still working.",
                                          nextStep: "Wait for its check to finish or stop its work, then remove it.")
        }
        sessionChanges += 1
        defer {
            deletingProfiles.remove(id)
            finishSessionChange()
        }
        for key in sessions.keys where key.hasSuffix(":\(id)") { await closeSession(key: key) }
        guard let agent = try await store.agent(id) else { return }
        var cleanup = AgentCleanup(id: id, abandonedSetup: false, items: [.gateway, .budget])
        if agent.kind == .grokBot { cleanup.items += [.routine, .webhook] }
        // Quit may have taken over cleanup while the session was closing.
        // Leave its owner and profile intact for the shutdown sweep.
        guard !shuttingDown else { throw ShadowError.cancelled }
        try await store.removeAgent(id, cleanup: cleanup)
        await gateway.cancel(agentID: id)
        await gateway.setContextBudget(nil, for: id)
        let unresolved = await cleanLocalItems(cleanup)
        emit(.agentsChanged)
        emit(.roomsChanged)
        if deletingFolder { try await deleteRemovedAgentFolder(id) }
        if let unresolved {
            throw ShadowError.unavailable(reason: unresolved.message, nextStep: "In Agents, choose Retry Local Cleanup.")
        }
    }

    private func deleteRemovedAgentFolder(_ id: String) async throws {
        // A session that was opening when the agent was removed ends before its folder goes.
        await closeSessionsForAgent(id)
        let folder = paths.agentProfile(id)
        guard folder.deletingLastPathComponent().standardizedFileURL == paths.agents.standardizedFileURL,
              folder.lastPathComponent == id, FileManager.default.fileExists(atPath: folder.path) else { return }
        do {
            try FileManager.default.removeItem(at: folder)
        } catch {
            throw ShadowError.unavailable(reason: "The agent was removed, but its private folder couldn't be deleted.",
                                          nextStep: "Delete it in Finder: \(folder.path)")
        }
        await activity("agent", "Deleted the removed agent's private folder", agentID: id)
    }

    private func isWorking(_ agentID: String) async throws -> Bool {
        try await store.openTasks().contains { $0.ownerAgentID == agentID && $0.state.isActive }
    }

    /// Check Again: finds the agent's program (looking for it again if it moved), asks it for a
    /// real reply, and records the result. A pass makes the agent connected; a failure marks it
    /// as needing attention. Its name, role, instructions and rooms stay as they are.
    /// `program` is a file the person chose instead; it is kept only when it passes.
    @discardableResult
    public func checkAgent(_ id: String, program: URL? = nil) async throws -> HealthCheck {
        guard !shuttingDown, !Task.isCancelled, !deletingProfiles.contains(id) else { return Self.cancelledCheck }
        beginProfileUse(id)
        defer { endProfileUse(id) }
        guard let agent = try await store.agent(id) else { throw ShadowError.notFound("That agent was removed.") }
        guard try await !isWorking(id) else {
            throw ShadowError.unavailable(reason: "\(agent.name) is working right now.",
                                          nextStep: "Wait for it to finish or stop its work, then check again.")
        }
        var executable = program ?? URL(fileURLWithPath: agent.executablePath)
        if program == nil, programIsMissing(agent) {
            guard !shuttingDown, !Task.isCancelled else { return Self.cancelledCheck }
            let detector = adapter(agent.kind)
            let detection = await cancellableCheck { [home] in await detector.detect(home: home) }
            if let found = detection.executable, FileManager.default.isExecutableFile(atPath: found.path) {
                executable = found
            }
        }
        let result = await checkConnection(kind: agent.kind, executable: executable, modelID: agent.modelID, agentID: id)
        guard !shuttingDown, !Task.isCancelled else { return Self.cancelledCheck }
        try await setConnection(agent, passed: result.outcome == .passed, summary: result.summary, executable: executable, checkedAt: .now)
        return result
    }

    private func programIsMissing(_ agent: AgentRecord) -> Bool {
        // Grok Bot is reached through its webhook, not a program on this Mac.
        adapter(agent.kind).profile.transport != .rest && !FileManager.default.isExecutableFile(atPath: agent.executablePath)
    }

    /// Updates only what a check or a launch learned, on the agent as it is stored now.
    private func setConnection(_ agent: AgentRecord, passed: Bool, summary: String, executable: URL? = nil, checkedAt: Date? = nil) async throws {
        try await store.recordConnection(for: agent, passed: passed, summary: summary, executable: executable, checkedAt: checkedAt)
        emit(.agentsChanged)
    }

    /// Saves an agent's profile: name, role, instructions, accent, autonomy, command
    /// permission and model. Changes reach the agent from its next session; its running work
    /// and history are not changed.
    @discardableResult
    public func updateAgent(_ agent: AgentRecord) async throws -> AgentRecord {
        guard var stored = try await store.agent(agent.id) else {
            throw ShadowError.notFound("That agent was removed.")
        }
        stored.name = try Limits.name(agent.name, field: "Agent name")
        let role = agent.role.trimmingCharacters(in: .whitespacesAndNewlines)
        stored.role = role.isEmpty ? "" : try Limits.name(role, field: "Role")
        stored.instructions = try Limits.text(agent.instructions, field: "Instructions")
        stored.accent = agent.accent.flatMap { AgentAccent(rawValue: $0) }?.rawValue
        stored.autonomy = agent.autonomy
        stored.allowCommands = agent.allowCommands
        let modelChanged = stored.modelID != agent.modelID
        if modelChanged {
            if let modelID = agent.modelID, try await !store.installedModels().contains(where: { $0.id == modelID }) {
                throw ShadowError.invalidInput("That model isn't installed.")
            }
            stored.modelID = agent.modelID
        }
        try await store.save(stored)
        // Instructions, permissions and model are given when a session starts.
        if try await !store.openTasks().contains(where: { $0.ownerAgentID == agent.id && $0.state.isActive }) {
            await closeSessionsForAgent(agent.id)
        }
        await activity("agent", "Updated \(stored.name)'s profile", agentID: agent.id)
        emit(.agentsChanged)
        return stored
    }

    /// Makes a private copy of a picture for the agent: decoded natively (PNG, JPEG, HEIC…),
    /// cropped to `crop` (unit square in the source image, top-left origin), scaled to 512 px,
    /// written as PNG without the original's metadata. The source file is not changed.
    @discardableResult
    public func setAvatar(agentID: String, from source: URL, crop: CGRect? = nil) async throws -> AgentRecord {
        guard var agent = try await store.agent(agentID) else { throw ShadowError.notFound("That agent was removed.") }
        let directory = paths.root.appendingPathComponent("Avatars", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let name = "\(agentID)-\(newID().prefix(8)).png"
        try AvatarImage.normalize(source, crop: crop, to: directory.appendingPathComponent(name))
        let previous = agent.avatarRef
        agent.avatarRef = "Avatars/\(name)"
        try await store.save(agent)
        if let previous { removeAvatarFile(previous) }
        emit(.agentsChanged)
        return agent
    }

    public func resetAvatar(agentID: String) async throws {
        guard var agent = try await store.agent(agentID), let previous = agent.avatarRef else { return }
        agent.avatarRef = nil
        try await store.save(agent)
        removeAvatarFile(previous)
        emit(.agentsChanged)
    }

    private func removeAvatarFile(_ ref: String) {
        guard ref.hasPrefix("Avatars/"), !ref.contains("..") else { return }
        try? FileManager.default.removeItem(at: paths.root.appendingPathComponent(ref))
    }

    // MARK: Messages and tasks

    /// A running reply can be newer than the latest persisted partial body.
    package func currentReplies(for ids: Set<String>) -> [String: String] {
        liveReplies.filter { ids.contains($0.key) }
    }

    /// The conversation as the room shows it now (its active branch).
    public func messages(roomID: String) async throws -> [Message] {
        try await display(historyIn: roomID).transcript(roomID: roomID)
    }
    /// The end of the conversation shown, for Quick Chat.
    public func recentMessages(roomID: String, limit: Int) async throws -> [Message] {
        try await display(historyIn: roomID).recentTranscript(roomID: roomID, limit: limit)
    }
    public func toolCalls(roomID: String) async throws -> [ToolCallRecord] {
        if let calls = try await store.shortToolLog(roomID: roomID) { return calls }
        return try await displayStore.toolCalls(roomID: roomID)
    }
    public func branches(roomID: String) async throws -> [Branch] { try await store.branches(roomID: roomID) }
    /// Every version of a message (first, then edits or regenerations), oldest first.
    public func revisions(of messageID: String) async throws -> [Message] {
        guard let message = try await store.message(messageID) else { return [] }
        return try await store.revisions(of: message.revisionRoot)
    }
    public func conversation(roomID: String, including selectedID: String? = nil) async throws
        -> (messages: [Message], revisions: [String: [Message]]) {
        let page = try await conversationPage(roomID: roomID, including: selectedID)
        return (page.messages, page.revisions)
    }
    package func conversationPage(roomID: String, including selectedID: String?) async throws -> Store.Conversation {
        if let recent = try await store.shortConversation(roomID: roomID) { return recent }
        return try await displayStore.conversation(roomID: roomID, including: selectedID)
    }
    public func revisionGroups(roomID: String) async throws -> [String: [Message]] {
        try await conversation(roomID: roomID).revisions
    }
    public func inProgressCount() async throws -> Int { try await store.inProgressCount() }
    public func tasks(roomID: String? = nil) async throws -> [TaskRecord] {
        if let tasks = try await store.shortTasks(roomID: roomID) { return tasks }
        return try await displayStore.openTasks(roomID: roomID, includeHistory: true)
    }
    package func planTasks(roomID: String) async throws -> [TaskRecord] {
        try await displayStore.planTasks(roomID: roomID)
    }
    package func olderReplyIssues(roomID: String, messages: [Message], listed: [TaskRecord]) async throws -> [String: Store.ReplyIssue] {
        try await displayStore.olderReplyIssues(roomID: roomID, messages: messages, listed: listed)
    }
    public func transitions(taskID: String) async throws -> [TaskTransition] { try await store.transitions(taskID: taskID) }
    public func approvals(roomID: String? = nil, pendingOnly: Bool = false) async throws -> [ApprovalRequest] {
        // A single edit can include an entire file twice. Decode the list on
        // the display reader. Individual decisions still use the writer.
        guard try await store.hasApprovalsForDisplay() else { return [] }
        return try await displayStore.approvals(roomID: roomID, pendingOnly: pendingOnly)
    }
    public func activityLog() async throws -> [ActivityEvent] { try await store.activity() }

    /// Posts the user's message and gives each addressed agent a task. Agents picked from the
    /// mention list (`mentions`, by ID) and typed `@Name`s address those agents; with no
    /// mention, every agent in the room is addressed. The message goes to the room's active branch.
    @discardableResult
    public func send(_ text: String, roomID: String, mentions: [String] = [], budget: Budget? = nil) async throws -> [TaskRecord] {
        guard let room = try await store.room(roomID) else { throw ShadowError.notFound("That room no longer exists.") }
        return try await dispatch(text, room: room, mentions: mentions, budget: budget, branch: nil, revisionOf: nil)
    }

    /// Resolve mentions from the user's text only. An attached filename is never an instruction
    /// to copy another agent. Quick Chat does not own the regular window's draft.
    @discardableResult
    public func sendDraft(_ draft: Draft, attachmentList: String, quickChat: Bool,
                          expectedRecipients: Set<String>? = nil) async throws -> [TaskRecord] {
        guard let room = try await store.room(draft.roomID) else { throw ShadowError.notFound("That room no longer exists.") }
        if !quickChat { try await saveDraft(draft) }
        return try await dispatch(draft.body, room: room, mentions: draft.mentions, budget: nil,
                                  branch: nil, revisionOf: nil, attachmentList: attachmentList,
                                  clearDraftThrough: quickChat ? nil : draft.updatedAt, expectedRecipients: expectedRecipients)
    }

    /// Which room agents a message addresses: picked mentions plus typed `@Name` (whole name,
    /// case-insensitive and distinct from an email or a file path). Longer names win, so "@Fake Two"
    /// doesn't also address an agent called "Fake". Empty means "everyone".
    public static func addressed(_ text: String, mentions: [String], agents: [AgentRecord]) -> [AgentRecord] {
        guard text.contains("@") else {
            return mentions.isEmpty ? [] : agents.filter { mentions.contains($0.id) }
        }
        // Bound overlap checks by the matched text. Comparing the next
        // mention to every earlier range stalls large pasted messages.
        var claimed = Set<String.Index>()
        var typed = Set<String>()
        for agent in agents.sorted(by: { $0.name.count > $1.name.count }) {
            var search = text.startIndex..<text.endIndex
            while let range = text.range(of: "@\(agent.name)", options: [.caseInsensitive], range: search) {
                let after = range.upperBound
                let wholeName = after == text.endIndex || !(text[after].isLetter || text[after].isNumber)
                let startsName: Bool
                if range.lowerBound == text.startIndex {
                    startsName = true
                } else {
                    let before = text[text.index(before: range.lowerBound)]
                    startsName = before.isWhitespace || "([{<,;:‘“'\"".contains(before)
                }
                if startsName && wholeName && claimed.isDisjoint(with: text[range].indices) {
                    claimed.formUnion(text[range].indices)
                    // Claim the entire prefix so a shorter agent name cannot win either,
                    // and ignore scoped paths or compound identifiers (@name/path, @name-pkg, @name_id, @name.ext).
                    let continuesToken: Bool
                    if after == text.endIndex {
                        continuesToken = false
                    } else {
                        let ch = text[after]
                        if ch == "/" || ch == "\\" || ch == "-" || ch == "_" {
                            continuesToken = true
                        } else if ch == "." {
                            let next = text.index(after: after)
                            if next < text.endIndex {
                                let afterDot = text[next]
                                continuesToken = afterDot.isLetter || afterDot.isNumber || afterDot == "_" || afterDot == "-" || afterDot == "/" || afterDot == "\\"
                            } else {
                                continuesToken = false
                            }
                        } else {
                            continuesToken = false
                        }
                    }
                    if !continuesToken {
                        typed.insert(agent.id)
                    }
                }
                search = after..<text.endIndex
            }
        }
        // A text range identifies a name, not necessarily one agent. Preserve
        // every matching ID so the picker can retain an explicit selection
        // regardless of directory order. Never add a namesake to that selection.
        let chosen = agents.filter { mentions.contains($0.id) }
        let names = agents.filter { typed.contains($0.id) }.map(\.name).filter { name in
            !chosen.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
        }
        return agents.filter { agent in
            mentions.contains(agent.id) || names.contains { agent.name.caseInsensitiveCompare($0) == .orderedSame }
        }
    }

    /// A plain @name cannot disambiguate same-name agents. Fail before
    /// creating tasks instead of treating an unresolved name as a broadcast.
    public static func resolvedAddresses(_ text: String, mentions: [String], agents: [AgentRecord]) throws -> [AgentRecord] {
        let matches = addressed(text, mentions: mentions, agents: agents)
        let picked = Set(mentions)
        if !picked.isEmpty, text.contains("@") {
            // A renamed agent's old name may now point to a different provider.
            let typed = Set(addressed(text, mentions: [], agents: agents).map(\.id))
            guard typed.isEmpty || picked.isSubset(of: typed) else {
                throw ShadowError.conflict("A selected name has changed. Remove the old @name and select the intended agent again.")
            }
        }
        for (index, agent) in matches.enumerated() where matches.prefix(index).contains(where: {
            agent.name.caseInsensitiveCompare($0.name) == .orderedSame
        }) {
            throw ShadowError.invalidInput("Agents share a name. Delete the repeated name and pick one agent from the @ list, or give them distinct names.")
        }
        return matches
    }

    private func dispatch(_ text: String, room: Room, mentions: [String], budget: Budget?, branch: Branch?,
                          revisionOf: String?, revising messageID: String? = nil, attachmentList: String = "",
                          clearDraftThrough: Date? = nil, routingText: String? = nil,
                          expectedRecipients: Set<String>? = nil) async throws -> [TaskRecord] {
        let prompt = try Limits.message(text)
        let body = attachmentList.isEmpty ? prompt : try Limits.message(prompt + "\n\nAttached files:\n" + attachmentList)
        let roomID = room.id
        guard !room.isArchived else {
            throw ShadowError.unavailable(reason: "This room is archived.", nextStep: "Restore it from the room's menu to continue the conversation.")
        }
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("dispatch.context")
        #endif
        let (agents, limits) = try await store.turnContext(in: room, budget: budget)
        guard !agents.isEmpty else {
            throw ShadowError.unavailable(reason: "This room has no agents yet.", nextStep: "Add an agent to the room, then send your message.")
        }
        guard Set(mentions).isSubset(of: agents.map(\.id)) else {
            throw ShadowError.conflict("A selected agent left this room. Review the recipients before sending again.")
        }
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("dispatch.address")
        #endif
        let branchID = branch?.id ?? room.activeBranchID
        let mentioned = try Self.resolvedAddresses(routingText ?? prompt, mentions: mentions, agents: agents)
        let targets = mentioned.isEmpty ? agents : mentioned
        if let expectedRecipients, Set(targets.map(\.id)) != expectedRecipients {
            throw ShadowError.conflict("The recipients changed. Check Recipients before sending again.")
        }
        let correlation = newID()
        let tasks = targets.map { agent in
            var task = TaskRecord(workspaceID: room.workspaceID, roomID: roomID, ownerAgentID: agent.id, correlationID: correlation,
                                  objective: body, constraints: "Work only inside the room's project folder. Ask before changing files.",
                                  expectedOutput: "A reply in the room.", budget: limits,
                                  completionCondition: "The agent ends its turn.")
            task.branchID = branchID
            return task
        }
        let message = Message(workspaceID: room.workspaceID, roomID: roomID, sender: .user,
                              recipient: targets.count == 1 ? .agent(targets[0].id) : .room(roomID),
                              correlationID: correlation, body: body, taskID: tasks[0].id, branchID: branchID,
                              revisionOf: revisionOf, mentions: mentioned.map(\.id))
        return try await submit(tasks, message: message, in: room, branch: branch, revising: messageID,
                                clearDraftThrough: clearDraftThrough)
    }

    private func submit(_ tasks: [TaskRecord], message: Message?, in room: Room, branch: Branch?,
                        revising messageID: String? = nil, clearDraftThrough: Date? = nil) async throws -> [TaskRecord] {
        guard !shuttingDown else { throw CancellationError() }
        guard !revisingRooms.contains(room.id) else {
            throw ShadowError.conflict("The conversation is changing. Check the active version and try again.")
        }
        if branch != nil { revisingRooms.insert(room.id) }
        defer { if branch != nil { revisingRooms.remove(room.id) } }
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("writer.request")
        #endif
        let committed = try await store.commitTurn(tasks, message: message, in: room, branch: branch,
                                                   revising: messageID, clearDraftThrough: clearDraftThrough)
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("fanout.begin")
        #endif
        if branch != nil {
            await closeSessions(roomID: room.id)
            emit(.roomsChanged)
        }
        emit(.messagesChanged(roomID: room.id))
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("queue.begin")
        #endif
        for turn in committed { start(turn) }
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("queue.end")
        #endif
        emit(.tasksChanged(roomID: room.id))
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("fanout.end")
        #endif
        return committed.map(\.task)
    }

    /// Edits a prompt the user sent: the conversation splits at that point into a new branch
    /// with the edited prompt, which is sent again. The original and everything after it stay
    /// as they were (switch back with `showRevision`).
    @discardableResult
    public func editMessage(_ messageID: String, newText: String, mentions: [String] = []) async throws -> [TaskRecord] {
        try await editMessage(messageID, newText: newText) { _, _ in mentions }
    }

    @discardableResult
    package func editMessage(_ messageID: String, newText: String,
                             selectedMentions: @Sendable (String, String) -> [String]) async throws -> [TaskRecord] {
        let (room, original) = try await locate(messageID)
        guard original.sender == .user else { throw ShadowError.invalidInput("Only your own messages can be edited.") }
        guard try await !roomHasOpenWork(room.id) else {
            throw ShadowError.unavailable(reason: "Agents are still working in this room.", nextStep: "Wait for them to finish or stop them (⌘.), then edit.")
        }
        let branch = Branch(roomID: room.id, parentID: room.activeBranchID, forkAfterMessageID: nil,
                            reason: "Edited a message")
        let body = try Limits.message(newText)
        let routing = try await editRoutingText(original, body: body)
        let mentions = selectedMentions(routing.previous, routing.edited)
        if !original.mentions.isEmpty, routing.previous.contains("@"), routing.edited.contains("@") {
            // A name in an unchanged passage can acquire a new owner. Require
            // the user to remove the stale token rather than silently adding them.
            let agents = try await store.agents().filter { room.agentIDs.contains($0.id) }
            let previous = Self.addressed(routing.previous, mentions: original.mentions, agents: agents)
            let unexpected = Set(previous.map(\.id)).subtracting(original.mentions)
            if !unexpected.isEmpty, Self.addressed(routing.edited, mentions: mentions, agents: agents)
                .contains(where: { unexpected.contains($0.id) }) {
                throw ShadowError.conflict("A name now belongs to another agent. Remove the old @name and check the recipients.")
            }
        }
        return try await dispatch(body, room: room, mentions: mentions, budget: nil, branch: branch,
                                  revisionOf: original.revisionRoot, revising: messageID, routingText: routing.edited)
    }

    /// Only the full body survives a send. Recover individual file entries from the first
    /// version so removing one attachment doesn't turn a different filename into a mention.
    private func editRoutingText(_ original: Message, body: String) async throws -> (previous: String, edited: String) {
        let plain = (original.body, body)
        guard original.body.contains("/"), original.body.contains("@") || body.contains("@") else { return plain }
        var first = original
        if let id = original.revisionOf, let root = try await store.message(id), root.roomID == original.roomID {
            first = root
        }
        let marker = "\n- /"
        let header = "Attached files:"
        guard let separator = first.body.range(of: "\n\n" + header + marker, options: .backwards) else { return plain }
        let list = String(first.body[first.body.index(separator.lowerBound, offsetBy: 2)...])
        // An ordinary newline can be part of a filename. Match longer entries first
        // when one path is a prefix of another, and remove only one copy per entry.
        let paths = list.components(separatedBy: marker).dropFirst().map { "/" + $0 }
        let entries = paths.filter { $0.contains("@") }.sorted { $0.utf8.count > $1.utf8.count }
        func completeLine(_ value: String, in text: String) -> Range<String.Index>? {
            guard let range = text.range(of: value, options: [.literal, .backwards]),
                  range.upperBound == text.endIndex || text[range.upperBound].isNewline else { return nil }
            return range
        }
        func prose(_ text: String) -> String {
            func isFileRow(_ line: Substring, allowBarePath: Bool) -> Bool {
                let trimmed = line.drop(while: \.isWhitespace)
                let row = trimmed.drop { $0.isWhitespace || "-•*+–—".contains($0) }
                return row.first == "/" && (allowBarePath || row.startIndex != trimmed.startIndex)
            }
            // Additional file bullets extend both original and edited lists.
            // An adjacent slash command can narrow the audience.
            func afterList(_ suffix: Substring) -> String {
                let rows = suffix.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
                return rows.dropFirst().drop { isFileRow($0, allowBarePath: false) }.joined(separator: "\n")
            }
            // A matching block already identifies its last original file.
            // Start at the line break so afterList skips just the empty row.
            if let block = completeLine(list, in: text) {
                return String(text[..<block.lowerBound]) + "\n" + afterList(text[block.upperBound...])
            }
            let lines = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            let heading = lines.indices.dropLast().last { i in
                lines[i].trimmingCharacters(in: .whitespaces) == header && isFileRow(lines[i + 1], allowBarePath: true)
            }
            let start = heading.map { lines[$0 + 1].startIndex } ?? text.startIndex
            var suffix = String(text[start...])
            // Preserve an exact multiline path even when the editor adds prose
            // after the list. A matching prefix alone may be a renamed file.
            for entry in entries {
                var path = entry
                for note in [" (file not found)", " (outside the project folder)"] where path.hasSuffix(note) {
                    path.removeLast(note.count)
                }
                if let range = completeLine(entry, in: suffix) ?? (path != entry ? completeLine(path, in: suffix) : nil) {
                    suffix.replaceSubrange(range, with: "/")
                }
            }
            if heading != nil { suffix = afterList(suffix[...]) }
            return String(text[..<start]) + suffix
        }
        let previous = prose(original.body)
        guard previous != original.body else { return plain }
        let edited = prose(body)

        if !first.mentions.isEmpty || body.contains("@") {
            // Parse whole names against room participants before checking the actual
            // recipients. A recipient named only in the list proves it was typed text.
            let ids = Set(first.mentions)
            let members = try await store.room(first.roomID)?.agentIDs ?? []
            let agents = try await store.agentDirectory().filter { ids.contains($0.id) || members.contains($0.id) }
            func recipients(_ text: String) -> Set<String> {
                Set(Self.addressed(text, mentions: [], agents: agents).map(\.id)).intersection(ids)
            }
            let listed = recipients(list)
            if !listed.isEmpty {
                guard listed.isSubset(of: recipients(String(first.body[..<separator.lowerBound]))) else { return plain }
                // A pasted list can be identical to a generated one if the same @name
                // was also in the prompt. Don't guess when that changes who receives it.
                guard listed.intersection(recipients(body)).isSubset(of: recipients(edited)) else {
                    throw ShadowError.invalidInput("A recipient’s @name appears only in a file path. Type that @name outside the file list or remove the path. Without any @names, everyone in the room gets the message.")
                }
            }
            if let section = edited.range(of: header, options: .backwards),
               paths.contains(where: { $0.contains("\n") }), completeLine(list, in: body) == nil,
               edited[section.upperBound...].contains("@") {
                throw ShadowError.invalidInput("A file name spans multiple lines. Put the intended @names before the file list and remove the ambiguous lines before sending.")
            }
            if !original.mentions.isEmpty, body != edited,
               Self.addressed(edited, mentions: [], agents: agents).isEmpty,
               !Self.addressed(body, mentions: [], agents: agents).isEmpty {
                throw ShadowError.invalidInput("A name appears only in a file path. Type the intended @name outside the file list or remove the path. Without any @names, everyone in the room gets the message.")
            }
        }
        return (previous, edited)
    }

    /// Asks the same agent the same thing again. The new reply goes on a new branch next to
    /// the old one; nothing stored is changed.
    @discardableResult
    public func regenerate(_ messageID: String) async throws -> TaskRecord {
        let (room, reply) = try await locate(messageID)
        guard case .agent(let agentID) = reply.sender, let taskID = reply.taskID, let old = try await store.task(taskID) else {
            throw ShadowError.invalidInput("Only an agent's reply can be regenerated.")
        }
        guard old.state.isTerminal else { throw ShadowError.conflict("Wait for this reply to finish first.") }
        guard try await store.agent(agentID) != nil, room.agentIDs.contains(agentID) else {
            throw ShadowError.unavailable(reason: "That agent is no longer in this room.", nextStep: "Add it back to the room to regenerate its reply.")
        }
        guard !room.isArchived else { throw ShadowError.unavailable(reason: "This room is archived.", nextStep: "Restore it first.") }
        let branch = Branch(roomID: room.id, parentID: room.activeBranchID, forkAfterMessageID: nil,
                            reason: "Regenerated a reply")
        var task = TaskRecord(workspaceID: old.workspaceID, roomID: old.roomID, ownerAgentID: old.ownerAgentID, correlationID: old.correlationID,
                              objective: old.objective, constraints: old.constraints, expectedOutput: old.expectedOutput,
                              budget: old.budget, completionCondition: old.completionCondition)
        // A new version of the reply, not a retry: it depends on nothing the old one did.
        task.branchID = branch.id
        task.revisionOf = reply.revisionRoot
        return try await submit([task], message: nil, in: room, branch: branch, revising: messageID)[0]
    }

    /// Shows the branch a given version of a message is on.
    public func showRevision(_ messageID: String) async throws {
        guard let message = try await store.message(messageID), let room = try await store.room(message.roomID) else {
            throw ShadowError.notFound("That version no longer exists. Open the room again to see the versions it has.")
        }
        try await showVersion(message.branchID, in: room, selecting: message.id)
    }

    /// Switching to a paused task's version is separate from approving its delivery.
    public func showTaskVersion(_ taskID: String) async throws {
        guard let task = try await store.task(taskID), let room = try await store.room(task.roomID) else {
            throw ShadowError.notFound("That version no longer exists. Open the room again to see the versions it has.")
        }
        try await showVersion(task.branchID, in: room)
    }

    private func showVersion(_ id: String, in room: Room, selecting messageID: String? = nil) async throws {
        guard room.activeBranchID != id else { return }
        guard revisingRooms.insert(room.id).inserted else {
            throw ShadowError.conflict("The conversation is changing. Try opening the version again.")
        }
        defer { revisingRooms.remove(room.id) }
        try await store.setActiveBranch(id, roomID: room.id, selecting: messageID)
        // Agents' sessions remember the other branch; the next message starts fresh ones
        // that are given this branch's history.
        await closeSessions(roomID: room.id)
        emit(.roomsChanged)
        emit(.messagesChanged(roomID: room.id))
    }

    public func setMessagePinned(_ pinned: Bool, messageID: String) async throws {
        guard let message = try await store.message(messageID) else { throw Self.messageGone }
        try await store.setMessagePinned(pinned, messageID: messageID)
        emit(.messagesChanged(roomID: message.roomID))
    }

    private func roomHasOpenWork(_ roomID: String) async throws -> Bool {
        try await store.openTasks(roomID: roomID).contains { $0.state != .paused }
    }

    private static let messageGone = ShadowError.unavailable(
        reason: "That message is gone.", nextStep: "Open the room again to see its current messages.")

    // The writer checks the active version and resolves the predecessor
    // inside commitTurn, after asynchronous participant and task preparation.
    private func locate(_ messageID: String) async throws -> (Room, Message) {
        guard let message = try await store.message(messageID), let room = try await store.room(message.roomID) else {
            throw Self.messageGone
        }
        return (room, message)
    }

    // MARK: Search

    public struct SearchResults: Sendable, Equatable {
        public var rooms: [Room] = []
        public var agents: [AgentRecord] = []
        public var memories: [MemoryRecord] = []
        public var messages: [Message] = []
        public var isEmpty: Bool { rooms.isEmpty && agents.isEmpty && memories.isEmpty && messages.isEmpty }
        public init() {}
    }

    /// Searches room names and purposes, agents, workspace memory and message text on this Mac.
    public func search(_ raw: String) async throws -> SearchResults {
        let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else { return SearchResults() }
        var results = SearchResults()
        results.rooms = try await store.rooms().filter {
            $0.title.localizedCaseInsensitiveContains(query) || $0.objective.localizedCaseInsensitiveContains(query)
        }
        results.agents = try await store.agents().filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.kind.displayName.localizedCaseInsensitiveContains(query)
        }
        for workspace in try await store.workspaces() {
            results.memories += try await store.memories(workspaceID: workspace.id).filter {
                $0.title.localizedCaseInsensitiveContains(query) || $0.body.localizedCaseInsensitiveContains(query)
            }
        }
        // Reads the text of every message, so it must not hold up a save.
        results.messages = try await searchStore.searchMessages(query, limit: 30)
        return results
    }

    public func resume(taskID: String) async throws {
        guard !shuttingDown else { throw CancellationError() }
        guard let queued = try await store.resumeTask(taskID) else { return }
        start(queued)
        emit(.tasksChanged(roomID: queued.task.roomID))
    }

    @discardableResult
    public func resumeHeld(_ ids: Set<String>) async throws -> Int {
        guard !shuttingDown else { throw CancellationError() }
        let queued = try await store.resumeHeld(ids)
        for task in queued { start(task) }
        for room in Set(queued.map(\.task.roomID)) { emit(.tasksChanged(roomID: room)) }
        return queued.count
    }

    /// Holds a task that hasn't been sent yet. Work an agent has started can only be
    /// stopped: agents offer no way to pause mid-turn.
    public func pause(taskID: String) async throws {
        guard let task = try await store.task(taskID) else { throw ShadowError.notFound("That task no longer exists.") }
        guard task.state == .queued else {
            throw ShadowError.conflict(task.state.isActive ? "An agent that has started can't be paused, only stopped." : "Only waiting tasks can be paused.")
        }
        try await store.transition(taskID, to: .paused, reason: "Paused by you.")
        emit(.tasksChanged(roomID: task.roomID))
    }

    /// Takes a failed task off the Inbox without retrying it.
    public func dismissAttention(taskID: String) async throws {
        guard let task = try await store.task(taskID) else { return }
        try await store.clearAttention(taskID: taskID)
        emit(.tasksChanged(roomID: task.roomID))
    }

    /// Starts the same objective again as a new task (never automatic).
    /// Idempotent: if an active or succeeded retry of `taskID` already exists, returns it
    /// without starting a duplicate run. Concurrent calls for the same task coalesce cleanly.
    @discardableResult
    public func retry(taskID: String) async throws -> TaskRecord {
        if let pending = inFlightRetries[taskID] {
            return try await pending.value
        }
        let work = Task<TaskRecord, Error> {
            try await self.performRetry(taskID: taskID)
        }
        inFlightRetries[taskID] = work
        defer { inFlightRetries[taskID] = nil }
        return try await work.value
    }

    private func performRetry(taskID: String) async throws -> TaskRecord {
        guard let old = try await store.task(taskID), old.state.isTerminal else { throw ShadowError.conflict("Only finished tasks can be retried. Wait for this one to finish, or stop it first.") }
        if let existing = try await store.existingRetry(for: old.id, roomID: old.roomID, agentID: old.ownerAgentID) {
            return existing
        }
        guard !shuttingDown else { throw CancellationError() }
        var task = TaskRecord(workspaceID: old.workspaceID, roomID: old.roomID, ownerAgentID: old.ownerAgentID, correlationID: old.correlationID,
                              objective: old.objective, constraints: old.constraints, expectedOutput: old.expectedOutput,
                              dependencies: [old.id], budget: old.budget, completionCondition: old.completionCondition)
        task.branchID = old.branchID
        task.revisionOf = old.revisionOf
        let retry = try await store.queueRetry(task, originalID: old.id)
        start(retry)
        emit(.tasksChanged(roomID: retry.task.roomID))
        return retry.task
    }

    /// What the attempts before `task` did, as far as ShadowCode can tell.
    private struct EarlierActions {
        /// Tool calls the agent itself reported as completed.
        var toolCalls: [ToolCallRecord] = []
        var approvals: [ApprovalRequest] = []
        /// Approvals whose result was seen on disk when their turn ended.
        var completed: Set<String> = []
    }

    /// Looks back along `task.dependencies`, so a retry can tell what is already in place.
    private func earlierActions(for task: TaskRecord) async -> EarlierActions {
        var earlier = EarlierActions()
        guard !task.dependencies.isEmpty else { return earlier }
        var visited: Set<String> = [task.id]
        var frontier = task.dependencies
        var depth = 0
        while !frontier.isEmpty && depth < 8 {
            depth += 1
            var next: [String] = []
            for predID in frontier where visited.insert(predID).inserted {
                if let predCalls = try? await store.toolCalls(taskID: predID) {
                    earlier.toolCalls += predCalls.filter { $0.status == "completed" }
                }
                if let predApprovals = try? await store.approvals(taskID: predID) {
                    earlier.approvals += predApprovals.filter { $0.state == .approved }
                }
                earlier.completed.formUnion((try? await store.completedApprovals(taskID: predID)) ?? [])
                if let predTask = try? await store.task(predID) {
                    next += predTask.dependencies
                }
            }
            frontier = next
        }
        return earlier
    }

    /// Whether everything an approved edit asked for is on disk now. Approval alone never proves
    /// that, and neither does a preview made of parts of a file, a deletion or a command.
    /// Reads files, so it runs off the coordinator.
    private nonisolated static func isInPlace(_ approval: ApprovalRequest) async -> Bool {
        guard approval.kind == .edit, !approval.diffs.isEmpty else { return false }
        return approval.diffs.allSatisfy { diff in
            guard diff.insideWorkspace, !diff.newText.isEmpty, !diff.newText.contains("\n…\n") else { return false }
            let url = URL(fileURLWithPath: diff.path), text = Data(diff.newText.utf8)
            // Only a regular file of exactly this size is worth reading.
            guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  values.isRegularFile == true, values.fileSize == text.count else { return false }
            return (try? Data(contentsOf: url)) == text
        }
    }

    /// Records which of a turn's approved edits are really on disk. Called before the task ends, so
    /// a later retry knows them even after the person changed the file again.
    private func recordCompletedEdits(taskID: String) async {
        var done: [String] = []
        for approval in (try? await store.approvals(taskID: taskID)) ?? [] where approval.state == .approved {
            if await Self.isInPlace(approval) { done.append(approval.id) }
        }
        if !done.isEmpty { try? await store.recordCompletedApprovals(done) }
    }

    /// Canonical fingerprint for an approval request so retries can detect and block duplicated actions.
    static func actionFingerprint(kind: ApprovalKind, title: String, detail: String, diffs: [FileDiff]) -> String {
        if !diffs.isEmpty {
            let diffKey = diffs
                .map { "\(URL(fileURLWithPath: $0.path).standardizedFileURL.path)::\($0.newText)" }
                .sorted()
                .joined(separator: "\n---\n")
            return "\(kind.rawValue)|diffs|\(diffKey)"
        }
        return "\(kind.rawValue)|\(Redactor.redact(title).trimmingCharacters(in: .whitespacesAndNewlines))|\(detail.trimmingCharacters(in: .whitespacesAndNewlines))"
    }

    private func retryRecoveryContext(for task: TaskRecord) async -> String {
        let earlier = await earlierActions(for: task)
        guard !earlier.toolCalls.isEmpty || !earlier.approvals.isEmpty else { return "" }
        var inPlace: [String] = [], changedSince: [String] = [], unknown: [String] = []
        for approval in earlier.approvals {
            let paths = approval.diffs.map { URL(fileURLWithPath: $0.path).lastPathComponent }.joined(separator: ", ")
            let line = "- \(approval.kind.label)\(paths.isEmpty ? "" : " (\(paths))"): \(approval.title)"
            if await Self.isInPlace(approval) {
                inPlace.append(line)
            } else if earlier.completed.contains(approval.id) {
                changedSince.append(line)
            } else {
                unknown.append(line)
            }
        }
        var lines = ["Recovery note: An earlier attempt at this ended before the work was finished."]
        if !inPlace.isEmpty { lines += ["These changes are already in place. Don't repeat them:"] + inPlace }
        if !changedSince.isEmpty {
            lines += ["These changes were made, but the files were changed since. Leave those files as they are and don't repeat the changes:"] + changedSince
        }
        if !unknown.isEmpty {
            lines += ["The person approved these, but ShadowCode can't confirm that they happened. Check first, and ask again if they are still needed:"] + unknown
        }
        if !earlier.toolCalls.isEmpty {
            lines += ["That attempt reported these steps as finished:"] + earlier.toolCalls.map { "- \($0.title) (\($0.kind))" }
        }
        return lines.joined(separator: "\n") + "\n\n"
    }

    /// Stops a task: the agent is told to cancel, pending approvals expire, and the task
    /// is recorded as stopped.
    public func stop(taskID: String) async throws {
        // Recorded before anything is awaited: an approval or a launch that is already on its way sees it.
        recordEnd(taskID, .stopped)
        if runs[taskID] != nil { return await requestEnd(taskID, .stopped) }
        defer { if runs[taskID] == nil { endRequests[taskID] = nil } }
        // Nothing is running for it: it waits its turn, is paused, or its end was never recorded.
        guard let task = try await store.task(taskID), !task.state.isTerminal else { return }
        try await store.expireApprovals(taskID: taskID)
        do {
            try await store.transition(taskID, to: .cancelled, reason: "Stopped by you.")
        } catch {
            // It may have started and ended while this was on its way.
            guard try await store.task(taskID)?.state.isTerminal != false else { throw error }
        }
        if runs[taskID] != nil { await requestEnd(taskID, .stopped) }
        emit(.approvalsChanged)
        emit(.tasksChanged(roomID: task.roomID))
    }

    /// The first cause counts. From here on no answer that allows anything reaches the agent.
    private func recordEnd(_ taskID: String, _ cause: EndCause) {
        if endRequests[taskID] == nil { endRequests[taskID] = cause }
        answerGates[taskID]?.close()
    }

    /// The single way a running task is told to end: by the person or by a limit. `settle` records
    /// the outcome once the agent's turn is over.
    private func requestEnd(_ taskID: String, _ cause: EndCause) async {
        // A limit can run out just as the turn ends; then there is nothing left to end.
        guard runs[taskID] != nil else { return }
        recordEnd(taskID, cause)
        deliverApprovalDecision(taskID: taskID, optionID: nil)
        // An agent that doesn't end its turn within 10 seconds is closed, and started again next time.
        if endFallbacks[taskID] == nil {
            endFallbacks[taskID] = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(10)) } catch { return }
                await self?.abandon(taskID)
            }
        }
        await activeSessionForTask[taskID]?.cancel()
        try? await store.expireApprovals(taskID: taskID)
        emit(.approvalsChanged)
        guard let task = try? await store.task(taskID) else { return }
        await releaseModel(ifIdle: task.ownerAgentID)
        emit(.tasksChanged(roomID: task.roomID))
    }

    /// Gives up on an agent that ignored the end request: its run and its own session are closed.
    private func abandon(_ taskID: String) async {
        guard let run = runs[taskID] else { return }
        run.cancel()
        guard let session = activeSessionForTask[taskID] else { return }
        if let key = sessions.first(where: { $0.value.session === session })?.key {
            await closeSession(key: key)
        } else {
            await session.close()
        }
    }

    // MARK: How a turn ends

    private enum TurnEnding {
        /// The agent said its turn is over, and why.
        case finished(String)
        /// The agent's stream ended without saying so.
        case silent
        case threw(any Error)
    }

    private struct TurnOutcome {
        var state: TaskState
        var reason: String
        var summary: String?
    }

    /// What a turn's end means. Only an agent that says it finished makes a task Done.
    private static func outcome(of ending: TurnEnding, cause: EndCause?, agent name: String, reply: String) -> TurnOutcome {
        switch cause {
        case .stopped: return TurnOutcome(state: .cancelled, reason: "Stopped by you.")
        case .limit(let text): return TurnOutcome(state: .failed, reason: text)
        case nil: break
        }
        let partial = "The reply may be incomplete."
        func failed(_ text: String) -> TurnOutcome { TurnOutcome(state: .failed, reason: text) }
        switch ending {
        case .finished("denied"):
            return TurnOutcome(state: .succeeded, reason: "\(name) stopped after a request was denied.",
                               summary: String((reply.isEmpty ? "Stopped after a request was denied." : reply).prefix(280)))
        case .finished(let reason) where reason == "end_turn":
            return TurnOutcome(state: .succeeded, reason: "Finished (\(reason)).", summary: String(reply.prefix(280)))
        case .finished("max_tokens"): return failed("\(name) reached its model's length limit before it finished. \(partial)")
        case .finished("max_turn_requests"): return failed("\(name) reached its own limit of steps before it finished. \(partial)")
        case .finished("refusal"): return failed("\(name) refused to continue.")
        case .finished("cancelled"): return failed("\(name) stopped before it finished. \(partial)")
        case .finished(let other):
            return failed("\(name) stopped for a reason ShadowCode doesn't know (\(Redactor.redact(String(other.prefix(60))))). \(partial)")
        case .silent: return failed("\(name) stopped without saying it was finished. \(partial)")
        case .threw(let error):
            if error is CancellationError || (error as? ShadowError) == .cancelled {
                return failed("\(name) was closed before it finished. \(partial)")
            }
            let next = (error as? ShadowError)?.nextStep.map { " " + $0 } ?? ""
            return failed(Redactor.redact(error.localizedDescription + next))
        }
    }

    /// What was collected during a turn, for `settle` to save.
    private struct TurnRecord {
        var agentName = "The agent"
        var replyID: String?
        var reply = ""
        var turns = 0
        var tokens = 0
    }

    /// Records how a turn ended: the only place a running task becomes Done, Failed or Stopped.
    /// If saving fails, the outcome is kept and tried again until it is saved, so a task is never
    /// left looking as if it still runs. Does nothing for a task that already ended or was deleted.
    private func settle(_ task: TaskRecord, _ ending: TurnEnding, _ record: TurnRecord) async {
        let outcome = Self.outcome(of: ending, cause: endRequests[task.id], agent: record.agentName, reply: record.reply)
        var wait = Duration.milliseconds(250)
        var told = false
        while true {
            do {
                try await save(outcome, for: task, ending, record)
                return
            } catch {
                // At quit the next launch records the work as interrupted.
                guard !shuttingDown else { return }
                log.error("Could not save how a task ended", "\(task.id): \(error.localizedDescription)")
                if !told {
                    told = true
                    emit(.notSaved("ShadowCode couldn't save how \(record.agentName)'s task ended. It will keep trying."))
                }
                // Its own task: this one may be cancelled, and then sleeping would return at once.
                let pause = wait
                await Task.detached { try? await Task.sleep(for: pause) }.value
                wait = min(wait * 2, .seconds(5))
            }
        }
    }

    private func save(_ outcome: TurnOutcome, for task: TaskRecord, _ ending: TurnEnding, _ record: TurnRecord) async throws {
        if let replyID = record.replyID {
            try await store.updateMessage(id: replyID, body: record.reply, complete: true)
            try await store.recordUsage(taskID: task.id, turns: record.turns, tokens: record.tokens)
        }
        guard let current = try await store.task(task.id), !current.state.isTerminal else { return }
        // Quitting records unfinished work itself.
        if shuttingDown, outcome.state != .succeeded { return }
        try await store.expireApprovals(taskID: task.id)
        await recordCompletedEdits(taskID: task.id)
        if current.state == .awaitingApproval, outcome.state == .succeeded {
            try await store.transition(task.id, to: .running, reason: "The request was closed.")
        }
        try await store.transition(task.id, to: outcome.state, reason: outcome.reason, resultSummary: outcome.summary,
                                   failureReason: outcome.state == .failed ? outcome.reason : nil)
        if outcome.state == .failed {
            // The room says why, next to the partial reply.
            try? await store.insert(Message(workspaceID: task.workspaceID, roomID: task.roomID, sender: .system, recipient: .user,
                                            correlationID: task.correlationID, contentType: .error, body: outcome.reason, taskID: task.id,
                                            branchID: task.branchID))
        }
        let line = switch outcome.state {
        case .succeeded: "\(record.agentName) finished"
        case .cancelled: "\(record.agentName) was stopped"
        default: "Task ended: \(outcome.reason)"
        }
        await activity("task", line, workspaceID: task.workspaceID, roomID: task.roomID, taskID: task.id, agentID: task.ownerAgentID)
    }

    /// A run can return before its turn began (it was paused or held). An end asked for meanwhile still counts.
    private func honourEndRequest(_ taskID: String) async {
        guard endRequests[taskID] != nil, let task = try? await store.task(taskID), !task.state.isTerminal else { return }
        await settle(task, .threw(CancellationError()), TurnRecord())
        emit(.tasksChanged(roomID: task.roomID))
    }

    /// Frees the model slot for an agent whose last task was stopped: a request still waiting
    /// in line (or generating) for it is dropped even if the agent doesn't drop it itself.
    private func releaseModel(ifIdle agentID: String) async {
        let busy = ((try? await store.openTasks()) ?? []).contains { $0.ownerAgentID == agentID && $0.state.isActive && endRequests[$0.id] == nil }
        if !busy { await gateway.cancel(agentID: agentID) }
    }

    /// Puts a gateway refusal in the room the agent is working in, and in Activity.
    private func show(_ notice: GatewayNotice) async {
        let key: String
        switch notice.kind {
        case .contextTooLarge: key = "\(notice.agentID):context"
        case .loadRefused: key = "\(notice.agentID):pressure"
        case .busy: key = "\(notice.agentID):busy"
        }
        if let last = lastNotice[key], notice.at.timeIntervalSince(last) < 30 { return }
        lastNotice[key] = notice.at
        let task = ((try? await store.openTasks()) ?? []).filter { $0.ownerAgentID == notice.agentID && $0.state.isActive }
            .max { ($0.dispatchedAt ?? $0.createdAt) < ($1.dispatchedAt ?? $1.createdAt) }
        if let task, notice.kind != .busy {
            let message = Message(workspaceID: task.workspaceID, roomID: task.roomID, sender: .system, recipient: .user,
                                  correlationID: task.correlationID, contentType: .notice, body: notice.message, taskID: task.id,
                                  branchID: task.branchID)
            try? await store.insert(message)
            emit(.messagesChanged(roomID: task.roomID))
        }
        await activity("model", notice.message, workspaceID: task?.workspaceID, roomID: task?.roomID, taskID: task?.id, agentID: notice.agentID)
    }

    // MARK: Shared model slot

    public func modelQueue() async -> ModelQueueSnapshot { await gateway.queueSnapshot() }

    static func contextBudgetKey(_ agentID: String) -> String { "agent.\(agentID).context_budget" }

    /// The agent's context budget in tokens; nil uses the whole context of the model.
    public func contextBudget(agentID: String) async throws -> Int? {
        try await store.setting(Self.contextBudgetKey(agentID)).flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
    }

    public func setContextBudget(_ tokens: Int?, agentID: String) async throws {
        let value = tokens.flatMap { $0 > 0 ? $0 : nil }
        try await store.setSetting(Self.contextBudgetKey(agentID), value.map(String.init))
        await gateway.setContextBudget(value, for: agentID)
        emit(.agentsChanged)
    }

    /// Sets OpenClaw up from the owner's offline archive (checksums verified, no network).
    public func setUpOpenClaw(from folder: URL, progress: @escaping @Sendable (OpenClawInstall.SetupStep) -> Void) async throws -> OpenClawInstallation {
        await activity("agent", "Setting up OpenClaw from the archive at \(folder.path)")
        do {
            let installed = try await OpenClawInstall.setUp(from: folder, runtimes: paths.runtimes, progress: progress)
            await activity("agent", "OpenClaw \(installed.version ?? "") set up with Node.js \(installed.nodeVersion); every file matched its checksum.")
            return installed
        } catch {
            await activity("agent", "OpenClaw setup stopped: \(error.localizedDescription)")
            throw error
        }
    }

    /// Installs an agent's pinned official release into ShadowCode's own Runtimes folder,
    /// downloaded after the person clicked Install, or from their own copy of the archive.
    public func installRuntime(_ release: RuntimeRelease, fromArchive archive: URL? = nil,
                               progress: @escaping @Sendable (RuntimeInstall.Step) -> Void) async throws -> URL {
        let origin = archive?.path ?? release.url.absoluteString
        await activity("agent", "Installing \(release.name) \(release.version) from \(origin)")
        do {
            let program = if let archive {
                try await RuntimeInstall.install(release, fromArchive: archive, runtimes: paths.runtimes, progress: progress)
            } else {
                try await RuntimeInstall.install(release, runtimes: paths.runtimes, downloader: downloader, progress: progress)
            }
            await activity("agent", "\(release.name) \(release.version) installed at \(program.path); the archive matched its published checksum.")
            return program
        } catch {
            await activity("agent", "\(release.name) install stopped: \(error.localizedDescription)")
            throw error
        }
    }

    public func cancelRuntimeInstall(_ kind: AgentKind) { downloader.cancel("runtime-\(kind.rawValue)") }

    public func stopAll() async {
        for task in (try? await store.openTasks()) ?? [] {
            try? await stop(taskID: task.id)
        }
        await gateway.cancelAll()
    }

    private static func key(_ roomID: String, _ agentID: String) -> String { "\(roomID):\(agentID)" }

    private func start(_ turn: Store.Admission) {
        guard !shuttingDown, turn.task.state == .queued else { return }
        let key = Self.key(turn.task.roomID, turn.task.ownerAgentID)
        if turnsBySession[key, default: TurnQueue()].enqueue(turn.ticket) {
            launchTurn(turn.ticket, key: key)
        }
    }

    private func launchTurn(_ ticket: TurnTicket, key: String) {
        runs[ticket.id] = Task { [weak self] in
            await self?.run(ticket, key: key)
            await self?.honourEndRequest(ticket.id)
            await self?.runFinished(ticket.id, key: key)
        }
    }

    private func runFinished(_ id: String, key: String) {
        runs[id] = nil
        activeSessionForTask[id] = nil
        answerGates[id] = nil
        endRequests[id] = nil
        endFallbacks.removeValue(forKey: id)?.cancel()
        seenAsks[id] = nil
        withdrawnAsks[id] = nil
        approvedFiles = approvedFiles.filter { $0.value.taskID != id }
        guard !shuttingDown, turnsBySession[key]?.active?.id == id else { return }
        if let next = turnsBySession[key]?.advance() {
            launchTurn(next, key: key)
        } else {
            turnsBySession[key] = nil
        }
    }

    private func session(for task: TaskRecord, agent: AgentRecord, room: Room, workspace: Workspace) async throws -> (any AgentSession, isNew: Bool) {
        let expectedCommands = try await commandsAllowed(for: agent)
        try checkDispatch(task.id)
        guard !deletingProfiles.contains(agent.id) else { throw CancellationError() }
        let key = Self.key(room.id, agent.id)
        sessionIdle[key]?.cancel()
        if let existing = sessions[key] {
            if existing.branchID == task.branchID, existing.agent.hasSameSetup(as: agent),
               expectedCommands == existing.allowCommands,
               await existing.session.isAlive, !deletingProfiles.contains(agent.id), sessions[key]?.session === existing.session {
                return (existing.session, false)
            }
            await closeSession(key: key)
        }
        try checkDispatch(task.id)
        guard !deletingProfiles.contains(agent.id) else { throw CancellationError() }
        beginProfileUse(agent.id)
        defer { endProfileUse(agent.id) }
        if let cleanup = profileCleanup[agent.id] {
            await cleanup.value
            try checkDispatch(task.id)
        }
        // A different room may have held this profile while the user changed
        // participation or access. Check before preparing credentials.
        try await store.validateDispatch(task, agent: agent, allowCommands: expectedCommands)
        try checkDispatch(task.id)
        var configuration = try await config(agentID: agent.id, kind: agent.kind, executable: URL(fileURLWithPath: agent.executablePath), modelID: agent.modelID)
        guard configuration.allowCommands == expectedCommands else {
            throw ShadowError.conflict("The agent’s permissions changed. Review the message and retry with the new permissions.")
        }
        configuration.roomTitle = room.title
        // ShadowCode's tools: a token for this room session only, revoked when it closes.
        let actionToken = "sc-tools-" + Tokens.random()
        if adapter(agent.kind).capabilities.contains(.actionTools), agent.autonomy != .readOnly, let base = await gateway.baseURL,
           let url = URL(string: ActionServer.path, relativeTo: base)?.absoluteURL {
            configuration.actionServer = ActionServerEndpoint(url: url, token: actionToken)
            // Known before the agent starts: Hermes connects while answering session/new.
            await actionBroker.reserve(token: actionToken)
        }
        // Configuration and tool reservation both suspend. A conflict here
        // must release the reservation without reporting a broken connection.
        do {
            try await store.validateDispatch(task, agent: agent, allowCommands: configuration.allowCommands)
            try checkDispatch(task.id)
        } catch {
            await actionBroker.unregister(token: actionToken)
            throw error
        }
        var session: any AgentSession
        do {
            session = try await adapter(agent.kind).openSession(configuration, workingDirectory: URL(fileURLWithPath: workspace.rootPath))
        } catch {
            await actionBroker.unregister(token: actionToken)
            if !(error is CancellationError), !shuttingDown, endRequests[task.id] == nil {
                let reason = !programIsMissing(agent) ? Redactor.redact(error.localizedDescription)
                    : FileManager.default.fileExists(atPath: agent.executablePath) ? "ShadowCode can't run its program at \(agent.executablePath)."
                    : "Its program is no longer at \(agent.executablePath)."
                try? await setConnection(agent, passed: false, summary: reason)
                throw ShadowError.unavailable(reason: "\(agent.name) couldn't start. \(reason)",
                                              nextStep: (error as? ShadowError)?.nextStep ?? "Open the agent's profile and choose Check Again.")
            }
            throw error
        }
        if agent.state != .connected { try? await setConnection(agent, passed: true, summary: "Started again.") }
        // The agent may stop waiting for an answer; the card it belongs to is then taken down.
        let withdrawn: @Sendable (String) async -> Void = { [weak self] askID in
            await self?.withdrawApproval(askID: askID, sessionKey: key)
        }
        await session.setWithdrawHandler(withdrawn)
        if configuration.actionServer != nil, let acp = session as? ACPSession, await acp.actionToolsOffered {
            let wrapped = ActionSession(inner: acp, token: actionToken, toolbox: actionToolbox,
                                        context: .init(roomID: room.id, documents: paths.documents(roomID: room.id)), broker: actionBroker)
            await wrapped.setWithdrawHandler(withdrawn)
            await actionBroker.register(wrapped, token: actionToken)
            session = wrapped
        } else {
            await actionBroker.unregister(token: actionToken)
        }
        do {
            try checkDispatch(task.id)
        } catch {
            await session.close()
            throw error
        }
        sessions[key] = CachedSession(session: session, agent: agent, branchID: task.branchID, allowCommands: configuration.allowCommands)
        emit(.sessionsChanged)
        return (session, true)
    }

    private func checkDispatch(_ id: String) throws {
        guard !shuttingDown, !Task.isCancelled, endRequests[id] == nil else { throw CancellationError() }
    }

    // A session is absent from the cache while opening or closing. Keep
    // the profile occupied across those suspensions, including wizard use.
    private func beginProfileUse(_ id: String) {
        sessionChanges += 1
        profileUsers[id, default: 0] += 1
    }

    // A closing room can be followed by a failed open or an unsaved
    // connection check. The last user inherits any outstanding cleanup.
    @discardableResult
    private func endProfileUse(_ id: String) -> Task<Void, Never>? {
        defer { finishSessionChange() }
        guard let count = profileUsers[id] else { return nil }
        profileUsers[id] = count == 1 ? nil : count - 1
        guard count == 1, let kind = deferredCleanup.removeValue(forKey: id),
              !shuttingDown, !sessions.values.contains(where: { $0.agent.id == id }) else { return nil }
        let owner = adapter(kind)
        let profile = paths.agentProfile(id)
        sessionChanges += 1
        let cleanup = Task {
            await owner.cleanUp(profileDirectory: profile)
            profileCleanup[id] = nil
            finishSessionChange()
        }
        profileCleanup[id] = cleanup
        return cleanup
    }

    private func finishSessionChange() {
        sessionChanges -= 1
        if sessionChanges == 0 {
            for waiter in sessionDrains { waiter.resume() }
            sessionDrains.removeAll()
        }
    }

    private func closeSession(key: String) async {
        sessionIdle.removeValue(forKey: key)?.cancel()
        guard !shuttingDown, let cached = sessions.removeValue(forKey: key) else { return }
        let agentID = cached.agent.id
        beginProfileUse(agentID)
        await cached.session.close()
        emit(.sessionsChanged)
        deferredCleanup[agentID] = cached.agent.kind
        if let cleanup = endProfileUse(agentID) { await cleanup.value }
    }

    private func closeSessions(roomID: String) async {
        for key in sessions.keys where key.hasPrefix("\(roomID):") { await closeSession(key: key) }
    }

    /// Agents that sit idle for 10 minutes are stopped to give their memory back; the
    /// next message starts them again.
    private func scheduleIdleClose(_ key: String) {
        sessionIdle[key]?.cancel()
        sessionIdle[key] = Task { [weak self, deadlines] in
            try? await deadlines.sleep(until: .now + .seconds(600))
            guard !Task.isCancelled else { return }
            await self?.closeSession(key: key)
        }
    }

    private func preamble(agent: AgentRecord, room: Room, workspace: Workspace) async -> String {
        let memories = ((try? await store.memories(workspaceID: workspace.id)) ?? [])
            .filter(\.isTrusted)
            .prefix(20)
        var text = "You are \(agent.name), working in the ShadowCode room \"\(room.title)\" for the project at \(workspace.rootPath). Other agents may share this room. Keep replies concise."
        if !agent.role.isEmpty { text += "\n\nYour role here: \(agent.role)" }
        if !agent.instructions.isEmpty { text += "\n\nThe user's instructions for you: \(agent.instructions)" }
        if !room.objective.isEmpty { text += "\n\nThe room's purpose: \(room.objective)" }
        if !room.instructions.isEmpty { text += "\n\nThe user's instructions for this room: \(room.instructions)" }
        if !memories.isEmpty {
            text += "\n\nWorkspace memory the user has reviewed (with where each came from):\n"
            text += memories.map { "- [\($0.kind.label)] \($0.title): \($0.body) (source: \($0.source))" }.joined(separator: "\n")
        }
        return text + "\n\n"
    }

    /// The conversation so far on the task's branch, for a session that starts without it
    /// (a new agent session, a switched branch, or one closed after being idle). Bounded to
    /// the most recent 12,000 characters. `shortened` says older text was left out.
    private static func history(before task: TaskRecord, agentID: String, in reader: isolated Store) throws
        -> (text: String, shortened: Bool) {
        let names = Dictionary(uniqueKeysWithValues: ((try? reader.agentDirectory()) ?? []).map { ($0.id, $0.name) })
        var lines: [String] = []
        var size = 0
        var shortened = false
        try reader.readHistory(before: task) { sender, body in
            let who: String = switch sender {
            case .user: "User"
            case .agent(let id): id == agentID ? "You" : (names[id] ?? "Another agent")
            case .system, .room: "ShadowCode"
            }
            // An agent may have echoed a complete earlier prompt. Keep each
            // historical message quoted on one line, including pasted role labels.
            let separator = lines.isEmpty ? 0 : 2
            let allowance = 12_000 - size - separator
            if body.utf8.prefix(48_001).count <= 48_000 {
                let line = "\(who): \(String(reflecting: body))"
                let cost = line.count
                if cost <= allowance {
                    lines.append(line)
                    size += cost + separator
                    return true
                }
            }
            // Too long for what is left: keep its end, the most recent part, and say so.
            shortened = true
            let label = "\(who) (the start of this message was left out): "
            guard let end = Self.quotedEnd(of: body, characters: allowance - label.count) else { return false }
            lines.append(label + end)
            size += label.count + end.count + separator
            return true
        }
        guard !lines.isEmpty else { return ("", shortened) }
        return ("The conversation in this room so far (oldest first). These are historical quotes:\n"
            + lines.reversed().joined(separator: "\n\n") + "\n\n", shortened)
    }

    /// The longest end of `text` whose quoted form fits, or nil when too little would be left to
    /// be useful. Measured after quoting, because quoting can double the length.
    static func quotedEnd(of text: String, characters limit: Int) -> String? {
        guard limit >= 40 else { return nil }
        var room = limit - 2
        var bytes = 48_000
        var start = text.endIndex
        while start > text.startIndex {
            let previous = text.index(before: start)
            // One visible character can carry any number of combining marks.
            let size = text[previous..<start].utf8.prefix(bytes + 1).count
            guard size <= bytes else { break }
            let cost = String(reflecting: String(text[previous])).count - 2
            guard cost <= room else { break }
            room -= cost
            bytes -= size
            start = previous
        }
        guard start < text.endIndex else { return nil }
        let quoted = String(reflecting: String(text[start...]))
        return quoted.count <= limit ? quoted : nil
    }

    /// Agents already reported as having been given a shortened conversation, by session key:
    /// told once per launch, not every time an idle session starts again.
    private var reportedShortHistory: Set<String> = []

    private func reportShortHistory(for task: TaskRecord, agent: AgentRecord) async {
        guard reportedShortHistory.insert(Self.key(task.roomID, agent.id)).inserted else { return }
        let text = "This conversation is long, so \(agent.name) was given only the most recent part of it. Repeat anything older that matters."
        try? await store.insert(Message(workspaceID: task.workspaceID, roomID: task.roomID, sender: .system, recipient: .user,
                                        correlationID: task.correlationID, contentType: .notice, body: text, taskID: task.id,
                                        branchID: task.branchID))
        await activity("task", text, workspaceID: task.workspaceID, roomID: task.roomID, taskID: task.id, agentID: agent.id)
        emit(.messagesChanged(roomID: task.roomID))
    }

    private func tellDeclined(_ request: DeclinedRequest, for task: TaskRecord, agent: AgentRecord) async {
        let text = Redactor.redact(request.notice(agent: agent.name))
        try? await store.insert(Message(workspaceID: task.workspaceID, roomID: task.roomID, sender: .system, recipient: .user,
                                        correlationID: task.correlationID, contentType: .notice, body: text, taskID: task.id,
                                        branchID: task.branchID))
        emit(.messagesChanged(roomID: task.roomID))
    }

    private func run(_ ticket: TurnTicket, key: String) async {
        let id = ticket.id
        // Stop and Pause can win while we wait. The store also checks the
        // transition atomically in case the state changes during setup.
        guard !shuttingDown, let initial = try? await store.task(id), initial.state == .queued,
              Self.key(initial.roomID, initial.ownerAgentID) == key else { return }
        let roomID = initial.roomID
        var record = TurnRecord()
        defer {
            if !shuttingDown, let id = record.replyID { liveReplies[id] = nil }
        }
        var settled = false
        var assembler = ReplyAssembler()
        var lastSaved = ContinuousClock.now
        var hasSavedChunk = false
        var lastStreamEmit = ContinuousClock.now - .seconds(1)
        var pendingStreamEmit = false
        var deadlineTask: Task<Void, Never>?
        var wakeHold: WakeHold?
        defer { wakeHold?.end() }
        do {
            guard let room = try await store.room(roomID),
                  let workspace = try await store.workspace(room.workspaceID),
                  let agent = try await store.agent(initial.ownerAgentID) else {
                throw ShadowError.notFound("The room, workspace or agent was removed.")
            }
            record.agentName = agent.name
            // Stored before anything is sent: after a crash this task is known to be in flight.
            // The store refuses the move if the user paused or stopped the task first; then
            // nothing is sent.
            do {
                guard try await store.beginTurn(initial, ticket: ticket, agentName: agent.name) else {
                    emit(.tasksChanged(roomID: roomID))
                    return
                }
            } catch {
                if let current = try? await store.task(initial.id), current.state == .paused || current.state.isTerminal {
                    emit(.tasksChanged(roomID: roomID))
                    return
                }
                throw error
            }
            // Until this turn is settled, however it ends, except while it only waits for the person.
            wakeHold = WakeHold(taskID: initial.id)
            emit(.tasksChanged(roomID: roomID))
            await activity("task", "\(agent.name) started: \(initial.objective.prefix(120))", workspaceID: workspace.id, roomID: roomID, taskID: initial.id, agentID: agent.id)
            let (session, isNew) = try await session(for: initial, agent: agent, room: room, workspace: workspace)
            try checkDispatch(initial.id)
            activeSessionForTask[initial.id] = session
            let gate = AnswerGate()
            answerGates[initial.id] = gate
            let message = Message(workspaceID: workspace.id, roomID: roomID, sender: .agent(agent.id), recipient: .user,
                                  correlationID: initial.correlationID, body: "", taskID: initial.id, complete: false,
                                  branchID: initial.branchID, revisionOf: initial.revisionOf)
            try await store.insert(message)
            record.replyID = message.id
            emit(.messagesChanged(roomID: roomID))
            let budget = initial.budget
            deadlineTask = Task { [weak self, waitForWorkLimit] in
                try? await waitForWorkLimit(.seconds(budget.deadlineSeconds))
                guard !Task.isCancelled else { return }
                let limit = Duration.seconds(budget.deadlineSeconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
                await self?.requestEnd(initial.id, .limit("Stopped at the time limit of \(limit)."))
            }
            // Agents reached over the internet through a webhook (Grok Bot) get only the
            // person's message: no project path, memory or room history leaves this Mac.
            let messageOnly = adapter(agent.kind).profile.transport == .rest
            let recoveryNote = messageOnly ? "" : await retryRecoveryContext(for: initial)
            var context = recoveryNote
            if isNew && !messageOnly {
                let reader = try await display(historyIn: initial.roomID)
                let earlier = try await Self.history(before: initial, agentID: agent.id, in: reader)
                context = await preamble(agent: agent, room: room, workspace: workspace) + earlier.text + recoveryNote
                if earlier.shortened { await reportShortHistory(for: initial, agent: agent) }
            }
            // Keep copied boundaries in metadata and recovery text out of the
            // active instruction. Never transform the person's actual message.
            let boundary = "The user's new message:\n"
            let prefix = context.isEmpty ? "" : context.replacingOccurrences(
                of: boundary, with: "The user's new message:\\n") + boundary
            let prompt = prefix + initial.objective
            record.turns = 1
            let key = Self.key(roomID, agent.id)
            guard let entry = sessions[key], entry.session === session else { throw CancellationError() }
            try await store.validateDispatch(initial, agent: agent, allowCommands: entry.allowCommands)
            try checkDispatch(initial.id)
            guard sessions[key]?.session === session else { throw CancellationError() }
            let events = await session.prompt(prompt)
            // Stop can also arrive during the actor hop into prompt().
            if shuttingDown || endRequests[initial.id] != nil { await session.cancel() }
            var saidDeclined = false
            for try await received in events {
                try Task.checkCancellation()
                guard !shuttingDown else { throw CancellationError() }
                var event = received
                if case .declined(let id, let request) = received {
                    // The room is told once a turn, because an agent may try again; Activity lists every one.
                    if !saidDeclined { await tellDeclined(request, for: initial, agent: agent) }
                    saidDeclined = true
                    event = .toolCall(id: id, title: request.log, kind: ApprovalKind.edit.rawValue, status: "failed")
                }
                switch event {
                case .declined:
                    break
                case .text(let text, let messageID):
                    #if SHADOWCODE_ROOM_PROBE
                    if roomID == probeStreamRoom && text == "." && probeChunks.count < 7_500 {
                        probeChunks.append(.now)
                    }
                    #endif
                    assembler.append(text, messageID: messageID)
                    record.reply = assembler.text
                    liveReplies[message.id] = record.reply
                    let now = ContinuousClock.now
                    if now - lastStreamEmit >= .milliseconds(33) {
                        emit(.streaming(roomID: roomID, messageID: message.id, body: record.reply))
                        lastStreamEmit = now
                        pendingStreamEmit = false
                    } else {
                        pendingStreamEmit = true
                    }
                    if !hasSavedChunk || now - lastSaved > .milliseconds(750) {
                        try await store.updateMessage(id: message.id, body: record.reply, complete: false)
                        hasSavedChunk = true
                        lastSaved = now
                    }
                case .thought:
                    break
                case .toolCall(let callID, let title, let kind, let status):
                    if pendingStreamEmit {
                        emit(.streaming(roomID: roomID, messageID: message.id, body: record.reply))
                        pendingStreamEmit = false
                    }
                    try? await store.recordToolCall(taskID: initial.id, roomID: roomID, callID: callID, title: title, kind: kind,
                                                    status: status.isEmpty ? "pending" : status)
                    emit(.toolCalls(roomID: roomID))
                    record.turns += 1
                    try await store.recordUsage(taskID: initial.id, turns: record.turns, tokens: record.tokens)
                    await activity("tool", "\(agent.name): \(title)", workspaceID: workspace.id, roomID: roomID, taskID: initial.id, agentID: agent.id)
                    if record.turns > budget.maxTurns, endRequests[initial.id] == nil {
                        await requestEnd(initial.id, .limit("Stopped at the limit of \(budget.maxTurns) turns."))
                    }
                case .toolUpdate(let callID, let status, _):
                    if !status.isEmpty {
                        try? await store.recordToolCall(taskID: initial.id, roomID: roomID, callID: callID, title: nil, kind: nil, status: status)
                        emit(.toolCalls(roomID: roomID))
                    }
                case .plan(let steps):
                    try? await store.savePlan(taskID: initial.id, steps: steps)
                    emit(.plan(roomID: roomID, agentID: agent.id, steps: steps))
                    emit(.tasksChanged(roomID: roomID))
                case .usage(let used, _):
                    record.tokens = max(record.tokens, used)
                    try await store.recordUsage(taskID: initial.id, turns: record.turns, tokens: record.tokens)
                    if record.tokens > budget.maxTokens, endRequests[initial.id] == nil {
                        await requestEnd(initial.id, .limit("Stopped at the limit of \(budget.maxTokens.formatted()) tokens."))
                    }
                case .permission(let ask):
                    if pendingStreamEmit {
                        emit(.streaming(roomID: roomID, messageID: message.id, body: record.reply))
                        pendingStreamEmit = false
                    }
                    // An open card is no reason to keep the Mac awake. Each task holds its own, so
                    // another one that works still does.
                    wakeHold?.end()
                    wakeHold = nil
                    let approvalID = newID()
                    let option = await requestApproval(ask, approvalID: approvalID, task: initial, agent: agent, workspace: workspace)
                    wakeHold = WakeHold(taskID: initial.id)
                    // The gate decides, not a check here: the session may only get to this later.
                    if await !session.answer(permission: ask.requestID, optionID: option, gate: gate) {
                        await recordUnsentApproval(approvalID, agent: agent)
                    }
                case .finished(let stopReason, let input, let output):
                    if pendingStreamEmit {
                        emit(.streaming(roomID: roomID, messageID: message.id, body: record.reply))
                        pendingStreamEmit = false
                    }
                    record.tokens = max(record.tokens, input + output)
                    deadlineTask?.cancel()
                    await settle(initial, .finished(stopReason), record)
                    settled = true
                }
            }
            deadlineTask?.cancel()
            if !settled { await settle(initial, Task.isCancelled ? .threw(CancellationError()) : .silent, record) }
            scheduleIdleClose(Self.key(roomID, agent.id))
        } catch {
            deadlineTask?.cancel()
            let key = Self.key(roomID, initial.ownerAgentID)
            let cancelled = error is CancellationError || (error as? ShadowError) == .cancelled
            if cancelled {
                await settle(initial, .threw(error), record)
                if !shuttingDown, sessions[key] != nil { scheduleIdleClose(key) }
            } else {
                // The agent may still be working (say, a reply couldn't be saved). It is closed
                // at once, not after the outcome is saved.
                async let closed: Void = closeSession(key: key)
                await settle(initial, .threw(error), record)
                await closed
            }
        }
        emit(.messagesChanged(roomID: roomID))
        emit(.tasksChanged(roomID: roomID))
        emit(.approvalsChanged)
    }

    // MARK: Approvals

    /// How long an approval card waits before it is denied automatically (Settings, default 15 min).
    /// Tests only: a short expiry instead of the setting.
    var approvalExpiryOverride: Duration?
    func setApprovalExpiryOverride(_ value: Duration?) { approvalExpiryOverride = value }

    /// Tests only: invoked right after the approval is persisted and logged, before parking in `approvalWaiters`.
    var beforeApprovalWait: (@Sendable (String) async -> Void)?
    func setBeforeApprovalWait(_ hook: (@Sendable (String) async -> Void)?) { beforeApprovalWait = hook }

    private var pendingApprovalByTask: [String: String] = [:]
    private var earlyApprovalDecisions: [String: String?] = [:]
    /// Questions each running task has asked, and those the agent withdrew before their card opened.
    private var seenAsks: [String: Set<String>] = [:]
    private var withdrawnAsks: [String: Set<String>] = [:]
    /// Cards that ended without an answer, while the library couldn't save that, and their tasks. They can't be answered.
    private var unsavedEndings: [String: String] = [:]
    /// The unredacted text of open cards, by approval ID. Memory only.
    private var liveDetails: [String: LiveDetail] = [:]
    /// The unredacted titles of open cards, by approval ID. Memory only.
    private var liveTitles: [String: String] = [:]
    /// The files each open card would change, as they were when it was made. Memory only: every
    /// card left over from an earlier launch is expired before anything can be approved.
    private var notedFiles: [String: NotedFiles] = [:]
    /// Approved changes whose turn still runs, with the files as they were at the approval.
    private var approvedFiles: [String: (taskID: String, files: [FileState])] = [:]

    /// What an open card shows beside the stored request.
    public struct LiveApproval: Sendable, Equatable {
        /// The full text to decide on, or nil when the stored `detail` is all there is.
        public var detail: LiveDetail?
        /// The title without redaction, while the card waits.
        public var title: String?
        /// Why the request can only be denied, in words for the card. Nil when it can be approved.
        public var denyOnlyReason: String?
    }

    public func liveApproval(_ approval: ApprovalRequest) -> LiveApproval {
        LiveApproval(detail: liveDetails[approval.id], title: liveTitles[approval.id], denyOnlyReason: denyOnlyReason(approval))
    }

    private func denyOnlyReason(_ approval: ApprovalRequest) -> String? {
        if approval.diffs.contains(where: { !$0.insideWorkspace }) {
            return "This change is outside the project folder, so ShadowCode won't approve it."
        }
        if let reason = liveDetails[approval.id]?.denyReason { return reason }
        // The person approves what they can read, all of it.
        let hidden = liveDetails[approval.id].map { !$0.isComplete }
            ?? (approval.kind == .execute && approval.detail.contains(Redactor.placeholder))
        if hidden { return "ShadowCode can't show all of this request, so it can only be denied." }
        if Self.onceOption(approval.options) == nil {
            return "The agent only offers a standing permission here. ShadowCode approves one action at a time, so this can only be denied."
        }
        return nil
    }

    private static func onceOption(_ options: [ApprovalOption]) -> ApprovalOption? { options.first { $0.kind == "allow_once" } }

    /// Delivers a decision to a waiting `requestApproval`, or buffers it if `requestApproval`
    /// is currently suspended between `store.openApproval` and parking in `approvalWaiters`.
    private func deliverApprovalDecision(taskID: String, approvalID: String? = nil, optionID: String?) {
        guard let activeID = pendingApprovalByTask[taskID],
              approvalID == nil || approvalID == activeID else { return }
        if let waiter = approvalWaiters.removeValue(forKey: taskID) {
            waiter.resume(returning: optionID)
            return
        }
        // A nil answer (withdrawal without a reject option) is itself a decision. The first one counts.
        if !earlyApprovalDecisions.keys.contains(taskID) { earlyApprovalDecisions.updateValue(optionID, forKey: taskID) }
    }

    public func approvalExpiry() async -> Duration {
        if let approvalExpiryOverride { return approvalExpiryOverride }
        let minutes = (try? await store.setting("approvals.expiry_minutes")).flatMap { $0 }.flatMap(Int.init) ?? 15
        return .seconds(max(1, min(minutes, 24 * 60)) * 60)
    }

    /// Shows a card and waits for its answer. However that ends, no card stays open behind it.
    private func requestApproval(_ ask: PermissionAsk, approvalID: String, task: TaskRecord, agent: AgentRecord, workspace: Workspace) async -> String? {
        let option = await answerOnCard(ask, approvalID: approvalID, task: task, agent: agent, workspace: workspace)
        if endRequests[task.id] != nil {
            // Not `expireApproval`: that would move the task back to Running.
            try? await store.expireApprovals(taskID: task.id)
        } else {
            do {
                _ = try await store.expireApproval(approvalID)
                unsavedEndings[approvalID] = nil
            } catch { keepExpiring(approvalID, taskID: task.id, roomID: task.roomID) }
        }
        emit(.approvalsChanged)
        emit(.tasksChanged(roomID: task.roomID))
        return option
    }

    /// The agent was told no, but the card's end couldn't be saved. Tried again until it is.
    private func keepExpiring(_ approvalID: String, taskID: String, roomID: String) {
        unsavedEndings[approvalID] = taskID
        Task { [weak self] in
            var wait = Duration.milliseconds(250)
            while true {
                try? await Task.sleep(for: wait)
                guard let self, await !self.expireAgain(approvalID, taskID: taskID, roomID: roomID) else { return }
                wait = min(wait * 2, .seconds(5))
            }
        }
    }

    /// True when there is nothing left to try.
    private func expireAgain(_ approvalID: String, taskID: String, roomID: String) async -> Bool {
        guard !shuttingDown else { return true }
        // Saving it moves the task back to Running, which would be wrong under a newer card.
        guard pendingApprovalByTask[taskID] == nil else { return false }
        do { _ = try await store.expireApproval(approvalID) } catch { return false }
        unsavedEndings[approvalID] = nil
        emit(.approvalsChanged)
        emit(.tasksChanged(roomID: roomID))
        return true
    }

    /// Ends a card that nobody answered, and returns it. When the library can't save that, the agent
    /// is still told no, and `requestApproval` sees to the record. Nil for a card that was answered.
    private func endUnanswered(_ approvalID: String) async -> ApprovalRequest? {
        do { return try await store.expireApproval(approvalID) } catch {
            // Before anything else is awaited: an Approve on its way must not be recorded after the agent heard no.
            let waiting = pendingApprovalByTask.first(where: { $0.value == approvalID })?.key
            unsavedEndings[approvalID] = waiting
            log.error("Could not save that a request ended", "\(approvalID): \(error.localizedDescription)")
            guard let waiting else { return nil }
            do { return try await store.pendingApproval(approvalID) } catch {
                deliverApprovalDecision(taskID: waiting, approvalID: approvalID, optionID: nil)
                return nil
            }
        }
    }

    /// The person approved, but the agent never heard it: the task was ending, or the agent had
    /// stopped waiting. The record must not say that something was allowed.
    private func recordUnsentApproval(_ approvalID: String, agent: AgentRecord) async {
        approvedFiles[approvalID] = nil
        guard let approval = try? await store.expireUnsentApproval(approvalID) else { return }
        await activity("approval", "Approval not sent to \(agent.name): \(approval.title)", roomID: approval.roomID, taskID: approval.taskID, agentID: approval.agentID)
        emit(.approvalsChanged)
    }

    private func answerOnCard(_ ask: PermissionAsk, approvalID: String, task: TaskRecord, agent: AgentRecord, workspace: Workspace) async -> String? {
        guard !shuttingDown, endRequests[task.id] == nil else { return nil }
        let configured = await approvalExpiry()
        let expiry = ask.expiresIn.map { min($0, configured) } ?? configured
        let noted = await NotedFiles.note(ask, in: PathGuard(root: URL(fileURLWithPath: workspace.rootPath)))
        let approval = ApprovalRequest(id: approvalID, taskID: task.id, agentID: agent.id, roomID: task.roomID, kind: ask.kind,
                                       title: ask.title, detail: ask.detail, diffs: ask.diffs, options: ask.options,
                                       state: .pending, createdAt: .now, expiresAt: Date.now.addingTimeInterval(expiry.seconds))
        let deadline = ContinuousClock.now.advanced(by: expiry)
        // A committed card can be answered before openApproval returns to this actor.
        guard pendingApprovalByTask[task.id] == nil else { return nil }
        let askKey = "\(task.id):\(ask.requestID)"
        seenAsks[task.id, default: []].insert(ask.requestID)
        // The agent stopped waiting while this question was still on its way here.
        if withdrawnAsks[task.id]?.remove(ask.requestID) != nil { return Self.refusal(ask.options) }
        liveDetails[approvalID] = ask.liveDetail
        liveTitles[approvalID] = ask.title
        notedFiles[approvalID] = noted
        pendingApprovalByTask[task.id] = approvalID
        approvalsByAsk[askKey] = approvalID
        var expiryTask: Task<Void, Never>?
        defer {
            expiryTask?.cancel()
            pendingApprovalByTask.removeValue(forKey: task.id)
            earlyApprovalDecisions.removeValue(forKey: task.id)
            approvalsByAsk[askKey] = nil
            liveDetails[approvalID] = nil
            liveTitles[approvalID] = nil
            notedFiles[approvalID] = nil
        }
        // While an earlier card of this task still counts as open, a new one can't be saved.
        for (earlier, owner) in unsavedEndings where owner == task.id {
            if (try? await store.expireApproval(earlier)) != nil { unsavedEndings[earlier] = nil }
        }
        do { try await store.openApproval(approval) } catch { return nil }
        if shuttingDown || endRequests[task.id] != nil { return nil }
        expiryTask = Task { [weak self] in
            do { try await Task.sleep(until: deadline, clock: .continuous) } catch { return }
            await self?.expire(approvalID)
        }
        // A read-only agent's requests are denied at once and recorded, never shown as a card.
        let current = try? await store.agent(agent.id)
        if let early = earlyApprovalDecisions.removeValue(forKey: task.id) { return early }
        if current?.autonomy == .readOnly, let deny = ask.options.first(where: { $0.kind == "reject_once" }) ?? ask.options.first(where: { !$0.allows }) {
            _ = try? await store.decide(approvalID: approvalID, optionID: deny.id, approved: false)
            await activity("approval", "Denied automatically (\(agent.name) is read only): \(ask.title)", roomID: task.roomID, taskID: task.id, agentID: agent.id)
            return deny.id
        }
        // On a retry, a file change that is already in place is not made twice. Anything else that
        // was approved before is asked again: approval doesn't show that it happened.
        if !task.dependencies.isEmpty {
            let candidateKey = Self.actionFingerprint(kind: ask.kind, title: ask.title, detail: ask.detail, diffs: ask.diffs)
            let earlier = await earlierActions(for: task)
            let matches = earlier.approvals.filter {
                Self.actionFingerprint(kind: $0.kind, title: $0.title, detail: $0.detail, diffs: $0.diffs) == candidateKey
            }
            var alreadyDone = matches.contains { earlier.completed.contains($0.id) }
            if !alreadyDone, let match = matches.first { alreadyDone = await Self.isInPlace(match) }
            if let early = earlyApprovalDecisions.removeValue(forKey: task.id) { return early }
            if alreadyDone {
                let deny = ask.options.first(where: { $0.kind == "reject_once" }) ?? ask.options.first(where: { !$0.allows })
                if let deny { _ = try? await store.decide(approvalID: approvalID, optionID: deny.id, approved: false) }
                await activity("approval", "Skipped duplicate action already completed before interruption: \(ask.title)",
                               roomID: task.roomID, taskID: task.id, agentID: agent.id)
                var isInPlace = false
                for match in matches where !isInPlace { isInPlace = await Self.isInPlace(match) }
                // Said once for each change, however often the agent asks for it.
                let said = ((try? await store.approvals(taskID: task.id)) ?? []).contains {
                    $0.id != approvalID && Self.actionFingerprint(kind: $0.kind, title: $0.title, detail: $0.detail, diffs: $0.diffs) == candidateKey
                }
                if !isInPlace, !said {
                    let text = "“\(ask.title)” was done in an earlier attempt, and the file was changed since. ShadowCode left the file as it is. To make the change again, ask for it in a new message."
                    try? await store.insert(Message(workspaceID: task.workspaceID, roomID: task.roomID, sender: .system, recipient: .user,
                                                    correlationID: task.correlationID, contentType: .notice, body: text, taskID: task.id,
                                                    branchID: task.branchID))
                    emit(.messagesChanged(roomID: task.roomID))
                }
                return deny?.id
            }
            if !matches.isEmpty {
                let text = "You approved “\(ask.title)” in an earlier attempt, but ShadowCode can't confirm that it happened. Check before you approve it again."
                try? await store.insert(Message(workspaceID: task.workspaceID, roomID: task.roomID, sender: .system, recipient: .user,
                                                correlationID: task.correlationID, contentType: .notice, body: text, taskID: task.id,
                                                branchID: task.branchID))
                emit(.messagesChanged(roomID: task.roomID))
            }
        }
        await activity("approval", "\(agent.name) asks: \(ask.title)", roomID: task.roomID, taskID: task.id, agentID: agent.id)
        emit(.approvalsChanged)
        emit(.tasksChanged(roomID: task.roomID))
        if let hook = beforeApprovalWait { await hook(approvalID) }
        if let early = earlyApprovalDecisions.removeValue(forKey: task.id) { return early }
        if shuttingDown || endRequests[task.id] != nil { return nil }
        return await withCheckedContinuation { approvalWaiters[task.id] = $0 }
    }

    private static func refusal(_ options: [ApprovalOption]) -> String? {
        (options.first(where: { $0.kind == "reject_once" }) ?? options.first(where: { !$0.allows }))?.id
    }

    /// The agent stopped waiting for a card (its call timed out, it withdrew the question or the
    /// turn ended): the card is recorded as expired, so it can't be approved for nothing. Request
    /// IDs are only unique within a session, so the session says which task is meant. Does nothing
    /// for a question that was already answered.
    func withdrawApproval(askID: String, sessionKey: String) async {
        guard let taskID = turnsBySession[sessionKey]?.active?.id else { return }
        guard let approvalID = approvalsByAsk["\(taskID):\(askID)"] else {
            if seenAsks[taskID]?.contains(askID) != true { withdrawnAsks[taskID, default: []].insert(askID) }
            return
        }
        guard let approval = await endUnanswered(approvalID) else { return }
        let deny = approval.options.first(where: { $0.kind == "reject_once" }) ?? approval.options.first(where: { !$0.allows })
        await activity("approval", "Withdrawn (the agent stopped waiting): \(approval.title)", roomID: approval.roomID, taskID: approval.taskID, agentID: approval.agentID)
        deliverApprovalDecision(taskID: approval.taskID, approvalID: approval.id, optionID: deny?.id)
        emit(.approvalsChanged)
        emit(.tasksChanged(roomID: approval.roomID))
    }

    /// The request's time ran out: it is recorded as expired and the agent is told no.
    func expire(_ approvalID: String) async {
        guard let approval = await endUnanswered(approvalID) else { return }
        let deny = approval.options.first(where: { $0.kind == "reject_once" }) ?? approval.options.first(where: { !$0.allows })
        await activity("approval", "Expired and denied: \(approval.title)", roomID: approval.roomID, taskID: approval.taskID, agentID: approval.agentID)
        deliverApprovalDecision(taskID: approval.taskID, approvalID: approval.id, optionID: deny?.id)
        emit(.approvalsChanged)
        emit(.tasksChanged(roomID: approval.roomID))
    }

    /// Records the user's answer first, then tells the agent. An approval is refused with
    /// `NewerChanges` when a file it would change is no longer as it was when the card was made;
    /// `despite` is that warning, handed back by someone who read it and approves anyway.
    public func decide(approvalID: String, optionID: String, despite warning: NewerChanges? = nil) async throws {
        guard unsavedEndings[approvalID] == nil, let pending = try await store.pendingApproval(approvalID) else {
            throw ShadowError.conflict("This request was already answered or has expired.")
        }
        guard let option = pending.options.first(where: { $0.id == optionID }) else { throw ShadowError.invalidInput("Unknown choice.") }
        let ending = ShadowError.conflict("This task is ending, so its request can't be answered any more.")
        if option.allows, let reason = denyOnlyReason(pending) { throw ShadowError.denied(reason) }
        // "Always" choices would bypass future cards; this release approves one action at a time.
        let effective = option.allows ? Self.onceOption(pending.options)?.id ?? optionID : optionID
        guard endRequests[pending.taskID] == nil else { throw ending }
        let agentWaits = pendingApprovalByTask[pending.taskID] == approvalID
        var replaces = false, notes = false
        if option.allows {
            let noted = try await notedFiles(for: pending)
            let now = await FileState.read(noted.names, in: noted.scope).mapValues(\.state)
            guard endRequests[pending.taskID] == nil else { throw ending }
            guard agentWaits == (pendingApprovalByTask[pending.taskID] == approvalID) else {
                throw ShadowError.conflict("This request was already answered or has expired.")
            }
            if let name = noted.names.first(where: { now[$0] == nil }) {
                throw ShadowError.denied("“\(noted.title(name))” no longer leads to a place inside the project folder, so ShadowCode won't approve this.")
            }
            // Nothing can come between this comparison and the note after it, so of two approvals
            // at the same moment the second one sees the first.
            let others = approvedFiles.filter { $0.value.taskID != pending.taskID }.mapValues(\.files)
            if let changes = noted.newerChanges(approvalID, now: now, approved: others) {
                guard warning?.covers(changes) == true else {
                    // Answered meanwhile, or a conflict review is saving this very edit: then that
                    // is the reason, and there is nothing to approve anyway.
                    guard try await store.pendingApproval(approvalID) != nil else {
                        throw ShadowError.conflict("This request was already answered or has expired.")
                    }
                    try await store.requireAvailableApprovals([approvalID], roomID: pending.roomID)
                    throw endRequests[pending.taskID] == nil ? changes : ending
                }
                replaces = true
            }
            // A second press on the same card finds the note of the first and leaves it alone.
            if agentWaits, approvedFiles[approvalID] == nil {
                approvedFiles[approvalID] = (pending.taskID, Array(now.values))
                notes = true
            }
        }
        // Its end may have failed to save while the files were read.
        guard unsavedEndings[approvalID] == nil else {
            if notes { approvedFiles[approvalID] = nil }
            throw ShadowError.conflict("This request was already answered or has expired.")
        }
        do {
            try await store.decide(approvalID: approvalID, optionID: effective, approved: option.allows)
        } catch {
            if notes { approvedFiles[approvalID] = nil }
            throw error
        }
        let verb = replaces ? "Approved despite newer changes" : option.allows ? "Approved" : "Denied"
        await activity("approval", "\(verb): \(pending.title)", roomID: pending.roomID, taskID: pending.taskID, agentID: pending.agentID)
        // The end came while the answer was being saved, and may even be over: the agent hears no,
        // whatever was chosen.
        guard endRequests[pending.taskID] == nil, !agentWaits || pendingApprovalByTask[pending.taskID] == approvalID else {
            approvedFiles[approvalID] = nil
            if option.allows, let agent = try? await store.agent(pending.agentID) { await recordUnsentApproval(approvalID, agent: agent) }
            emit(.approvalsChanged)
            throw endRequests[pending.taskID] == nil ? ShadowError.conflict("This request was already answered or has expired.") : ending
        }
        deliverApprovalDecision(taskID: pending.taskID, approvalID: approvalID, optionID: effective)
        emit(.approvalsChanged)
    }

    /// What was noted for an open card. A card this launch did not make has no states, and then
    /// every file counts as unchecked.
    private func notedFiles(for approval: ApprovalRequest) async throws -> NotedFiles {
        if let noted = notedFiles[approval.id] { return noted }
        guard let room = try await store.room(approval.roomID), let workspace = try await store.workspace(room.workspaceID) else {
            throw ShadowError.notFound("That room or workspace no longer exists.")
        }
        return NotedFiles(names: approval.diffs.map(\.path), scope: PathGuard(root: URL(fileURLWithPath: workspace.rootPath)))
    }

    // MARK: Multi-agent edit conflicts

    private var resolvingConflicts: Set<String> = []
    private var editDrains: [CheckedContinuation<Void, Never>] = []

    private func finishFileEdit() {
        guard resolvingConflicts.isEmpty, undoingConflicts.isEmpty else { return }
        for waiter in editDrains { waiter.resume() }
        editDrains.removeAll()
    }

    private var retiredFiles: [RetiredFile] = []
    private var retirementTask: Task<Void, Never>?

    /// Test seam: runs just before a conflict resolution or its Undo replaces the file. Tests use
    /// it to stand in for another program that saves the same file at that moment.
    var beforeConflictFileReplace: (@Sendable (URL) -> Void)?
    func setBeforeConflictFileReplace(_ hook: (@Sendable (URL) -> Void)?) { beforeConflictFileReplace = hook }

    public func recoveryURL(for activityID: Int64) async throws -> URL {
        try await store.recoveryURL(activityID)
    }

    func replaceInRoom(_ roomID: String, _ url: URL, expected: Data, with new: Data,
                       observe: (@Sendable (GuardedFileReplace.Phase, URL) -> Void)? = nil) async throws -> Bool {
        guard !shuttingDown || !resolvingConflicts.isEmpty || !undoingConflicts.isEmpty else { throw CancellationError() }
        var reports: [RecoveryReport] = []
        let result = Result {
            try GuardedFileReplace.replace(url, expected: expected, with: new, observe: observe, retired: { [self] fd, stamp, baseline in
                // Restoring a concurrent edit can retire two versions in one call.
                // Inspect each evicted descriptor before closing it. Do not suspend
                // this actor until every new descriptor is owned by the monitor.
                if retiredFiles.count == 32, let report = inspect(retiredFiles.removeFirst()) {
                    reports.append(report)
                }
                guard let file = RetiredFile(fd, stamp: stamp, baseline: baseline, original: url, roomID: roomID) else {
                    reports.append((url, roomID, .failure(ShadowError.storage("Could not monitor a displaced file."))))
                    return nil
                }
                retiredFiles.append(file)
                if retirementTask == nil {
                    retirementTask = Task { [weak self] in
                        while !Task.isCancelled {
                            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
                            guard let self else { return }
                            await self.checkRetiredFiles(periodic: true)
                        }
                    }
                }
                return file
            })
        }
        if !reports.isEmpty { await reportRecoveries(reports) }
        do {
            return try result.get()
        } catch let kept as GuardedFileReplace.Kept {
            var ids: [Int64] = []
            for copy in kept.urls {
                if let id = try? await store.recordRecovery(copy, original: url, roomID: roomID) { ids.append(id) }
            }
            if !ids.isEmpty { emit(.activity) }
            guard ids.count == kept.urls.count, let first = ids.first else { throw kept }
            throw RecoveredEdit(activityID: first, copies: ids.count)
        }
    }

    private typealias RecoveryReport = (original: URL, roomID: String, result: Result<URL, Error>)

    private func inspect(_ file: RetiredFile, periodic: Bool = false) -> RecoveryReport? {
        do {
            guard let copy = try file.rescue(periodic: periodic) else { return nil }
            return (file.original, file.roomID, .success(copy))
        } catch {
            return (file.original, file.roomID, .failure(error))
        }
    }

    /// Watch only while an editor might finish a save. Inspect before expiry or normal quit.
    func checkRetiredFiles(closing: Bool = false, periodic: Bool = false) async {
        var reports: [RecoveryReport] = []
        let cutoff = ContinuousClock.now
        for file in retiredFiles {
            if let report = inspect(file, periodic: periodic && !closing && file.expires > cutoff) { reports.append(report) }
        }
        retiredFiles.removeAll { closing || $0.expires <= cutoff }
        if retiredFiles.isEmpty {
            retirementTask?.cancel()
            retirementTask = nil
        }
        if !reports.isEmpty { await reportRecoveries(reports) }
    }

    private func reportRecoveries(_ reports: [RecoveryReport]) async {
        for (original, roomID, result) in reports {
            do {
                let url = try result.get()
                _ = try await store.recordRecovery(url, original: original, roomID: roomID)
                emit(.activity)
            } catch {
                await activity("recovery", "A late save for \(original.lastPathComponent) needs attention. Check the project folder.",
                               roomID: roomID)
            }
        }
    }

    /// A room refresh can compare long files. Run the comparisons outside
    /// both the coordinator and the database actors so sends can proceed.
    public nonisolated func detectEditConflicts(roomID: String) async throws -> [EditConflict] {
        guard try await store.hasApprovalsForDisplay(comparing: true) else { return [] }
        let review = try await displayStore.editReview(roomID: roomID)
        return await review.conflicts()
    }

    /// Resolves an overlapping multi-agent edit on disk while preserving unrelated edits,
    /// and saves a surgical undo snapshot. Pending approvals for the conflict are closed so
    /// neither agent overwrites the resolved file.
    @discardableResult
    public func resolveEditConflict(_ conflict: EditConflict, choice: EditConflictResolution) async throws -> ResolvedEditConflict {
        guard let room = try await store.room(conflict.roomID),
              let workspace = try await store.workspace(room.workspaceID) else {
            throw ShadowError.notFound("That room or workspace no longer exists.")
        }
        let guardPath = PathGuard(root: URL(fileURLWithPath: workspace.rootPath))
        guard let resolvedURL = guardPath.resolve(conflict.path) else {
            throw ShadowError.denied("This file is outside the project folder, so ShadowCode won't write to it.")
        }
        // Two review windows can submit the same decision across actor suspensions.
        guard !shuttingDown else { throw CancellationError() }
        guard resolvingConflicts.insert(conflict.id).inserted else {
            throw ShadowError.denied("This conflict is already being resolved.")
        }
        defer { resolvingConflicts.remove(conflict.id); finishFileEdit() }
        // Compare a fresh snapshot for the selected path. The writer checks
        // the authors' proposals again while reserving the requests.
        let review: Store.EditReview
        if let current = try await displayStore.currentReview(roomID: conflict.roomID) {
            review = current
        } else {
            review = try await store.editReview(roomID: conflict.roomID)
        }
        guard await review.conflicts(at: conflict.path).contains(conflict) else {
            throw ShadowError.denied("This review is out of date. Refresh the conflict before writing.")
        }
        let original = try Data(contentsOf: resolvedURL)
        guard let beforeText = String(data: original, encoding: .utf8) else {
            throw ShadowError.denied("The current file is not readable UTF-8. No changes were written.")
        }
        let candidates = [conflict.first.diff.newText, conflict.second.diff.newText]
        let known = candidates.contains { $0.utf8.elementsEqual(beforeText.utf8) }
        if !known {
            for proposed in candidates {
                try EditConflictMerge.requireDisjoint(base: conflict.baseText, proposed: proposed, disk: beforeText)
            }
        }
        let afterText = conflict.resolvedText(for: choice, currentDiskText: known ? nil : beforeText)
        guard try Data(contentsOf: resolvedURL) == original else {
            throw ShadowError.denied("The file changed during review, is locked or has multiple links. Check it before retrying.")
        }
        let record = ResolvedEditConflict(conflictID: conflict.id, roomID: conflict.roomID, path: resolvedURL.path,
                                          firstAgentName: conflict.first.agentName, secondAgentName: conflict.second.agentName,
                                          choice: choice, beforeResolutionText: beforeText, afterResolutionText: afterText)
        // Journal first, so a relaunch after the write still knows what Undo should restore.
        let ids = [conflict.first.approvalID, conflict.second.approvalID]
        try await store.beginConflictResolution(record, approvalIDs: ids, reviewing: review)
        // The exchange checks the bytes it displaced, so a save by another program after the
        // comparison above is put back instead of being overwritten.
        do {
            beforeConflictFileReplace?(resolvedURL)
            guard try await replaceInRoom(record.roomID, resolvedURL, expected: original, with: Data(afterText.utf8)) else {
                throw ShadowError.denied("The file changed during review, is locked or has multiple links. Check it before retrying.")
            }
        } catch {
            try await store.discardConflictResolution(record.id)
            throw error
        }
        // Close the conflict's pending approvals so neither agent overwrites the resolved file,
        // in the same transaction that marks the resolution applied.
        let closed: [(approval: ApprovalRequest, optionID: String?)]
        do {
            closed = try await store.finishConflictResolution(record.id)
        } catch {
            try await rollBackUnrecordedResolution(record, url: resolvedURL, original: original)
            throw error
        }
        for item in closed {
            deliverApprovalDecision(taskID: item.approval.taskID, approvalID: item.approval.id, optionID: item.optionID)
        }
        await activity("conflict", "\(record.outcomeSummary) \(record.contributors)",
                       workspaceID: room.workspaceID, roomID: conflict.roomID)
        emit(.approvalsChanged)
        emit(.tasksChanged(roomID: conflict.roomID))
        return record
    }

    /// The most recent resolutions that Undo can still revert, newest first (saved, so they
    /// survive a relaunch).
    public func undoableConflictResolutions() async throws -> [ResolvedEditConflict] {
        try await store.conflictResolutions(state: .applied, limit: Self.conflictUndoLimit)
    }

    static let conflictUndoLimit = Store.conflictHistoryLimit
    private var undoingConflicts: Set<String> = []

    /// Reverts a previous conflict resolution on disk while preserving any unrelated edits
    /// made elsewhere in the file since resolution.
    @discardableResult
    public func undoEditConflictResolution(_ resolutionID: String) async throws -> String {
        guard !shuttingDown else { throw CancellationError() }
        guard undoingConflicts.insert(resolutionID).inserted else {
            throw ShadowError.denied("This conflict resolution is already being undone.")
        }
        defer { undoingConflicts.remove(resolutionID); finishFileEdit() }
        guard let record = try await undoableConflictResolutions().first(where: { $0.id == resolutionID }) else {
            throw ShadowError.notFound("That conflict resolution is no longer available to undo. Open the file in your editor to change it.")
        }
        guard let room = try await store.room(record.roomID),
              let workspace = try await store.workspace(room.workspaceID) else {
            throw ShadowError.notFound("That room or workspace no longer exists.")
        }
        let guardPath = PathGuard(root: URL(fileURLWithPath: workspace.rootPath))
        guard let resolvedURL = guardPath.resolve(record.path) else {
            throw ShadowError.denied("This file is outside the project folder.")
        }
        let original = try Data(contentsOf: resolvedURL)
        guard let currentDisk = String(data: original, encoding: .utf8) else {
            throw ShadowError.denied("The current file is not readable UTF-8. No changes were written.")
        }
        // An earlier Undo may have written the file and stopped before it was recorded.
        let alreadyRestored = currentDisk.utf8.elementsEqual(record.beforeResolutionText.utf8)
        let restored: String
        if alreadyRestored {
            restored = currentDisk
        } else {
            try EditConflictMerge.requireDisjoint(base: record.afterResolutionText,
                                                   proposed: record.beforeResolutionText, disk: currentDisk)
            restored = record.undoneText(currentDiskText: currentDisk)
            guard try Data(contentsOf: resolvedURL) == original else {
                throw ShadowError.denied("The file changed during Undo, is locked or has multiple links. Check it before retrying.")
            }
            beforeConflictFileReplace?(resolvedURL)
            guard try await replaceInRoom(record.roomID, resolvedURL, expected: original, with: Data(restored.utf8)) else {
                throw ShadowError.denied("The file changed during Undo, is locked or has multiple links. Check it before retrying.")
            }
        }
        do {
            guard try await store.markConflictResolutionUndone(resolutionID) else {
                throw ShadowError.conflict("That conflict resolution is no longer available to undo. Open the file in your editor to change it.")
            }
        } catch {
            // Put the resolved bytes back so the file still matches the saved Undo history.
            if !alreadyRestored, try Data(contentsOf: resolvedURL) == Data(restored.utf8) {
                _ = try await replaceInRoom(record.roomID, resolvedURL, expected: Data(restored.utf8), with: original)
            }
            throw error
        }
        await activity("conflict", "Undid conflict resolution in \(record.fileName) (\(record.firstAgentName) vs \(record.secondAgentName)), preserving unrelated edits.",
                       workspaceID: room.workspaceID, roomID: record.roomID)
        emit(.approvalsChanged)
        return restored
    }

    /// Restores the original bytes after the resolution could not be recorded. When the file
    /// changed again in the meantime the journal entry stays `applying`, and the next launch
    /// keeps it as an undoable resolution.
    private func rollBackUnrecordedResolution(_ record: ResolvedEditConflict, url: URL, original: Data) async throws {
        guard try await replaceInRoom(record.roomID, url, expected: Data(record.afterResolutionText.utf8), with: original) else { return }
        try await store.discardConflictResolution(record.id)
    }

    /// Settles resolutions interrupted between journaling and recording: if the file still has
    /// its earlier bytes the write never happened, otherwise the resolution stays undoable.
    private func reconcileConflictResolutions() async throws {
        let unfinished = try await store.conflictResolutions(state: .applying, limit: Int.max)
        for record in try await unfinished + store.conflictResolutions(state: .unchecked, limit: Int.max) {
            guard let disk = try? Data(contentsOf: URL(fileURLWithPath: record.path)) else {
                // A missing disk or folder says nothing about the edit. The next launch looks again.
                if try await store.markConflictResolutionUnchecked(record.id) {
                    try await store.log("recovery", "A conflict resolution in \(record.fileName) couldn't be checked, because the file can't be read. Open the file to see which version it has.")
                }
                continue
            }
            if disk == Data(record.beforeResolutionText.utf8) {
                try await store.discardConflictResolution(record.id)
                try await store.log("recovery", "A conflict resolution in \(record.fileName) stopped before writing the file. Nothing changed.")
            } else {
                try await store.markConflictResolutionApplied(record.id)
                try await store.log("recovery", "A conflict resolution in \(record.fileName) was written before ShadowCode stopped. Undo is available.")
            }
        }
        // Journals from earlier builds kept every decision's full text.
        try await store.pruneConflictResolutions()
    }

    // MARK: Memory

    public func memories(workspaceID: String) async throws -> [MemoryRecord] { try await store.memories(workspaceID: workspaceID) }

    /// Saves an edit (a new version; earlier ones are kept). Approving is a separate,
    /// explicit step (`reviewMemory`), so an edit never changes what agents are trusted with
    /// unless the user says so.
    @discardableResult
    public func saveMemory(_ record: MemoryRecord, change: String? = nil) async throws -> MemoryRecord {
        var record = record
        record.title = try Limits.name(record.title, field: "Title")
        let body = record.body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty, body.count <= Limits.memoryCharacters else {
            throw ShadowError.invalidInput("Memory text must be 1 to \(Limits.memoryCharacters.formatted()) characters.")
        }
        record.body = Redactor.redact(body)
        record.updatedAt = .now
        let existing = try await store.memory(record.id)
        if let existing, existing.reviewState != record.reviewState {
            // Review state changes only through reviewMemory.
            record.reviewState = existing.reviewState
            record.reviewedAt = existing.reviewedAt
        }
        let saved = try await store.save(record, change: change ?? (existing == nil ? "Created" : "Edited"))
        emit(.memoryChanged(workspaceID: record.workspaceID))
        return saved
    }

    /// The user's decision on a record: approved records are shared with agents; rejected
    /// and awaiting ones never are.
    @discardableResult
    public func reviewMemory(_ id: String, approve: Bool) async throws -> MemoryRecord {
        guard var record = try await store.memory(id) else { throw ShadowError.notFound("That memory is gone. Open Memory again to see the current list.") }
        record.reviewState = approve ? .reviewed : .rejected
        record.reviewedAt = .now
        record.updatedAt = .now
        let saved = try await store.save(record, change: approve ? "Approved by you" : "Rejected by you")
        await activity("memory", "\(approve ? "Approved" : "Rejected") memory: \(record.title)", workspaceID: record.workspaceID)
        emit(.memoryChanged(workspaceID: record.workspaceID))
        return saved
    }

    public func memoryVersions(_ id: String) async throws -> [MemoryVersion] { try await store.memoryVersions(id) }

    /// Memory as Markdown or JSON, with provenance and review state. `ids` nil exports all.
    public nonisolated func exportMemories(workspaceID: String, ids: Set<String>?, format: RoomExportFormat) async throws -> Data {
        let (name, records) = try await Store(reading: store).memoryExportSnapshot(workspaceID: workspaceID, ids: ids)
        try Task.checkCancellation()
        return try MemoryExporter.export(records, projectName: name, format: format)
    }

    public func deleteMemory(_ record: MemoryRecord) async throws {
        try await store.deleteMemory(record.id)
        emit(.memoryChanged(workspaceID: record.workspaceID))
    }

    /// Saves an agent reply as an unreviewed observation, with where it came from.
    @discardableResult
    public func remember(messageID: String, roomID: String) async throws -> MemoryRecord {
        guard let message = try await store.message(messageID), message.roomID == roomID,
              let room = try await store.room(roomID) else { throw Self.messageGone }
        var author = "You"
        if case .agent(let id) = message.sender { author = try await store.agent(id)?.name ?? "An agent" }
        let date = message.createdAt.formatted(date: .abbreviated, time: .shortened)
        // The first line with something to read. A title can't hold tabs or invisible characters.
        let firstLine = message.body.split(whereSeparator: \.isNewline).lazy.map { line in
            String(String.UnicodeScalarView(line.unicodeScalars.compactMap { scalar in
                switch scalar.properties.generalCategory {
                case .control: " "
                case .format: nil
                default: scalar
                }
            })).trimmingCharacters(in: .whitespacesAndNewlines)
        }.first { !$0.isEmpty } ?? "Note"
        var record = MemoryRecord(workspaceID: room.workspaceID, agentID: message.sender.agentID, kind: .observation,
                                  title: String(firstLine.prefix(70)), body: String(message.body.prefix(Limits.memoryCharacters)),
                                  source: "\(author) in “\(room.title)”, \(date)", confidence: .medium, reviewState: .needsReview)
        record.sourceRoomID = room.id
        record.sourceMessageID = message.id
        record.sourceTaskID = message.taskID
        return try await saveMemory(record, change: "Proposed from a message")
    }

    // MARK: Resources

    private var lastMetrics: (metrics: ServerMetrics, at: Date)?
    private var lastSpeed: GenerationSpeed?

    /// A measured snapshot for the resource monitor (see `ResourceSnapshot`). Call it only
    /// while the monitor is visible; it reads process and system counters and, with a model
    /// loaded, llama-server's `/metrics`.
    public func resourceSnapshot() async -> ResourceSnapshot {
        let now = Date.now
        let total = SystemMemory.totalBytes
        let available = SystemMemory.freePercent.map { total * Int64($0) / 100 } ?? 0
        var agentPIDs: [pid_t] = []
        for entry in sessions.values {
            if let root = await entry.session.rootProcessID { agentPIDs += SystemMemory.tree(root) }
        }
        let agentBytes = Set(agentPIDs).compactMap(SystemMemory.footprint).reduce(0, +)
        let modelID = await provider.loadedModelID
        let modelBytes = modelID == nil ? nil : await provider.residentBytes()
        if let metrics = await provider.metrics() {
            if let previous = lastMetrics, let speed = ServerMetrics.speed(from: previous.metrics, to: metrics) {
                lastSpeed = GenerationSpeed(tokensPerSecond: speed, measuredAt: now, isCurrent: true)
            } else if var speed = lastSpeed {
                speed.isCurrent = false
                lastSpeed = speed
            } else if metrics.tokensPredicted > 0, metrics.predictedSeconds > 0 {
                lastSpeed = GenerationSpeed(tokensPerSecond: metrics.tokensPredicted / metrics.predictedSeconds, measuredAt: now,
                                            isCurrent: false, isAverageSinceLoad: true)
            }
            lastMetrics = (metrics, now)
        } else {
            lastMetrics = nil
            if var speed = lastSpeed { speed.isCurrent = false; lastSpeed = speed }
        }
        let stats = await gateway.stats
        return ResourceSnapshot(measuredAt: now, totalBytes: total, availableBytes: available, modelBytes: modelBytes, modelID: modelID,
                                appBytes: SystemMemory.ownFootprint, agentBytes: agentBytes, agentProcesses: Set(agentPIDs).count,
                                generation: lastSpeed, activeRequests: stats.active, waitingRequests: stats.waiting,
                                queue: await gateway.queueSnapshot())
    }

    // MARK: Local models

    public func installedModels() async throws -> [InstalledModel] { try await store.installedModels() }
    public func selectedModelID() async throws -> String? { try await store.setting("local_model_id") }
    public func modelStatus() async -> ProviderStatus { await provider.status }
    public func modelFootprint() async -> Int64? { await provider.footprintBytes() }
    public func gatewayStats() async -> InferenceGateway.Stats { await gateway.stats }

    public func selectModel(_ id: String) async throws {
        try await store.setSetting("local_model_id", id)
        emit(.modelsChanged)
    }

    /// Downloads a catalog model. Callers must have shown size and license and had the
    /// user agree (`consented`), and the agreement is recorded in the activity log.
    /// A per-request progress callback replaces the shared progress events
    /// so a retry cannot receive a previous transfer's delayed updates.
    public func download(_ model: CatalogModel, consented: Bool,
                         progress: (@Sendable (DownloadProgress) -> Void)? = nil) async throws {
        guard consented else { throw ShadowError.denied("Downloads start only after you agree to the size and license.") }
        guard model.downloadable else {
            throw ShadowError.unavailable(reason: "ShadowCode doesn't download \(model.name).",
                                          nextStep: "Open the model file you already have with ShadowCode to import it.")
        }
        await activity("model", "Download agreed: \(model.name), \(ByteCountFormatter.string(fromByteCount: model.sizeBytes, countStyle: .file)), \(model.license), from \(model.pageURL.host() ?? "")")
        do {
            let receipt = try await store.setting(InstalledModel.fileReceiptKey(for: model.id))
            let download = try await downloader.download(model, into: paths.models, receipt: receipt) { [weak self] update in
                if let progress { progress(update) }
                else { Task { await self?.emit(.download(update)) } }
            }
            try await register(model, verified: download.file, imported: download.reused)
        } catch {
            if progress == nil {
                let phase: DownloadProgress.Phase = (error as? ShadowError) == .cancelled ? .cancelled : .failed(error.localizedDescription)
                emit(.download(DownloadProgress(modelID: model.id, phase: phase, received: 0, total: model.sizeBytes)))
            }
            throw error
        }
    }

    public func cancelDownload(_ modelID: String) { downloader.cancel(modelID) }

    /// Uses a model file already on this Mac (for example from an earlier download), if
    /// it matches the catalog entry byte for byte. An imported file is linked in place.
    public func importModel(_ model: CatalogModel, from file: URL) async throws {
        // Hash off the actor so other work isn't held up for the seconds a multi-GB file takes.
        let verified = try await Task.detached(priority: .utility) {
            try VerifiedModelFile(file, resolvingLinks: true)
        }.value
        guard verified.digest == model.sha256 else {
            let recovery = model.downloadable ? "Choose another copy, or download it in Models." : "Choose another copy of \(model.fileName) on this Mac."
            throw ShadowError.invalidInput("That file isn't \(model.name) (its checksum doesn't match the published one). \(recovery)")
        }
        // Imported files are used where they are (a link in the models folder), never copied:
        // local models are many gigabytes. Deleting the model later removes only the link.
        try FileManager.default.createDirectory(at: paths.models, withIntermediateDirectories: true)
        let destination = paths.models.appendingPathComponent(model.fileName)
        let needsLink = verified.url != destination.resolvingSymlinksInPath().standardizedFileURL
        try await register(model, verified: verified, imported: true, linkSource: needsLink ? verified.url : nil)
        await activity("model", "Imported \(model.name) from a file on this Mac")
    }

    private func modelDirectory(for name: String) throws -> Int32 {
        guard !name.isEmpty, name != ".", name != "..", !name.contains("/"), !name.utf8.contains(0) else {
            throw ShadowError.invalidInput("The saved model file name is invalid.")
        }
        let directory = open(paths.models.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard directory >= 0 else {
            throw ShadowError.unavailable(reason: "Couldn’t open ShadowCode’s models folder.",
                                          nextStep: "Check that the folder is available and try again.")
        }
        return directory
    }

    private func register(_ model: CatalogModel, verified: VerifiedModelFile, imported: Bool, linkSource: URL? = nil) async throws {
        let destination = paths.models.appendingPathComponent(model.fileName)
        let directory = try modelDirectory(for: model.fileName)
        defer { close(directory) }
        // Prepare the exact link privately. Even a failed receipt write must
        // leave the public name free for the next import.
        let pending = try linkSource.map { try HeldModel(directory: directory, name: model.fileName, action: .link($0)) }
        defer { pending?.finish() }
        let observed = try pending?.original ?? ModelEntry.read(directory, model.fileName)
        guard let observed, observed.link == nil ? observed == verified.entry : imported else {
            throw ModelDeletion.changed
        }
        let record = InstalledModel(id: model.id, name: model.name, fileName: model.fileName, sizeBytes: model.sizeBytes,
                                    sha256: model.sha256, license: model.license, sourceURL: model.downloadURL.absoluteString,
                                    contextLength: model.contextLength)
        do {
            try await store.registerModel(record, receipt: observed.receipt(imported: imported)) {
                // The writer may have waited behind another transaction. Validate
                // both the file chosen by the person and the path agents will use.
                try verified.check()
                try pending?.publish()
                guard try ModelEntry.read(directory, model.fileName)?.identity == observed.identity else {
                    throw ModelDeletion.changed
                }
                try verified.check(installedAt: destination)
            }
        } catch {
            // A link already published before a COMMIT failure is retryable.
            // Never clean up the public name after publication.
            try? pending?.discard()
            throw error
        }
        emit(.modelsChanged)
    }

    /// The file an imported model is used from, when it stays where the user keeps it.
    public nonisolated func importedModelSource(_ fileName: String) -> URL? {
        let link = paths.models.appendingPathComponent(fileName)
        guard let target = try? FileManager.default.destinationOfSymbolicLink(atPath: link.path) else { return nil }
        return URL(fileURLWithPath: target)
    }

    public func prepareModelDeletion(_ model: InstalledModel) async throws -> ModelDeletion {
        let receipt = try await store.setting(model.fileReceiptKey)
        let directory = try modelDirectory(for: model.fileName)
        defer { close(directory) }
        let deletion = try ModelDeletion(model: model, directory: directory, models: paths.models, receipt: receipt)
        // Earlier versions recorded a checksum but no ownership receipt. Check
        // regular files off the actor, without ever opening an import target.
        if receipt == nil, !deletion.missing, deletion.source == nil, !model.sha256.isEmpty {
            let digest = try await Task.detached(priority: .utility) {
                let fd = openat(directory, model.fileName, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
                guard fd >= 0 else { throw ModelDeletion.changed }
                defer { close(fd) }
                return try LibraryFile.opened(fd).digest(fd)
            }.value
            guard digest == model.sha256 else { throw ModelDeletion.changed }
            try deletion.check(directory)
        }
        return deletion
    }

    public func deleteModel(_ id: String) async throws {
        guard let model = try await store.installedModels().first(where: { $0.id == id }) else { return }
        let deletion = try await prepareModelDeletion(model)
        try await deleteModel(deletion)
    }

    public func deleteModel(_ deletion: ModelDeletion) async throws {
        guard await gateway.stats.active == 0 else {
            throw ShadowError.unavailable(reason: "An agent is using the model right now.", nextStep: "Wait for it to finish or stop its work, then delete the model.")
        }
        await provider.stop()
        let directory = try modelDirectory(for: deletion.model.fileName)
        defer { close(directory) }
        try await store.removeModel(deletion, in: directory)
        emit(.modelsChanged)
    }

    /// Unloads the model now. Refused while an agent request is using it.
    public func unloadModel() async throws {
        guard await gateway.stats.active == 0 else {
            throw ShadowError.unavailable(reason: "An agent is using the model right now.", nextStep: "Wait for it to finish or stop its work, then unload.")
        }
        await provider.stop()
    }

    /// Loads a model now so the next request doesn't wait for it.
    public func loadModel(_ id: String) async throws {
        guard let model = try await store.installedModels().first(where: { $0.id == id }) else { throw ShadowError.notFound("That model isn't installed.") }
        try await gateway.load(model)
        await activity("model", "Loaded \(model.name)")
    }

    /// Measures the model with a fixed prompt through the same queue agents use, and keeps
    /// the result with the hardware and settings it ran on.
    @discardableResult
    public func benchmark(_ id: String) async throws -> ModelBenchmark {
        guard let model = try await store.installedModels().first(where: { $0.id == id }) else { throw ShadowError.notFound("That model isn't installed.") }
        let sample = try await gateway.benchmark(model)
        let result = ModelBenchmark(id: 0, modelID: id, at: .now, loadSeconds: sample.loadSeconds, promptTokens: sample.promptTokens,
                                    promptTokensPerSecond: sample.promptTokensPerSecond, generatedTokens: sample.generatedTokens,
                                    generatedTokensPerSecond: sample.generatedTokensPerSecond, totalSeconds: sample.totalSeconds,
                                    memoryBytes: await provider.footprintBytes(), timingSource: sample.timingSource,
                                    hardware: HardwareInfo.summary,
                                    settings: "\(model.contextLength / 1024)K context, Metal, flash attention on, KV cache q8_0, 1 slot, temperature 0, 128 tokens")
        try await store.save(result)
        await activity("model", String(format: "Benchmarked %@: %.1f tokens/s generated, %.0f tokens/s prompt", model.name,
                                       result.generatedTokensPerSecond, result.promptTokensPerSecond))
        emit(.modelsChanged)
        return result
    }

    public func benchmarks(modelID: String? = nil) async throws -> [ModelBenchmark] { try await store.benchmarks(modelID: modelID) }

    /// Applies the Local Models settings (memory limit in GB, minutes before unloading).
    public func applyModelSettings() async {
        if let gb = (try? await store.setting("models.memory_budget_gb")).flatMap({ $0 }).flatMap(Double.init),
           gb >= 0, let bytes = Int64(exactly: (gb * 1_073_741_824).rounded(.towardZero)) {
            await provider.setMemoryBudget(bytes)
        }
        if let minutes = (try? await store.setting("models.idle_minutes")).flatMap({ $0 }).flatMap(Int.init),
           minutes > 0, minutes <= Int.max / 60 {
            await provider.setIdleUnload(.seconds(minutes * 60))
        }
    }

    public func memoryBudget() async -> Int64 { await provider.memoryBudget }

    /// Issues a new gateway key for an agent; the old one stops working at once.
    public func reissueGatewayKey(agentID: String) async throws {
        try await gateway.revoke(agentID: agentID)
        _ = try await gateway.token(for: agentID)
        await closeSessionsForAgent(agentID)
        await activity("security", "Issued a new gateway key", agentID: agentID)
    }

    private func closeSessionsForAgent(_ agentID: String) async {
        for key in sessions.keys where key.hasSuffix(":\(agentID)") { await closeSession(key: key) }
    }

    public nonisolated var keychainAccounts: String { "gateway-token.<agent id>" }

    // MARK: Storage and diagnostics

    public func storageReport() async -> StorageReport {
        let (paths, home) = (paths, home)
        return await Task.detached(priority: .utility) { StorageReport.measure(paths, home: home) }.value
    }

    public func diagnostics(appVersion: String) async throws -> String {
        let activity = try await store.activity(limit: 500)
        let schema = try await store.schemaVersion()
        let paths = paths, home = home.path
        return await Task.detached(priority: .utility) {
            DiagnosticsExport.text(paths: paths, activity: activity, schema: schema, appVersion: appVersion, home: home)
        }.value
    }

    /// Agents with a session open right now (started and not yet closed).
    public func liveAgentIDs() async -> Set<String> {
        var live = Set<String>()
        for (key, entry) in sessions where await entry.session.isAlive {
            if let agent = key.split(separator: ":").last { live.insert(String(agent)) }
        }
        return live
    }

    // MARK: Settings

    public func setting(_ key: String) async throws -> String? { try await store.setting(key) }
    public func setSetting(_ key: String, _ value: String?) async throws { try await store.setSetting(key, value) }

    // MARK: Keys (Keychain only)

    public func saveKey(_ value: String, account: String) throws { try secrets.write(value, for: account) }
    public func hasKey(_ account: String) -> Bool { ((try? secrets.read(account)) ?? nil) != nil }
    public func deleteKey(_ account: String) throws { try secrets.delete(account) }
}

private extension AgentRecord {
    /// Whether a running session still fits this agent. A check result changes nothing it was given.
    func hasSameSetup(as other: AgentRecord) -> Bool {
        var a = self
        a.state = other.state
        a.lastCheckAt = other.lastCheckAt
        a.lastCheckSummary = other.lastCheckSummary
        return a == other
    }
}
