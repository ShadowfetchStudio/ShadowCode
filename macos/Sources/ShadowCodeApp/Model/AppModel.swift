import AppKit
import Foundation
import Observation
import ShadowCodeKit

/// What the main window shows in its content column.
public enum SidebarItem: Hashable, Sendable {
    case room(String)
    case inbox
    case activity
    case agents
    case models
    case projects
    case memory
    /// ShadowBridge's Mission Control (listed only while T3 Code is connected).
    case missionControl
}

/// The create/edit room sheet: a new room (optionally in a given project) or an edit.
public enum RoomEditorRequest: Identifiable, Equatable {
    case create(workspaceID: String?)
    case edit(Room)
    public var id: String {
        switch self {
        case .create(let workspaceID): "create-\(workspaceID ?? "")"
        case .edit(let room): "edit-\(room.id)"
        }
    }
}

/// A room deleted in the last 30 seconds, which Undo can bring back.
public struct PendingDeletion: Equatable {
    public var room: Room
    public var deadline: Date
    let end: ContinuousClock.Instant
    /// The banner was closed. Undo in the Edit menu still works until the deadline.
    var bannerClosed = false
}

public struct UserFacingError: Identifiable, Equatable {
    public let id = UUID()
    public var message: String
    public var nextStep: String?
    public var recoveryID: Int64?
    // Keep the original submission only for the life of the alert. Never
    // replace a newer draft or put private text on the clipboard by default.
    var unsentText: String?

    init(_ error: Error) {
        message = error.localizedDescription
        recoveryID = (error as? RecoveredEdit)?.activityID
        nextStep = (error as? ShadowError)?.nextStep
    }

    init(message: String, nextStep: String?) {
        self.message = message
        self.nextStep = nextStep
    }

    /// The message and what to do next, as VoiceOver says them.
    var spoken: String { [message, nextStep].compactMap { $0 }.joined(separator: " ") }
}

/// An approval that was held back because files changed after the request was made. The person
/// chooses again, on purpose.
struct ApprovalWarning {
    let approval: ApprovalRequest
    let changes: NewerChanges
    let shown = ContinuousClock.now
}

/// The main-actor view model. It holds what the views show, calls the coordinator for
/// every change and refreshes from coordinator events. It never touches the database or
/// starts a process itself.
@MainActor @Observable
public final class AppModel {
    public let coordinator: Coordinator
    /// Where the choices this model remembers between launches are kept.
    let settings: any SettingsStore
    let exports = FileExports()
    public var workspaces: [Workspace] = []
    public var rooms: [Room] = []
    /// Agents the user has now.
    public var agents: [AgentRecord] = []
    /// Current and removed agents by ID, so history keeps each sender's name and picture.
    public var agentDirectory: [String: AgentRecord] = [:]
    public var selection: SidebarItem? {
        didSet {
            guard selection != oldValue else { return }
            // SwiftUI can draw the new title before an asynchronous fetch completes.
            // Invalidate outstanding loads and remove the old room's content now.
            appliedRoomLoad = roomLoad
            loadedRoomID = nil
            overflowRoomPlans = nil
            messages = []
            roomTasks = []
            replyIssues = [:]
            pendingToolRoom = nil
            pendingReviewRoom = nil
            reviewLoad &+= 1
            toolLoad &+= 1
            roomTools = ToolHistory()
            revisionGroups = [:]
            selectedRevisionID = nil
            revisionLabels = [:]
            historyGapAfter = nil
            editConflicts = []
            findMatchID = nil
            scrollTarget = nil
            showFind = false
            if selection == .memory { loadMemories() } else { memorySearchID = nil }
            guard case .room(let id) = selection else { return }
            // Memory follows the last room.
            if let project = currentRoom?.workspaceID { memoryProjectID = project }
            // Remembered so a relaunch (or recovery after a crash) reopens the same room.
            if settings.string(forKey: "selection.room") != id { settings.set(id, forKey: "selection.room") }
            // Startup awaits its own initial read before announcing readiness.
            if ready { Task { await loadRoom(id) } }
        }
    }
    /// The room whose messages have been read.
    private(set) var loadedRoomID: String?
    public var messages: [Message] = [] { didSet { messagesRevision &+= 1 } }
    /// Changes with `messages`, so Find can look again without comparing every message.
    private(set) var messagesRevision = 0
    public var streaming: [String: String] = [:]
    // Group once per snapshot instead of scanning the queue for every visible prompt.
    // Dictionary(grouping:) preserves the display order within each correlation.
    private var originalTasksByCorrelation: [String: [TaskRecord]] = [:]
    public var roomTasks: [TaskRecord] = [] {
        didSet {
            // Menus and Stop observe only whether the room has work they can act on.
            let active = roomTasks.contains { $0.state.isActive || $0.state == .queued }
            if activeTaskInRoom != active { activeTaskInRoom = active }
            let retried = Self.retryOrigins(in: roomTasks)
            if roomRetries != retried { roomRetries = retried }
            originalTasksByCorrelation = Dictionary(grouping: roomTasks.lazy.filter { $0.revisionOf == nil },
                                                    by: \.correlationID)
        }
    }
    // Sidebar and status item depend only on work that needs attention and
    // the number of active agents. A queued turn changes neither value.
    private(set) var taskByID: [String: TaskRecord] = [:]
    private(set) var replyIssues: [String: Store.ReplyIssue] = [:]
    // Activity and the selected room have separate history limits. Match
    // Store.existingRetry even when another room fills global history.
    private struct RetryOrigin: Hashable {
        let id, branch, room, correlation, owner: String

        init(_ task: TaskRecord, id: String) {
            self.id = id
            branch = task.branchID
            room = task.roomID
            correlation = task.correlationID
            owner = task.ownerAgentID
        }
    }
    private var globalRetries: Set<RetryOrigin> = []
    private var roomRetries: Set<RetryOrigin> = []

    func wasRetried(_ task: TaskRecord) -> Bool {
        let key = RetryOrigin(task, id: task.id)
        return globalRetries.contains(key) || roomRetries.contains(key)
    }

    private static func retryOrigins(in tasks: [TaskRecord]) -> Set<RetryOrigin> {
        var result = Set<RetryOrigin>()
        for attempt in tasks where !attempt.dependencies.isEmpty && attempt.state != .failed && attempt.state != .cancelled {
            for id in attempt.dependencies where id != attempt.id {
                result.insert(RetryOrigin(attempt, id: id))
            }
        }
        return result
    }

