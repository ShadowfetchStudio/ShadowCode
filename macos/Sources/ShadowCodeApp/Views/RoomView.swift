import ShadowCodeKit
import SwiftUI

struct RoomView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let room = model.currentRoom {
            @Bindable var bindableModel = model
            VStack(spacing: 0) {
                if model.showFind { FindBar() }
                if room.isArchived { ArchivedBanner(room: room) }
                ConflictBanner(room: room)
                PinnedStrip()
                ConversationView(room: room)
                TaskStrip()
                ComposerView(room: room).id(room.id)
            }
            .navigationTitle(room.title)
            .navigationSubtitle(model.subtitle)
            .toolbar { RoomToolbar(room: room) }
            .onDisappear { model.showFind = false; model.findMatchID = nil }
            .sheet(item: $bindableModel.resolvingConflict) { conflict in
                ConflictResolutionSheet(conflict: conflict)
            }
        }
    }
}

struct ArchivedBanner: View {
    @Environment(AppModel.self) private var model
    let room: Room

    var body: some View {
        HStack {
            Label("This room is archived. Its history is kept; agents don't work here.", systemImage: "archivebox")
            Spacer()
            Button("Restore") { model.setArchived(false, room: room) }
        }
        .font(.callout)
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(.bar)
    }
}

struct ParticipantChoices: View {
    @Environment(AppModel.self) private var model
    let room: Room

    var body: some View {
        ForEach(model.agents) { agent in
            Toggle(agent.name, isOn: Binding(
                get: { room.agentIDs.contains(agent.id) },
                set: { model.setParticipant($0, agentID: agent.id, roomID: room.id) }))
        }
        if model.currentRoom?.id == room.id {
            if !model.agents.isEmpty { Divider() }
            Button("Add an Agent…") { model.showAddAgent = true }
        } else if model.agents.isEmpty {
            Text("No agents connected")
        }
    }
}

struct RoomToolbar: ToolbarContent {
    @Environment(AppModel.self) private var model
    let room: Room

    var body: some ToolbarContent {
        let agents = model.roomAgents(room)
        // An empty avatar stack has no intrinsic size for the native toolbar.
        if !agents.isEmpty {
            ToolbarItem(placement: .navigation) {
                HStack(spacing: -6) {
                    ForEach(agents) { agent in
                        AgentAvatar(agent, size: 22).help(agent.role.isEmpty ? agent.name : "\(agent.name), \(agent.role)")
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Agents: \(agents.map(\.name).joined(separator: ", "))")
            }
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Menu {
                ParticipantChoices(room: room)
                Button("Edit Room…") { model.roomEditor = .edit(room) }
            } label: {
                Label { Text("Participants") } icon: {
                    Image(systemName: "person.badge.plus").accessibilityLabel("Participants")
                }
            }
            // A toolbar Menu's AX name falls back to the symbol description; name it.
            .accessibilityLabel("Participants")
            .help("Choose which agents are in this room")
            ActivityPopoverButton()
            Button { model.togglePause() } label: {
                Label(room.paused ? "Resume" : "Pause", systemImage: room.paused ? "play.circle" : "pause.circle")
            }
            .help(room.paused ? "Resume waiting messages in this version" : "Pause new messages until you resume")
            Button(role: .destructive) { model.stopCurrentRoom() } label: {
                Label("Stop", systemImage: "stop.circle")
            }
            .disabled(!model.activeTaskInRoom)
            .help("Stop all work in this room (⌘.)")
            Button { model.inspectorVisible.toggle() } label: {
                Label("Inspector", systemImage: "sidebar.trailing")
            }
            .disabled(!model.canToggleInspector)
            .help(model.presentationMode ? "Exit Presentation Mode to use the inspector" : "Show or hide the inspector (⇧⌘I)")
        }
    }
}

/// ⌘F: find in this conversation (the version shown). Return: next, Shift-Return: previous.
struct FindBar: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var index = 0
    @FocusState private var focused: Bool

    var matches: [Message] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return [] }
        return model.messages.filter { $0.body.localizedCaseInsensitiveContains(needle) }
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Find in conversation", text: $query)
                .textFieldStyle(.plain)
                .focused($focused)
                .onSubmit { step(NSEvent.modifierFlags.contains(.shift) ? -1 : 1) }
                .accessibilityLabel("Find in conversation")
            if !query.isEmpty {
                Text(matches.isEmpty ? "Not found" : "\(min(index, matches.count - 1) + 1) of \(matches.count)")
                    .font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
            Button { step(-1) } label: { Image(systemName: "chevron.up") }
                .disabled(matches.isEmpty).accessibilityLabel("Previous match")
            Button { step(1) } label: { Image(systemName: "chevron.down") }
                .disabled(matches.isEmpty).accessibilityLabel("Next match")
            Button("Done") { close() }
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 16).padding(.vertical, 6)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
        .onAppear { focused = true }
        .onChange(of: model.showFind) { if model.showFind { focused = true } }
        .onChange(of: query) { index = 0; model.findMatchID = matches.first?.id }
        .onExitCommand { close() }
    }

    func step(_ delta: Int) {
        guard !matches.isEmpty else { return }
        index = (index + delta + matches.count) % matches.count
        model.findMatchID = matches[index].id
    }

    func close() {
        model.showFind = false
        model.findMatchID = nil
        model.composerFocusToken += 1
    }
}

