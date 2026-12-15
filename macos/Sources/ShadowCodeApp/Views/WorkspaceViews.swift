import ShadowCodeKit
import SwiftUI

struct MemoryEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var record: MemoryRecord
    @State private var expires = false

    var body: some View {
        Form {
            Section(record.title.isEmpty && record.body.isEmpty ? "New Memory" : "Edit Memory") {
                TextField("Title", text: $record.title).accessibilityLabel("Title")
                TextField("What to remember", text: $record.body, axis: .vertical).lineLimit(4...10)
                    .accessibilityLabel("What to remember")
            }
            Picker("Kind", selection: $record.kind) { ForEach(MemoryKind.allCases, id: \.self) { Text($0.label).tag($0) } }
                .accessibilityLabel("Kind")
            Picker("Confidence", selection: $record.confidence) { ForEach(Confidence.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) } }
                .accessibilityLabel("Confidence")
            LabeledContent("Review", value: record.reviewState.label)
            LabeledContent("Source", value: record.source)
            Toggle("Expires", isOn: $expires).accessibilityLabel("Expires")
            if expires {
                DatePicker("On", selection: Binding(get: { record.expiresAt ?? .now.addingTimeInterval(30 * 86_400) },
                                                    set: { record.expiresAt = $0 }), displayedComponents: .date)
            }
            Text("Only approved records are shared with agents, with their source. Approve or reject in Memory; an edit doesn't change the review.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    if !expires { record.expiresAt = nil }
                    model.saveMemory(record); dismiss()
                }
                .disabled(record.title.trimmingCharacters(in: .whitespaces).isEmpty || record.body.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear { expires = record.expiresAt != nil }
    }
}