    public var allTasks: [TaskRecord] = [] {
        didSet {
            #if SHADOWCODE_ROOM_PROBE
            RoomTrace.mark("taskPublish.begin")
            defer { RoomTrace.mark("taskPublish.end", count: allTasks.count) }
            #endif
            taskByID = Dictionary(allTasks.lazy.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let retried = Self.retryOrigins(in: allTasks)
            if globalRetries != retried { globalRetries = retried }
            let attention = allTasks.filter(\.needsAttention)
            if attentionTasks != attention { attentionTasks = attention }
            let running = Set(allTasks.lazy.filter { $0.state == .running }.map(\.ownerAgentID)).count
            if workingAgentCount != running { workingAgentCount = running }
        }
    }
    private(set) var workingAgentCount = 0
    public var approvals: [ApprovalRequest] = []
    public var pendingApprovals: [ApprovalRequest] = []
    /// Overlapping file edits between distinct agents in the current room.
    public var editConflicts: [EditConflict] = []
    /// Shown as an alert over the page the request was approved on.
    var approvalWarning: ApprovalWarning?
    /// Conflict currently open in the resolution sheet.
    public var resolvingConflict: EditConflict?
    /// Most recent conflict resolution in this room, available for surgical Undo.
    public var lastConflictResolution: ResolvedEditConflict?
    /// The resolution whose banner was closed. Its Undo stays in the inspector.
    var dismissedConflictUndo: String? {
        didSet { settings.set(dismissedConflictUndo, forKey: "conflict.dismissedUndo") }
    }
    public var plans: [String: [PlanStep]] = [:]
    private(set) var roomTools = ToolHistory()
    public var toolCalls: [ToolCallRecord] {
        get { roomTools.records }
        set { roomTools = ToolHistory(newValue) }
    }
    /// Agents with a session open right now (real process state, for the status line).
    public var liveAgentIDs: Set<String> = []
    /// The records of `memoryWorkspace`, read while Memory is open or when they change.
    public var memories: [MemoryRecord] = []
    /// The project Memory shows: the last room's, a remembered or found record's, or the one chosen there.
    private var memoryProjectID: String? {
        didSet {
            guard memoryProjectID != oldValue else { return }
            memorySearchID = nil
            memories = []
            memoriesLoaded = false
        }
    }
    /// False until the first read for the project, so its page never claims to be empty.
    private(set) var memoriesLoaded = false
    /// A single palette destination, independent of the saved filter and local search.
    var memorySearchID: String?
    /// What the Memory page shows (`MemoryView.Filter`); the choice is remembered.
    var memoryFilter: String {
        didSet { settings.set(memoryFilter, forKey: "memory.filter") }
    }
    public var installedModels: [InstalledModel] = []
    /// This Mac's memory and the saved Local Models limits (see `loadModelLimits`).
    var modelLimits = ModelLimits()
    public var selectedModelID: String?
    public var modelStatus: ProviderStatus = .stopped
    /// The shared model slot: who holds it, who waits (in serve order), memory pressure.
    public var modelQueue = ModelQueueSnapshot()
    public var modelFootprint: Int64?
    public var downloads: [String: DownloadProgress] = [:]
    @ObservationIgnored private var modelTransfers: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var runtimeTransfers: [AgentKind: Task<Void, Never>] = [:]
    public var activity: [ActivityEvent] = []
    // A failed message can be the only remaining copy of its submitted text.
    // Present these in completion order. Retain the latest ordinary alert too.
    private var presentedError: UserFacingError?
    @ObservationIgnored private var pendingSendErrors: [UserFacingError] = []
    @ObservationIgnored private var deferredError: UserFacingError?
    public var error: UserFacingError? {
        get { presentedError }
        set {
            if let next = newValue {
                if presentedError?.unsentText == nil { presentedError = next }
                else if next.unsentText != nil { pendingSendErrors.append(next) }
                else { deferredError = next }
            } else if !pendingSendErrors.isEmpty {
                presentedError = pendingSendErrors.removeFirst()
            } else {
                presentedError = deferredError
                deferredError = nil
            }
        }
    }
    public var recovery: Store.RecoveryReport?
    /// Hidden by default (kit: one primary content area); the choice is remembered.
    public var showInspector: Bool {
        didSet { settings.set(showInspector, forKey: "inspector.visible") }
    }
    public var sidebarHidden = false
    /// The main window's height, so sheets never extend past it (kit minimum 560).
    public var windowHeight: CGFloat = 780

    /// A sheet's height: its ideal, or what fits in the window with a margin.
    public func sheetHeight(_ ideal: CGFloat) -> CGFloat { min(ideal, max(380, windowHeight - 48)) }
    /// Sidebars and inspector hidden; the conversation fills the window.
    public var presentationMode = false

    // Presentation and non-room pages hide panels temporarily. A binding
    // update while a panel is unavailable must preserve the user's choice.
    var sidebarVisible: Bool {
        get { !presentationMode && !sidebarHidden }
        set { if !presentationMode { sidebarHidden = !newValue } }
    }

    var canToggleInspector: Bool { !presentationMode && currentRoom != nil }

    var inspectorVisible: Bool {
        get { canToggleInspector && showInspector }
        set { if canToggleInspector { showInspector = newValue } }
    }

    public var showAddAgent = false {
        didSet { if !showAddAgent { requestedAgent = nil } }
    }
    private(set) var requestedAgent: AgentKind?

    func addFromDirectory(_ kind: AgentKind) {
        if kind == .grokBot { setUpGrokBot(); return }
        requestedAgent = kind
        showAddAgent = true
    }
    /// First-launch setup (and Settings › Agents › Set Up Agents…).
    /// The Grok Bot setup sheet (Agents, Add Agent), while it is open.
    public var grokBotSetup: GrokBotSetupModel?
    public func setUpGrokBot() { grokBotSetup = GrokBotSetupModel(app: self) }

    public var showOnboarding = false {
        didSet {
            if showOnboarding && onboarding == nil {
                onboarding = OnboardingModel(app: self)
            } else if !showOnboarding {
                onboarding?.retire()
                onboarding = nil
            }
        }
    }
    public private(set) var onboarding: OnboardingModel?
    public var roomEditor: RoomEditorRequest?
    public var editingAgent: AgentRecord?
    public var showCommandPalette = false
    public var showArchived = false
    /// Deleted rooms that can still come back, oldest first.
    private(set) var pendingDeletions: [PendingDeletion] = []
    private var restoringRooms: Set<String> = []
    /// What Undo restores next: the newest deletion.
    public var pendingDeletion: PendingDeletion? { pendingDeletions.last { $0.end > .now } }
    public var composerFocusToken = 0
    /// ⌘F in a room: the find bar and the message it is on.
    public var showFind = false {
        didSet {
            if showFind { composerTokenAtFind = composerFocusToken }
        }
    }
    // A pending draft may mount its editor after either keyboard shortcut.
    // Only a composer request newer than the current Find takes precedence.
    private var composerTokenAtFind = 0
    var findHasFocusPriority: Bool { showFind && composerTokenAtFind == composerFocusToken }
    public var findMatchID: String?
    /// A message to bring into view (search result, pinned list). Set it after `selection`: it belongs to that room.
    public var scrollTarget: String? {
        didSet {
            guard let id = messageTarget, let room = currentRoom?.id else { return }
            // An earlier page must not dismiss a newer search while the room opens.
            guard roomLoad > appliedRoomLoad || (loadedRoomID == room && !messages.contains(where: { $0.id == id })) else { return }
            appliedRoomLoad = roomLoad
            Task { await loadRoom(room) }
        }
    }
    private var messageTarget: String? {
        guard let id = scrollTarget, !pendingApprovals.contains(where: { $0.id == id }) else { return nil }
        return id
    }
    #if SHADOWCODE_ROOM_PROBE
    @ObservationIgnored public var transcriptAtEnd = false
    #endif
    /// Messages with several versions in the current room, by first version.
    public var revisionGroups: [String: [Message]] = [:]
    private(set) var revisionLabels: [String: Store.VersionLabel] = [:]
    private(set) var historyGapAfter: String?
    @ObservationIgnored private var selectedRevisionID: String?
    public var benchmarks: [ModelBenchmark] = []
    /// The latest measured resources, while something shows them (menu bar, Models).
    public var resources: ResourceSnapshot?
    private var resourceViewers: Set<String> = []
    private var resourceTask: Task<Void, Never>?
    @ObservationIgnored private var shuttingDown = false
    /// The menu bar companion is shown. Kept here, not in `@AppStorage` on the App: an
    /// App-level `@AppStorage` re-evaluates every scene on any defaults write, and AppKit
    /// writes window and split-view frames to defaults during layout, which looped.
    /// Not called in tests (no menu bar there); the app calls `MenuBarController.update`.
    public var menuBarEnabled: Bool {
        didSet {
            settings.set(menuBarEnabled, forKey: MenuBarSetting.key)
            MenuBarController.shared.update(model: self)
        }
    }
    /// The recovery notice was read and closed.
    public var recoveryDismissed = false
    /// Task notifications and approval alerts (posts only when the user turned them on).
    public let notifier = TaskNotifier()
    /// Tells VoiceOver what changed while ShadowCode is in front.
    public let announcer = Announcer()
    private var knownTaskStates: [String: TaskState]?
    private var knownApprovalIDs: Set<String>?
    public var ready = false
    public private(set) var startupFailure: StartupFailure?
    private var listener: Task<Void, Never>?
    @ObservationIgnored private var roomChangeSerial: UInt64 = 0
    @ObservationIgnored private var changedRooms = Set<String>()
    @ObservationIgnored private var reconcileRooms = false
    @ObservationIgnored private var changedPlansWhileReading: Set<String>?
    @ObservationIgnored private var overflowRoomPlans: [TaskRecord]?
    @ObservationIgnored private var missingPlansByRoom: [String: Set<String>] = [:]
    @ObservationIgnored private var repliesBeingRead: Set<String>?
    @ObservationIgnored private var refresh: Task<Void, Never>?
    @ObservationIgnored private var pendingToolRoom: String?
    @ObservationIgnored private var toolLoad = 0
    @ObservationIgnored private var pendingReviewRoom: String?
    @ObservationIgnored private var reviewLoad = 0
    @ObservationIgnored private var approvalRefresh: Task<Void, Never>?
    @ObservationIgnored private var approvalsChanged = false
    @ObservationIgnored private var approvalLoad = 0
    @ObservationIgnored private var roomLoad = 0
    @ObservationIgnored private var appliedRoomLoad = 0

    /// ShadowBridge (T3 Code): connection, Mission Control's data and the connect sheet.
    public let bridge: BridgeModel

    /// `settings` is where the remembered choices are kept: the standard settings in the
    /// app, a store of its own in a test.
    public init(coordinator: Coordinator, settings: any SettingsStore = UserDefaults.standard) {
        self.coordinator = coordinator
        self.settings = settings
        // First values, read where the store is known. Nothing is written back here.
        dismissedConflictUndo = settings.string(forKey: "conflict.dismissedUndo")
        showInspector = settings.bool(forKey: "inspector.visible")
        menuBarEnabled = settings.object(forKey: MenuBarSetting.key) as? Bool ?? MenuBarSetting.defaultValue
        quickChatRoomID = settings.string(forKey: "quickChat.room")
        memoryFilter = settings.string(forKey: "memory.filter") ?? MemoryView.Filter.all.rawValue
        bridge = BridgeModel(bridge: coordinator.bridge, store: coordinator.store)
        bridge.announce = { [weak self] in self?.announcer.announceResult($0) }
        bridge.onConnected = { [weak self] in self?.selection = .missionControl }
    }

    public var currentRoom: Room? {
        if case .room(let id) = selection { return rooms.first { $0.id == id } }
        return nil
    }

    public var currentWorkspace: Workspace? {
        guard let room = currentRoom else { return workspaces.first }
        return workspaces.first { $0.id == room.workspaceID }
    }

    /// The project whose memory is shown.
    public var memoryWorkspace: Workspace? { workspaces.first { $0.id == memoryProjectID } ?? workspaces.first }

    /// Opens Memory on one project, optionally inspecting a particular record.
    func showMemory(of workspaceID: String, recordID: String? = nil) {
        memoryProjectID = workspaceID
        memorySearchID = recordID
        if selection == .memory { loadMemories() } else { selection = .memory }
    }

    private func loadMemories() {
        guard let id = memoryWorkspace?.id else { return }
        perform { try await self.readMemories(of: id) }
    }

    private func readMemories(of id: String) async throws {
        let latest = try await coordinator.memories(workspaceID: id)
        guard memoryWorkspace?.id == id else { return }
        memories = latest
        memoriesLoaded = true
    }

    /// Any agent that ever appeared, removed ones included (check `isRemoved`).
    public func agent(_ id: String) -> AgentRecord? { agentDirectory[id] }

    public func roomAgents(_ room: Room) -> [AgentRecord] { room.agentIDs.compactMap(agent).filter { !$0.isRemoved } }

    private(set) var pendingAgentCleanups: [AgentCleanup] = []
    private(set) var agentCleanupWarning: String?

    func retryAgentCleanup(_ id: String) {
        perform { try await self.coordinator.retryAgentCleanup(id) }
    }

    func reloadAgents() async throws {
        agents = try await coordinator.agents()
        do {
            let status = try await coordinator.agentCleanupStatus()
            pendingAgentCleanups = status.pending
            agentCleanupWarning = status.hasUnreadable ? "Some local cleanup records couldn't be read. Check the library before removing any remaining items manually." : nil
        } catch {
            agentCleanupWarning = "Couldn't read local agent cleanup status. Check the library and reopen Agents."
        }
        agentDirectory = Dictionary(uniqueKeysWithValues: try await coordinator.agentDirectory().map { ($0.id, $0) })
        var budgets: [String: Int] = [:]
        for agent in agents { if let budget = try await coordinator.contextBudget(agentID: agent.id) { budgets[agent.id] = budget } }
        if budgets != contextBudgets { contextBudgets = budgets }
    }

    // MARK: Shared local model

    /// Each agent's context budget in tokens (absent: the model's whole context).
    public var contextBudgets: [String: Int] = [:]

    public func setContextBudget(_ tokens: Int?, agent: AgentRecord) {
        perform { try await self.coordinator.setContextBudget(tokens, agentID: agent.id) }
    }

    /// What the agent's local-model request is doing: generating, or waiting in line.
    public func modelSlotState(agentID: String) -> ModelSlotState? {
        if modelQueue.isServing(agentID) { return .serving(loading: modelQueue.loadingModelID != nil) }
        if let position = modelQueue.position(of: agentID) {
            let ahead = modelQueue.active.map { [$0] } ?? []
            let holder = ahead.first.map { $0.agentID == ModelSlotEntry.user ? "you" : (agent($0.agentID)?.name ?? "another agent") }
            return .waiting(position: position, behind: holder)
        }
        return nil
    }

    /// A readable name for who holds or waits for the model.
    public func slotName(_ entry: ModelSlotEntry) -> String {
        if entry.agentID == ModelSlotEntry.user {
            return entry.purpose == .benchmark ? "Measure Speed" : "Load Now"
        }
        return agent(entry.agentID)?.name ?? "An agent"
    }

    /// The OpenClaw guided setup, while it runs and after it fails.
    public var openClawSetup: OpenClawSetupState?

    /// Verifies and unpacks the OpenClaw archive in `folder` (no network), then re-detects.
    public func setUpOpenClaw(from folder: URL, then done: @escaping @MainActor (Detection) -> Void) {
        openClawSetup = OpenClawSetupState(folder: folder, step: nil, failure: nil)
        let report: @Sendable (OpenClawInstall.SetupStep) -> Void = { [weak self] step in
            Task { @MainActor in
                guard let self, self.openClawSetup?.failure == nil else { return }
                self.openClawSetup?.step = step
            }
        }
        Task { [coordinator] in
            do {
                _ = try await coordinator.setUpOpenClaw(from: folder, progress: report)
                self.openClawSetup = nil
                self.announcer.announceResult("OpenClaw is installed.")
                done(await coordinator.detect(.openclaw))
            } catch {
                let failure = UserFacingError(error)
                self.openClawSetup?.failure = failure
                self.announcer.announceResult(failure.spoken)
            }
        }
    }

    /// Agent installs from official releases, while they run and after they fail.
    public var runtimeInstalls: [AgentKind: RuntimeInstallState] = [:]

    /// Keep progress in order and stop delivering it before the next attempt.
    /// Cancel may arrive even before the coordinator starts the transfer.
    private func withProgress<Step: Sendable>(_ update: @escaping @MainActor (Step) -> Void,
        run: (_ report: @escaping @Sendable (Step) -> Void) async throws -> Void) async throws {
        guard !Task.isCancelled else { throw ShadowError.cancelled }
        let (events, feed) = AsyncStream<Step>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let listener = Task {
            for await step in events {
                guard !Task.isCancelled else { return }
                update(step)
            }
        }
        defer { listener.cancel(); feed.finish() }
        try await run { feed.yield($0) }
    }

    /// Installs `kind`'s pinned official release (downloaded now, or from the person's own copy
    /// of the archive), then re-detects. Runs only from an Install or Use My Archive click.
    public func installRuntime(_ kind: AgentKind, fromArchive archive: URL? = nil, then done: @escaping @MainActor (Detection) -> Void) {
        guard let release = RuntimeInstall.release(for: kind) else { return }
        installRuntime(release, fromArchive: archive, then: done)
    }

    func installRuntime(_ release: RuntimeRelease, fromArchive archive: URL? = nil, then done: @escaping @MainActor (Detection) -> Void) {
        let kind = release.kind
        guard runtimeTransfers[kind] == nil else { return }
        runtimeInstalls[kind] = RuntimeInstallState(release: release, archive: archive, step: nil, failure: nil)
        runtimeTransfers[kind] = Task { [coordinator] in
            defer { runtimeTransfers[kind] = nil }
            do {
                try await withProgress({ (step: RuntimeInstall.Step) in
                    self.runtimeInstalls[kind]?.step = step
                }) { report in
                    _ = try await coordinator.installRuntime(release, fromArchive: archive, progress: report)
                }
                let detection = await coordinator.detect(kind)
                self.runtimeInstalls[kind] = nil
                self.announcer.announceResult("\(release.name) is installed.")
                done(detection)
            } catch ShadowError.cancelled {
                self.runtimeInstalls[kind] = nil
            } catch {
                let failure = UserFacingError(error)
                self.runtimeInstalls[kind]?.failure = failure
                self.announcer.announceResult(failure.spoken)
            }
        }
    }

    public func cancelRuntimeInstall(_ kind: AgentKind) {
        guard runtimeInstalls[kind]?.canCancel == true else { return }
        runtimeTransfers[kind]?.cancel()
    }

    public private(set) var activeTaskInRoom = false

    // MARK: Startup

    public func start() async {
        guard !shuttingDown, listener == nil else { return }
        CustomAvatars.root = coordinator.paths.root
        notifier.onOpen = { [weak self] target in self?.open(target) }
        // Not awaited: Notification Center can be slow to answer (or never answers for an
        // app it can't register), and opening the workspace must not wait for it.
        Task { await notifier.refresh() }
        let events = await coordinator.events()
        guard !shuttingDown else { return }
        listener = Task { [weak self] in
            for await event in events {
                guard !Task.isCancelled else { return }
                await self?.handle(event)
            }
        }
        await bridge.start()
        guard !shuttingDown else { return }
        do {
            recovery = try await coordinator.bootstrap()
            guard !shuttingDown else { return }
            let latest = try await coordinator.latestDraftTime()
            guard !shuttingDown else { return }
            lastDraftTime = max(lastDraftTime, latest)
            await reloadAll()
            guard !shuttingDown else { return }
            knownTaskStates = Dictionary(uniqueKeysWithValues: allTasks.map { ($0.id, $0.state) })
            knownApprovalIDs = Set(pendingApprovals.map(\.id))
            if selection == nil {
                let remembered = settings.string(forKey: "selection.room")
                if let id = remembered, rooms.contains(where: { $0.id == id && !$0.isArchived }) { selection = .room(id) }
                else if let first = rooms.first { selection = .room(first.id) }
            }
            if case .room(let id) = selection { await loadRoom(id) }
            guard !shuttingDown else { return }
            // With no rooms yet, the welcome page shows the next setup step.
            ready = true
            // First launch: the setup sheet, until it is finished or skipped once.
            if agents.isEmpty, rooms.isEmpty, (try? await coordinator.setting(OnboardingModel.completedKey)) != "1",
               !shuttingDown, ProcessInfo.processInfo.environment["SHADOWCODE_SKIP_ONBOARDING"] == nil {
                showOnboarding = true
            }
        } catch {
            guard !shuttingDown else { return }
            startupFailure = StartupFailure(error, paths: coordinator.paths, libraryClosed: false)
        }
    }

    @ObservationIgnored private var setupCleanup: Task<Void, Never>?

    private func dismissSetup() {
        let sheets = [grokBotSetup, onboarding?.grokBotSetup].compactMap { $0 }
        for sheet in sheets { sheet.retire() }
        showOnboarding = false
        grokBotSetup = nil
        guard !sheets.isEmpty else { return }
        // The menu dismisses the sheets before the delegate starts shutdown.
        // Finish any abandoned setup while its store is still writable.
        let earlier = setupCleanup
        setupCleanup = Task {
            await earlier?.value
            for sheet in sheets { await sheet.discardIfUnconnected() }
        }
    }

    /// Quit from the menu or ⌘Q. Open sheets are closed first: with a sheet open, SwiftUI's
    /// own Quit item never reached the app delegate (macOS 27), so ShadowCode didn't quit.
    /// `terminate` is called from a run-loop timer, never from a main-queue task: AppKit then
    /// waits in a nested run loop for the delegate's `.terminateLater` reply, and the shutdown
    /// task that sends that reply needs the main queue to be free.
    public func quit() {
        let sheetOpen = showAddAgent || showOnboarding || roomEditor != nil || editingAgent != nil || showCommandPalette || bridge.showConnect
            || grokBotSetup != nil || resolvingConflict != nil || approvalWarning != nil
        dismissSetup()
        showAddAgent = false; roomEditor = nil; editingAgent = nil; showCommandPalette = false; resolvingConflict = nil; approvalWarning = nil
        if bridge.showConnect { bridge.closeConnect() }
        Timer.scheduledTimer(withTimeInterval: sheetOpen ? 0.35 : 0, repeats: false) { _ in
            MainActor.assumeIsolated { NSApp.terminate(nil) }
        }
    }

    public func shutdown(retrySaving: @Sendable () async -> Bool = { false }) async {
        // Termination can bypass the menu's quit action. Setup owns this
        // model, and a viewer may disappear only after shutdown has begun.
        shuttingDown = true
        dismissSetup()
        resourceTask?.cancel()
        resourceTask = nil
        resourceViewers.removeAll()
        for task in modelTransfers.values { task.cancel() }
        for (kind, task) in runtimeTransfers where runtimeInstalls[kind]?.canCancel == true { task.cancel() }
        listener?.cancel()
        approvalRefresh?.cancel()
        approvalsChanged = false
        approvalLoad &+= 1
        refresh?.cancel()
        reconcileRooms = false
        pendingToolRoom = nil
        pendingReviewRoom = nil
        reviewLoad &+= 1
        toolLoad &+= 1
        changedRooms.removeAll()
        await setupCleanup?.value
        setupCleanup = nil
        await coordinator.shutdown(retrySaving: retrySaving)
    }

    func revealRecovery(_ id: Int64) {
        perform {
            let url = try await self.coordinator.recoveryURL(for: id)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    func perform(_ work: @escaping () async throws -> Void) {
        Task {
            do { try await work() } catch { self.error = UserFacingError(error) }
        }
    }

    // MARK: Loading

    public func reloadAll() async {
        do {
            workspaces = try await coordinator.workspaces()
            rooms = try await coordinator.rooms()
            try await reloadAgents()
            installedModels = try await coordinator.installedModels()
            selectedModelID = try await coordinator.selectedModelID()
            allTasks = try await coordinator.tasks()
            try await loadApprovals()
            modelStatus = await coordinator.modelStatus()
            activity = try await coordinator.activityLog()
            benchmarks = try await coordinator.benchmarks()
            // The saved Undo history outlives a relaunch, so the banner offers it again.
            lastConflictResolution = try await coordinator.undoableConflictResolutions().first
            if let project = currentRoom?.workspaceID { memoryProjectID = project }
            if let id = memoryWorkspace?.id { try await readMemories(of: id) } else { memories = [] }
            if case .room(let id) = selection { await loadRoom(id) }
        } catch {
            self.error = UserFacingError(error)
        }
    }

    func loadRoom(_ id: String) async {
        guard currentRoom?.id == id else { return }
        roomLoad &+= 1
        let request = roomLoad
        do {
            #if SHADOWCODE_ROOM_PROBE
            RoomTrace.mark("history.begin")
            #endif
            let page = try await coordinator.conversationPage(roomID: id, including: messageTarget ?? selectedRevisionID)
            let loaded = page.messages
            #if SHADOWCODE_ROOM_PROBE
            RoomTrace.mark("history.read", count: loaded.count)
            #endif
            let tasks = try await coordinator.tasks(roomID: id)
            let mayHaveOlder = Self.mayHaveOlderTasks(tasks)
            var issues = mayHaveOlder
                ? try await coordinator.olderReplyIssues(roomID: id, messages: loaded, listed: tasks) : [:]
            for task in tasks where task.state == .failed || task.state == .cancelled {
                issues[task.id] = Store.ReplyIssue(state: task.state, failureReason: task.failureReason)
            }
            let repairing = changedPlansWhileReading != nil || missingPlansByRoom[id]?.isEmpty == false
            let planPage = repairing && mayHaveOlder
                ? try await coordinator.planTasks(roomID: id) : nil
            try await loadTools(id)
            guard request > appliedRoomLoad, currentRoom?.id == id, !Task.isCancelled else { return }
            appliedRoomLoad = request
            #if SHADOWCODE_ROOM_PROBE
            RoomTrace.mark("publish.begin", count: loaded.count)
            #endif
            messages = loaded
            loadedRoomID = id
            roomTasks = tasks
            if replyIssues != issues { replyIssues = issues }
            if changedPlansWhileReading != nil { overflowRoomPlans = planPage }
            if let missing = missingPlansByRoom.removeValue(forKey: id) {
                // A live event during either read removes its agent from this set.
                for task in Self.planTasks(in: planPage ?? tasks, roomID: id).values where missing.contains(task.ownerAgentID) {
                    plans["\(id):\(task.ownerAgentID)"] = task.plan.isEmpty ? nil : task.plan
                }
            }
            revisionGroups = page.revisions
            revisionLabels = page.versionLabels
            historyGapAfter = page.gapAfter
            // A scroll consumes its target. Keep an older result through room refreshes.
            if let anchor = page.gapAfter { selectedRevisionID = anchor }
            if let selectedRevisionID, !loaded.contains(where: { $0.id == selectedRevisionID }) { self.selectedRevisionID = nil }
            clearFinishedStreams(in: loaded, roomID: id)
            dropMissingTarget()
            #if SHADOWCODE_ROOM_PROBE
            RoomTrace.mark("publish.end", count: tasks.count)
            RoomTrace.tail("model.tail", in: loaded)
            #endif
            try await loadReview(id)
        } catch {
            self.error = UserFacingError(error)
        }
    }

    /// A search also finds messages of other versions. Without this the room would open at its end and say nothing.
    private func dropMissingTarget() {
        guard let id = messageTarget, !messages.contains(where: { $0.id == id }) else { return }
        scrollTarget = nil
        error = UserFacingError(message: "What you chose isn't in the conversation shown here.",
                                nextStep: "A request may already be answered. To see other versions of an edited or regenerated message, use its arrows.")
    }

    private func clearFinishedStreams(in loaded: [Message], roomID: String) {
        guard streamingRooms.values.contains(roomID) else { return }
        for message in loaded where message.complete && streamingRooms[message.id] != nil {
            streaming[message.id] = nil
            streamingRooms[message.id] = nil
        }
    }

    private func loadTools(_ id: String) async throws {
        guard currentRoom?.id == id else { return }
        toolLoad &+= 1
        let ticket = toolLoad
        let log = try await ToolHistory.read(id, from: coordinator)
        guard ticket == toolLoad, currentRoom?.id == id, !Task.isCancelled else { return }
        if !log.records.isEmpty || !roomTools.records.isEmpty {
            roomTools = log
        }
    }

    /// A send announces both a message and a task. Read the latest snapshot once
    /// per burst, leaving the event listener free for tokens and approval cards.
    private func refreshRoom(_ id: String) {
        roomChangeSerial &+= 1
        changedRooms.insert(id)
        scheduleRefresh()
    }

    /// A tool may send many status changes before its reply is complete.
    /// Keep one pending read and do not delay approvals in the event listener.
    func refreshTools(_ id: String) {
        guard currentRoom?.id == id else { return }
        pendingToolRoom = id
        scheduleRefresh()
    }

    /// File comparisons can finish out of order. A later approval or room
    /// change invalidates the older result even if the user comes back.
    private func loadReview(_ id: String) async throws {
        guard currentRoom?.id == id else { return }
        reviewLoad &+= 1
        let ticket = reviewLoad
        let conflicts = try await coordinator.detectEditConflicts(roomID: id)
        guard ticket == reviewLoad, currentRoom?.id == id, !Task.isCancelled else { return }
        editConflicts = conflicts
    }

    private func loadApprovals() async throws {
        try await loadApprovals { try await coordinator.approvals() }
    }

    func loadApprovals(using read: () async throws -> [ApprovalRequest]) async throws {
        approvalLoad &+= 1
        let ticket = approvalLoad
        let latest = try await read()
        guard ticket == approvalLoad, !Task.isCancelled else { return }
        approvals = latest
        pendingApprovals = latest.filter { $0.state == .pending }
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("publish.approvals", count: pendingApprovals.count)
        #endif
        // Stopped, expired or answered elsewhere: there is nothing left to choose.
        if let warned = approvalWarning?.approval.id, !pendingApprovals.contains(where: { $0.id == warned }) { approvalWarning = nil }
        // A full reload can finish in place of a listener refresh. Plan
        // notifications from whichever committed list was published.
        noticeChanges()
    }

    /// An inbox snapshot can include large diffs. Allow the listener to
    /// deliver other events while it loads. Keep one follow-up for changes
    /// during the read, even if a different room is selected in the meantime.
    private func refreshApprovals() {
        // A response already being read may include a withdrawn request.
        // Only the follow-up read may announce the new state.
        approvalLoad &+= 1
        reviewLoad &+= 1
        approvalsChanged = true
        guard approvalRefresh == nil else { return }
        approvalRefresh = Task { [weak self] in
            guard let self else { return }
            defer { approvalRefresh = nil }
            while approvalsChanged && !Task.isCancelled {
                approvalsChanged = false
                try? await loadApprovals()
                guard !Task.isCancelled else { return }
                refreshReview()
            }
        }
    }

    private func refreshReview() {
        guard let id = currentRoom?.id else { return }
        reviewLoad &+= 1
        pendingReviewRoom = id
        scheduleRefresh()
    }

    private func scheduleRefresh() {
        guard refresh == nil else { return }
        refresh = Task { [weak self] in
            guard let self else { return }
            defer { refresh = nil }
            // Show the first change immediately. During a continuous burst leave time
            // for drawing and for the separate approval and token events.
            var interval = 16
            while (reconcileRooms || !changedRooms.isEmpty || pendingToolRoom != nil || pendingReviewRoom != nil) && !Task.isCancelled {
                // Coalesce a burst before building the next snapshot. Stop waiting
                // after four frames even if the sender never pauses. Tokens and
                // approval notifications use separate paths and stay immediate.
                if let id = currentRoom?.id, changedRooms.contains(id), !pendingApprovals.isEmpty {
                    for _ in 0..<4 {
                        let serial = roomChangeSerial
                        do { try await Task.sleep(for: .milliseconds(12)) } catch { return }
                        if roomChangeSerial == serial { break }
                    }
                }
                let reconcile = reconcileRooms
                reconcileRooms = false
                var changed = changedRooms
                if reconcile {
                    changed.formUnion(streamingRooms.values)
                    if let room = currentRoom { changed.insert(room.id) }
                    if let quick = quickChatRoom { changed.insert(quick.id) }
                }
                let tools = pendingToolRoom
                let review = pendingReviewRoom
                changedRooms.removeAll()
                pendingToolRoom = nil
                pendingReviewRoom = nil
                if reconcile {
                    await reconcileProgress { await updateRooms(changed, reconcile: true) }
                } else if !changed.isEmpty {
                    await updateRooms(changed, reconcile: false)
                }
                guard !Task.isCancelled else { return }
                if let tools, !changed.contains(tools) { try? await loadTools(tools) }
                if let review, !changed.contains(review) { try? await loadReview(review) }
                // A long history can take longer to load than the interval.
                // Start the pause after publishing so we never run back to back.
                try? await Task.sleep(for: .milliseconds(interval))
                interval = min(80, interval * 2)
            }
        }
    }

    private func updateRooms(_ changed: Set<String>, reconcile: Bool) async {
        if reconcile {
            let latest = try? await coordinator.rooms()
            guard !Task.isCancelled else { return }
            if let latest { rooms = latest }
        }
        await updateTasks { try await coordinator.tasks() }
        guard !Task.isCancelled else { return }
        if let room = currentRoom, reconcile || changed.contains(room.id) { await loadRoom(room.id) }
        guard !Task.isCancelled else { return }
        let quick = reconcile || QuickChatController.shared.isVisible ? quickChatRoom?.id : nil
        if let quick, reconcile || changed.contains(quick) { await loadQuickChat() }
        guard !Task.isCancelled else { return }
        for (key, room) in streamingRooms where changed.contains(room) && room != currentRoom?.id && room != quick {
            streaming[key] = nil
            streamingRooms[key] = nil
        }
    }

    func updateTasks(using read: () async throws -> [TaskRecord]) async {
        let tasks = try? await read()
        guard !Task.isCancelled else { return }
        if let tasks { allTasks = tasks }
        noticeChanges()
    }

    private static func mayHaveOlderTasks(_ tasks: [TaskRecord]) -> Bool {
        tasks.count >= Store.displayHistoryLimit &&
            tasks.count(where: { $0.state.isTerminal }) >= Store.displayHistoryLimit
    }

    // The store returns newest submissions first, including undispatched
    // prompts. Prefer live work to history, even in a background room.
    private static func planTasks(in tasks: [TaskRecord], roomID: String?, otherRooms: [TaskRecord] = []) -> [String: TaskRecord] {
        var latest: [String: TaskRecord] = [:]
        func consider(_ task: TaskRecord) {
            guard task.state.isActive || task.dispatchedAt != nil || !task.plan.isEmpty else { return }
            let key = "\(task.roomID):\(task.ownerAgentID)"
            if let existing = latest[key] {
                // A paused prompt can be sent after a more recent submission.
                // Keep the store's stable order for equal dispatch times.
                if existing.state.isActive != task.state.isActive {
                    guard task.state.isActive else { return }
                } else {
                    guard (task.dispatchedAt ?? task.createdAt) > (existing.dispatchedAt ?? existing.createdAt) else { return }
                }
            }
            latest[key] = task
        }
        for task in tasks where task.roomID == roomID { consider(task) }
        for task in otherRooms where task.roomID != roomID { consider(task) }
        return latest
    }

    /// Only on real overflow. Leave the listener free to handle approvals. A
    /// fresher token or plan that arrived during a read already has priority.
    func reconcileProgress(after refresh: () async -> Void) async {
        // Receipt of a later event matters even when its value matches the
        // one before the read. Only one refresh loop owns these sets.
        changedPlansWhileReading = []
        defer {
            changedPlansWhileReading = nil
            overflowRoomPlans = nil
            repliesBeingRead = nil
        }
        await refresh()
        guard !Task.isCancelled else { return }
        // The room snapshot was read after the global task list.
        let loaded = loadedRoomID
        // A full global page can include an older dispatch for the same
        // agent while hiding a later one. Only live work is never clipped.
        let background = Self.mayHaveOlderTasks(allTasks) ? allTasks.filter { $0.state.isActive } : allTasks
        let latest = Self.planTasks(in: overflowRoomPlans ?? roomTasks, roomID: loaded, otherRooms: background)
        for (key, task) in latest where changedPlansWhileReading?.contains(key) == false {
            plans[key] = task.plan.isEmpty ? nil : task.plan
        }
        // Defer incomplete background history until the room opens.
        // Don't issue a read for every room or show an obsolete plan.
        missingPlansByRoom.removeAll()
        for room in rooms {
            for agent in room.agentIDs {
                let key = "\(room.id):\(agent)"
                guard latest[key] == nil, changedPlansWhileReading?.contains(key) == false else { continue }
                if plans[key] != nil { plans[key] = nil }
                if room.id != loaded { missingPlansByRoom[room.id, default: []].insert(agent) }
            }
        }
        let visible = messages.lazy.filter { !$0.complete }.map(\.id)
        let quick = quickTranscript.lazy.filter { !$0.complete }.map(\.id)
        let ids = Set(visible).union(quick)
        guard !ids.isEmpty else { return }
        repliesBeingRead = ids
        let replies = await coordinator.currentReplies(for: ids)
        guard !Task.isCancelled else { return }
        for transcript in [messages, quickTranscript] {
            for message in transcript where !message.complete {
                if let body = replies[message.id], repliesBeingRead?.contains(message.id) == true {
                    streaming[message.id] = body
                    streamingRooms[message.id] = message.roomID
                }
            }
        }
    }

    func refreshRoomSnapshots() {
        reconcileRooms = true
        scheduleRefresh()
    }

    func handle(_ event: CoordinatorEvent) async {
        switch event {
        case .workspacesChanged: workspaces = (try? await coordinator.workspaces()) ?? workspaces
        case .roomsChanged:
            rooms = (try? await coordinator.rooms()) ?? rooms
            // A branch switch changes which messages the room shows.
            if let id = currentRoom?.id { await loadRoom(id) }
        case .agentsChanged:
            try? await reloadAgents()
            rooms = (try? await coordinator.rooms()) ?? rooms
        case .messagesChanged(let roomID), .tasksChanged(let roomID):
            refreshRoom(roomID)
        case .roomSnapshotsChanged:
            refreshRoomSnapshots()
        case .streaming(let roomID, let messageID, let body):
            // Kept for any room: the quick chat panel may show a room the window doesn't.
            repliesBeingRead?.remove(messageID)
            streaming[messageID] = body
            streamingRooms[messageID] = roomID
        case .approvalsChanged:
            refreshApprovals()
        case .sessionsChanged:
            liveAgentIDs = await coordinator.liveAgentIDs()
        case .toolCalls(let roomID):
            refreshTools(roomID)
        case .plan(let roomID, let agentID, let steps):
            let key = "\(roomID):\(agentID)"
            changedPlansWhileReading?.insert(key)
            missingPlansByRoom[roomID]?.remove(agentID)
            plans[key] = steps.isEmpty ? nil : steps
        case .memoryChanged(let workspaceID):
            if memoryWorkspace?.id == workspaceID { try? await readMemories(of: workspaceID) }
        case .memorySnapshotChanged:
            if let id = memoryWorkspace?.id { try? await readMemories(of: id) }
        case .modelsChanged:
            installedModels = (try? await coordinator.installedModels()) ?? installedModels
            selectedModelID = try? await coordinator.selectedModelID()
            benchmarks = (try? await coordinator.benchmarks()) ?? benchmarks
            onboarding?.modelsChanged()
        case .modelStatus(let status):
            modelStatus = status
            modelFootprint = await coordinator.modelFootprint()
        case .download(let progress):
            downloads[progress.modelID] = progress
        case .activity:
            activity = (try? await coordinator.activityLog()) ?? activity
        case .recovered(let report):
            recovery = report
        case .modelQueue(let snapshot):
            if modelQueue != snapshot { modelQueue = snapshot }
        case .notSaved(let text):
            error = UserFacingError(message: text, nextStep: "Check that your disk has free space.")
        }
    }

    // MARK: Notifications

    /// Compares what changed since the last look and hands the notifier what is worth a
    /// notification (a task finished or failed, an agent is waiting for approval).
    private func noticeChanges() {
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("notice.begin")
        defer { RoomTrace.mark("notice.end") }
        #endif
        guard let previousTasks = knownTaskStates, let previousApprovals = knownApprovalIDs else { return }
        let planned = NotificationPlanner.plan(previousStates: previousTasks, tasks: allTasks, previousApprovalIDs: previousApprovals,
                                               approvals: pendingApprovals, agents: agentDirectory,
                                               rooms: Dictionary(uniqueKeysWithValues: rooms.map { ($0.id, $0) }))
        let expired = NotificationPlanner.expired(previousApprovalIDs: previousApprovals, approvals: approvals, agents: agentDirectory)
        knownTaskStates = Dictionary(uniqueKeysWithValues: allTasks.map { ($0.id, $0.state) })
        knownApprovalIDs = Set(pendingApprovals.map(\.id))
        for item in planned { announcer.announce(item.announcement, urgent: item.urgent) }
        for text in expired { announcer.announce(text) }
        if !planned.isEmpty { notifier.post(planned, appIsActive: NSApp?.isActive ?? true) }
    }

    /// Set by the main window's view: SwiftUI's own window and Settings actions, so the menu
    /// bar item and Quick Chat can reopen a closed main window.
    public var openMainWindowAction: (() -> Void)?
    public var openSettingsAction: (() -> Void)?

    public func showMainWindow() {
        NSApp.activate()
        if let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" && $0.isVisible }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            openMainWindowAction?()
        }
    }

    /// Opens what a notification points at.
    public func open(_ target: NotificationTarget) {
        showMainWindow()
        switch target {
        case .room(let id): selection = .room(id)
        case .inbox: selection = .inbox
        }
    }

    // MARK: Resources

    /// Measures resources every 2 seconds while at least one viewer is showing them, and
    /// not at all otherwise (no idle cost).
    public var isMeasuringResources: Bool { resourceTask != nil }

    public func showResources(_ viewer: String, visible: Bool) {
        guard !shuttingDown else { return }
        if visible { resourceViewers.insert(viewer) } else { resourceViewers.remove(viewer) }
        if resourceViewers.isEmpty {
            resourceTask?.cancel()
            resourceTask = nil
        } else if resourceTask == nil {
            resourceTask = Task { [weak self] in
                while !Task.isCancelled {
                    guard let self else { return }
                    let snapshot = await self.coordinator.resourceSnapshot()
                    guard !Task.isCancelled else { return }
                    self.resources = snapshot
                    try? await Task.sleep(for: .seconds(2))
                }
            }
        }
    }

    // MARK: Quick chat

    /// The room the quick chat panel talks to (remembered).
    public var quickChatRoomID: String? {
        didSet {
            settings.set(quickChatRoomID, forKey: "quickChat.room")
        }
    }
    private var quickTranscript: [Message] = []
    public var quickChatMessages: [Message] {
        // The panel can follow the window when a pin is missing or archived.
        guard let id = quickChatRoom?.id, quickTranscript.first?.roomID == id else { return [] }
        return quickTranscript
    }
    private var streamingRooms: [String: String] = [:]

    public var quickChatRoom: Room? {
        let open = rooms.filter { !$0.isArchived }
        return open.first { $0.id == quickChatRoomID } ?? currentRoom.flatMap { room in open.first { $0.id == room.id } } ?? open.first
    }

    public func loadQuickChat() async {
        guard !Task.isCancelled else { return }
        guard let room = quickChatRoom else { quickTranscript = []; return }
        let loaded = (try? await coordinator.recentMessages(roomID: room.id, limit: 6)) ?? []
        guard room.id == quickChatRoom?.id, !Task.isCancelled else { return }
        quickTranscript = loaded
        clearFinishedStreams(in: loaded, roomID: room.id)
    }

    // MARK: Actions

    // Track changes at the time of input. The view may disappear, or Quit may
    // arrive, before the delayed autosave runs. Typing must not redraw the room.
    @ObservationIgnored private var pendingDrafts: [String: Draft] = [:]

    // Keep the audience of an inspected draft across room switches during
    // this session. Store only IDs and the exact SQLite revision, never text.
    @ObservationIgnored private var inspectedDrafts: [String: (revision: Double, ids: Set<String>)] = [:]

    func rememberRecipients(_ ids: Set<String>, for draft: Draft) {
        inspectedDrafts[draft.roomID] = (draft.updatedAt.timeIntervalSince1970, ids)
    }

    func inspectedRecipients(for draft: Draft) -> Set<String>? {
        guard let saved = inspectedDrafts[draft.roomID],
              saved.revision == draft.updatedAt.timeIntervalSince1970 else { return nil }
        return saved.ids
    }

    @ObservationIgnored private var lastDraftTime: Double = 0

    /// Order keystrokes even across a wall-clock correction. Advance the exact
    /// seconds value bound to SQLite, including edits during an outstanding Send.
    @discardableResult
    func stageDraft(_ input: Draft) -> Date {
        var draft = input
        lastDraftTime = max(lastDraftTime.nextUp, input.updatedAt.timeIntervalSince1970)
        draft.updatedAt = Date(timeIntervalSince1970: lastDraftTime)
        pendingDrafts[draft.roomID] = draft
        inspectedDrafts[draft.roomID] = nil
        return draft.updatedAt
    }

    // A room switch destroys the view, but the submission still owns its
    // revision. Quick Chat and the room editor are independent composers.
    private struct ComposerID: Hashable {
        let roomID: String
        let quickChat: Bool
    }
    struct Submission {
        let revision: Date
        let delivery: Task<Bool, Never>
        var delayed = false
    }
    private var submissions: [ComposerID: Submission] = [:]

    func submission(in roomID: String, quickChat: Bool = false) -> Submission? {
        submissions[ComposerID(roomID: roomID, quickChat: quickChat)]
    }

    func roomDraft(_ id: String) async throws -> Draft? {
        var draft = pendingDrafts[id]
        if draft == nil {
            let saved = try await coordinator.draft(roomID: id)
            draft = pendingDrafts[id] ?? saved
        }
        if let draft, let sending = submission(in: id), draft.updatedAt <= sending.revision { return nil }
        return draft
    }

    func flushDraft(_ id: String) async throws {
        guard let draft = pendingDrafts[id] else { return }
        let saved = try await coordinator.saveDraft(draft)
        guard pendingDrafts[id] == draft else { return }
        guard saved else {
            let latest = try await coordinator.latestDraftTime()
            lastDraftTime = max(lastDraftTime, latest)
            guard pendingDrafts[id] == draft else { return }
            throw ShadowError.conflict("A newer draft is already saved. Your text is still here. Copy it or edit it again to save a new version.")
        }
        pendingDrafts[id] = nil
    }

    func prepareToQuit() async throws {
        while let id = pendingDrafts.keys.first { try await flushDraft(id) }
    }

    /// A send can be waiting for the writer without a task row yet. Let each
    /// accepted submission settle before asking the store what Quit will stop.
    func settleSubmissions() async -> Bool {
        while !submissions.isEmpty {
            for submission in submissions.values {
                guard await submission.delivery.value else { return false }
            }
        }
        // Give the user the chance to copy the failed message before closing.
        return error?.unsentText == nil
    }

    /// Register synchronously so repeated Return, a room switch and Quit all
    /// observe the submission even before its first turn on the main actor.
    @discardableResult
    func submit(_ draft: Draft, attachmentList: String, quickChat: Bool, expectedRecipients: Set<String>? = nil,
                onSuccess: @escaping @MainActor () -> Void = {}) -> Task<Bool, Never>? {
        let key = ComposerID(roomID: draft.roomID, quickChat: quickChat)
        guard submissions[key] == nil else { return nil }
        let delivery = Task {
            // Short commits should not flash a busy indicator.
            let indicator = Task {
                try await Task.sleep(for: .milliseconds(200))
                if !Task.isCancelled { submissions[key]?.delayed = true }
            }
            defer {
                indicator.cancel()
                submissions[key] = nil
            }
            guard await deliver(draft, attachmentList: attachmentList, quickChat: quickChat, expectedRecipients: expectedRecipients) else { return false }
            onSuccess()
            return true
        }
        submissions[key] = Submission(revision: draft.updatedAt, delivery: delivery)
        return delivery
    }

    /// A late selection change must never route a draft to the newly selected room.
    private func deliver(_ draft: Draft, attachmentList: String, quickChat: Bool, expectedRecipients: Set<String>?) async -> Bool {
        do {
            guard (quickChat ? quickChatRoom : currentRoom)?.id == draft.roomID else {
                // Keep the original room's text even if the composer has already
                // disappeared. Quick Chat must never replace a room's saved draft.
                if !quickChat { try await coordinator.saveDraft(draft) }
                throw ShadowError.conflict("The selected room changed. Review your draft before sending.")
            }
            try await coordinator.sendDraft(draft, attachmentList: attachmentList, quickChat: quickChat,
                                            expectedRecipients: expectedRecipients)
            if !quickChat, inspectedRecipients(for: draft) != nil { inspectedDrafts[draft.roomID] = nil }
            if quickChat { await loadQuickChat() }
            else if let staged = pendingDrafts[draft.roomID], staged.updatedAt <= draft.updatedAt {
                pendingDrafts[draft.roomID] = nil
            }
            return true
        } catch {
            // A rejected recipient or a room switch can leave the first text
            // just as hard to recover as a failed write. The editor may now
            // contain the user's next thought, and Quick Chat has no autosave.
            let origin = quickChat ? "Quick Chat" : rooms.first(where: { $0.id == draft.roomID })?.title
            let detail = [origin, error.localizedDescription, (error as? ShadowError)?.nextStep,
                          "You can copy the original text even if you kept typing. Check the draft before trying again."]
                .compactMap { $0 }.joined(separator: "\n\n")
            var failure = UserFacingError(message: "Message not sent", nextStep: detail)
            failure.unsentText = draft.body
            self.error = failure
            return false
        }
    }

    /// The new text decides who gets it: a stored mention counts only while its name is still there.
    func editMessage(_ message: Message, newText: String) async throws {
        let everyone = Array(agentDirectory.values)
        try await coordinator.editMessage(message.id, newText: newText) { previous, edited in
            MentionQuery.retained(message.mentions, from: previous, to: edited, agents: everyone)
        }
    }

    public func regenerate(_ message: Message) { perform { _ = try await self.coordinator.regenerate(message.id) } }
    public func showRevision(_ message: Message) {
        showRevision(message.id, in: message.roomID)
    }
    func showRevision(_ id: String, in roomID: String) {
        perform {
            try await self.coordinator.showRevision(id)
            guard self.currentRoom?.id == roomID else { return }
            // Ignore loads started before the switch completed. Keep the
            // requested row through subsequent event-driven refreshes.
            self.appliedRoomLoad = self.roomLoad
            self.selectedRevisionID = id
            self.scrollTarget = id
        }
    }
    public func setPinned(_ pinned: Bool, message: Message) {
        perform { try await self.coordinator.setMessagePinned(pinned, messageID: message.id) }
    }

    /// Tasks started by one message (same correlation), for "Sent to …" under it.
    public func tasks(for message: Message) -> [TaskRecord] {
        originalTasksByCorrelation[message.correlationID] ?? []
    }

    public func stop(_ task: TaskRecord) { perform { try await self.coordinator.stop(taskID: task.id) } }

    public func stopCurrentRoom() {
        let active = roomTasks.filter { !$0.state.isTerminal }
        perform { for task in active { try await self.coordinator.stop(taskID: task.id) } }
    }

    func onOtherVersion(_ task: TaskRecord) -> Bool {
        guard let room = rooms.first(where: { $0.id == task.roomID }) else { return false }
        return room.activeBranchID != task.branchID
    }

    func openVersion(_ task: TaskRecord) {
        perform {
            try await self.coordinator.showTaskVersion(task.id)
            self.rooms = try await self.coordinator.rooms()
            self.selection = .room(task.roomID)
        }
    }

    func resumeRecovered(_ report: Store.RecoveryReport) {
        perform {
            let count = try await self.coordinator.resumeHeld(Set(report.held))
            if count < report.held.count {
                self.error = UserFacingError(ShadowError.conflict(
                    "Some messages were no longer eligible. Review paused rooms and earlier versions in Activity."))
            }
            self.recoveryDismissed = true
        }
    }

    public func retry(_ task: TaskRecord) { perform { _ = try await self.coordinator.retry(taskID: task.id) } }
    public func pause(_ task: TaskRecord) { perform { try await self.coordinator.pause(taskID: task.id) } }
    public func dismissAttention(_ task: TaskRecord) { perform { try await self.coordinator.dismissAttention(taskID: task.id) } }

    /// Failed tasks the user hasn't seen to (Inbox "Needs attention").
    public private(set) var attentionTasks: [TaskRecord] = []
    /// What the Inbox badge counts.
    public var inboxCount: Int { pendingApprovals.count + attentionTasks.count }
    public func resume(_ task: TaskRecord) { perform { try await self.coordinator.resume(taskID: task.id) } }

    public func togglePause() {
        guard let room = currentRoom else { return }
        perform { try await self.coordinator.setPaused(!room.paused, roomID: room.id) }
    }

    public func decide(_ approval: ApprovalRequest, allow: Bool) { decide(approval, allow: allow, despite: nil) }

    private func decide(_ approval: ApprovalRequest, allow: Bool, despite changes: NewerChanges?) {
        // Approve Once never sends a standing permission.
        let option = allow ? approval.options.first { $0.kind == "allow_once" }
                           : approval.options.first { $0.kind == "reject_once" } ?? approval.options.first { !$0.allows }
        guard let option else {
            error = UserFacingError(message: allow ? "This request can’t be approved once." : "This request can’t be answered.",
                                    nextStep: allow ? "The agent only offers a standing permission. Deny it, then ask the agent to try another way."
                                        : "Stop the task to end it. Requests also expire on their own.")
            return
        }
        perform {
            do {
                try await self.coordinator.decide(approvalID: approval.id, optionID: option.id, despite: changes)
            } catch let newer as NewerChanges where self.pendingApprovals.contains(where: { $0.id == approval.id }) {
                self.approvalWarning = ApprovalWarning(approval: approval, changes: newer)
            }
        }
    }

    /// The second choice in the alert. It holds only for the files as the alert described them.
    func approveAnyway(_ warning: ApprovalWarning) {
        guard ContinuousClock.now >= warning.shown + ApprovalGate.settling else {
            // A click that was already on its way when the alert came up. Ask again.
            Task { approvalWarning = ApprovalWarning(approval: warning.approval, changes: warning.changes) }
            return
        }
        decide(warning.approval, allow: true, despite: warning.changes)
    }

    public func createRoom(title: String, workspaceID: String, agentIDs: [String], objective: String = "",
                           instructions: String = "", budget: Budget? = nil) async throws {
        let room = try await coordinator.createRoom(workspaceID: workspaceID, title: title, agentIDs: agentIDs,
                                                    objective: objective, instructions: instructions, budget: budget)
        rooms = try await coordinator.rooms()
        selection = .room(room.id)
        composerFocusToken += 1
    }

    public func saveRoom(_ room: Room) async throws {
        try await coordinator.updateRoom(room)
        rooms = try await coordinator.rooms()
    }

    public func setPinned(_ pinned: Bool, room: Room) { perform { try await self.coordinator.setPinned(pinned, roomID: room.id) } }

    /// Moves a pinned room up (-1) or down (+1) among the pinned rooms.
    public func movePinned(_ room: Room, by offset: Int) {
        var pinned = Room.sidebarOrder(rooms.filter(\.isPinned)).map(\.id)
        guard let index = pinned.firstIndex(of: room.id), pinned.indices.contains(index + offset) else { return }
        pinned.swapAt(index, index + offset)
        perform { try await self.coordinator.reorderPinned(pinned) }
    }

    public func duplicate(_ room: Room, includeAgents: Bool = true) {
        perform {
            let copy = try await self.coordinator.duplicateRoom(room.id, includeAgents: includeAgents)
            self.rooms = try await self.coordinator.rooms()
            self.selection = .room(copy.id)
        }
    }

    public func setArchived(_ archived: Bool, room: Room) {
        perform {
            try await self.coordinator.setArchived(archived, roomID: room.id)
            if archived, self.currentRoom?.id == room.id, !self.showArchived { self.selection = nil }
        }
    }

    public func saveTemplate(name: String, from room: Room) {
        perform { _ = try await self.coordinator.saveTemplate(name: name, from: room.id) }
    }

    static let exportNotice = "Includes the project name, room details, instructions and saved messages, including earlier edits. Check for secrets and private text before sharing."

    /// Asks where to save, then writes the room's conversation.
    public func export(_ room: Room, format: RoomExportFormat) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(room.title).\(format == .markdown ? "md" : "json")"
        panel.allowedContentTypes = [format == .markdown ? .init(filenameExtension: "md") ?? .plainText : .json]
        panel.message = Self.exportNotice
        guard panel.runModal() == .OK, let url = panel.url else { return }
        exports.save(to: url) { [coordinator] in
            try await coordinator.exportRoom(room.id, format: format)
        } onFailure: { [weak self] error in
            self?.error = error
        }
    }

    /// The folder's project. A known folder keeps its project and memories; a new one gets a project.
    func project(for folder: URL) async throws -> Workspace {
        try await coordinator.addWorkspace(name: folder.lastPathComponent, folder: folder)
    }

    /// Removes a project's rooms and memories from ShadowCode. Its folder is never touched.
    func removeProject(_ workspace: Workspace) {
        perform {
            try await self.coordinator.removeWorkspace(workspace.id)
            self.workspaces = try await self.coordinator.workspaces()
            self.rooms = try await self.coordinator.rooms()
            if case .room(let id) = self.selection, !self.rooms.contains(where: { $0.id == id }) { self.selection = nil }
            self.pendingDeletions.removeAll { $0.room.workspaceID == workspace.id }
            if self.memoryProjectID == workspace.id { self.memoryProjectID = nil }
            self.allTasks = try await self.coordinator.tasks()
            try await self.loadApprovals()
        }
    }

    public func chooseProjectFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Open Project"
        panel.message = "Choose the folder agents will work in."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        openProject(url)
    }