/// Pinned messages in the version shown; choosing one scrolls to it.
struct PinnedStrip: View {
    @Environment(AppModel.self) private var model
    @State private var expanded = false

    var body: some View {
        let pinned = model.messages.filter { $0.pinnedAt != nil }
        if !pinned.isEmpty {
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(pinned) { message in
                        Button { model.scrollTarget = message.id } label: {
                            HStack(spacing: 6) {
                                Text(SenderLabel(message.sender, directory: model.agentDirectory).name).font(.caption.weight(.semibold))
                                Text(message.body.replacingOccurrences(of: "\n", with: " ")).font(.caption).lineLimit(1)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 4)
            } label: {
                Label("Pinned (\(pinned.count))", systemImage: "pin").font(.callout)
            }
            .padding(.horizontal, 16).padding(.vertical, 6)
            .background(.bar)
            .overlay(alignment: .bottom) { Divider() }
        }
    }
}

struct ConversationView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let room: Room
    @State private var position = ScrollPosition(idType: String.self, edge: .bottom)
    @State private var compactTranscript = false

    var body: some View {
        let waiting = model.pendingApprovals.filter { $0.roomID == room.id }
        if model.messages.isEmpty && waiting.isEmpty {
            ContentUnavailableView {
                Label("Start the conversation", systemImage: "bubble.left.and.text.bubble.right")
            } description: {
                if room.isArchived {
                    Text("Restore this room to start a conversation.")
                } else if room.agentIDs.isEmpty {
                    Text(model.agents.isEmpty ? "Connect an agent to get started." : "Choose who should reply in this room.")
                } else {
                    Text(room.objective.isEmpty ? "Write a message below. Mention an agent with @ to ask just that agent."
                         : "Purpose: \(room.objective)\nWrite a message below. Mention an agent with @ to ask just that agent.")
                }
            } actions: {
                if room.agentIDs.isEmpty && !room.isArchived {
                    if model.agents.isEmpty {
                        Button("Add an Agent…") { model.showAddAgent = true }
                    } else {
                        Menu("Choose Participants") { ParticipantChoices(room: room) }.fixedSize()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    ForEach(model.messages) { message in
                        MessageRow(message: message, liveBody: model.streaming[message.id],
                                   highlighted: model.findMatchID == message.id)
                            .id(message.id)
                    }
                    ForEach(Array(waiting.enumerated()), id: \.element.id) { index, approval in
                        ApprovalCard(approval: approval, primary: index == 0).id(approval.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, Layout.transcriptInset(compact: compactTranscript))
                .padding(.vertical, 20)
                .frame(maxWidth: Layout.transcriptMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            // A bottom edge follows a growing reply and a resize without racing
            // one animation per token. An explicit history target keeps its own anchor.
            .scrollPosition($position)
            .onGeometryChange(for: Bool.self) { $0.size.width < 600 } action: { compactTranscript = $0 }
            #if SHADOWCODE_ROOM_PROBE
            .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height - $0.visibleRect.maxY <= 24 }
                action: { _, atEnd in model.transcriptAtEnd = atEnd }
            #endif
            .onChange(of: model.messages.count) { if model.findMatchID == nil { position.scrollTo(edge: .bottom) } }
            .onChange(of: waiting.count) { if model.findMatchID == nil { position.scrollTo(edge: .bottom) } }
            .onChange(of: model.findMatchID) { if let id = model.findMatchID { scroll(to: id, anchor: .center) } }
            .onChange(of: model.scrollTarget, initial: true) {
                if let id = model.scrollTarget { scroll(to: id, anchor: .top); model.scrollTarget = nil }
            }
        }
    }

    func scroll(to id: String, anchor: UnitPoint) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { position.scrollTo(id: id, anchor: anchor) }
    }
}

/// A reply whose task ended without finishing it (stopped, failed, or cut off by a quit or
/// crash): its text is kept but marked, so it isn't mistaken for a whole answer.
struct ReplyInterruption: Equatable {
    let label: String
    let detail: String

    init?(message: Message, task: TaskRecord?) {
        guard case .agent = message.sender, let task, task.state.isTerminal, task.state != .succeeded else { return nil }
        // Cut off by a crash (never completed) or by quitting ShadowCode (recorded reason).
        let reason = task.failureReason ?? ""
        if !message.complete || reason.hasPrefix("Interrupted") || reason.hasPrefix("Stopped because ShadowCode quit") {
            label = "Interrupted"
            detail = "This reply was cut off when ShadowCode quit or stopped unexpectedly. What's shown is what arrived before that."
        } else if task.state == .cancelled {
            label = "Stopped"
            detail = "You stopped this task, so the reply may be incomplete."
        } else {
            label = "Incomplete"
            detail = "The task failed before the agent finished, so the reply may be incomplete."
        }
    }
}

struct MessageRow: View {
    @Environment(AppModel.self) private var model
    let message: Message
    let liveBody: String?
    var highlighted = false
    @State private var editing = false

    var author: SenderLabel { SenderLabel(message.sender, directory: model.agentDirectory) }

    var interruption: ReplyInterruption? {
        guard case .agent = message.sender, let id = message.taskID else { return nil }
        return ReplyInterruption(message: message, task: model.allTasks.first { $0.id == id })
    }

    /// Still arriving (not cut off).
    var isWriting: Bool { !message.complete && interruption == nil }

    var body: some View {
        let body = liveBody ?? message.body
        HStack(alignment: .top, spacing: 12) {
            Group {
                if let agent = author.agent { AgentAvatar(agent, size: 28) }
                else if message.sender == .user {
                    Image(systemName: "person.crop.circle.fill").resizable().foregroundStyle(.secondary)
                } else {
                    Image(systemName: message.contentType == .error ? "exclamationmark.triangle.fill" : "info.circle.fill")
                        .resizable().foregroundStyle(message.contentType == .error ? .orange : .secondary)
                }
            }
            .frame(width: 28, height: 28)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                header
                if body.isEmpty && interruption != nil {
                    Text("No reply arrived before the task ended.").foregroundStyle(.secondary)
                } else if body.isEmpty && !message.complete {
                    Text("Thinking…").foregroundStyle(.secondary)
                } else if message.contentType == .error {
                    Text(body).foregroundStyle(.primary).textSelection(.enabled)
                    TaskRetryButton(taskID: message.taskID)
                } else {
                    MarkdownView(text: body)
                }
                if message.sender == .user { RoutingLine(message: message) }
                if interruption != nil { TaskRetryButton(taskID: message.taskID) }
                if case .agent = message.sender, let taskID = message.taskID { ToolLog(taskID: taskID) }
            }
        }
        .padding(highlighted ? 6 : 0)
        .background(highlighted ? Color.accentColor.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .contextMenu { menu(body) }
        .sheet(isPresented: $editing) { EditMessageSheet(message: message) }
    }

    @ViewBuilder var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(author.name).font(.headline)
            if author.removed {
                Text("Removed").font(.caption).foregroundStyle(.secondary)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .overlay(Capsule().strokeBorder(.separator))
                    .help("This agent was removed. Its messages keep the name and picture it had.")
            } else if let role = author.agent?.role, !role.isEmpty {
                Text(role).font(.caption).foregroundStyle(.secondary)
            }
            Text(message.createdAt, style: .time).font(.caption).foregroundStyle(.secondary)
            if message.pinnedAt != nil {
                Image(systemName: "pin.fill").font(.caption).foregroundStyle(.secondary).accessibilityLabel("Pinned")
            }
            if isWriting {
                ProgressView().controlSize(.mini).accessibilityLabel("Writing")
            }
            if let interruption {
                Label(interruption.label, systemImage: "scissors")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .overlay(Capsule().strokeBorder(.orange.opacity(0.5)))
                    .help(interruption.detail)
                    .accessibilityLabel("\(interruption.label) reply")
                    .accessibilityHint(interruption.detail)
            }
            Spacer(minLength: 0)
            RevisionSwitcher(message: message)
            // Selectable text shows the system text menu on right-click, so the message's own
            // actions also live in this visible menu (and are reachable with VoiceOver).
            if message.complete || interruption != nil {
                Menu { menu(liveBody ?? message.body) } label: { Image(systemName: "ellipsis.circle").accessibilityLabel("Message actions") }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .foregroundStyle(.secondary)
                    .help("Message actions")
                    .accessibilityLabel("Message actions")
            }
        }
    }

    @ViewBuilder func menu(_ body: String) -> some View {
        Button("Copy") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(body, forType: .string)
        }
        Button(message.pinnedAt == nil ? "Pin" : "Unpin") { model.setPinned(message.pinnedAt == nil, message: message) }
        if message.sender == .user {
            Button("Edit…") { editing = true }.disabled(model.activeTaskInRoom)
        }
        if case .agent = message.sender, message.complete {
            Button("Regenerate") { model.regenerate(message) }.disabled(model.activeTaskInRoom)
            Button("Remember This…") { model.remember(message) }
        }
    }
}

