import ShadowCodeKit
import SwiftUI

// MARK: - Activity center

/// What every agent is doing, in every room: working, waiting for you, done and failed,
/// plus the activity log. Progress appears only when the agent reported a plan.
struct ActivityView: View {
    @Environment(AppModel.self) private var model
    @AppStorage("activity.section") private var section = Section.working.rawValue
    @State private var search = ""

    enum Section: String, CaseIterable, Identifiable {
        case working = "Working", waiting = "Waiting", done = "Done", failed = "Failed", log = "Log"
        var id: String { rawValue }
    }

    var current: Section { Section(rawValue: section) ?? .working }

    func tasks(_ section: Section) -> [TaskRecord] {
        switch section {
        case .working: model.allTasks.filter { [.running, .queued, .paused].contains($0.state) }
        case .waiting: model.allTasks.filter { $0.state == .awaitingApproval }
        case .done: model.allTasks.filter { $0.state == .succeeded }
        case .failed: model.allTasks.filter { $0.state == .failed || $0.state == .cancelled }
        case .log: []
        }
    }

    var events: [ActivityEvent] {
        search.isEmpty ? model.activity : model.activity.filter { $0.text.localizedCaseInsensitiveContains(search) || $0.kind.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        Group {
            if current == .log { log } else { taskList(current) }
        }
        .navigationTitle("Activity")
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItem {
                Picker("Show", selection: $section) {
                    ForEach(Section.allCases) { item in
                        let count = item == .log ? 0 : tasks(item).count
                        Text(count > 0 && item != .done ? "\(item.rawValue) \(count)" : item.rawValue).tag(item.rawValue)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Show")
            }
        }
        .modifier(LogSearch(enabled: current == .log, text: $search))
    }

    var subtitle: String {
        let working = Set(model.allTasks.filter { $0.state == .running }.map(\.ownerAgentID)).count
        let today = model.allTasks.filter { $0.state == .succeeded && Calendar.current.isDateInToday($0.finishedAt ?? .distantPast) }.count
        var parts: [String] = []
        if working > 0 { parts.append("\(working) working") }
        parts.append("\(today) finished today")
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    func taskList(_ section: Section) -> some View {
        let items = tasks(section)
        if items.isEmpty {
            switch section {
            case .working: ContentUnavailableView("No agent is working", systemImage: "circle.dotted",
                                                  description: Text("Each message you send to an agent becomes a task here, in any room.").foregroundStyle(.hintInk))
            case .waiting: ContentUnavailableView("Nothing is waiting for you", systemImage: "hand.raised",
                                                  description: Text("Requests to change files or run commands appear here and in the Inbox.").foregroundStyle(.hintInk))
            case .done: ContentUnavailableView("Nothing finished yet", systemImage: "checkmark.circle",
                                               description: Text("Finished tasks are kept here with their result.").foregroundStyle(.hintInk))
            default: ContentUnavailableView("No failed tasks", systemImage: "checkmark.seal",
                                            description: Text("Tasks that fail or are stopped show here with the reason.").foregroundStyle(.hintInk))
            }
        } else {
            List {
                ForEach(groups(items), id: \.title) { group in
                    SwiftUI.Section(group.title) {
                        ForEach(group.tasks) { ActivityTaskRow(task: $0) }
                    }
                }
            }
        }
    }

    func groups(_ items: [TaskRecord]) -> [(title: String, tasks: [TaskRecord])] {
        let calendar = Calendar.current
        let dated = Dictionary(grouping: items) { task -> String in
            let date = task.finishedAt ?? task.updatedAt
            return calendar.isDateInToday(date) ? "Today" : calendar.isDateInYesterday(date) ? "Yesterday" : "Earlier"
        }
        return ["Today", "Yesterday", "Earlier"].compactMap { key in dated[key].map { (key, $0) } }
    }

    @ViewBuilder
    var log: some View {
        if model.activity.isEmpty {
            ContentUnavailableView("No activity yet", systemImage: "clock.arrow.circlepath",
                                   description: Text("Connections, tasks, approvals and downloads are recorded here, with secrets removed.").foregroundStyle(.hintInk))
        } else if events.isEmpty {
            ContentUnavailableView.search(text: search)
        } else {
            Table(events) {
                TableColumn("Time") { Text($0.at.formatted(date: .abbreviated, time: .standard)).monospacedDigit() }.width(min: 150, ideal: 180, max: 220)
                TableColumn("Kind") { Text($0.kind.capitalized) }.width(min: 70, ideal: 90, max: 120)
                TableColumn("What happened") { event in
                    HStack {
                        Text(event.text).lineLimit(3).textSelection(.enabled)
                        if event.hasRecoveryCopy {
                            Button("Reveal in Finder") { model.revealRecovery(event.id) }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Reveal saved copy in Finder")
                                .accessibilityHint(event.text)
                        }
                    }
                }
            }
        }
    }
}

/// The search field only where there is something to search (the log).
private struct LogSearch: ViewModifier {
    let enabled: Bool
    @Binding var text: String
    func body(content: Content) -> some View {
        if enabled { content.searchable(text: $text, placement: .toolbar, prompt: "Search the log") } else { content }
    }
}

/// Switching to the original version is a review step. It never sends the task.
struct OpenTaskVersionButton: View {
    @Environment(AppModel.self) private var model
    let task: TaskRecord
    var position: Int? = nil

    var body: some View {
        let subject = position.map { "task \($0), \(task.objective)" } ?? task.objective
        Button("Open Version") { model.openVersion(task) }
            .help("Review the version this task belongs to before sending it.")
            .accessibilityLabel("Open conversation version for \(subject)")
            .accessibilityHint("Switches versions without sending anything")
    }
}

/// A task with its agent, room, real state, agent-reported progress and what you can do.
struct ActivityTaskRow: View {
    @Environment(AppModel.self) private var model
    @State private var pendingRetry: RepeatRequest?
    let task: TaskRecord

    var agentName: String { model.agent(task.ownerAgentID)?.name ?? "Removed agent" }
    var roomName: String { model.rooms.first { $0.id == task.roomID }?.title ?? "Deleted room" }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if let agent = model.agent(task.ownerAgentID) { AgentAvatar(agent, size: 26).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(agentName).font(.headline)
                    Text("in \(roomName)").foregroundStyle(.secondary)
                    Spacer()
                    TaskStateLabel(state: task.state)
                }
                Text(task.objective).lineLimit(2)
                if let progress = task.reportedProgress, !task.state.isTerminal {
                    HStack(spacing: 8) {
                        ProgressView(value: Double(progress.done), total: Double(progress.total)).frame(maxWidth: 160)
                        Text("\(progress.done) of \(progress.total) steps (reported by \(agentName))").font(.caption).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                detailLine.font(.caption).foregroundStyle(.hintInk)
                if task.state == .running { ModelSlotLine(agentID: task.ownerAgentID) }
                actions.controlSize(.small)
            }
        }
        .padding(.vertical, 4)
        .contextMenu { contextActions }
        .confirmGrokBotRepeat($pendingRetry, model: model)
    }

    @ViewBuilder
    var detailLine: some View {
        switch task.state {
        case .running:
            if let started = task.dispatchedAt {
                HStack(spacing: 4) {
                    Text("Running for")
                    Text(timerInterval: started...Date.distantFuture, countsDown: false).monospacedDigit()
                    Text("· \(task.turnsUsed) of \(task.budget.maxTurns) turns")
                }
            }
        case .queued: Text("Waiting to be sent")
        case .paused: Text(model.onOtherVersion(task) ? "Paused in another version." : "Paused. Not sent yet.")
        case .awaitingApproval: Text("Waiting for your approval")
        case .succeeded:
            Text("Finished \((task.finishedAt ?? task.updatedAt).formatted(date: .omitted, time: .shortened)) · \(task.turnsUsed) \(task.turnsUsed == 1 ? "turn" : "turns"), \(task.tokensUsed.formatted()) tokens")
        case .failed, .cancelled:
            Text(task.failureReason ?? (task.state == .cancelled ? "Stopped." : "Failed.")).lineLimit(2)
        }
    }

    @ViewBuilder
    var actions: some View {
        if model.rooms.contains(where: { $0.id == task.roomID }) {
            HStack(spacing: 8) {
                let elsewhere = model.onOtherVersion(task)
                if elsewhere { OpenTaskVersionButton(task: task) }
                else { Button("Open Room") { model.selection = .room(task.roomID) } }
                switch task.state {
                case .queued:
                    Button("Pause") { model.pause(task) }
                    Button("Cancel") { model.stop(task) }
                case .paused:
                    if !elsewhere { Button("Resume") { model.resume(task) } }
                    Button("Cancel") { model.stop(task) }
                case .running, .awaitingApproval:
                    Button("Stop") { model.stop(task) }
                case .failed, .cancelled:
                    if !elsewhere { RepeatRequestButton(request: .retry(task), pending: $pendingRetry) }
                    if task.needsAttention { Button("Dismiss") { model.dismissAttention(task) } }
                case .succeeded:
                    EmptyView()
                }
            }
        }
    }

    @ViewBuilder
    var contextActions: some View { actions }
}

// MARK: - Inbox

/// Everything that needs you: approval requests and failures you haven't seen to, with
/// filters by kind and by room.
struct InboxView: View {
    @Environment(AppModel.self) private var model
    @State private var filter = Filter.all
    @State private var roomID: String?
    @State private var gate = ApprovalGate()

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", approvals = "Approvals", failed = "Couldn't Finish"
        var id: String { rawValue }
    }

    var approvals: [ApprovalRequest] {
        filter == .failed ? [] : model.pendingApprovals.filter { roomID == nil || $0.roomID == roomID }
    }
    var failures: [TaskRecord] {
        filter == .approvals ? [] : model.attentionTasks.filter { roomID == nil || $0.roomID == roomID }
    }
    /// Rooms that have something in the Inbox, for the room filter.
    var rooms: [Room] {
        let ids = Set(model.pendingApprovals.map(\.roomID) + model.attentionTasks.map(\.roomID))
        return model.rooms.filter { ids.contains($0.id) }
    }
    var roomTitle: String { roomID.flatMap { id in model.rooms.first { $0.id == id }?.title } ?? "All Rooms" }

    var body: some View {
        // The filter bar sits in the content, not the toolbar: at the narrowest window the
        // toolbar would fold it into its overflow menu.
        ScrollViewReader { page in
            VStack(spacing: 0) {
                if model.inboxCount > 0 { filterBar }
                content.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(ApprovalKeys(approvals: approvals, gate: gate) { page.scrollTo($0, anchor: .top) })
        }
        .environment(\.approvalGate, gate)
        .navigationTitle("Inbox")
        .navigationSubtitle(model.inboxCount == 0 ? "" : "\(model.inboxCount) \(model.inboxCount == 1 ? "item" : "items")")
        .onChange(of: model.inboxCount) { _, count in if count == 0 { filter = .all; roomID = nil } }
    }

    var filterBar: some View {
        HStack(spacing: 10) {
            Picker("Show", selection: $filter) {
                ForEach(Filter.allCases) { item in Text(item.rawValue).tag(item) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            .accessibilityLabel("Show")
            Spacer(minLength: 0)
            Menu {
                Button("All Rooms") { roomID = nil }
                Divider()
                ForEach(rooms) { room in Button(room.title) { roomID = room.id } }
            } label: {
                Label { Text(roomTitle) } icon: {
                    Image(symbol: roomID == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill",
                          saying: "Room filter, \(roomTitle)")
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Show the Inbox for one room")
            .accessibilityLabel("Room filter, \(roomTitle)")
        }
        .controlSize(.small)
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
    }

    @ViewBuilder var content: some View {
        Group {
            if model.inboxCount == 0 {
                ContentUnavailableView("Nothing needs you", systemImage: "tray",
                                       description: Text("Requests to change files or run commands, and tasks that couldn't finish, appear here.").foregroundStyle(.hintInk))
            } else if approvals.isEmpty && failures.isEmpty {
                ContentUnavailableView {
                    Label("Nothing matches these filters", systemImage: "line.3.horizontal.decrease.circle")
                } description: {
                    Text("\(model.inboxCount) \(model.inboxCount == 1 ? "item is" : "items are") hidden by the filters.").foregroundStyle(.hintInk)
                } actions: {
                    Button("Show Everything") { filter = .all; roomID = nil }
                }
            } else {
                List {
                    if !approvals.isEmpty {
                        SwiftUI.Section("Waiting for approval") {
                            ForEach(Array(approvals.enumerated()), id: \.element.id) { index, approval in
                                VStack(alignment: .leading, spacing: 6) {
                                    Button { model.selection = .room(approval.roomID); model.scrollTarget = approval.id } label: {
                                        Label("In \(model.rooms.first { $0.id == approval.roomID }?.title ?? "a room")", systemImage: "bubble.left.and.bubble.right")
                                            .font(.caption).foregroundStyle(.linkInk)
                                    }
                                    .buttonStyle(.link)
                                    .accessibilityHint("Opens the request in its room")
                                    ApprovalCard(approval: approval, primary: index == 0)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                    if !failures.isEmpty {
                        SwiftUI.Section("Couldn't finish") {
                            ForEach(failures) { ActivityTaskRow(task: $0) }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Memory explorer

/// What agents may know about this project: every record with where it came from, its
/// review state and its history. Proposed lessons stay "Awaiting review" until you approve
/// them; only approved records are shared with agents.
struct MemoryView: View {
    @Environment(AppModel.self) private var model
    private var filter: String { model.memoryFilter }
    @State private var search = ""
    @State private var editing: MemoryRecord?
    private struct Inspection: Identifiable { let id: String }
    @State private var inspecting: Inspection?
    @State private var deleting: MemoryRecord?

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", awaiting = "Awaiting Review", approved = "Approved", rejected = "Rejected"
        var id: String { rawValue }
        func matches(_ record: MemoryRecord) -> Bool {
            switch self {
            case .all: true
            case .awaiting: record.reviewState == .needsReview
            case .approved: record.reviewState == .reviewed
            case .rejected: record.reviewState == .rejected || record.reviewState == .expired
            }
        }
    }

    var records: [MemoryRecord] {
        let chosen = Filter(rawValue: filter) ?? .all
        return model.memories.filter { chosen.matches($0) }.filter {
            search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) || $0.body.localizedCaseInsensitiveContains(search)
                || $0.source.localizedCaseInsensitiveContains(search)
        }
    }

    var awaiting: Int { model.memories.filter { $0.reviewState == .needsReview }.count }

    /// Wait for the palette to close and the destination project to load before
    /// opening Details. The filtered list behind the sheet stays as the user left it.
    private var searchDestination: String? {
        model.memoriesLoaded && !model.showCommandPalette ? model.memorySearchID : nil
    }

    var body: some View {
        Group {
            if model.memoryWorkspace == nil {
                ContentUnavailableView("No project yet", systemImage: "brain", description: Text("Open a project folder to start its memory.").foregroundStyle(.hintInk))
            } else if !model.memoriesLoaded {
                Color.clear
            } else if model.memories.isEmpty {
                ContentUnavailableView {
                    Label("Nothing remembered yet", systemImage: "brain")
                } description: {
                    Text("Add a note, or choose Remember on an agent's reply. A remembered reply waits for your review before agents see it.").foregroundStyle(.hintInk)
                } actions: {
                    Button("New Memory…") { newRecord() }
                }
            } else if records.isEmpty, search.isEmpty {
                ContentUnavailableView {
                    Label("Nothing under “\(filter)”", systemImage: "line.3.horizontal.decrease.circle")
                } description: {
                    Text("This project has other notes.").foregroundStyle(.hintInk)
                } actions: {
                    Button("Show All") { model.memoryFilter = Filter.all.rawValue }
                }
            } else if records.isEmpty {
                ContentUnavailableView.search(text: search)
            } else {
                List {
                    ForEach(records) { record in
                        MemoryRow(record: record, inspect: { inspecting = Inspection(id: record.id) })
                            .contextMenu { menu(record) }
                    }
                }
            }
        }
        .navigationTitle("Memory")
        .navigationSubtitle(subtitle)
        .searchable(text: $search, placement: .toolbar, prompt: "Search memory")
        .toolbar {
            if model.workspaces.count > 1 {
                ToolbarItem {
                    Picker("Project", selection: Binding(get: { model.memoryWorkspace?.id ?? "" }, set: { model.showMemory(of: $0) })) {
                        ForEach(model.workspaces) { Text($0.name).tag($0.id) }
                    }
                    .pickerStyle(.menu)
                    .fixedSize()
                    .help("Choose whose memory to show")
                    .accessibilityLabel("Project")
                }
            }
            ToolbarItem {
                Picker("Show", selection: Binding(get: { model.memoryFilter }, set: { model.memoryFilter = $0 })) {
                    ForEach(Filter.allCases) { item in
                        Text(item == .awaiting && awaiting > 0 ? "\(item.rawValue) \(awaiting)" : item.rawValue).tag(item.rawValue)
                    }
                }
                .pickerStyle(.menu)
                .fixedSize()
                .accessibilityLabel("Show")
            }
            ToolbarItem {
                Menu {
                    Button("Export All as Markdown…") { model.exportMemories(ids: nil, format: .markdown) }
                    Button("Export All as JSON…") { model.exportMemories(ids: nil, format: .json) }
                } label: { Label("Export", systemImage: "square.and.arrow.up") }
                    .disabled(model.memories.isEmpty)
                    .accessibilityLabel("Export memory")
            }
            ToolbarItem { Button { newRecord() } label: { Label("New Memory", systemImage: "plus") }.disabled(model.memoryWorkspace == nil) }
        }
        .sheet(item: $editing) { record in MemoryEditor(record: record) }
        .onChange(of: searchDestination, initial: true) { _, id in
            guard let id, id == searchDestination else { return }
            model.memorySearchID = nil
            inspecting = Inspection(id: id)
        }
        .sheet(item: $inspecting) { record in MemoryDetailSheet(recordID: record.id) }
        .confirmationDialog(deleting.map { "Delete “\($0.title)”?" } ?? "", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) { if let record = deleting { model.deleteMemory(record) }; deleting = nil }
        } message: {
            Text(MemoryDeletionText.message(copies: LibraryCopyText.exist(model.coordinator.paths)))
        }
    }

    var subtitle: String {
        guard let workspace = model.memoryWorkspace else { return "" }
        let approved = model.memories.filter(\.isTrusted).count
        return "\(workspace.name) · \(approved) shared with agents" + (awaiting > 0 ? " · \(awaiting) awaiting review" : "")
    }

    @ViewBuilder
    func menu(_ record: MemoryRecord) -> some View {
        Button("Details…") { inspecting = Inspection(id: record.id) }
        Button("Edit…") { editing = record }
        if record.reviewState != .reviewed { Button("Approve") { model.reviewMemory(record, approve: true) } }
        if record.reviewState != .rejected { Button("Reject") { model.reviewMemory(record, approve: false) } }
        if record.sourceRoomID != nil { Button("Show Source Message") { model.showSource(of: record) } }
        Divider()
        Button("Export as Markdown…") { model.exportMemories(ids: [record.id], format: .markdown) }
        Divider()
        Button("Delete…", role: .destructive) { deleting = record }
    }

    func newRecord() {
        guard let workspace = model.memoryWorkspace else { return }
        var record = MemoryRecord(workspaceID: workspace.id, kind: .userApproved, title: "", body: "",
                                  source: "You, \(Date.now.formatted(date: .abbreviated, time: .omitted))", confidence: .high, reviewState: .reviewed)
        record.reviewedAt = .now
        editing = record
    }
}

/// The wording of the delete-memory confirmation (kept separate so it can be tested).
enum MemoryDeletionText {
    static func message(copies: Bool = false) -> String {
        "The record and its history are removed from ShadowCode. Agents stop seeing it from their next session. This can't be undone." + (copies ? LibraryCopyText.note : "")
    }
}

struct MemoryRow: View {
    @Environment(AppModel.self) private var model
    let record: MemoryRecord
    let inspect: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(inlineMarkdown(record.title)).font(.headline).lineLimit(1)
                Spacer()
                Text(record.kind.label).font(.caption).padding(.horizontal, 6).padding(.vertical, 2).background(.quaternary, in: Capsule())
                ReviewBadge(state: record.reviewState)
            }
            Text(inlineMarkdown(record.body)).lineLimit(3)
            HStack(spacing: 12) {
                Label(record.source, systemImage: "quote.bubble").lineLimit(1)
                Label(record.updatedAt.formatted(date: .abbreviated, time: .shortened), systemImage: "calendar")
                if record.version > 1 { Label("Version \(record.version)", systemImage: "clock.arrow.circlepath") }
            }
            .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                if record.reviewState == .needsReview {
                    Button("Approve") { model.reviewMemory(record, approve: true) }
                        .accessibilityLabel("Approve \(record.title)")
                    Button("Reject") { model.reviewMemory(record, approve: false) }
                        .accessibilityLabel("Reject \(record.title)")
                }
                Button("Details…", action: inspect).accessibilityLabel("Details for \(record.title)")
            }
            .controlSize(.small)
        }
        .padding(.vertical, 4)
    }
}

struct ReviewBadge: View {
    let state: ReviewState
    var body: some View {
        let (symbol, color, ink): (String, Color, Color) = switch state {
        case .reviewed: ("checkmark.seal.fill", .green, .successInk)
        case .needsReview: ("eye", .orange, .warningInk)
        case .rejected: ("xmark.seal", .red, .dangerInk)
        case .expired: ("hourglass", .secondary, .secondary)
        }
        InkLabel(state.label, systemImage: symbol, ink: ink, symbol: color).font(.caption)
    }
}

/// One record in full: its text, provenance, review and every saved version.
struct MemoryDetailSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let recordID: String
    @State private var versions: [MemoryVersion] = []
    @State private var editing: MemoryRecord?

    var record: MemoryRecord? { model.memories.first { $0.id == recordID } }

    var body: some View {
        NavigationStack {
            Form {
                if let record {
                    Section {
                        Text(inlineMarkdown(record.title)).font(.title3.weight(.semibold))
                        MarkdownView(text: record.body).textSelection(.enabled)
                    }
                    Section("Review") {
                        LabeledContent("State") { ReviewBadge(state: record.reviewState) }
                        if let reviewed = record.reviewedAt {
                            LabeledContent("Decided", value: reviewed.formatted(date: .abbreviated, time: .shortened))
                        }
                        Text(record.isTrusted ? "Shared with agents in this project, with its source." : "Not shared with agents.")
                            .font(.caption).foregroundStyle(.hintInk)
                        HStack {
                            if record.reviewState != .reviewed { Button("Approve") { model.reviewMemory(record, approve: true) } }
                            if record.reviewState != .rejected { Button("Reject") { model.reviewMemory(record, approve: false) } }
                            Button("Edit…") { editing = record }
                        }
                    }
                    Section("Where it came from") {
                        LabeledContent("Source", value: record.source)
                        if let agentID = record.agentID, let agent = model.agent(agentID) {
                            LabeledContent("Agent") { HStack { AgentAvatar(agent, size: 16).accessibilityHidden(true); Text(agent.name) } }
                        }
                        LabeledContent("Kind", value: record.kind.label)
                        LabeledContent("Confidence", value: record.confidence.rawValue.capitalized)
                        LabeledContent("Created", value: record.createdAt.formatted(date: .abbreviated, time: .shortened))
                        if let expires = record.expiresAt { LabeledContent("Expires", value: expires.formatted(date: .abbreviated, time: .omitted)) }
                        if record.sourceRoomID != nil {
                            Button("Show Source Message") { model.showSource(of: record); dismiss() }
                        }
                    }
                    Section("History") {
                        ForEach(versions) { version in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text("Version \(version.version)").font(.callout.weight(.medium))
                                    Text(version.change).foregroundStyle(.secondary)
                                    Spacer()
                                    Text(version.savedAt.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                                }
                                Text(version.body).font(.caption).lineLimit(3).foregroundStyle(.hintInk)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                } else {
                    ContentUnavailableView("This memory was deleted", systemImage: "trash")
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Memory")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .frame(width: 520, height: model.sheetHeight(600))
        .task(id: record?.version) { versions = (try? await model.coordinator.memoryVersions(recordID)) ?? [] }
        .sheet(item: $editing) { MemoryEditor(record: $0) }
    }
}

// MARK: - Recovery

/// Shown after a launch that found interrupted or held work, or an unexpected exit.
struct RecoveryBanner: View {
    @Environment(AppModel.self) private var model
    let report: Store.RecoveryReport

    var text: String {
        var parts: [String] = []
        if report.uncleanExit { parts.append("ShadowCode didn't quit normally last time.") }
        if !report.interrupted.isEmpty {
            parts.append("\(report.interrupted.count) \(report.interrupted.count == 1 ? "task was" : "tasks were") interrupted and not re-sent (the agent may already have acted).")
        }
        if !report.held.isEmpty { parts.append("\(report.held.count) unsent \(report.held.count == 1 ? "message is" : "messages are") paused.") }
        if !report.expiredApprovals.isEmpty { parts.append("\(report.expiredApprovals.count) approval \(report.expiredApprovals.count == 1 ? "request" : "requests") closed unanswered.") }
        if parts.count == 1 && report.uncleanExit { parts.append("Nothing was in progress.") }
        return parts.joined(separator: " ")
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: report.uncleanExit ? "exclamationmark.arrow.triangle.2.circlepath" : "arrow.clockwise.circle")
                .foregroundStyle(.orange).accessibilityHidden(true)
            // Takes the width the buttons leave (a fixed-size text in an HStack with a Spacer
            // was measured at a narrow width, grew very tall and pushed the window's content up).
            Text(text).font(.callout).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading)
            if !report.interrupted.isEmpty { Button("Review in Inbox") { model.selection = .inbox; model.recoveryDismissed = true } }
            if !report.held.isEmpty {
                Button("Resume Paused") { model.resumeRecovered(report) }
                    .help("Resume recovered messages in order. Paused rooms and other versions stay on hold.")
            }
            Button("Dismiss") { model.recoveryDismissed = true }
        }
        .controlSize(.small)
        .padding(.horizontal, 12).padding(.vertical, 8)
        // Opaque: the transcript scrolls under it.
        .background { Rectangle().fill(.bar).overlay(Color.orange.opacity(0.12)) }
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Recovery")
    }
}

// MARK: - Activity popover

/// The collapsible activity panel: what every agent is doing in every room, from the room
/// toolbar, without leaving the conversation.
struct ActivityPopoverButton: View {
    @Environment(AppModel.self) private var model
    @State private var shown = false

    var open: [TaskRecord] { model.allTasks.filter { !$0.state.isTerminal } }

    var body: some View {
        Button { shown.toggle() } label: {
            Label(open.isEmpty ? "Activity Across Rooms" : "Activity Across Rooms, \(open.count) open", systemImage: open.isEmpty ? "list.bullet.rectangle" : "list.bullet.rectangle.fill")
        }
        .help("What every agent is doing, in every room")
        .popover(isPresented: $shown, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                Text(open.isEmpty ? "No agent is working" : "\(open.count) open \(open.count == 1 ? "task" : "tasks")").font(.headline)
                if open.isEmpty {
                    Text("Tasks in every room show here while they run or wait for you.").font(.caption).foregroundStyle(.hintInk)
                }
                ForEach(open.prefix(8)) { task in
                    Button { model.selection = .room(task.roomID); shown = false } label: { CompactTaskRow(task: task) }
                        .buttonStyle(.plain)
                }
                Divider()
                Button("Show Activity") { model.selection = .activity; shown = false }
            }
            .padding(14)
            .frame(width: 320)
        }
    }
}
