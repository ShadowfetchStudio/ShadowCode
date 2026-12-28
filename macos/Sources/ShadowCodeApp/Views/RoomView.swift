import ShadowCodeKit
import SwiftUI

struct RoomView: View {
    @Environment(AppModel.self) private var model
    @State private var gate = ApprovalGate()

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
            .background(ApprovalKeys(approvals: model.pendingApprovals.filter { $0.roomID == room.id }, gate: gate) { model.scrollTarget = $0 })
            .environment(\.approvalGate, gate)
            .navigationTitle(room.title)
            .navigationSubtitle(model.subtitle)
            .toolbar { RoomToolbar(room: room) }
            .onDisappear { model.showFind = false; model.findMatchID = nil }
            .sheet(item: $bindableModel.resolvingConflict) { conflict in
                ConflictResolutionSheet(conflict: conflict, gate: gate)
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
    @State var finder = MessageFinder()
    @State private var query = ""
    @FocusState private var focused: Bool

    private struct Search: Equatable { var query: String; var revision: Int }

    /// The results on screen belong to what is typed now.
    private var current: Bool { finder.needle == MessageFinder.needle(query) }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Find in conversation", text: $query)
                .textFieldStyle(.plain)
                .focused($focused)
                .onSubmit { step(NSEvent.modifierFlags.contains(.shift) ? -1 : 1) }
                .accessibilityLabel("Find in conversation")
            if !query.isEmpty && current {
                Text(finder.matches.isEmpty ? "Not found" : "\(finder.index + 1) of \(finder.matches.count)")
                    .font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
            Button { step(-1) } label: { Image(systemName: "chevron.up") }
                .disabled(finder.matches.isEmpty).accessibilityLabel("Previous match")
            Button { step(1) } label: { Image(systemName: "chevron.down") }
                .disabled(finder.matches.isEmpty).accessibilityLabel("Next match")
            Button("Done") { close() }
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 16).padding(.vertical, 6)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
        .onAppear { focused = true }
        .onChange(of: model.showFind) { if model.showFind { focused = true } }
        .task(id: Search(query: query, revision: model.messagesRevision)) { await search() }
        .onExitCommand { close() }
    }

    /// Runs once for each change of the words or of the conversation.
    private func search() async {
        let typed = !current
        if typed && !query.isEmpty {
            // Wait for a pause in typing.
            try? await Task.sleep(for: finder.pause)
            guard !Task.isCancelled else { return }
        }
        guard await finder.search(query, in: model.messages), !Task.isCancelled else { return }
        model.findMatchID = finder.currentID
        guard typed, !query.isEmpty else { return }
        let count = finder.matches.count
        model.announcer.announceLatest(count == 0 ? "Not found" : "\(count) \(count == 1 ? "match" : "matches")", key: "find")
    }