/// "‹ 2 of 3 ›" for a message that was edited or regenerated. Each version is on its own
/// branch; switching shows that branch. Nothing is rewritten.
struct RevisionSwitcher: View {
    @Environment(AppModel.self) private var model
    let message: Message

    var body: some View {
        if let versions = model.revisionGroups[message.revisionRoot], let index = versions.firstIndex(where: { $0.id == message.id }) {
            HStack(spacing: 2) {
                Button { model.showRevision(versions[index - 1]) } label: { Image(systemName: "chevron.left") }
                    .disabled(index == 0 || model.activeTaskInRoom)
                    .accessibilityLabel("Previous version")
                Text("\(index + 1) of \(versions.count)").font(.caption).monospacedDigit().foregroundStyle(.secondary)
                Button { model.showRevision(versions[index + 1]) } label: { Image(systemName: "chevron.right") }
                    .disabled(index == versions.count - 1 || model.activeTaskInRoom)
                    .accessibilityLabel("Next version")
            }
            .buttonStyle(.borderless)
            .help("Versions of this message. Earlier versions and their replies are kept.")
        }
    }
}

/// Which agents a message went to, with each task's state (from the engine's tasks).
struct RoutingLine: View {
    @Environment(AppModel.self) private var model
    let message: Message

    var body: some View {
        let tasks = model.tasks(for: message)
        if !tasks.isEmpty {
            HStack(spacing: 10) {
                Text("Sent to").foregroundStyle(.secondary)
                ForEach(tasks) { task in
                    HStack(spacing: 4) {
                        if let agent = model.agent(task.ownerAgentID) { AgentAvatar(agent, size: 14) }
                        Text(model.agent(task.ownerAgentID)?.name ?? "an agent")
                        Image(systemName: TaskStateLabel.symbol(task.state)).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(model.agent(task.ownerAgentID)?.name ?? "An agent"), \(task.state.label)")
                }
            }
            .font(.caption)
        }
    }
}

/// The tools an agent used for one reply, folded away by default.
struct ToolLog: View {
    @Environment(AppModel.self) private var model
    let taskID: String
    @State private var expanded = false

