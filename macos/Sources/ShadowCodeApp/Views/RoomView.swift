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

/// Whether a person is at the end of a page or reading further up. A class, so that scrolling draws nothing again.
@MainActor final class PagePlace {
    /// The end is in view and stays in view.
    fileprivate var follows = false
    /// The person left the end. Being near it is then not enough.
    fileprivate var left = false
    /// How far the end is below the view.
    private var gap: CGFloat { now?.gap ?? 0 }
    private var now: Reach?
    /// The last change was an older scroll to the end that came after a newer one.
    fileprivate var crossed = false
    /// Where the end was in the last half second, and where the app itself went for it.
    private var ends: [(at: ContinuousClock.Instant, top: CGFloat)] = []
    fileprivate var lastLiveScroll = ContinuousClock.now - .seconds(60)
    private var lastJump = ContinuousClock.now - .seconds(60)
    private var catchUp: Task<Void, Never>?
    private var wayBack: Task<Void, Never>?
    private var jumped = ContinuousClock.now - .seconds(60)

    /// New content must not move the page.
    var isReadingBack: Bool { left && (gap > 24 || ContinuousClock.now - lastJump < .milliseconds(500)) }

    /// The app itself goes somewhere. The way back to where the person was is then not wanted.
    func jump() {
        wayBack?.cancel()
        turn += 1
        before = nil
        jumped = .now
    }

    /// The app itself brings something further up into view.
    func leave() {
        jump()
        catchUp?.cancel()
        follows = false
        left = true
        lastJump = .now
    }

    /// Home, End, Page Up, Page Down and the up and down arrows. AppKit reports a live scroll for a trackpad, a wheel and the scroll bar only.
    static var scrollKeyIsRecent: () -> Bool = {
        guard let event = NSApp.currentEvent, event.type == .keyDown, [115, 116, 119, 121, 125, 126].contains(event.keyCode) else { return false }
        return ProcessInfo.processInfo.systemUptime - event.timestamp < 1
    }

    fileprivate struct Reach: Equatable {
        var height, top, end: CGFloat
        var gap: CGFloat { height - end }
        var window: CGFloat { end - top }
    }

    fileprivate func moved(from old: Reach, to new: Reach) {
        guard new.height > 0 else { return }
        now = new
        let sameWindow = abs(new.window - old.window) < 0.5
        // A page that is opening can settle a little by itself, and a bounce at the end goes up too.
        // However slowly a person scrolls up, the next line must not take the page away from them.
        // The page can also get shorter in the same step, when rows turn out smaller than expected.
        // Nor is it the person when the page was further down, and goes up to an end it was at or sent to a moment ago.
        // Any other way up can be a person: macOS 15 says so only after the page has moved.
        let time = ContinuousClock.now
        ends.removeAll { time - $0.at > .milliseconds(500) }
        crossed = ends.contains { abs(new.top - $0.top) < 1 && old.top - $0.top > 1 }
            && time - lastLiveScroll > .seconds(1) && !Self.scrollKeyIsRecent()
        if new.gap > 1, new.top < old.top, new.gap > old.gap, sameWindow, old.gap > -0.5, !crossed,
           new.gap > 24 || ContinuousClock.now - lastLiveScroll < .seconds(1) || Self.scrollKeyIsRecent() {
            follows = false
            left = true
        } else if new.gap <= 1 || new.gap <= 24 && (!left || new.top > old.top && new.height == old.height) {
            follows = true
            left = false
            if new.top != old.top { ends.append((time, new.top)) }
        } else if !follows, abs(old.gap) <= 1, new.height > old.height, ContinuousClock.now - lastJump > .seconds(1) {
            // The app brought something into view that was already there, so the page never left the end.
            follows = true
            left = false
        }
    }

    /// Where the page was before the window changed, once or several times closely. A scroll by the person starts again.
    private var before: (start: ContinuousClock.Instant, last: ContinuousClock.Instant, reach: Reach)?

    /// Tests read here what the system reported.
    static var trace: ((String) -> Void)?

