import ShadowCodeKit
import SwiftUI

struct TasksView: View {
    @Environment(AppModel.self) private var model
    @State private var filter = Filter.open
    @State private var selection: TaskRecord.ID?

    enum Filter: String, CaseIterable, Identifiable { case open = "Open", all = "All"; var id: String { rawValue } }

    var tasks: [TaskRecord] { filter == .open ? model.allTasks.filter { !$0.state.isTerminal } : model.allTasks }

    var body: some View {
        Group {
            if tasks.isEmpty {
                ContentUnavailableView(filter == .open ? "No open tasks" : "No tasks yet", systemImage: "checklist",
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
        .navigationTitle("Tasks")
        .toolbar {
            ToolbarItem {
                Picker("Show", selection: $filter) { ForEach(Filter.allCases) { Text($0.rawValue).tag($0) } }
                    .pickerStyle(.segmented)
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

struct ActivityView: View {
    @Environment(AppModel.self) private var model
    @State private var search = ""

    var events: [ActivityEvent] {
        search.isEmpty ? model.activity : model.activity.filter { $0.text.localizedCaseInsensitiveContains(search) || $0.kind.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        Group {
            if model.activity.isEmpty {
                ContentUnavailableView("No activity yet", systemImage: "clock.arrow.circlepath",
                                       description: Text("Connections, tasks, approvals and downloads are recorded here, with secrets removed."))
            } else {
                Table(events) {
                    TableColumn("Time") { Text($0.at.formatted(date: .abbreviated, time: .standard)).monospacedDigit() }.width(min: 150, ideal: 180, max: 220)
                    TableColumn("Kind") { Text($0.kind.capitalized) }.width(min: 70, ideal: 90, max: 120)
                    TableColumn("What happened") { Text($0.text).lineLimit(3).textSelection(.enabled) }
                }
            }
        }
        .navigationTitle("Activity")
        .searchable(text: $search, placement: .toolbar, prompt: "Search activity")
    }
}

/// ⌘K: jump to rooms and run common commands by typing.
struct CommandPalette: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @FocusState private var focused: Bool

    struct Entry: Identifiable { let id: String; let title: String; let symbol: String; let run: @MainActor () -> Void }

    var entries: [Entry] {
        var list: [Entry] = model.rooms.map { room in
            Entry(id: "room-\(room.id)", title: "Go to \(room.title)", symbol: "bubble.left.and.bubble.right") { model.selection = .room(room.id) }
        }
        list += [
            Entry(id: "new-room", title: "New Room…", symbol: "plus.bubble") { model.showNewRoom = true },
            Entry(id: "open", title: "Open Project Folder…", symbol: "folder.badge.plus") { model.chooseProjectFolder() },
            Entry(id: "add-agent", title: "Add Agent…", symbol: "person.badge.plus") { model.showAddAgent = true },
            Entry(id: "models", title: "Show Models", symbol: "cpu") { model.selection = .models },
            Entry(id: "tasks", title: "Show Tasks", symbol: "checklist") { model.selection = .tasks },
            Entry(id: "memory", title: "Show Memory", symbol: "brain") { model.selection = .memory },
            Entry(id: "activity", title: "Show Activity", symbol: "clock.arrow.circlepath") { model.selection = .activity },
            Entry(id: "stop", title: "Stop All Work in This Room", symbol: "stop.circle") { model.stopCurrentRoom() },
        ]
        return query.isEmpty ? list : list.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Type a command or room name", text: $query)
                .textFieldStyle(.plain)
                .font(.title3)
                .padding(14)
                .focused($focused)
                .onSubmit { run(entries.first) }
            Divider()
            List(entries) { entry in
                Button { run(entry) } label: { Label(entry.title, systemImage: entry.symbol) }
                    .buttonStyle(.plain)
            }
            .listStyle(.plain)
            .frame(height: 280)
        }
        .frame(width: 480)
        .onAppear { focused = true }
        .onExitCommand { dismiss() }
    }

    func run(_ entry: Entry?) {
        guard let entry else { return }
        dismiss()
        entry.run()
    }
}