/// ⌘K: one search over rooms, agents, memory and messages on this Mac, plus commands.
/// ↑↓ choose, Return opens, Escape closes.
struct CommandPalette: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results = Coordinator.SearchResults()
    @State private var highlighted = 0
    @FocusState private var focused: Bool

    struct Entry: Identifiable {
        let id: String
        let section: String
        let title: String
        var detail: String = ""
        let symbol: String
        let run: @MainActor () -> Void
    }

    var commands: [Entry] {
        let list = [
            Entry(id: "new-room", section: "Commands", title: "New Conversation…", symbol: "square.and.pencil") { model.roomEditor = .create(workspaceID: model.currentWorkspace?.id) },
            Entry(id: "open", section: "Commands", title: "Open Project Folder…", symbol: "folder.badge.plus") { model.chooseProjectFolder() },
            Entry(id: "add-agent", section: "Commands", title: "Add Agent…", symbol: "person.badge.plus") { model.showAddAgent = true },
            Entry(id: "inbox", section: "Commands", title: "Show Inbox", symbol: "tray") { model.selection = .inbox },
            Entry(id: "activity", section: "Commands", title: "Show Activity", symbol: "clock.arrow.circlepath") { model.selection = .activity },
            Entry(id: "agents", section: "Commands", title: "Show Agents", symbol: "person.2") { model.selection = .agents },
            Entry(id: "models", section: "Commands", title: "Show Models", symbol: "cpu") { model.selection = .models },
            Entry(id: "memory", section: "Commands", title: "Show Memory", symbol: "brain") { model.selection = .memory },
            model.bridge.isConnected
                ? Entry(id: "mission", section: "Commands", title: "Show Mission Control (T3 Code)", symbol: "point.3.connected.trianglepath.dotted") { model.selection = .missionControl }
                : Entry(id: "connect-t3", section: "Commands", title: "Connect T3 Code…", symbol: "point.3.connected.trianglepath.dotted") { model.bridge.openConnect() },
            Entry(id: "stop", section: "Commands", title: "Stop All Work in This Room", symbol: "stop.circle") { model.stopCurrentRoom() },
        ]
        return query.isEmpty ? list : list.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    var entries: [Entry] {
        var list: [Entry] = []
        let rooms = query.count < 2 ? Array(Room.sidebarOrder(model.rooms.filter { !$0.isArchived }).prefix(8)) : results.rooms
        list += rooms.map { room in
            Entry(id: "room-\(room.id)", section: "Rooms", title: room.title, detail: room.objective, symbol: room.isArchived ? "archivebox" : "bubble.left.and.bubble.right") {
                model.selection = .room(room.id)
            }
        }
        list += results.agents.map { agent in
            Entry(id: "agent-\(agent.id)", section: "Agents", title: agent.name, detail: agent.role, symbol: "person") { model.editingAgent = agent }
        }
        list += results.memories.map { memory in
            Entry(id: "memory-\(memory.id)", section: "Memory", title: memory.title, detail: memory.body, symbol: "brain") { model.selection = .memory }
        }
        list += results.messages.prefix(20).map { message in
            Entry(id: "message-\(message.id)", section: "Messages", title: message.body.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces),
                  detail: model.rooms.first { $0.id == message.roomID }?.title ?? "", symbol: "text.bubble") {
                model.selection = .room(message.roomID)
                model.scrollTarget = message.id
            }
        }
        return list + commands
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Search rooms, agents, memory and messages", text: $query)
                .textFieldStyle(.plain)
                .font(.title3)
                .padding(14)
                .focused($focused)
                .onSubmit { run(entries.indices.contains(highlighted) ? entries[highlighted] : nil) }
                .onKeyPress(.downArrow) { highlighted = min(highlighted + 1, max(entries.count - 1, 0)); return .handled }
                .onKeyPress(.upArrow) { highlighted = max(highlighted - 1, 0); return .handled }
                .accessibilityLabel("Search")
            Divider()
            ScrollViewReader { proxy in
                List {
                    let all = entries
                    ForEach(Array(all.enumerated()), id: \.element.id) { index, entry in
                        if index == 0 || all[index - 1].section != entry.section {
                            Text(entry.section).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                .accessibilityAddTraits(.isHeader)
                        }
                        Button { run(entry) } label: {
                            HStack {
                                Label(entry.title, systemImage: entry.symbol).lineLimit(1)
                                Spacer()
                                Text(entry.detail).lineLimit(1).foregroundStyle(.secondary).font(.caption)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(index == highlighted ? Color.accentColor.opacity(0.18) : Color.clear)
                        .id(entry.id)
                        .accessibilityAddTraits(index == highlighted ? .isSelected : [])
                    }
                    if all.isEmpty { Text("Nothing matches “\(query)”.").foregroundStyle(.secondary) }
                }
                .listStyle(.plain)
                .onChange(of: highlighted) { if entries.indices.contains(highlighted) { proxy.scrollTo(entries[highlighted].id) } }
            }
            .frame(height: 340)
        }
        .frame(width: 560)
        .onAppear { focused = true }
        .onExitCommand { dismiss() }
        .task(id: query) {
            highlighted = 0
            guard query.trimmingCharacters(in: .whitespaces).count >= 2 else { results = .init(); return }
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            results = (try? await model.coordinator.search(query)) ?? .init()
        }
    }

    func run(_ entry: Entry?) {
        guard let entry else { return }
        dismiss()
        entry.run()
    }
}

/// Project folders rooms work in.
struct ProjectsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List(model.workspaces) { workspace in
            let rooms = model.rooms.filter { $0.workspaceID == workspace.id && !$0.isArchived }
            HStack(spacing: 12) {
                Image(systemName: "folder.fill").font(.title2).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(workspace.name).font(.headline)
                    Text(workspace.rootPath).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        .textSelection(.enabled)
                    Text("\(rooms.count) \(rooms.count == 1 ? "room" : "rooms")").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("New Conversation…") { model.roomEditor = .create(workspaceID: workspace.id) }
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: workspace.rootPath)]) }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .contain)
        }
        .navigationTitle("Projects")
        .toolbar {
            ToolbarItem { Button { model.chooseProjectFolder() } label: { Label("Open Project Folder", systemImage: "folder.badge.plus") } }
        }
    }
}
