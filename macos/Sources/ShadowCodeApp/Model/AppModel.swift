import AppKit
import Foundation
import Observation
import ShadowCodeKit

/// What the main window shows in its content column.
public enum SidebarItem: Hashable, Sendable {
    case room(String)
    case agents
    case models
    case tasks
    case memory
    case activity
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
    public var showInspector = true
    public var showAddAgent = false
    public var showNewRoom = false
    public var showCommandPalette = false
    public var composerFocusToken = 0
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
            guard currentRoom?.id == id else { return }
            messages = loaded
            roomTasks = tasks
            streaming = streaming.filter { key, _ in loaded.contains { $0.id == key && !$0.complete } }
            if let workspace = currentWorkspace { memories = try await coordinator.memories(workspaceID: workspace.id) }
        } catch {
            self.error = UserFacingError(error)
        }
    }

    private func handle(_ event: CoordinatorEvent) async {
        switch event {
        case .workspacesChanged: workspaces = (try? await coordinator.workspaces()) ?? workspaces
        case .roomsChanged: rooms = (try? await coordinator.rooms()) ?? rooms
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
            if pendingApprovals.contains(where: { $0.roomID == currentRoom?.id }) { showInspector = true }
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

    public func send(_ text: String) {
        guard let room = currentRoom else { return }
        perform { _ = try await self.coordinator.send(text, roomID: room.id) }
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

    public func createRoom(title: String, workspaceID: String, agentIDs: [String]) {
        perform {
            let room = try await self.coordinator.createRoom(workspaceID: workspaceID, title: title, agentIDs: agentIDs)
            self.rooms = try await self.coordinator.rooms()
            self.selection = .room(room.id)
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

    public func removeAgent(_ agent: AgentRecord) { perform { try await self.coordinator.removeAgent(agent.id) } }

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