    /// Opens a folder as a project (from the Open panel, Finder "Open With" or the Dock icon)
    /// at its first active room, or in a new room with the connected agents.
    public func openProject(_ url: URL) {
        perform {
            // Earlier versions could add a folder twice, so look in every project that has it.
            // Off the main thread: a project may be on a slow network drive.
            let known = await Task.detached { [workspaces = self.workspaces] in Workspace.projects(of: url, among: workspaces) }.value
            if let room = self.rooms.first(where: { known.contains($0.workspaceID) && !$0.isArchived }) {
                self.selection = .room(room.id)
                return
            }
            let workspace = try await self.project(for: url)
            self.workspaces = try await self.coordinator.workspaces()
            let room = try await self.coordinator.createRoom(workspaceID: workspace.id, title: url.lastPathComponent,
                                                             agentIDs: self.agents.map(\.id))
            self.rooms = try await self.coordinator.rooms()
            self.selection = .room(room.id)
        }
    }

    func setParticipant(_ included: Bool, agentID: String, roomID: String) {
        perform { try await self.coordinator.setParticipant(included, agentID: agentID, roomID: roomID) }
    }

    public func setRoomAgents(_ room: Room, agentIDs: [String]) {
        var updated = room
        updated.agentIDs = agentIDs
        perform { try await self.coordinator.updateRoom(updated) }
    }

