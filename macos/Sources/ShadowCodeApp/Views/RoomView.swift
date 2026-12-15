import ShadowCodeKit
import SwiftUI

struct RoomView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let room = model.currentRoom {
            VStack(spacing: 0) {
                ConversationView(room: room)
                TaskStrip()
                Divider()
                ComposerView(room: room)
            }
            .navigationTitle(room.title)
            .navigationSubtitle(model.subtitle)
            .toolbar { RoomToolbar(room: room) }
        }
    }
}

struct RoomToolbar: ToolbarContent {
    @Environment(AppModel.self) private var model
    let room: Room

    var body: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            HStack(spacing: -6) {
                ForEach(model.roomAgents(room)) { agent in
                    AgentAvatar(agent.kind, size: 22).help(agent.name)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Agents: \(model.roomAgents(room).map(\.name).joined(separator: ", "))")
        }
        ToolbarItemGroup(placement: .primaryAction) {
            Menu {
                ForEach(model.agents) { agent in
                    Toggle(isOn: Binding(get: { room.agentIDs.contains(agent.id) }, set: { on in
                        model.setRoomAgents(room, agentIDs: on ? room.agentIDs + [agent.id] : room.agentIDs.filter { $0 != agent.id })
                    })) { Text(agent.name) }
                }
                Divider()
                Button("Add an Agent…") { model.showAddAgent = true }
            } label: {
                Label("Agents in Room", systemImage: "person.badge.plus")
            }
            // A toolbar Menu's AX name falls back to the symbol description; name it.
            .accessibilityLabel("Agents in Room")
            .help("Choose which agents are in this room")
            Button { model.togglePause() } label: {
                Label(room.paused ? "Resume" : "Pause", systemImage: room.paused ? "play.circle" : "pause.circle")
            }
            .help(room.paused ? "Resume: queued messages start" : "Pause: new messages wait until you resume")
            Button(role: .destructive) { model.stopCurrentRoom() } label: {
                Label("Stop", systemImage: "stop.circle")
            }
            .disabled(!model.activeTaskInRoom)
            .help("Stop all work in this room (⌘.)")
            Button { model.showInspector.toggle() } label: {
                Label("Inspector", systemImage: "sidebar.trailing")
            }
            .help("Show or hide the inspector (⌥⌘0)")
        }
    }
}

struct ConversationView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let room: Room

    var body: some View {
        if model.messages.isEmpty {
            ContentUnavailableView {
                Label("Start the conversation", systemImage: "bubble.left.and.text.bubble.right")
            } description: {
                Text(room.agentIDs.isEmpty
                     ? "This room has no agents yet. Add one with the Agents in Room button."
                     : "Write a message below. Mention an agent with @ to ask just that agent.")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(model.messages) { message in
                            MessageRow(message: message, liveBody: model.streaming[message.id])
                                .id(message.id)
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                    .frame(maxWidth: 820, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .onChange(of: model.messages.count) { scroll(proxy) }
                .onChange(of: model.streaming) { scroll(proxy) }
                .onAppear { proxy.scrollTo("bottom", anchor: .bottom) }
            }
        }
    }

    func scroll(_ proxy: ScrollViewProxy) {
        if reduceMotion { proxy.scrollTo("bottom", anchor: .bottom) }
        else { withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo("bottom", anchor: .bottom) } }
    }
}

struct MessageRow: View {
    @Environment(AppModel.self) private var model
    let message: Message
    let liveBody: String?

    var author: SenderLabel { SenderLabel(message.sender, directory: model.agentDirectory) }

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
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(author.name).font(.headline)
                    if author.removed {
                        Text("Removed").font(.caption).foregroundStyle(.secondary)
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .overlay(Capsule().strokeBorder(.separator))
                            .help("This agent was removed. Its messages keep the name and picture it had.")
                    }
                    Text(message.createdAt, style: .time).font(.caption).foregroundStyle(.secondary)
                    if !message.complete {
                        ProgressView().controlSize(.mini).accessibilityLabel("Writing")
                    }
                }
                if body.isEmpty && !message.complete {
                    Text("Thinking…").foregroundStyle(.secondary)
                } else if message.contentType == .error {
                    Text(body).foregroundStyle(.primary).textSelection(.enabled)
                    TaskRetryButton(taskID: message.taskID)
                } else {
                    MarkdownView(text: body)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .contextMenu {
            Button("Copy") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(body, forType: .string)
            }
            if case .agent = message.sender, message.complete {
                Button("Remember This…") { model.remember(message) }
            }
        }
    }
}

struct TaskRetryButton: View {
    @Environment(AppModel.self) private var model
    let taskID: String?

    var body: some View {
        if let task = model.roomTasks.first(where: { $0.id == taskID }), task.state.isTerminal {
            Button("Retry") { model.retry(task) }.controlSize(.small)
        }
    }
}