    var body: some View {
        let log = model.roomTools
        let count = log.count(for: taskID)
        if count > 0 {
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(expanded ? log.calls(for: taskID) : []) { call in
                        HStack(spacing: 6) {
                            Image(systemName: Self.symbol(call.status)).foregroundStyle(call.status == "failed" ? .red : .secondary)
                            Text(call.title.isEmpty ? call.kind : call.title).lineLimit(2).textSelection(.enabled)
                            Spacer(minLength: 4)
                            Text(call.kind).foregroundStyle(.tertiary)
                        }
                        .font(.caption)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 2)
            } label: {
                Text("\(count) tool \(count == 1 ? "call" : "calls")").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    static func symbol(_ status: String) -> String {
        switch status {
        case "completed": "checkmark.circle"
        case "failed": "xmark.octagon"
        case "in_progress": "circle.dotted"
        default: "circle"
        }
    }
}

struct EditMessageSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let message: Message
    @State private var text = ""
    @State private var saving = false
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Edit Message").font(.title3.weight(.semibold))
            Text("Editing starts a new branch. Use the arrows beside the message to return to the original conversation.")
                .font(.callout).foregroundStyle(.secondary)
            TextEditor(text: $text)
                .font(.body)
                .frame(minHeight: 120)
                .padding(4)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator))
                .accessibilityLabel("Message")
            if let failure { Text(failure).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Send Edited Message") {
                    saving = true
                    Task {
                        defer { saving = false }
                        do {
                            try await model.editMessage(message, newText: text)
                            dismiss()
                        } catch { failure = error.localizedDescription }
                    }
                }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || text == message.body)
            }
        }
        .disabled(saving)
        .interactiveDismissDisabled(saving)
        .padding(20)
        .frame(width: 520)
        .onAppear { text = message.body }
    }
}