    public func renameRoom(_ room: Room, to title: String) {
        var updated = room
        updated.title = title
        perform { try await self.coordinator.updateRoom(updated) }
    }

    public func deleteRoom(_ room: Room) {
        perform {
            try await self.flushDraft(room.id)
            let (deadline, end) = try await self.coordinator.deleteRoomForUndo(room.id)
            if self.currentRoom?.id == room.id { self.selection = nil }
            guard end > .now else { return }
            self.pendingDeletions.append(PendingDeletion(room: room, deadline: deadline, end: end))
            try? await Task.sleep(until: end, clock: .continuous)
            self.pendingDeletions.removeAll { $0.room.id == room.id && $0.deadline == deadline && $0.end == end }
        }
    }

    /// The newest deletion whose banner is still open.
    var deletionInBanner: PendingDeletion? { pendingDeletions.last { !$0.bannerClosed && $0.end > .now } }

    func closeDeletionBanner(_ deletion: PendingDeletion) {
        if let index = pendingDeletions.firstIndex(where: { $0.room.id == deletion.room.id && $0.deadline == deletion.deadline && $0.end == deletion.end }) {
            pendingDeletions[index].bannerClosed = true
        }
    }

    public func undoDelete() {
        if let deletion = pendingDeletion { undoDelete(deletion) }
    }