/// Work in progress for the room, with Stop.
struct TaskStrip: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let open = model.roomTasks.filter { !$0.state.isTerminal }
        if !open.isEmpty {
            VStack(spacing: 6) {
                ForEach(open) { task in
                    HStack(spacing: 8) {
                        if let agent = model.agent(task.ownerAgentID) { AgentAvatar(agent.kind, size: 16) }
                        TaskStateLabel(state: task.state)
                        Text(task.objective).lineLimit(1).truncationMode(.tail).foregroundStyle(.secondary)
                        Spacer()
                        Text("\(task.turnsUsed)/\(task.budget.maxTurns) turns").font(.caption).monospacedDigit().foregroundStyle(.secondary)
                        if task.state == .paused {
                            Button("Resume") { model.resume(task) }.controlSize(.small)
                        }
                        Button { model.stop(task) } label: { Label("Stop", systemImage: "stop.fill") }
                            .labelStyle(.iconOnly).controlSize(.small)
                            .help("Stop this task")
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }
}

struct TaskStateLabel: View {
    let state: TaskState

    var body: some View {
        let symbol = switch state {
        case .queued: "clock"
        case .running: "circle.dotted"
        case .awaitingApproval: "hand.raised"
        case .paused: "pause.circle"
        case .succeeded: "checkmark.circle"
        case .failed: "xmark.octagon"
        case .cancelled: "stop.circle"
        }
        Label(state.label, systemImage: symbol)
            .font(.caption.weight(.medium))
            .foregroundStyle(state == .failed ? .red : state == .awaitingApproval ? .orange : .secondary)
    }
}

struct ComposerView: View {
    @Environment(AppModel.self) private var model
    let room: Room
    @State private var text = ""
    @State private var attachments: [URL] = []
    @FocusState private var focused: Bool

    var mentionQuery: String? {
        guard let at = text.lastIndex(of: "@") else { return nil }
        let after = text[text.index(after: at)...]
        guard !after.contains(" "), !after.contains("\n") else { return nil }
        if at > text.startIndex, !text[text.index(before: at)].isWhitespace { return nil }
        return String(after)
    }

    var suggestions: [AgentRecord] {
        guard let query = mentionQuery else { return [] }
        return model.roomAgents(room).filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !suggestions.isEmpty {
                HStack {
                    ForEach(suggestions) { agent in
                        Button { insertMention(agent) } label: {
                            Label { Text("@\(agent.name)") } icon: { AgentAvatar(agent.kind, size: 14) }
                        }
                        .buttonStyle(.bordered).controlSize(.small)
                    }
                }
                .accessibilityLabel("Mention suggestions")
            }
            if !attachments.isEmpty {
                HStack {
                    ForEach(attachments, id: \.self) { url in
                        Label(url.lastPathComponent, systemImage: "doc")
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(.quaternary, in: Capsule())
                            .onTapGesture { attachments.removeAll { $0 == url } }
                            .help("Click to remove")
                    }
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                Button { attach() } label: { Image(systemName: "paperclip") }
                    .buttonStyle(.borderless)
                    .help("Attach files from the project folder")
                    .accessibilityLabel("Attach files")
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(room.paused ? "This room is paused. Messages wait until you resume." : "Message room or @mention an agent")
                            .foregroundStyle(.tertiary)
                            .padding(.leading, 5).padding(.top, 1)
                            .accessibilityHidden(true)
                    }
                    TextEditor(text: $text)
                        .font(.body)
                        .scrollContentBackground(.hidden)
                        // A legacy scroller track would show as a white box beside the field.
                        .scrollIndicators(.never)
                        .frame(minHeight: 22, maxHeight: 140)
                        .fixedSize(horizontal: false, vertical: true)
                        .focused($focused)
                        .accessibilityLabel("Message")
                        .onKeyPress(.return, phases: .down) { press in
                            if press.modifiers.contains(.command) { send(); return .handled }
                            return .ignored
                        }
                }
                Button { send() } label: { Image(systemName: "arrow.up.circle.fill").font(.title2) }
                    .buttonStyle(.borderless)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || room.agentIDs.isEmpty)
                    .help("Send (⌘↩)")
                    .accessibilityLabel("Send")
            }
        }
        .padding(12)
        .onAppear { focused = true }
        .onChange(of: model.composerFocusToken) { focused = true }
    }

    func insertMention(_ agent: AgentRecord) {
        if let at = text.lastIndex(of: "@") { text = String(text[..<at]) }
        text += "@\(agent.name) "
        focused = true
    }

    func attach() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if let root = model.currentWorkspace?.rootPath { panel.directoryURL = URL(fileURLWithPath: root) }
        panel.message = "Agents can read files in the project folder. Files elsewhere are mentioned by path only."
        guard panel.runModal() == .OK else { return }
        attachments += panel.urls.filter { !attachments.contains($0) }
    }

    func send() {
        var body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return }
        if !attachments.isEmpty {
            let root = model.currentWorkspace.map { PathGuard(root: URL(fileURLWithPath: $0.rootPath)) }
            let lines = attachments.map { url in
                root?.contains(url.path) == true ? "- \(url.path)" : "- \(url.path) (outside the project folder; the agent may not be able to read it)"
            }
            body += "\n\nAttached files:\n" + lines.joined(separator: "\n")
        }
        model.send(body)
        text = ""
        attachments = []
    }
}