struct TaskRetryButton: View {
    @Environment(AppModel.self) private var model
    let taskID: String?

    var body: some View {
        if let task = model.roomTasks.first(where: { $0.id == taskID }), task.state.isTerminal {
            let alreadyRetried = model.roomTasks.contains {
                $0.id != task.id && $0.branchID == task.branchID && $0.dependencies.contains(task.id)
                    && $0.state != .cancelled && $0.state != .failed
            }
            if model.onOtherVersion(task) {
                OpenTaskVersionButton(task: task).controlSize(.small)
            } else if alreadyRetried {
                Label("Retried", systemImage: "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("This interrupted task was already retried")
            } else {
                Button("Retry") { model.retry(task) }
                    .controlSize(.small)
                    .accessibilityLabel("Retry interrupted task")
                    .accessibilityHint("Runs one retry without repeating already-approved actions")
            }
        }
    }
}

/// Keep the composer and conversation reachable even when hundreds of turns are held.
struct TaskStrip: View {
    @Environment(AppModel.self) private var model
    @ScaledMetric private var queueHeight: CGFloat = 82

    /// Store results arrive newest first. Show work needing attention, then unsent
    /// turns in dispatch order. A new arrival must not move the next turn offscreen.
    static func ordered(_ tasks: [TaskRecord]) -> [TaskRecord] {
        let oldest = tasks.reversed()
        return oldest.filter { $0.state.isActive } + oldest.filter { $0.state == .queued || $0.state == .paused }
    }

    var body: some View {
        let open = Self.ordered(model.roomTasks)
        if !open.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                if open.count > 3 {
                    Text("\(open.count) open tasks").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    ScrollView {
                        LazyVStack(spacing: 6) { ForEach(open) { row($0) } }
                    }
                    .frame(height: queueHeight)
                    .accessibilityLabel("Open tasks")
                } else {
                    ForEach(open) { row($0) }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(.bar)
        }
    }

    private func row(_ task: TaskRecord) -> some View {
        let agent = model.agent(task.ownerAgentID)
        let name = agent?.name ?? "agent"
        return HStack(spacing: 8) {
            if let agent { AgentAvatar(agent, size: 16) }
            TaskStateLabel(state: task.state)
            Text(task.objective).lineLimit(1).foregroundStyle(.secondary)
            Spacer()
            if task.state == .running { ModelSlotLine(agentID: task.ownerAgentID, short: true) }
            Text("\(task.turnsUsed)/\(task.budget.maxTurns) turns").font(.caption).monospacedDigit().foregroundStyle(.secondary)
            if model.onOtherVersion(task) {
                OpenTaskVersionButton(task: task).controlSize(.small)
            } else if task.state == .paused {
                Button("Resume") { model.resume(task) }.controlSize(.small)
                    .accessibilityLabel("Resume \(name)’s task, \(task.objective)")
            }
            Button { model.stop(task) } label: { Label("Stop", systemImage: "stop.fill") }
                .labelStyle(.iconOnly).controlSize(.small)
                .help("Stop this task")
                .accessibilityLabel("Stop \(name)’s task, \(task.objective)")
        }
    }
}

struct TaskStateLabel: View {
    let state: TaskState

    static func symbol(_ state: TaskState) -> String {
        switch state {
        case .queued: "clock"
        case .running: "circle.dotted"
        case .awaitingApproval: "hand.raised"
        case .paused: "pause.circle"
        case .succeeded: "checkmark.circle"
        case .failed: "xmark.octagon"
        case .cancelled: "stop.circle"
        }
    }

    var body: some View {
        Label(state.label, systemImage: Self.symbol(state))
            .font(.caption.weight(.medium))
            .foregroundStyle(state == .failed ? .red : state == .awaitingApproval ? .orange : .secondary)
    }
}