    func undoDelete(_ deletion: PendingDeletion) {
        let id = deletion.room.id
        // A failed write must leave this Undo available until the original deadline.
        // A stale banner must never undo a later deletion of the same room.
        guard deletion.end > .now, pendingDeletions.contains(where: { $0.room.id == id && $0.deadline == deletion.deadline && $0.end == deletion.end }),
              restoringRooms.insert(id).inserted else { return }
        perform {
            defer { self.restoringRooms.remove(id) }
            let restored = try await self.coordinator.undoDeleteRoom(id)
            self.pendingDeletions.removeAll { $0.room.id == id && $0.deadline == deletion.deadline && $0.end == deletion.end }
            if restored {
                self.rooms = try await self.coordinator.rooms()
                self.selection = .room(deletion.room.id)
            } else {
                self.error = UserFacingError(message: "The room was already removed for good.", nextStep: nil)
            }
        }
    }

    public func remember(_ message: Message) {
        perform {
            let record = try await self.coordinator.remember(messageID: message.id, roomID: message.roomID)
            // The new note awaits review, which another choice would hide.
            self.memoryFilter = MemoryView.Filter.all.rawValue
            self.showMemory(of: record.workspaceID)
        }
    }

    /// The editor closes only after this returns.
    public func saveMemory(_ record: MemoryRecord) async throws { try await coordinator.saveMemory(record) }
    public func reviewMemory(_ record: MemoryRecord, approve: Bool) {
        perform { try await self.coordinator.reviewMemory(record.id, approve: approve) }
    }

