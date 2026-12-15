import ShadowCodeKit
import SwiftUI

/// Tasks across all rooms (inside Activity).
struct TasksTable: View {
    @Environment(AppModel.self) private var model
    let openOnly: Bool
    @State private var selection: TaskRecord.ID?

    var tasks: [TaskRecord] { openOnly ? model.allTasks.filter { !$0.state.isTerminal } : model.allTasks }

    var body: some View {
        if tasks.isEmpty {
            ContentUnavailableView(openOnly ? "No open tasks" : "No tasks yet", systemImage: "checklist",
                                   description: Text("Each message you send to an agent becomes a task you can follow, pause or stop."))
        } else {
            Table(tasks, selection: $selection) {
                TableColumn("State") { TaskStateLabel(state: $0.state) }.width(min: 120, ideal: 150)
                TableColumn("Task") { Text($0.objective).lineLimit(2) }
                TableColumn("Agent") { task in Text(model.agent(task.ownerAgentID)?.name ?? "—") }.width(min: 80, ideal: 100)
                TableColumn("Room") { task in Text(model.rooms.first { $0.id == task.roomID }?.title ?? "—") }.width(min: 80, ideal: 120)
                TableColumn("Turns") { Text("\($0.turnsUsed)/\($0.budget.maxTurns)").monospacedDigit() }.width(60)
                TableColumn("Updated") { Text($0.updatedAt, style: .relative) }.width(min: 80, ideal: 100)
            }
            .contextMenu(forSelectionType: TaskRecord.ID.self) { ids in
                if let task = model.allTasks.first(where: { ids.contains($0.id) }) {
                    Button("Open Room") { model.selection = .room(task.roomID) }
                    if task.state == .paused { Button("Resume") { model.resume(task) } }
                    if !task.state.isTerminal { Button("Stop") { model.stop(task) } }
                    if task.state.isTerminal { Button("Retry") { model.retry(task) } }
                }
            } primaryAction: { ids in
                if let task = model.allTasks.first(where: { ids.contains($0.id) }) { model.selection = .room(task.roomID) }
            }
        }
    }
}

/// Workspace memory with provenance. Everything here is visible, editable and deletable;
/// only reviewed records are shared with agents.
struct MemoryView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: MemoryRecord?

    var body: some View {
        Group {
            if model.currentWorkspace == nil {
                ContentUnavailableView("No project yet", systemImage: "brain", description: Text("Open a project folder to start its memory."))
            } else if model.memories.isEmpty {
                ContentUnavailableView {
                    Label("Nothing remembered yet", systemImage: "brain")
                } description: {
                    Text("Add a note, or right-click an agent's reply and choose Remember This. Agents see only records you've marked reviewed.")
                } actions: {
                    Button("New Memory…") { newRecord() }
                }
            } else {
                List {
                    ForEach(model.memories) { record in
                        MemoryRow(record: record)
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) { editing = record }
                            .contextMenu {
                                Button("Edit…") { editing = record }
                                if record.reviewState != .reviewed {
                                    Button("Mark Reviewed") {
                                        var updated = record; updated.reviewState = .reviewed; model.saveMemory(updated)
                                    }
                                }
                                Divider()
                                Button("Delete", role: .destructive) { model.deleteMemory(record) }
                            }
                    }
                }
            }
        }
        .navigationTitle("Memory")
        .navigationSubtitle(model.currentWorkspace?.name ?? "")
        .toolbar {
            ToolbarItem { Button { newRecord() } label: { Label("New Memory", systemImage: "plus") }.disabled(model.currentWorkspace == nil) }
        }
        .sheet(item: $editing) { record in MemoryEditor(record: record) }
    }

    func newRecord() {
        guard let workspace = model.currentWorkspace else { return }
        editing = MemoryRecord(workspaceID: workspace.id, kind: .userApproved, title: "", body: "",
                               source: "You, \(Date.now.formatted(date: .abbreviated, time: .omitted))", confidence: .high, reviewState: .reviewed)
    }
}