    func step(_ delta: Int) {
        guard current, !finder.matches.isEmpty else { return }
        finder.step(delta)
        model.findMatchID = finder.currentID
        model.announcer.announceLatest("\(finder.index + 1) of \(finder.matches.count)", key: "find")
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
        #if SHADOWCODE_ROOM_PROBE
        let _ = RoomTrace.mark("pinScan.begin")
        #endif
        let pinned = model.messages.filter { $0.pinnedAt != nil }
        #if SHADOWCODE_ROOM_PROBE
        let _ = RoomTrace.mark("pinScan.end", count: pinned.count)
        #endif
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
    let room: Room
    @State private var position = ScrollPosition(idType: String.self, edge: .bottom)
    @State private var place = PagePlace()
    @State private var compactTranscript = false
    @Environment(\.approvalGate) private var gate
    /// On its way to the message asked for, on systems that need a moment first.
    @State private var opening: Task<Void, Never>?
    @State private var ready: String?
    private struct Pin: Equatable {
        let id: String
        let requested = ContinuousClock.now
    }
    @State private var pin: Pin?
    @State private var pinOffset: CGFloat = 0

    /// The system keeps to the end of a growing page, and can be sent to a message while the page
    /// opens. Seen on macOS 27, and not on macOS 15. macOS 26 was not tried.
    /// Tests also set it to false on macOS 27.
    static var isCurrentSystem = if #available(macOS 27, *) { true } else { false }

    /// What the messages say about where to go: how many there are, and when the person sent the last one.
    private struct Arrived: Equatable { var count: Int, sent: Date? }

    /// The message or request asked for, once the room's messages are read. A waiting request can show the page
    /// before that, and the messages would then move it.
    private var target: String? {
        guard let id = model.scrollTarget, model.loadedRoomID == room.id else { return nil }
        return model.messages.contains { $0.id == id } || model.pendingApprovals.contains { $0.id == id && $0.roomID == room.id } ? id : nil
    }

    var body: some View {
        #if SHADOWCODE_ROOM_PROBE
        let _ = RoomTrace.mark("conversation.body", count: model.messages.count)
        let _ = RoomTrace.tail("conversation.tail", in: model.messages)
        #endif
        let waiting = model.pendingApprovals.filter { $0.roomID == room.id }
        if model.messages.isEmpty && waiting.isEmpty {
            ContentUnavailableView {
                Label("Start the conversation", systemImage: "bubble.left.and.text.bubble.right")
                    .foregroundStyle(.primary)
            } description: {
                Group {
                    if room.isArchived {
                        Text("Restore this room to start a conversation.")
                    } else if room.agentIDs.isEmpty {
                        Text(model.agents.isEmpty ? "Connect an agent to get started." : "Choose who should reply in this room.")
                    } else {
                        Text(room.objective.isEmpty ? "Write a message below. Mention an agent with @ to ask just that agent."
                             : "Purpose: \(room.objective)\nWrite a message below. Mention an agent with @ to ask just that agent.")
                    }
                }
                .foregroundStyle(.hintInk)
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
                            .equatable()
                            .background {
                                if let pin, pin.id == message.id {
                                    Color.clear.onGeometryChange(for: CGFloat.self) {
                                        $0.frame(in: .scrollView).minY
                                    } action: { offset in
                                        if self.pin == pin { pinOffset = offset }
                                    }
                                }
                            }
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
            // Without these a short conversation could stay blank after the composer or the task
            // strip changed height while the room opened. All three are needed. A person who has
            // scrolled away keeps their place.
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
            .defaultScrollAnchor(.top, for: .alignment)
            .followsGrowth($position, place: place)
            .onGeometryChange(for: Bool.self) { $0.size.width < 600 } action: { compactTranscript = $0 }
            #if SHADOWCODE_ROOM_PROBE
            .onScrollGeometryChange(for: Bool.self) { $0.contentSize.height - $0.visibleRect.maxY <= 24 }
                action: { _, atEnd in model.transcriptAtEnd = atEnd }
            #endif
            .onChange(of: Arrived(count: model.messages.count, sent: model.messages.last { $0.sender == .user }?.createdAt)) { old, new in
                guard old.count != new.count else { return }
                #if SHADOWCODE_ROOM_PROBE
                RoomTrace.mark("conversation.changed", count: new.count)
                #endif
                // A room that opens, or something the person just sent. Another version of the conversation can
                // end with another message of theirs, but that one is not new.
                let shown = old.count == 0 || old.sent != new.sent && new.sent.map { $0 > .now - 10 } == true
                if shown { gate?.hold() }
                if shown || !place.isReadingBack { showEnd() }
            }
            .onChange(of: waiting.count) { if !place.isReadingBack { showEnd() } }
            .onChange(of: model.findMatchID) { if let id = model.findMatchID { scroll(to: id, anchor: .center) } }
            .onChange(of: target, initial: true) {
                guard let id = target else { return }
                if Self.isCurrentSystem { return show(id) }
                // Before the page is on screen, macOS 15 puts "start at the end" above the message asked for.
                opening?.cancel()
                opening = Task {
                    try? await Task.sleep(for: .milliseconds(50))
                    if !Task.isCancelled { ready = id }
                }
            }
            .onChange(of: ready) {
                if let id = ready, model.scrollTarget == id { show(id) }
                ready = nil
            }
            // On macOS 15 a growing reply can change estimated row heights
            // after the initial jump. Measure just the requested message and
            // correct once after layout, never from the geometry callback.
            .task(id: pin) { [pin] in
                guard let pin else { return }
                try? await Task.sleep(for: .milliseconds(200))
                if !Task.isCancelled, self.pin == pin { self.pin = nil }
            }
            .onChange(of: pin) { old, new in
                guard let old, new == nil, model.scrollTarget == nil, model.findMatchID == nil,
                      model.messages.contains(where: { $0.id == old.id }),
                      let top = place.pinDestination(offset: pinOffset, since: old.requested) else { return }
                gate?.hold()
                position.scrollTo(y: top)
            }
            .onDisappear { opening?.cancel() }
        }
    }

    private func show(_ id: String) {
        model.scrollTarget = nil
        scroll(to: id, anchor: .top)
        if !Self.isCurrentSystem, model.messages.contains(where: { $0.id == id }) {
            pinOffset = 0
            pin = Pin(id: id)
        }
    }

    private func showEnd() {
        guard model.findMatchID == nil, target == nil else { return }
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("scroll.endRequested")
        #endif
        place.jump()
        position.scrollTo(edge: .bottom)
    }

    func scroll(to id: String, anchor: UnitPoint) {
        place.leave()
        // A card can come to lie under the pointer.
        gate?.hold()
        // Not animated: on a busy Mac the way there could end where the row was expected, before the rows above it were measured.
        position.scrollTo(id: id, anchor: anchor)
    }
}

/// A reply whose task ended without finishing it (stopped, failed, or cut off by a quit or
/// crash): its text is kept but marked, so it isn't mistaken for a whole answer.
struct ReplyInterruption: Equatable {
    let label: String
    let detail: String

    init?(message: Message, task: TaskRecord?, roomIssue: Store.ReplyIssue? = nil) {
        guard case .agent = message.sender,
              let issue = roomIssue ?? task.flatMap({ Store.ReplyIssue(state: $0.state, failureReason: $0.failureReason) }) else { return nil }
        // Cut off by a crash (never completed) or by quitting ShadowCode (recorded reason).
        if !message.complete || issue == .interrupted {
            label = "Interrupted"
            detail = "This reply was cut off when ShadowCode quit or stopped unexpectedly. What's shown is what arrived before that."
        } else if issue == .cancelled {
            label = "Stopped"
            detail = "You stopped this task, so the reply may be incomplete."
        } else {
            label = "Incomplete"
            detail = "The task failed before the agent finished, so the reply may be incomplete."
        }
    }
}

struct MessageRow: View, Equatable {
    // Observable environment dependencies still invalidate the individual row.
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.highlighted == rhs.highlighted && lhs.liveBody == rhs.liveBody && lhs.message == rhs.message
    }

    @Environment(AppModel.self) private var model
    let message: Message
    let liveBody: String?
    var highlighted = false
    @State private var editing = false
    @State private var pendingRegeneration: RepeatRequest?

    // A single plain line has no Markdown runs, links or list markers. Keep the
    // fast path narrow so that Markdown and multiline text retain their semantics.
    nonisolated static func plainLine(_ text: String) -> Bool {
        guard !text.isEmpty, text.utf8.count <= 512, text.utf8.first != 32, text.utf8.last != 32 else { return false }
        return text.utf8.allSatisfy { byte in
            byte == 32 || (48...57).contains(byte) || (65...90).contains(byte) || (97...122).contains(byte)
        }
    }

    var author: SenderLabel { SenderLabel(message.sender, directory: model.agentDirectory) }

    var interruption: ReplyInterruption? {
        guard case .agent = message.sender, let id = message.taskID else { return nil }
        return ReplyInterruption(message: message, task: model.taskByID[id], roomIssue: model.replyIssues[id])
    }

    /// Still arriving (not cut off).
    var isWriting: Bool { !message.complete && interruption == nil }

    var body: some View {
        #if SHADOWCODE_ROOM_PROBE
        let _ = RoomTrace.mark("row.body")
        #endif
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
                    Text("No reply arrived before the task ended.").foregroundStyle(.hintInk)
                } else if body.isEmpty && !message.complete {
                    Text("Thinking…").foregroundStyle(.secondary)
                } else if message.contentType == .notice {
                    // Plain text: it can name a file or quote an agent, and ShadowCode's own words must not gain links.
                    Text(body).textSelection(.enabled)
                } else if message.contentType == .error {
                    Text(body).foregroundStyle(.primary).textSelection(.enabled)
                    TaskRetryButton(taskID: message.taskID)
                } else if message.sender == .user && Self.plainLine(body) {
                    Text(verbatim: body).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                } else {
                    MarkdownView(text: body, growing: isWriting)
                }
                if message.sender == .user { RoutingLine(message: message) }
                if interruption != nil { TaskRetryButton(taskID: message.taskID) }
                if case .agent = message.sender, let taskID = message.taskID { ToolLog(taskID: taskID) }
                if model.historyGapAfter == message.id {
                    Text("Some messages between this version and the recent conversation are outside the visible history.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(highlighted ? 6 : 0)
        .background(highlighted ? Color.accentColor.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
        // Under the wash, the content colour: on the grey window of the app's design version
        // (scripts/stamp.sh) the wash is too dark for a status ink or a code block's words.
        .background(highlighted ? Color(nsColor: .textBackgroundColor) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .contain)
        .contextMenu { menu(body) }
        .confirmGrokBotRepeat($pendingRegeneration, model: model)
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
                InkLabel(interruption.label, systemImage: "scissors", ink: .warningInk, symbol: .orange)
                    .font(.caption.weight(.medium))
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
        #if SHADOWCODE_ROOM_PROBE
        let _ = RoomTrace.mark("row.menu")
        #endif
        Button("Copy") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(body, forType: .string)
        }
        Button(message.pinnedAt == nil ? "Pin" : "Unpin") { model.setPinned(message.pinnedAt == nil, message: message) }
        if message.sender == .user {
            Button("Edit…") { editing = true }.disabled(model.activeTaskInRoom)
        }
        if case .agent = message.sender, message.complete {
            RepeatRequestButton(request: .regenerate(message), pending: $pendingRegeneration)
            Button("Remember This…") { model.remember(message) }
        }
    }
}

/// "‹ 2 of 3 ›" for a message that was edited or regenerated. Each version is on its own
/// branch; switching shows that branch. Nothing is rewritten.
struct RevisionSwitcher: View {
    @Environment(AppModel.self) private var model
    let message: Message

    private var position: Store.VersionLabel? {
        if let label = model.revisionLabels[message.id] { return label }
        guard let versions = model.revisionGroups[message.revisionRoot],
              let index = versions.firstIndex(where: { $0.id == message.id }) else { return nil }
        return (index + 1, versions.count, index > 0 ? versions[index - 1].id : nil,
                index + 1 < versions.count ? versions[index + 1].id : nil)
    }

    var body: some View {
        if let position {
            HStack(spacing: 2) {
                Button {
                    if let id = position.previous { model.showRevision(id, in: message.roomID) }
                } label: { Image(systemName: "chevron.left") }
                    .disabled(position.previous == nil || model.activeTaskInRoom)
                    .accessibilityLabel("Previous version")
                Text("\(position.number) of \(position.total)")
                    .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                Button {
                    if let id = position.next { model.showRevision(id, in: message.roomID) }
                } label: { Image(systemName: "chevron.right") }
                    .disabled(position.next == nil || model.activeTaskInRoom)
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
        #if SHADOWCODE_ROOM_PROBE
        let _ = RoomTrace.mark("routing.body")
        #endif
        let tasks = model.tasks(for: message)
        if !tasks.isEmpty {
            HStack(spacing: 10) {
                Text("Sent to").foregroundStyle(.secondary)
                ForEach(tasks) { task in
                    HStack(spacing: 4) {
                        if let agent = model.agent(task.ownerAgentID) { AgentAvatar(agent, size: 14) }
                        Text(model.agent(task.ownerAgentID)?.name ?? "an agent")
                        if task.state == .failed {
                            TaskStateLabel(state: task.state)
                        } else {
                            Image(systemName: TaskStateLabel.symbol(task.state)).foregroundStyle(.secondary)
                        }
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
                    ForEach(expanded ? log.calls(for: taskID) : []) { ToolCallRow(call: $0) }
                }
                .padding(.top, 2)
            } label: {
                Text("\(count) tool \(count == 1 ? "call" : "calls")").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct ToolCallRow: View {
    let call: ToolCallRecord

    var body: some View {
        HStack(spacing: 6) {
            // The symbol's own name would be read as "Selected" or "Dotted Circle".
            Image(systemName: Self.symbol(call.status)).foregroundStyle(call.status == "failed" ? .red : .secondary)
                .accessibilityHidden(true)
            Text(call.title.isEmpty ? call.kind : call.title).lineLimit(2).textSelection(.enabled)
            Spacer(minLength: 4)
            // Without a title, the kind already stands in its place.
            if !call.title.isEmpty { Text(call.kind).foregroundStyle(.hintInk) }
        }
        .font(.caption)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Self.words(call.status))
        // The title can be selected. With the app's design version (scripts/stamp.sh), a combined
        // element that holds selectable text gets no role, and macOS then files these words as a
        // value description and leaves the value empty. Marked as text, the row reads the same in
        // every style: its label names the call, its value says how the call went.
        .accessibilityAddTraits(.isStaticText)
    }

    static func symbol(_ status: String) -> String {
        switch status {
        case "completed": "checkmark.circle"
        case "failed": "xmark.octagon"
        case "in_progress": "circle.dotted"
        default: "circle"
        }
    }

    static func words(_ status: String) -> String {
        switch status {
        case "completed": "Completed"
        case "failed": "Failed"
        case "in_progress": "In progress"
        default: "Waiting"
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
                .font(.callout).foregroundStyle(.hintInk)
            TextEditor(text: $text)
                .font(.body)
                .frame(minHeight: 120)
                .padding(4)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.separator))
                .accessibilityLabel("Message")
            if let failure { Text(failure).foregroundStyle(.dangerInk).fixedSize(horizontal: false, vertical: true) }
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

/// Preserve the exact operation selected in the menu. Regeneration creates a
/// conversation version, while a retry depends on the previous attempt.
enum RepeatRequest {
    case retry(TaskRecord)
    case regenerate(Message)

    var title: String {
        switch self {
        case .retry: "Retry"
        case .regenerate: "Regenerate"
        }
    }

    @MainActor func participant(in model: AppModel) -> AgentRecord? {
        let owner: String, roomID: String
        switch self {
        case .retry(let task):
            guard task.state.isTerminal, !model.onOtherVersion(task) else { return nil }
            owner = task.ownerAgentID
            roomID = task.roomID
        case .regenerate(let reply):
            guard case .agent(let id) = reply.sender, reply.complete, reply.taskID != nil else { return nil }
            owner = id
            roomID = reply.roomID
        }
        guard let agent = model.agent(owner), !agent.isRemoved,
              let room = model.rooms.first(where: { $0.id == roomID }),
              !room.isArchived, room.agentIDs.contains(owner) else { return nil }
        return agent
    }

    @MainActor func isBusy(in model: AppModel) -> Bool {
        if case .regenerate = self { return model.activeTaskInRoom }
        return false
    }

    @MainActor func alreadyRetried(in model: AppModel) -> Bool {
        if case .retry(let task) = self { return model.wasRetried(task) }
        return false
    }

    /// A menu or question may outlive a change to the roster.
    @MainActor func send(in model: AppModel, confirmedGrokBot: Bool) {
        if alreadyRetried(in: model) {
            model.error = UserFacingError(message: "This task was already retried.", nextStep: "Check Activity for the latest attempt.")
            return
        }
        guard let agent = participant(in: model), (agent.kind == .grokBot) == confirmedGrokBot,
              !isBusy(in: model) else {
            model.error = UserFacingError(message: "No new request was sent.", nextStep: "Check the room’s participants, current version and running tasks.")
            return
        }
        switch self {
        case .retry(let task): model.retry(task)
        case .regenerate(let reply): model.regenerate(reply)
        }
    }
}

/// Keep the question on the row so it survives dismissal of either menu.
struct RepeatRequestButton: View {
    @Environment(AppModel.self) private var model
    let request: RepeatRequest
    @Binding var pending: RepeatRequest?
    var interrupted = false

    var body: some View {
        if request.alreadyRetried(in: model) {
            Label("Retried", systemImage: "checkmark.circle")
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(interrupted ? "This interrupted task was already retried" : "This task was already retried")
        } else if let agent = request.participant(in: model) {
            Button(request.title) {
                guard let current = request.participant(in: model), !request.isBusy(in: model) else { return }
                if current.kind == .grokBot { pending = request }
                else { request.send(in: model, confirmedGrokBot: false) }
            }
            .disabled(request.isBusy(in: model))
            .accessibilityLabel(interrupted ? "Retry interrupted task" : request.title)
            .accessibilityHint(agent.kind == .grokBot
                               ? "Asks before sending another request to Grok Bot"
                               : interrupted ? "Starts another attempt. Check completed actions first." : "")
        }
    }
}

extension View {
    @MainActor func confirmGrokBotRepeat(_ pending: Binding<RepeatRequest?>, model: AppModel) -> some View {
        confirmationDialog("Send this task to Grok Bot again?",
                           isPresented: Binding(get: { pending.wrappedValue != nil }, set: { if !$0 { pending.wrappedValue = nil } }),
                           titleVisibility: .visible, presenting: pending.wrappedValue) { request in
            Button("Send Again") { request.send(in: model, confirmedGrokBot: true) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The previous run may still finish in Grok Bot. Sending another request can repeat the work and count toward your plan.")
        }
    }
}

struct TaskRetryButton: View {
    @Environment(AppModel.self) private var model
    @State private var pendingRetry: RepeatRequest?
    let taskID: String?

    var body: some View {
        if let task = model.roomTasks.first(where: { $0.id == taskID }), task.state.isTerminal {
            if model.onOtherVersion(task) {
                OpenTaskVersionButton(task: task).controlSize(.small)
            } else {
                RepeatRequestButton(request: .retry(task), pending: $pendingRetry, interrupted: true)
                    .controlSize(.small)
                    .confirmGrokBotRepeat($pendingRetry, model: model)
            }
        }
    }
}

#if SHADOWCODE_ROOM_PROBE
extension AppModel {
    /// Use the same ordering as the actual queue, including active tasks first.
    package var probeOpenTasks: [TaskRecord] { TaskStrip.ordered(roomTasks) }
}
#endif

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
        #if SHADOWCODE_ROOM_PROBE
        let _ = RoomTrace.mark("taskStrip.body", count: model.roomTasks.count)
        #endif
        let open = Self.ordered(model.roomTasks)
        if !open.isEmpty {
            // Keep the task ID as identity when work moves. Position distinguishes
            // repeated prompts in the accessibility list, even across a scroll.
            let multiple = open.count > 1
            let items = open.indices.lazy.map { (task: open[$0], position: $0 + 1) }
            let rows = ForEach(items, id: \.task.id) { item in
                TaskStripRow(task: item.task, position: multiple ? item.position : nil).equatable()
            }
            VStack(alignment: .leading, spacing: 6) {
                if open.count > 3 {
                    Text("\(open.count) open tasks").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    ScrollView {
                        LazyVStack(spacing: 6) { rows }
                    }
                    .frame(height: queueHeight)
                    .accessibilityLabel("Open tasks")
                } else {
                    rows
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(.bar)
        }
    }
}

// A growing queue often leaves the visible tasks unchanged. Keep the native
// controls on the row and observe the agent and branch here, as in MessageRow.
private struct TaskStripRow: View, Equatable {
    @Environment(AppModel.self) private var model
    let task: TaskRecord
    let position: Int?

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.position == rhs.position && lhs.task == rhs.task
    }

    var body: some View {
        let agent = model.agent(task.ownerAgentID)
        let name = agent?.name ?? "agent"
        let subject = if let position {
            "\(name)’s task \(position), \(task.objective)"
        } else {
            "\(name)’s task, \(task.objective)"
        }
        return HStack(spacing: 8) {
            if let agent { AgentAvatar(agent, size: 16) }
            TaskStateLabel(state: task.state)
            Text(task.objective).lineLimit(1).foregroundStyle(.secondary)
            Spacer()
            if task.state == .running { ModelSlotLine(agentID: task.ownerAgentID, short: true) }
            Text("\(task.turnsUsed)/\(task.budget.maxTurns) turns").font(.caption).monospacedDigit().foregroundStyle(.secondary)
            if model.onOtherVersion(task) {
                OpenTaskVersionButton(task: task, position: position).controlSize(.small)
            } else if task.state == .paused {
                Button("Resume") { model.resume(task) }.controlSize(.small)
                    .accessibilityLabel("Resume \(subject)")
            }
            Button { model.stop(task) } label: { Label("Stop", systemImage: "stop.fill") }
                .labelStyle(.iconOnly).controlSize(.small)
                .help("Stop this task")
                .accessibilityLabel("Stop \(subject)")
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
        InkLabel(state.label, systemImage: Self.symbol(state),
                 ink: state == .failed ? .dangerInk : state == .awaitingApproval ? .warningInk : .secondary,
                 symbol: state == .failed ? .red : state == .awaitingApproval ? .orange : .secondary)
            .font(.caption.weight(.medium))
    }
}
