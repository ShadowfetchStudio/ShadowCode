import ShadowCodeKit
import SwiftUI

/// Sidebar tint can nearly disappear in an inactive window. Use the native
/// selected-row colour on the highlight and the app's adaptive ink elsewhere.
private struct SidebarLabel: View {
    @Environment(\.backgroundProminence) private var prominence
    let title: LocalizedStringKey
    let systemImage: String

    init(_ title: LocalizedStringKey, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        Label { Text(title) } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(prominence == .increased ? Color(nsColor: .alternateSelectedControlTextColor) : .hintInk)
        }
    }
}

/// Navigation: actions and inbox at the top, rooms in the middle, the workspace pages in a
/// collapsible section, Settings and one status line at the bottom (UI_FEATURES_PLAN §1).
struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("sidebar.workspaceExpanded") private var workspaceExpanded = true
    @State private var renaming: Room?
    @State private var newTitle = ""
    @State private var templating: Room?
    @State private var templateName = ""
    @State private var deleting: (room: Room, contents: RoomContents, copies: Bool)?

    var visibleRooms: [Room] {
        Room.sidebarOrder(model.rooms.filter { model.showArchived || !$0.isArchived })
    }

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            Section {
                Button { model.roomEditor = .create(workspaceID: model.currentWorkspace?.id) } label: {
                    SidebarLabel("New Conversation", systemImage: "square.and.pencil")
                }
                .buttonStyle(.plain)
                .help("New Conversation (⌘N)")
                Button { model.showCommandPalette = true } label: {
                    SidebarLabel("Search", systemImage: "magnifyingglass")
                }
                .buttonStyle(.plain)
                .help("Search rooms, agents and memory (⌘K)")
                // Rows are only selectable when .tag is the outermost modifier (a .badge after it
                // leaves rows unselectable; found in the 1.0 UI run).
                SidebarLabel("Inbox", systemImage: "tray")
                    .badge(model.inboxCount)
                    .tag(SidebarItem.inbox)
                SidebarLabel("Activity", systemImage: "clock.arrow.circlepath")
                    .tag(SidebarItem.activity)
            }
            Section {
                if visibleRooms.isEmpty {
                    if model.workspaces.isEmpty {
                        Button { model.chooseProjectFolder() } label: {
                            SidebarLabel("Open a Project Folder…", systemImage: "folder.badge.plus")
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text("No rooms yet.").foregroundStyle(.secondary).font(.callout)
                    }
                }
                ForEach(visibleRooms) { room in
                    RoomRow(room: room)
                        .contextMenu { roomMenu(room) }
                        .tag(SidebarItem.room(room.id))
                }
                if model.rooms.contains(where: \.isArchived) {
                    Toggle(isOn: $model.showArchived) {
                        Text("Show Archived (\(model.rooms.filter(\.isArchived).count))")
                    }
                    .toggleStyle(.checkbox)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                }
            } header: {
                Text("Rooms").foregroundStyle(.hintInk)
            }
            Section(isExpanded: $workspaceExpanded) {
                SidebarLabel("Agents", systemImage: "person.2").tag(SidebarItem.agents)
                SidebarLabel("Models", systemImage: "cpu")
                    .badge(model.workspaceSetup == .download ? Text("Set up") : nil)
                    .tag(SidebarItem.models)
                if !model.workspaces.isEmpty {
                    SidebarLabel("Projects", systemImage: "folder").tag(SidebarItem.projects)
                }
                SidebarLabel("Memory", systemImage: "brain").tag(SidebarItem.memory)
                // Listed only once T3 Code is connected (UI_FEATURES_PLAN); no badge (kit rule).
                if model.bridge.isConnected {
                    SidebarLabel("ShadowBridge", systemImage: "point.3.connected.trianglepath.dotted")
                        .help("Mission Control: T3 Code's work in the projects you shared")
                        .tag(SidebarItem.missionControl)
                }
            } header: {
                Text("Workspace").foregroundStyle(.hintInk)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) { SidebarFooter() }
        .confirmationDialog(deleting.map { "Delete “\($0.room.title)”?" } ?? "",
                            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { target in
            if target.contents.activeTasks > 0 {
                Button("Stop Work in This Room") { model.selection = .room(target.room.id); model.stopCurrentRoom() }
                Button("Cancel", role: .cancel) {}
            } else {
                Button("Delete Room", role: .destructive) { model.deleteRoom(target.room) }
                Button("Cancel", role: .cancel) {}
            }
        } message: { target in
            Text(RoomDeletionText.message(title: target.room.title, contents: target.contents, copies: target.copies))
        }
        .alert("Rename Room", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $newTitle)
            Button("Rename") { if let room = renaming { model.renameRoom(room, to: newTitle) }; renaming = nil }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
        .alert("Save as Template", isPresented: Binding(get: { templating != nil }, set: { if !$0 { templating = nil } })) {
            TextField("Template name", text: $templateName)
            Button("Save") { if let room = templating { model.saveTemplate(name: templateName, from: room) }; templating = nil }
            Button("Cancel", role: .cancel) { templating = nil }
        } message: {
            Text("Keeps the room's purpose, instructions and limits, not its messages or agents.")
        }
    }

    @ViewBuilder func roomMenu(_ room: Room) -> some View {
        Button("Rename…") { renaming = room; newTitle = room.title }
        Button("Edit Room…") { model.roomEditor = .edit(room) }
        Menu("Participants") { ParticipantChoices(room: room) }
        Divider()
        Button(room.isPinned ? "Unpin" : "Pin") { model.setPinned(!room.isPinned, room: room) }
        if room.isPinned {
            let pinned = Room.sidebarOrder(model.rooms.filter(\.isPinned))
            Button("Move Up") { model.movePinned(room, by: -1) }.disabled(pinned.first?.id == room.id)
            Button("Move Down") { model.movePinned(room, by: 1) }.disabled(pinned.last?.id == room.id)
        }
        Button("Duplicate Setup") { model.duplicate(room) }
        Button(room.paused ? "Resume Room" : "Pause Room") { model.selection = .room(room.id); model.togglePause() }
        Button(room.isArchived ? "Restore" : "Archive") { model.setArchived(!room.isArchived, room: room) }
        Divider()
        Menu("Export") {
            Button("Markdown…") { model.export(room, format: .markdown) }
            Button("JSON…") { model.export(room, format: .json) }
        }
        Button("Save as Template…") { templating = room; templateName = room.title }
        Divider()
        Button("Delete…", role: .destructive) { askToDelete(room) }
    }

    func askToDelete(_ room: Room) {
        Task {
            do { deleting = (room, try await model.coordinator.roomContents(room.id), LibraryCopyText.exist(model.coordinator.paths)) } catch { model.error = UserFacingError(error) }
        }
    }
}