struct MemoryRow: View {
    let record: MemoryRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(record.title).font(.headline)
                Spacer()
                Text(record.kind.label).font(.caption).padding(.horizontal, 6).padding(.vertical, 2).background(.quaternary, in: Capsule())
                Label(record.reviewState.label, systemImage: record.reviewState == .reviewed ? "checkmark.seal" : "eye")
                    .font(.caption).foregroundStyle(record.reviewState == .reviewed ? .green : .orange)
            }
            Text(record.body).lineLimit(3)
            HStack(spacing: 12) {
                Label(record.source, systemImage: "quote.bubble")
                Label("Confidence: \(record.confidence.rawValue)", systemImage: "gauge.medium")
                Label(record.updatedAt.formatted(date: .abbreviated, time: .shortened), systemImage: "calendar")
                if let expires = record.expiresAt { Label("Expires \(expires.formatted(date: .abbreviated, time: .omitted))", systemImage: "hourglass") }
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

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
            Picker("Review", selection: $record.reviewState) { ForEach(ReviewState.allCases, id: \.self) { Text($0.label).tag($0) } }
                .accessibilityLabel("Review")
            LabeledContent("Source", value: record.source)
            Toggle("Expires", isOn: $expires).accessibilityLabel("Expires")
            if expires {
                DatePicker("On", selection: Binding(get: { record.expiresAt ?? .now.addingTimeInterval(30 * 86_400) },
                                                    set: { record.expiresAt = $0 }), displayedComponents: .date)
            }
            Text("Only reviewed records are shared with agents, with their source.").font(.caption).foregroundStyle(.secondary)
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

/// What happened and what is happening: tasks (open or all) and the activity log.
struct ActivityView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("activity.section") private var section = Section.open.rawValue
    @State private var search = ""

    enum Section: String, CaseIterable, Identifiable {
        case open = "Open Tasks", tasks = "All Tasks", log = "Log"
        var id: String { rawValue }
    }

    var events: [ActivityEvent] {
        search.isEmpty ? model.activity : model.activity.filter { $0.text.localizedCaseInsensitiveContains(search) || $0.kind.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        Group {
            switch Section(rawValue: section) ?? .open {
            case .open: TasksTable(openOnly: true)
            case .tasks: TasksTable(openOnly: false)
            case .log:
                if model.activity.isEmpty {
                    ContentUnavailableView("No activity yet", systemImage: "clock.arrow.circlepath",
                                           description: Text("Connections, tasks, approvals and downloads are recorded here, with secrets removed."))
                } else if events.isEmpty {
                    ContentUnavailableView.search(text: search)
                } else {
                    Table(events) {
                        TableColumn("Time") { Text($0.at.formatted(date: .abbreviated, time: .standard)).monospacedDigit() }.width(min: 150, ideal: 180, max: 220)
                        TableColumn("Kind") { Text($0.kind.capitalized) }.width(min: 70, ideal: 90, max: 120)
                        TableColumn("What happened") { Text($0.text).lineLimit(3).textSelection(.enabled) }
                    }
                }
            }
        }
        .navigationTitle("Activity")
        .toolbar {
            ToolbarItem {
                Picker("Show", selection: $section) { ForEach(Section.allCases) { Text($0.rawValue).tag($0.rawValue) } }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Show")
            }
        }
        .searchable(text: $search, placement: .toolbar, prompt: "Search the log")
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

/// Approval requests waiting across all rooms (the 1.5b Inbox adds mentions, failures and
/// filters). Opening one goes to its card in the room.
struct InboxView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if model.pendingApprovals.isEmpty {
                ContentUnavailableView("Nothing is waiting for you", systemImage: "tray",
                                       description: Text("When an agent asks before changing a file or running a command, the request appears here and in its room."))
            } else {
                List(model.pendingApprovals) { approval in
                    Button { model.selection = .room(approval.roomID); model.scrollTarget = approval.id } label: {
                        HStack(spacing: 10) {
                            if let agent = model.agent(approval.agentID) { AgentAvatar(agent, size: 24) }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(model.agent(approval.agentID)?.name ?? "An agent") wants to \(approval.kind.label.lowercased())").font(.headline)
                                Text(approval.title).lineLimit(2).foregroundStyle(.secondary)
                                Text(model.rooms.first { $0.id == approval.roomID }?.title ?? "").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let expires = approval.expiresAt, expires > .now {
                                Text(timerInterval: Date.now...expires, countsDown: true).monospacedDigit().font(.caption).foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens the request in its room")
                }
            }
        }
        .navigationTitle("Inbox")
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