    /// Asks where to save, then writes the chosen memories (all when `ids` is nil).
    public func exportMemories(ids: Set<String>?, format: RoomExportFormat) {
        guard let workspace = memoryWorkspace else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(workspace.name) memory.\(format.fileExtension)"
        panel.allowedContentTypes = [format == .markdown ? .init(filenameExtension: "md") ?? .plainText : .json]
        panel.message = "Each record with its review state and where it came from."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        exports.save(to: url) { [coordinator] in
            try await coordinator.exportMemories(workspaceID: workspace.id, ids: ids, format: format)
        } onFailure: { [weak self] error in
            self?.error = error
        }
    }

    /// Opens the conversation a memory came from, at its message.
    public func showSource(of record: MemoryRecord) {
        guard let roomID = record.sourceRoomID, rooms.contains(where: { $0.id == roomID }) else { return }
        selection = .room(roomID)
        scrollTarget = record.sourceMessageID
    }
    public func deleteMemory(_ record: MemoryRecord) { perform { try await self.coordinator.deleteMemory(record) } }

    public func download(_ model: CatalogModel) {
        guard modelTransfers[model.id] == nil, downloads[model.id]?.phase != .verifying else { return }
        downloads[model.id] = DownloadProgress(modelID: model.id, phase: .downloading, received: 0, total: model.sizeBytes)
        modelTransfers[model.id] = Task {
            defer { modelTransfers[model.id] = nil }
            let phase: DownloadProgress.Phase
            do {
                try await withProgress({ (update: DownloadProgress) in
                    self.downloads[model.id] = update
                }) { report in
                    try await coordinator.download(model, consented: true, progress: report)
                }
                phase = .installed
            } catch ShadowError.cancelled {
                phase = .cancelled
            } catch {
                phase = .failed(error.localizedDescription)
                self.error = UserFacingError(error)
            }
            downloads[model.id] = DownloadProgress(modelID: model.id, phase: phase,
                                                   received: phase == .installed ? model.sizeBytes : 0, total: model.sizeBytes)
        }
    }

