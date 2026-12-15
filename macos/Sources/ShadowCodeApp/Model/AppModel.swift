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
}

public struct UserFacingError: Identifiable, Equatable {
    public let id = UUID()
    public var message: String
    public var nextStep: String?

    init(_ error: Error) {
        message = error.localizedDescription
        nextStep = (error as? ShadowError)?.nextStep
    }

    init(message: String, nextStep: String?) {
        self.message = message
        self.nextStep = nextStep
    }
}

/// The main-actor view model. It holds what the views show, calls the coordinator for
/// every change and refreshes from coordinator events. It never touches the database or
/// starts a process itself.
@MainActor @Observable
public final class AppModel {
    public let coordinator: Coordinator
    public var workspaces: [Workspace] = []
    public var rooms: [Room] = []
    /// Agents the user has now.
    public var agents: [AgentRecord] = []
    /// Current and removed agents by ID, so history keeps each sender's name and picture.
    public var agentDirectory: [String: AgentRecord] = [:]
    public var selection: SidebarItem? {
        didSet { if case .room(let id) = selection { Task { await loadRoom(id) } } }
    }
    public var messages: [Message] = []
    public var streaming: [String: String] = [:]
    public var roomTasks: [TaskRecord] = []
    public var allTasks: [TaskRecord] = []
    public var approvals: [ApprovalRequest] = []
    public var pendingApprovals: [ApprovalRequest] = []
    public var plans: [String: [PlanStep]] = [:]
    public var toolCalls: [ToolCallRecord] = []
    /// Agents with a session open right now (real process state, for the status line).
    public var liveAgentIDs: Set<String> = []
    public var memories: [MemoryRecord] = []
    public var installedModels: [InstalledModel] = []
    public var selectedModelID: String?
    public var modelStatus: ProviderStatus = .stopped
    public var modelFootprint: Int64?
    public var downloads: [String: DownloadProgress] = [:]
    public var activity: [ActivityEvent] = []
    public var error: UserFacingError?
    public var recovery: Store.RecoveryReport?
    /// Hidden by default (kit: one primary content area); the choice is remembered.
    public var showInspector = UserDefaults.standard.bool(forKey: "inspector.visible") {
        didSet { UserDefaults.standard.set(showInspector, forKey: "inspector.visible") }
    }
    public var sidebarHidden = false
    /// The main window's height, so sheets never extend past it (kit minimum 560).
    public var windowHeight: CGFloat = 780

    /// A sheet's height: its ideal, or what fits in the window with a margin.
    public func sheetHeight(_ ideal: CGFloat) -> CGFloat { min(ideal, max(380, windowHeight - 48)) }
    /// Sidebars and inspector hidden; the conversation fills the window.
    public var presentationMode = false
    public var showAddAgent = false
    public var roomEditor: RoomEditorRequest?
    public var editingAgent: AgentRecord?
    public var showCommandPalette = false
    public var showArchived = false
    public var pendingDeletion: PendingDeletion?
    public var composerFocusToken = 0
    /// ⌘F in a room: the find bar and the message it is on.
    public var showFind = false
    public var findMatchID: String?
    /// A message to bring into view (search result, pinned list).
    public var scrollTarget: String?
    /// Messages with several versions in the current room, by first version.
    public var revisionGroups: [String: [Message]] = [:]
    public var benchmarks: [ModelBenchmark] = []
    public var ready = false
    public var startupFailure: String?
    private var listener: Task<Void, Never>?

    public init(coordinator: Coordinator) {
        self.coordinator = coordinator
    }

    public var currentRoom: Room? {
        if case .room(let id) = selection { return rooms.first { $0.id == id } }
        return nil
    }

    public var currentWorkspace: Workspace? {
        guard let room = currentRoom else { return workspaces.first }
        return workspaces.first { $0.id == room.workspaceID }
    }

    /// Any agent that ever appeared, removed ones included (check `isRemoved`).
    public func agent(_ id: String) -> AgentRecord? { agentDirectory[id] }

    public func roomAgents(_ room: Room) -> [AgentRecord] { room.agentIDs.compactMap(agent).filter { !$0.isRemoved } }

    func reloadAgents() async throws {
        agents = try await coordinator.agents()
        agentDirectory = Dictionary(uniqueKeysWithValues: try await coordinator.agentDirectory().map { ($0.id, $0) })
    }

    public var activeTaskInRoom: Bool { roomTasks.contains { $0.state.isActive || $0.state == .queued } }

    // MARK: Startup

    public func start() async {
        guard listener == nil else { return }
        CustomAvatars.root = coordinator.paths.root
        let events = await coordinator.events()
        listener = Task { [weak self] in
            for await event in events { await self?.handle(event) }
        }
        do {
            recovery = try await coordinator.bootstrap()
            await reloadAll()
            if selection == nil, let first = rooms.first { selection = .room(first.id) }
            // With no rooms yet, the welcome page shows the next setup step.
            ready = true
        } catch {
            startupFailure = error.localizedDescription
        }
    }