    /// The place to go back to when a new height of the window moved the page. macOS 15 keeps the end of the view
    /// about where it was, so a row more in the task strip pushed up what someone was reading.
    /// On macOS 15.8 the window got 22 points shorter, and a moment later the page moved by 27. Either can come first.
    fileprivate func pushed(from old: Reach, to new: Reach) -> CGFloat? {
        let time = ContinuousClock.now
        guard time - jumped > .milliseconds(500) else { return nil }
        // A reply that only grows below is no change here, and must not keep an old place alive.
        if abs(new.window - old.window) < 0.5, abs(new.top - old.top) < 0.1 { return nil }
        // AppKit tells of a person's scroll a moment before the page has moved.
        if let known = before, time - known.last < .milliseconds(300), lastLiveScroll < known.start - .milliseconds(100), !Self.scrollKeyIsRecent() {
            // Only the window keeps the old place alive. Steps someone makes later are theirs.
            if abs(new.window - old.window) >= 0.5 { before?.last = time }
        } else {
            before = (time, time, old)
        }
        guard let from = before?.reach, isReadingBack else { return nil }
        // Shorter pushes up, higher pushes down, and by little more than the window changed.
        let shorter = from.window - new.window, moved = new.top - from.top
        return abs(moved) >= 1 && moved * shorter > 0 && abs(moved) <= abs(shorter) * 1.5 ? from.top : nil
    }

    /// Where the page has to go. `GrowthFollower` scrolls there when it sees a new one.
    /// Without a place, that is the end.
    fileprivate struct Wanted: Equatable { var back: CGFloat? = nil, turn: Int }
    private var turn = 0
    private var home: CGFloat = 0
    private var askedFor: CGFloat?
    private var nudge: CGFloat = 0.5

    /// The person or the app can have gone elsewhere since. The page can also have grown again: going to the end it had
    /// would then go up, and look like the person leaving.
    fileprivate func destination(_ wanted: Wanted) -> CGFloat? {
        guard wanted.turn == turn, let now else { return nil }
        if let back = wanted.back { return isReadingBack ? back : nil }
        // A place, not the edge: a position that already is the edge doesn't scroll again. Nor does the same place,
        // so every other time it is half a point less, which is not seen.
        guard follows, gap > 1 else { return nil }
        let end = now.height - now.window - (turn % 2 == 0 ? 0 : 0.5)
        ends.append((.now, end))
        Self.trace?("to the end \(end)")
        return end
    }

    // Both wait for the layout to end, and neither scrolls by itself. A scroll in a layout, or one from outside
    // `onChange` in the same update as a new message, can make SwiftUI lay out the page forever.

    fileprivate func goBack(to top: CGFloat, _ want: @escaping (Wanted) -> Void) {
        let asked = ContinuousClock.now
        wayBack?.cancel()
        wayBack = Task {
            guard !Task.isCancelled, isReadingBack, lastLiveScroll < asked else { return }
            // The same place as last time would not scroll again. Half a point up or down is not seen.
            if let last = askedFor, abs(top - last) <= 1 { nudge = -nudge; askedFor = home + nudge } else { home = top; askedFor = top }
            turn += 1
            want(Wanted(back: askedFor ?? top, turn: turn))
        }
    }

    fileprivate func catchUp(_ want: @escaping (Wanted) -> Void) {
        catchUp?.cancel()
        catchUp = Task {
            let asked = ContinuousClock.now
            // Once more a little later, when the page did not get there. macOS 15 can lose a scroll in a busy moment.
            for wait in [0, 100, 200] {
                if wait > 0 { try? await Task.sleep(for: .milliseconds(wait)) }
                // Leaving the end cancels this, or the next change of the page does with its own.
                guard !Task.isCancelled, follows, gap > 1, wait == 0 || lastLiveScroll < asked && !Self.scrollKeyIsRecent() else { return }
                turn += 1
                want(Wanted(turn: turn))
                Self.trace?("catch up")
            }
        }
    }
}