    func canCancelDownload(_ model: CatalogModel) -> Bool {
        guard let progress = downloads[model.id], modelTransfers[model.id] != nil else { return false }
        return progress.phase == .downloading || progress.phase == .verifying
    }

    public func cancelDownload(_ model: CatalogModel) {
        if canCancelDownload(model) { modelTransfers[model.id]?.cancel() }
    }

    public func importModel(_ model: CatalogModel) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.data]
        panel.message = "Choose \(model.fileName). ShadowCode checks that it matches the published file before using it."
        panel.prompt = "Use This File"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        downloads[model.id] = DownloadProgress(modelID: model.id, phase: .verifying, received: 0, total: model.sizeBytes)
        perform {
            do {
                try await self.coordinator.importModel(model, from: url)
                self.downloads[model.id] = DownloadProgress(modelID: model.id, phase: .installed, received: model.sizeBytes, total: model.sizeBytes)
            } catch {
                self.downloads[model.id] = DownloadProgress(modelID: model.id, phase: .failed(error.localizedDescription), received: 0, total: model.sizeBytes)
                throw error
            }
        }
    }

    /// Imports a model file opened with ShadowCode (Finder "Open With", drag and drop).
    /// The file must be one of the catalog models; its checksum is verified before use.
    public func importModelFile(_ url: URL) {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? -1
        guard let entry = ModelCatalog.all.first(where: { $0.sizeBytes == size }) else {
            error = UserFacingError(message: "ShadowCode doesn't know this model file.",
                                    nextStep: "Models lists the models ShadowCode has checked. Download one there, or open its published file.")
            return
        }
        selection = .models
        downloads[entry.id] = DownloadProgress(modelID: entry.id, phase: .verifying, received: 0, total: entry.sizeBytes)
        perform {
            do {
                try await self.coordinator.importModel(entry, from: url)
                self.downloads[entry.id] = DownloadProgress(modelID: entry.id, phase: .installed, received: entry.sizeBytes, total: entry.sizeBytes)
            } catch {
                self.downloads[entry.id] = DownloadProgress(modelID: entry.id, phase: .failed(error.localizedDescription), received: 0, total: entry.sizeBytes)
                throw error
            }
        }
    }

    public func deleteModel(_ deletion: ModelDeletion) { perform { try await self.coordinator.deleteModel(deletion) } }
    public func selectModel(_ id: String) { perform { try await self.coordinator.selectModel(id) } }
    public func unloadModel() { perform { try await self.coordinator.unloadModel() } }

    public func loadModel(_ id: String) { perform { try await self.coordinator.loadModel(id) } }

    public func removeAgent(_ agent: AgentRecord, deletingFolder: Bool = false) {
        perform { try await self.coordinator.removeAgent(agent.id, deletingFolder: deletingFolder) }
    }

    public func resolveConflict(_ conflict: EditConflict, choice: EditConflictResolution) {
        perform {
            let record = try await self.coordinator.resolveEditConflict(conflict, choice: choice)
            self.lastConflictResolution = record
            self.resolvingConflict = nil
            self.announcer.announceResult(record.outcomeSummary)
            if let id = self.currentRoom?.id { try await self.loadReview(id) }
        }
    }

    public func undoLastConflictResolution() {
        guard let record = lastConflictResolution else { return }
        perform {
            _ = try await self.coordinator.undoEditConflictResolution(record.id)
            if self.lastConflictResolution?.id == record.id {
                self.lastConflictResolution = try await self.coordinator.undoableConflictResolutions().first
            }
            if let id = self.currentRoom?.id { try await self.loadReview(id) }
        }
    }

    /// Visible state for the sidebar's status line, from real process and task state.
    public var statusLine: (text: String, symbol: String) {
        let working = workingAgentCount
        let waiting = pendingApprovals.count
        var parts: [String] = []
        if waiting > 0 { parts.append("\(waiting) waiting for you") }
        if working > 0 { parts.append("\(working) \(working == 1 ? "agent" : "agents") working") }
        switch modelStatus {
        case .ready: parts.append("Model ready")
        case .loading: parts.append("Loading model")
        case .restarting: parts.append("Restarting model")
        case .failed: parts.append("Model problem")
        case .stopped: if parts.isEmpty { parts.append(workspaceSetup == .download ? "No local model" : "Idle") }
        }
        let symbol = waiting > 0 ? "hand.raised.fill" : working > 0 ? "circle.dotted" : {
            if case .failed = modelStatus { return "exclamationmark.triangle.fill" }
            return "circle"
        }()
        return (parts.joined(separator: " · "), symbol)
    }

    public var subtitle: String {
        guard let room = currentRoom else { return "" }
        let agentCount = room.agentIDs.count
        let open = roomTasks.filter { !$0.state.isTerminal }.count
        var parts = ["\(agentCount) \(agentCount == 1 ? "agent" : "agents")", "\(open) open \(open == 1 ? "task" : "tasks")"]
        if case .ready = modelStatus { parts.append("Local model ready") }
        if room.paused { parts.append("Paused") }
        return parts.joined(separator: " • ")
    }
}

