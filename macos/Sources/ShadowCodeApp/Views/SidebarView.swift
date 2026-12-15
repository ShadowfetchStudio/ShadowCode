import ShadowCodeKit
import SwiftUI

struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @State private var renaming: Room?
    @State private var newTitle = ""
    @State private var deleting: (room: Room, contents: RoomContents)?

    var body: some View {
        @Bindable var model = model
        List(selection: $model.selection) {
            Section("Workspace") {
                Label("Agents", systemImage: "person.2").tag(SidebarItem.agents)
                // Rows are only selectable when .tag is the outermost modifier and has the
                // non-optional selection type (a .badge after it, or an Optional tag, leaves
                // rows unselectable; found in the UI run and reproduced in a minimal app).
                Label("Models", systemImage: "cpu")
                    .badge(modelBadge)
                    .tag(SidebarItem.models)
                Label("Tasks", systemImage: "checklist")
                    .badge(model.allTasks.filter { !$0.state.isTerminal }.count)
                    .tag(SidebarItem.tasks)
                Label("Memory", systemImage: "brain").tag(SidebarItem.memory)
                Label("Activity", systemImage: "clock.arrow.circlepath").tag(SidebarItem.activity)
            }
            ForEach(model.workspaces) { workspace in
                Section {
                    ForEach(model.rooms.filter { $0.workspaceID == workspace.id }) { room in
                        RoomRow(room: room)
                            .contextMenu {
                                Button("Rename…") { renaming = room; newTitle = room.title }
                                Button(room.paused ? "Resume Room" : "Pause Room") {
                                    model.selection = .room(room.id); model.togglePause()
                                }
                                Divider()
                                Button("Delete Room…", role: .destructive) { askToDelete(room) }
                            }
                            .tag(SidebarItem.room(room.id))
                    }
                } header: {
                    Label(workspace.name, systemImage: "folder")
                        .help(workspace.rootPath)
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Button { model.showNewRoom = true } label: { Label("New Room", systemImage: "plus") }
                    .buttonStyle(.borderless)
                    .help("New Room (⌘N)")
                Spacer()
                ModelStatusBadge()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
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
            Text(RoomDeletionText.message(title: target.room.title, contents: target.contents))
        }
        .alert("Rename Room", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $newTitle)
            Button("Rename") { if let room = renaming { model.renameRoom(room, to: newTitle) }; renaming = nil }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
    }

    func askToDelete(_ room: Room) {
        Task {
            guard let contents = try? await model.coordinator.roomContents(room.id) else { return }
            deleting = (room, contents)
        }
    }

    var modelBadge: Text? {
        model.installedModels.isEmpty ? Text("Set up") : nil
    }
}

struct RoomRow: View {
    @Environment(AppModel.self) private var model
    let room: Room

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: room.paused ? "pause.circle" : "bubble.left.and.bubble.right")
                .foregroundStyle(.secondary)
            Text(room.title).lineLimit(1)
            Spacer(minLength: 4)
            let waiting = model.pendingApprovals.filter { $0.roomID == room.id }.count
            if waiting > 0 {
                Image(systemName: "hand.raised.fill")
                    .foregroundStyle(.orange)
                    .accessibilityLabel("\(waiting) approval \(waiting == 1 ? "request" : "requests") waiting")
            }
            HStack(spacing: -4) {
                ForEach(model.roomAgents(room).prefix(3)) { AgentAvatar($0.kind, size: 16) }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(room.paused ? "Paused" : "")
    }
}

/// Local model state, always visible, never colour alone.
struct ModelStatusBadge: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let (symbol, text, tint): (String, String, Color) = switch model.modelStatus {
        case .ready: ("checkmark.circle.fill", "Model ready", .green)
        case .loading: ("hourglass", "Loading model", .secondary)
        case .restarting: ("arrow.clockwise", "Restarting model", .orange)
        case .failed: ("exclamationmark.triangle.fill", "Model problem", .red)
        case .stopped: ("moon.zzz", "Model idle", .secondary)
        }
        Label(text, systemImage: symbol)
            .labelStyle(.titleAndIcon)
            .font(.caption)
            .foregroundStyle(tint)
            .help(model.modelStatus.label)
            .onTapGesture { model.selection = .models }
            .accessibilityAddTraits(.isButton)
    }
}

struct NewRoomSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var workspaceID = ""
    @State private var chosen: Set<String> = []

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $title, prompt: Text("For example, Release checklist"))
                if model.workspaces.isEmpty {
                    LabeledContent("Project") {
                        Button("Open a Project Folder…") { dismiss(); model.chooseProjectFolder() }
                    }
                } else {
                    Picker("Project", selection: $workspaceID) {
                        ForEach(model.workspaces) { Text($0.name).tag($0.id) }
                    }
                }
            }
            Section("Agents in this room") {
                if model.agents.isEmpty {
                    Text("No agents are connected yet. You can add one now and invite it later.")
                        .foregroundStyle(.secondary)
                    Button("Add an Agent…") { dismiss(); model.showAddAgent = true }
                }
                ForEach(model.agents) { agent in
                    Toggle(isOn: Binding(get: { chosen.contains(agent.id) }, set: { on in
                        if on { chosen.insert(agent.id) } else { chosen.remove(agent.id) }
                    })) {
                        Label { Text(agent.name) } icon: { AgentAvatar(agent.kind, size: 18) }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Create Room") {
                    model.createRoom(title: title, workspaceID: workspaceID, agentIDs: Array(chosen))
                    dismiss()
                }
                .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || workspaceID.isEmpty)
            }
        }
        .navigationTitle("New Room")
        .onAppear {
            workspaceID = model.currentWorkspace?.id ?? model.workspaces.first?.id ?? ""
            chosen = Set(model.agents.map(\.id))
        }
    }
}

/// The wording of the delete-room confirmation (kept separate so it can be tested).
public enum RoomDeletionText {
    public static func message(title: String, contents: RoomContents) -> String {
        if contents.activeTasks > 0 {
            let count = contents.activeTasks
            return "\(count == 1 ? "An agent is" : "\(count) agents are") working in this room right now. Stop the work first; then you can delete the room."
        }
        func plural(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
        return "This permanently deletes the room's \(plural(contents.messages, "message")) and \(plural(contents.tasks, "task")), with their approvals. Files in the project folder are not touched. This can't be undone."
    }
}