/// Settings, then one quiet line of real state (approvals waiting, agents working, model).
struct SidebarFooter: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let status = model.statusLine
        VStack(alignment: .leading, spacing: 6) {
            SettingsLink { Label("Settings", systemImage: "gearshape").foregroundStyle(.linkInk) }
                .buttonStyle(.plain)
                .help("Settings (⌘,)")
            Button {
                model.selection = model.inboxCount == 0 ? .models : .inbox
            } label: {
                Label(status.text, systemImage: status.symbol)
                    .font(.caption)
                    .foregroundStyle(.hintInk)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
            .help(model.modelStatus.label)
            .accessibilityLabel("Status: \(status.text)")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

struct RoomRow: View {
    @Environment(AppModel.self) private var model
    let room: Room

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: room.isArchived ? "archivebox" : room.paused ? "pause.circle" : room.isPinned ? "pin" : "bubble.left.and.bubble.right")
                .foregroundStyle(.secondary)
            Text(room.title).lineLimit(1)
            Spacer(minLength: 4)
            let waiting = model.pendingApprovals.filter { $0.roomID == room.id }.count
            if waiting > 0 {
                WaitingHand(count: waiting)
            }
            HStack(spacing: -4) {
                ForEach(model.roomAgents(room).prefix(3)) { AgentAvatar($0, size: 16) }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue([room.isPinned ? "Pinned" : nil, room.paused ? "Paused" : nil, room.isArchived ? "Archived" : nil]
            .compactMap { $0 }.joined(separator: ", "))
    }
}

/// The only sign, in a sidebar row, that a room waits for an answer.
struct WaitingHand: View {
    let count: Int
    @Environment(\.backgroundProminence) private var prominence

    var body: some View {
        Image(systemName: "hand.raised.fill")
            // On the selected row of a focused list the ink would sink into the selection colour.
            .foregroundStyle(prominence == .increased ? Color(nsColor: .alternateSelectedControlTextColor) : .warningInk)
            .accessibilityLabel("\(count) approval \(count == 1 ? "request" : "requests") waiting")
    }
}

/// Local model state, never colour alone.
struct ModelStatusBadge: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let (symbol, text, tint, ink): (String, String, Color, Color) = switch model.modelStatus {
        case .ready: ("checkmark.circle.fill", "Model ready", .green, .successInk)
        case .loading: ("hourglass", "Loading model", .secondary, .secondary)
        case .restarting: ("arrow.clockwise", "Restarting model", .orange, .warningInk)
        case .failed: ("exclamationmark.triangle.fill", "Model problem", .red, .dangerInk)
        case .stopped: ("moon.zzz", "Model idle", .secondary, .secondary)
        }
        InkLabel(text, systemImage: symbol, ink: ink, symbol: tint)
            .labelStyle(.titleAndIcon)
            .font(.caption)
            .help(model.modelStatus.label)
    }
}