public enum ModelSlotState: Equatable, Sendable {
    case serving(loading: Bool)
    /// 1-based place in line, and who holds the model now.
    case waiting(position: Int, behind: String?)

    public var text: String {
        switch self {
        case .serving(let loading): loading ? "Loading the local model…" : "Using the local model"
        case .waiting(let position, let behind):
            "Waiting for the local model (\(position.formatted(.number))\(Self.suffix(position)) in line\(behind.map { ", behind \($0)" } ?? ""))"
        }
    }

    static func suffix(_ n: Int) -> String {
        if (11...13).contains(n % 100) { return "th" }
        switch n % 10 { case 1: return "st"; case 2: return "nd"; case 3: return "rd"; default: return "th" }
    }
}

public struct RuntimeInstallState: Equatable {
    public var release: RuntimeRelease
    /// The person's own copy of the archive; nil when downloading.
    public var archive: URL?
    public var step: RuntimeInstall.Step?
    public var failure: UserFacingError?
    public var isRunning: Bool { failure == nil }
    var canCancel: Bool {
        guard isRunning, archive == nil else { return false }
        switch step {
        case nil, .downloading, .verifying: return true
        case .unpacking, .checking: return false
        }
    }
}

public struct OpenClawSetupState: Equatable {
    public var folder: URL
    public var step: OpenClawInstall.SetupStep?
    public var failure: UserFacingError?
}