    public func shutdown() async {
        listener?.cancel()
        await coordinator.shutdown()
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
            approvals = try await coordinator.approvals()
            pendingApprovals = approvals.filter { $0.state == .pending }
            modelStatus = await coordinator.modelStatus()
            activity = try await coordinator.activityLog()
            benchmarks = try await coordinator.benchmarks()
            if let workspace = currentWorkspace { memories = try await coordinator.memories(workspaceID: workspace.id) }
            if case .room(let id) = selection { await loadRoom(id) }
        } catch {
            self.error = UserFacingError(error)
        }
    }

    func loadRoom(_ id: String) async {
        do {
            let loaded = try await coordinator.messages(roomID: id)
            let tasks = try await coordinator.tasks(roomID: id)
            let calls = try await coordinator.toolCalls(roomID: id)
            let groups = try await coordinator.revisionGroups(roomID: id)
            guard currentRoom?.id == id else { return }
            messages = loaded
            roomTasks = tasks
            toolCalls = calls
            revisionGroups = groups
            streaming = streaming.filter { key, _ in loaded.contains { $0.id == key && !$0.complete } }
            if let workspace = currentWorkspace { memories = try await coordinator.memories(workspaceID: workspace.id) }
        } catch {
            self.error = UserFacingError(error)
        }
    }

    private func handle(_ event: CoordinatorEvent) async {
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
            allTasks = (try? await coordinator.tasks()) ?? allTasks
            if currentRoom?.id == roomID { await loadRoom(roomID) }
        case .streaming(let roomID, let messageID, let body):
            if currentRoom?.id == roomID { streaming[messageID] = body }
        case .approvalsChanged:
            approvals = (try? await coordinator.approvals()) ?? approvals
            pendingApprovals = approvals.filter { $0.state == .pending }
        case .sessionsChanged:
            liveAgentIDs = await coordinator.liveAgentIDs()
        case .toolCalls(let roomID):
            if currentRoom?.id == roomID { toolCalls = (try? await coordinator.toolCalls(roomID: roomID)) ?? toolCalls }
        case .plan(let roomID, let agentID, let steps):
            plans["\(roomID):\(agentID)"] = steps
        case .memoryChanged(let workspaceID):
            if currentWorkspace?.id == workspaceID { memories = (try? await coordinator.memories(workspaceID: workspaceID)) ?? memories }
        case .modelsChanged:
            installedModels = (try? await coordinator.installedModels()) ?? installedModels
            selectedModelID = try? await coordinator.selectedModelID()
            benchmarks = (try? await coordinator.benchmarks()) ?? benchmarks
        case .modelStatus(let status):
            modelStatus = status
            modelFootprint = await coordinator.modelFootprint()
        case .download(let progress):
            downloads[progress.modelID] = progress
        case .activity:
            activity = (try? await coordinator.activityLog()) ?? activity
        case .recovered(let report):
            recovery = report
        }
    }

    // MARK: Actions

    public func send(_ text: String, mentions: [String] = []) {
        guard let room = currentRoom else { return }
        perform { _ = try await self.coordinator.send(text, roomID: room.id, mentions: mentions) }
    }

    public func editMessage(_ message: Message, newText: String) {
        perform { _ = try await self.coordinator.editMessage(message.id, newText: newText, mentions: message.mentions) }
    }

    public func regenerate(_ message: Message) { perform { _ = try await self.coordinator.regenerate(message.id) } }
    public func showRevision(_ message: Message) { perform { try await self.coordinator.showRevision(message.id) } }
    public func setPinned(_ pinned: Bool, message: Message) {
        perform { try await self.coordinator.setMessagePinned(pinned, messageID: message.id) }
    }

    /// Tasks started by one message (same correlation), for "Sent to …" under it.
    public func tasks(for message: Message) -> [TaskRecord] {
        roomTasks.filter { $0.correlationID == message.correlationID && $0.revisionOf == nil }
    }

    public func stop(_ task: TaskRecord) { perform { try await self.coordinator.stop(taskID: task.id) } }

    public func stopCurrentRoom() {
        let active = roomTasks.filter { !$0.state.isTerminal }
        perform { for task in active { try await self.coordinator.stop(taskID: task.id) } }
    }

    public func retry(_ task: TaskRecord) { perform { _ = try await self.coordinator.retry(taskID: task.id) } }
    public func resume(_ task: TaskRecord) { perform { try await self.coordinator.resume(taskID: task.id) } }

    public func togglePause() {
        guard let room = currentRoom else { return }
        perform { try await self.coordinator.setPaused(!room.paused, roomID: room.id) }
    }

    public func decide(_ approval: ApprovalRequest, allow: Bool) {
        let option = allow ? approval.options.first { $0.kind == "allow_once" } ?? approval.options.first { $0.allows }
                           : approval.options.first { $0.kind == "reject_once" } ?? approval.options.first { !$0.allows }
        guard let option else { return }
        perform { try await self.coordinator.decide(approvalID: approval.id, optionID: option.id) }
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

    /// Asks where to save, then writes the room's conversation.
    public func export(_ room: Room, format: RoomExportFormat) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(room.title).\(format == .markdown ? "md" : "json")"
        panel.allowedContentTypes = [format == .markdown ? .init(filenameExtension: "md") ?? .plainText : .json]
        panel.message = "The conversation only: no keys, settings or agent files."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        perform {
            let data = try await self.coordinator.exportRoom(room.id, format: format)
            try data.write(to: url, options: .atomic)
        }
    }

    public func addWorkspace(folder: URL) async throws -> Workspace {
        try await coordinator.addWorkspace(name: folder.lastPathComponent, folder: folder)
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
    /// and creates a room for it with the connected agents.
    public func openProject(_ url: URL) {
        perform {
            if let existing = self.workspaces.first(where: { $0.rootPath == url.standardizedFileURL.path }),
               let room = self.rooms.first(where: { $0.workspaceID == existing.id }) {
                self.selection = .room(room.id)
                return
            }
            let workspace = try await self.addWorkspace(folder: url)
            self.workspaces = try await self.coordinator.workspaces()
            let room = try await self.coordinator.createRoom(workspaceID: workspace.id, title: url.lastPathComponent,
                                                             agentIDs: self.agents.map(\.id))
            self.rooms = try await self.coordinator.rooms()
            self.selection = .room(room.id)
        }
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
            try await self.coordinator.deleteRoom(room.id)
            if self.currentRoom?.id == room.id { self.selection = nil }
            let deletion = PendingDeletion(room: room, deadline: .now.addingTimeInterval(Double(Coordinator.deleteUndoWindow.components.seconds)))
            self.pendingDeletion = deletion
            try? await Task.sleep(for: Coordinator.deleteUndoWindow)
            if self.pendingDeletion == deletion { self.pendingDeletion = nil }
        }
    }

    public func undoDelete() {
        guard let deletion = pendingDeletion else { return }
        pendingDeletion = nil
        perform {
            if try await self.coordinator.undoDeleteRoom(deletion.room.id) {
                self.rooms = try await self.coordinator.rooms()
                self.selection = .room(deletion.room.id)
            } else {
                self.error = UserFacingError(message: "The room was already removed for good.", nextStep: nil)
            }
        }
    }

    public func remember(_ message: Message) {
        perform {
            _ = try await self.coordinator.remember(messageID: message.id, roomID: message.roomID)
            self.selection = .memory
        }
    }

    public func saveMemory(_ record: MemoryRecord) { perform { try await self.coordinator.saveMemory(record) } }
    public func deleteMemory(_ record: MemoryRecord) { perform { try await self.coordinator.deleteMemory(record) } }

    public func download(_ model: CatalogModel) {
        downloads[model.id] = DownloadProgress(modelID: model.id, phase: .downloading, received: 0, total: model.sizeBytes)
        perform { try await self.coordinator.download(model, consented: true) }
    }

    public func cancelDownload(_ model: CatalogModel) { Task { await coordinator.cancelDownload(model.id) } }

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

    public func deleteModel(_ model: InstalledModel) { perform { try await self.coordinator.deleteModel(model.id) } }
    public func selectModel(_ id: String) { perform { try await self.coordinator.selectModel(id) } }
    public func unloadModel() { perform { try await self.coordinator.unloadModel() } }

    public func loadModel(_ id: String) { perform { try await self.coordinator.loadModel(id) } }

    public func removeAgent(_ agent: AgentRecord) { perform { try await self.coordinator.removeAgent(agent.id) } }

    /// Visible state for the sidebar's status line, from real process and task state.
    public var statusLine: (text: String, symbol: String) {
        let working = Set(allTasks.filter { $0.state == .running }.map(\.ownerAgentID)).count
        let waiting = pendingApprovals.count
        var parts: [String] = []
        if waiting > 0 { parts.append("\(waiting) waiting for you") }
        if working > 0 { parts.append("\(working) \(working == 1 ? "agent" : "agents") working") }
        switch modelStatus {
        case .ready: parts.append("Model ready")
        case .loading: parts.append("Loading model")
        case .restarting: parts.append("Restarting model")
        case .failed: parts.append("Model problem")
        case .stopped: if parts.isEmpty { parts.append(installedModels.isEmpty ? "No local model" : "Idle") }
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