/// A matching filename alone does not establish who made a copy or what it contains.
enum LibraryCopyText {
    static let note = " Any library copies in ShadowCode's data folder stay there and may still contain the deleted information."

    static func exist(_ paths: AppPaths) -> Bool { !Store.backups(of: paths.database).isEmpty }
}

/// The wording of the delete-room confirmation (kept separate so it can be tested).
public enum RoomDeletionText {
    public static func message(title: String, contents: RoomContents, copies: Bool = false) -> String {
        if contents.activeTasks > 0 {
            let count = contents.activeTasks
            return "\(count == 1 ? "An agent is" : "\(count) agents are") working in this room right now. Stop the work first; then you can delete the room."
        }
        func plural(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
        var parts = [plural(contents.messages, "message"), plural(contents.tasks, "task")]
        if contents.approvals > 0 { parts.append(plural(contents.approvals, "approval record")) }
        parts.append("any unsent draft")
        let seconds = Coordinator.deleteUndoWindow.components.seconds
        var text = "You can undo for \(seconds) seconds or until ShadowCode quits, whichever comes first. After a restart, this can't be undone."
        text += "\n\nThis deletes the room's " + ListFormatter.localizedString(byJoining: parts) + "."
        var cancelled: [String] = []
        if contents.queuedTasks > 0 { cancelled.append(plural(contents.queuedTasks, "queued task")) }
        if contents.pausedTasks > 0 { cancelled.append(plural(contents.pausedTasks, "paused task")) }
        if !cancelled.isEmpty {
            text += " Deleting cancels \(ListFormatter.localizedString(byJoining: cancelled)) immediately. Undo leaves this work cancelled."
        } else {
            text += " If work is queued or paused before you delete, it stays cancelled even after Undo."
        }
        text += "\n\nFiles in the project folder, models and agents are not touched. Documents agents made here stay in ShadowCode's data folder."
        if copies { text += LibraryCopyText.note }
        return text
    }
}
