import ShadowCodeKit
import SwiftUI

struct MemoryEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var record: MemoryRecord
    @State private var saving = false
    @State private var failure: UserFacingError?

    var tooLong: Bool { record.body.count > Limits.memoryCharacters }

    var body: some View {
        Form {
            Section(record.title.isEmpty && record.body.isEmpty ? "New Memory" : "Edit Memory") {
                TextField("Title", text: $record.title).accessibilityLabel("Title")
                TextField("What to remember", text: $record.body, axis: .vertical).lineLimit(4...10)
                    .accessibilityLabel("What to remember")
                if tooLong {
                    Text("\(record.body.count.formatted()) characters. A memory can have up to \(Limits.memoryCharacters.formatted()).")
                        .font(.caption).foregroundStyle(.dangerInk)
                }
            }
            Picker("Kind", selection: $record.kind) { ForEach(MemoryKind.allCases, id: \.self) { Text($0.label).tag($0) } }
                .accessibilityLabel("Kind")
            Picker("Confidence", selection: $record.confidence) { ForEach(Confidence.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) } }
                .accessibilityLabel("Confidence")
            LabeledContent("Review", value: record.reviewState.label)
            LabeledContent("Source", value: record.source)
            // The date is set here, not only shown, so saving keeps the one on screen.
            Toggle("Expires", isOn: Binding(get: { record.expiresAt != nil },
                                            set: { record.expiresAt = $0 ? .now.addingTimeInterval(30 * 86_400) : nil }))
                .accessibilityLabel("Expires")
            if let expiresAt = record.expiresAt {
                DatePicker("On", selection: Binding(get: { expiresAt }, set: { record.expiresAt = $0 }), displayedComponents: .date)
            }
            Text("Only approved records are shared with agents, with their source. Approve or reject in Memory; an edit doesn't change the review.")
                .font(.caption).foregroundStyle(.hintInk)
            if let failure {
                Text(failure.message + (failure.nextStep.map { " " + $0 } ?? "")).foregroundStyle(.dangerInk)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .disabled(saving)
        .interactiveDismissDisabled(saving)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                .disabled(saving || tooLong || record.title.trimmingCharacters(in: .whitespaces).isEmpty || record.body.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    /// Closes only when the text is safely stored.
    func save() {
        saving = true
        failure = nil
        Task {
            defer { saving = false }
            do {
                try await model.saveMemory(record)
                dismiss()
            } catch { failure = UserFacingError(error) }
        }
    }
}

/// The field invalidates the previous batch synchronously, before SwiftUI can
/// start the next task. Returning to the same words still starts a new request.
@MainActor @Observable
final class PaletteSearch {
    struct Request: Equatable {
        let query: String
        let generation: Int
    }

    private(set) var text = ""
    private(set) var request = Request(query: "", generation: 0)
    private var results: Coordinator.SearchResults? = Coordinator.SearchResults()
    private var chosenID: String?
    private(set) var lookupFailed = false
    static let lookupFailure = "Couldn’t search the library. Edit the search to retry. Commands are still available."
    static let chooseStop = "To stop work, select the command with an arrow key, then press Return."

    var pending: Bool { results == nil }

    func update(_ text: String, in model: AppModel) {
        self.text = text
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query != request.query else { return }
        request = Request(query: query, generation: request.generation &+ 1)
        results = query.count < 2 ? Coordinator.SearchResults() : nil
        chosenID = nil
        lookupFailed = false
        model.announcer.announceLatest(nil, key: "palette")
    }

    func load(_ request: Request, in model: AppModel,
              using lookup: @MainActor (String) async throws -> Coordinator.SearchResults) async {
        guard request == self.request, !Task.isCancelled else { return }
        if request.query.count >= 2 {
            try? await Task.sleep(for: .milliseconds(150))
            guard request == self.request, !Task.isCancelled else { return }
            let found = try? await lookup(request.query)
            guard request == self.request, !Task.isCancelled else { return }
            lookupFailed = found == nil
            results = found ?? .init()
        }
        let all = entries(in: model)
        let title = all.isEmpty ? nil : all[highlighted(in: all)].title
        let summary = title.map { "\(all.count) \(all.count == 1 ? "result" : "results"), \($0)" } ?? "No results"
        model.announcer.announceLatest(lookupFailed ? Self.lookupFailure : summary, key: "palette")
    }

    struct Entry: Identifiable {
        let id: String
        let section: String
        let title: String
        var detail: String = ""
        let symbol: String
        let run: @MainActor () -> Void
    }

    private func commands(in model: AppModel) -> [Entry] {
        let query = request.query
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
        // Down must not arm a temporary Stop row while a matching room is loading.
        return query.isEmpty ? list : list.filter {
            !(pending && $0.id == "stop") && $0.title.localizedCaseInsensitiveContains(query)
        }
    }

    func entries(in model: AppModel) -> [Entry] {
        let query = request.query
        let results = self.results ?? Coordinator.SearchResults()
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
            Entry(id: "memory-\(memory.id)", section: "Memory", title: memory.title, detail: memory.body, symbol: "brain") {
                model.showMemory(of: memory.workspaceID, recordID: memory.id)
            }
        }
        list += results.messages.prefix(20).map { message in
            Entry(id: "message-\(message.id)", section: "Messages", title: message.body.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces),
                  detail: model.rooms.first { $0.id == message.roomID }?.title ?? "", symbol: "text.bubble") {
                model.selection = .room(message.roomID)
                model.scrollTarget = message.id
            }
        }
        return list + commands(in: model)
    }

    /// An arrow-selected command stays selected when results arrive above it.
    func highlighted(in all: [Entry]) -> Int {
        guard let chosenID else { return 0 }
        return all.firstIndex { $0.id == chosenID } ?? 0
    }

    func isSelected(_ entry: Entry, at index: Int, highlighted: Int) -> Bool {
        index == highlighted && (entry.id != "stop" || chosenID == entry.id)
    }

    /// Focus stays in the field. Tell VoiceOver which row is selected.
    func move(_ step: Int, in model: AppModel) {
        let all = entries(in: model)
        guard !all.isEmpty else { return }
        let entry = all[min(max(highlighted(in: all) + step, 0), all.count - 1)]
        chosenID = entry.id
        model.announcer.announceLatest(entry.title, key: "palette")
    }

    func submit(in model: AppModel, dismiss: () -> Void) {
        let all = entries(in: model)
        guard !all.isEmpty else { return }
        let entry = all[highlighted(in: all)]
        // Result order changes while searching. Never interpret a partial search
        // or an unavailable library as an instruction to cancel active tasks.
        if entry.id == "stop", chosenID != entry.id {
            model.announcer.announceLatest(Self.chooseStop, key: "palette")
            return
        }
        run(entry, for: request, dismiss: dismiss)
    }

    func run(_ entry: Entry, for request: Request, dismiss: () -> Void) {
        guard request == self.request else { return }
        dismiss()
        entry.run()
    }
}