/// Keeps the end of a page in view while the page grows, once it was in view and until the person scrolls up.
private struct GrowthFollower: ViewModifier {
    @Binding var position: ScrollPosition
    let place: PagePlace
    let systemDoes: Bool
    @State private var wanted: PagePlace.Wanted?

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: PagePlace.Reach.self) {
            PagePlace.Reach(height: $0.contentSize.height, top: $0.visibleRect.minY, end: $0.visibleRect.maxY)
        } action: { old, new in
            place.moved(from: old, to: new)
            if !systemDoes, place.follows, new.gap > 1, new.height > old.height || place.crossed || abs(new.window - old.window) >= 0.5 {
                place.catchUp { wanted = $0 }
            } else if !systemDoes, let top = place.pushed(from: old, to: new) {
                place.goBack(to: top) { wanted = $0 }
                PagePlace.trace?("back to \(top)")
            }
            PagePlace.trace?("top \(old.top) → \(new.top), end \(old.end) → \(new.end), height \(old.height) → \(new.height), back \(place.isReadingBack)")
        }
        .onChange(of: wanted) { if let top = wanted.flatMap(place.destination) { position.scrollTo(y: top) } }
        // Sent for a trackpad, a wheel and the scroll bar, and not for what the app does.
        .onReceive(NotificationCenter.default.publisher(for: NSScrollView.didLiveScrollNotification)) { _ in place.lastLiveScroll = .now }
    }
}

extension View {
    /// `defaultScrollAnchor` does this on macOS 27, and not on macOS 15 for a reply that grows. Then only `place` is kept.
    func followsGrowth(_ position: Binding<ScrollPosition>, place: PagePlace, systemDoes: Bool = ConversationView.isCurrentSystem) -> some View {
        modifier(GrowthFollower(position: position, place: place, systemDoes: systemDoes))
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
        let waiting = model.pendingApprovals.filter { $0.roomID == room.id }
        if model.messages.isEmpty && waiting.isEmpty {
            ContentUnavailableView {
                Label("Start the conversation", systemImage: "bubble.left.and.text.bubble.right")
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
            .onDisappear { opening?.cancel() }
        }
    }

    private func show(_ id: String) {
        model.scrollTarget = nil
        scroll(to: id, anchor: .top)
    }

    private func showEnd() {
        guard model.findMatchID == nil, target == nil else { return }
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
                    Text("No reply arrived before the task ended.").foregroundStyle(.hintInk)
                } else if body.isEmpty && !message.complete {
                    Text("Thinking…").foregroundStyle(.secondary)
                } else if message.contentType == .notice {
                    // Plain text: it can name a file or quote an agent, and ShadowCode's own words must not gain links.
                    Text(body).textSelection(.enabled)
                } else if message.contentType == .error {
                    Text(body).foregroundStyle(.primary).textSelection(.enabled)
                    TaskRetryButton(taskID: message.taskID)
                } else {
                    MarkdownView(text: body, growing: liveBody != nil && isWriting)
                }
                if message.sender == .user { RoutingLine(message: message) }
                if interruption != nil { TaskRetryButton(taskID: message.taskID) }
                if case .agent = message.sender, let taskID = message.taskID { ToolLog(taskID: taskID) }
            }
        }
        .padding(highlighted ? 6 : 0)
        .background(highlighted ? Color.accentColor.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
        // Under the wash, the content colour: on the grey window of the app's design version
        // (scripts/stamp.sh) the wash is too dark for a status ink or a code block's words.
        .background(highlighted ? Color(nsColor: .textBackgroundColor) : .clear, in: RoundedRectangle(cornerRadius: 8))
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
        InkLabel(state.label, systemImage: Self.symbol(state),
                 ink: state == .failed ? .dangerInk : state == .awaitingApproval ? .warningInk : .secondary,
                 symbol: state == .failed ? .red : state == .awaitingApproval ? .orange : .secondary)
            .font(.caption.weight(.medium))
    }
}