/// ⌘K: one search over rooms, agents, memory and messages on this Mac, plus commands.
/// ↑↓ choose, Return opens, Escape closes.
struct CommandPalette: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = PaletteSearch()
    @FocusState private var focused: Bool

    var body: some View {
        let request = search.request
        let all = search.entries(in: model)
        let highlighted = search.highlighted(in: all)
        VStack(spacing: 0) {
            TextField("Search rooms, agents, memory and messages", text: Binding(get: { search.text }, set: { search.update($0, in: model) }))
                .textFieldStyle(.plain)
                .font(.title3)
                .padding(14)
                .focused($focused)
                .onSubmit { search.submit(in: model) { dismiss() } }
                .onKeyPress(.downArrow) { search.move(1, in: model); return .handled }
                .onKeyPress(.upArrow) { search.move(-1, in: model); return .handled }
                .accessibilityLabel("Search")
            Divider()
            ScrollViewReader { proxy in
                List {
                    ForEach(Array(all.enumerated()), id: \.element.id) { index, entry in
                        if index == 0 || all[index - 1].section != entry.section {
                            Text(entry.section).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                .accessibilityAddTraits(.isHeader)
                        }
                        let selected = search.isSelected(entry, at: index, highlighted: highlighted)
                        Button { search.run(entry, for: request) { dismiss() } } label: {
                            HStack {
                                Label(entry.title, systemImage: entry.symbol).lineLimit(1)
                                Spacer()
                                Text(entry.detail).lineLimit(1).foregroundStyle(.secondary).font(.caption)
                            }
                            .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .listRowBackground(selected ? Color.accentColor.opacity(0.18) : Color.clear)
                        .id(entry.id)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                    if search.pending && all.isEmpty {
                        ProgressView("Searching…").controlSize(.small)
                    } else if search.lookupFailed {
                        Text(PaletteSearch.lookupFailure).foregroundStyle(.warningInk)
                    } else if all.isEmpty && !search.pending {
                        Text("Nothing matches “\(request.query)”.").foregroundStyle(.secondary)
                    }
                    if all.first?.id == "stop" {
                        Text(PaletteSearch.chooseStop).foregroundStyle(.secondary)
                    }
                }
                .listStyle(.plain)
                .onChange(of: highlighted) { if all.indices.contains(highlighted) { proxy.scrollTo(all[highlighted].id) } }
            }
            .frame(height: 340)
        }
        .frame(width: 560)
        .onAppear { focused = true }
        .onExitCommand { dismiss() }
        .onDisappear { model.announcer.announceLatest(nil, key: "palette") }
        .task(id: request) {
            await search.load(request, in: model) { try await model.coordinator.search($0) }
        }
    }
}

/// Project folders rooms work in.
struct ProjectsView: View {
    @Environment(AppModel.self) private var model
    @State private var removing: (project: Workspace, contents: Coordinator.WorkspaceContents, copies: Bool)?

    var body: some View {
        List(model.workspaces) { workspace in
            let rooms = model.rooms.filter { $0.workspaceID == workspace.id && !$0.isArchived }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    details(workspace, rooms: rooms.count)
                    Spacer()
                    actions(workspace)
                }
                VStack(alignment: .leading, spacing: 8) {
                    details(workspace, rooms: rooms.count)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { actions(workspace) }
                        VStack(alignment: .leading, spacing: 6) { actions(workspace) }
                    }
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .contain)
        }
        .navigationTitle("Projects")
        .confirmationDialog(removing.map { "Remove “\($0.project.name)” from ShadowCode?" } ?? "",
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible, presenting: removing) { target in
            if target.contents.activeTasks == 0 {
                Button("Remove Project", role: .destructive) { model.removeProject(target.project) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { target in
            Text(ProjectRemovalText.message(target.contents, copies: target.copies))
        }
        .toolbar {
            ToolbarItem { Button { model.chooseProjectFolder() } label: { Label("Open Project Folder", systemImage: "folder.badge.plus") } }
        }
    }

    private func details(_ workspace: Workspace, rooms: Int) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "folder.fill").font(.title2).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(workspace.name).font(.headline)
                Text(workspace.rootPath).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    .textSelection(.enabled)
                Text("\(rooms) \(rooms == 1 ? "room" : "rooms")").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func actions(_ workspace: Workspace) -> some View {
        Button("New Conversation…") { model.roomEditor = .create(workspaceID: workspace.id) }
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: workspace.rootPath)]) }
        Button("Remove Project…") { askToRemove(workspace) }
            .accessibilityLabel("Remove project \(workspace.name)")
    }

    func askToRemove(_ project: Workspace) {
        model.perform { removing = (project, try await model.coordinator.workspaceContents(project.id), LibraryCopyText.exist(model.coordinator.paths)) }
    }
}

/// The wording of the remove-project confirmation (kept separate so it can be tested).
enum ProjectRemovalText {
    static func message(_ contents: Coordinator.WorkspaceContents, copies: Bool = false) -> String {
        if contents.activeTasks > 0 {
            return "An agent is working in this project right now. Stop its work first. Then you can remove the project."
        }
        let rooms = "\(contents.rooms) \(contents.rooms == 1 ? "room" : "rooms")"
        let memories = "\(contents.memories) \(contents.memories == 1 ? "memory" : "memories")"
        return "This deletes \(rooms) and \(memories). It can't be undone. The project folder and its files are not touched." + (copies ? LibraryCopyText.note : "")
    }
}
