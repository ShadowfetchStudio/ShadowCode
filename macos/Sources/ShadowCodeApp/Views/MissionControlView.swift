import ShadowCodeKit
import SwiftUI

/// ShadowBridge's Mission Control: T3 Code's work in the projects the user shared — what
/// needs a person, what's running on which model, what failed, and the evidence T3 Code
/// reported for finished work. Read-only: answers and approvals happen in T3 Code.
struct MissionControlView: View {
    @Environment(AppModel.self) private var model
    @State private var width: CGFloat = 900

    var bridge: BridgeModel { model.bridge }
    /// Wide enough for the list and the thread side by side; otherwise the thread opens as a sheet.
    var sideBySide: Bool { width >= 760 }

    var body: some View {
        @Bindable var bridge = bridge
        VStack(spacing: 0) {
            StatusBar(showsOverviewButton: sideBySide && bridge.selectedThreadID != nil)
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle("Mission Control")
        .navigationSubtitle(bridge.snapshot.connection.map { "T3 Code · \($0.host)" } ?? "")
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .onExitCommand { if bridge.selectedThreadID != nil { bridge.select(nil) } }
        .onAppear { bridge.setFocused(true) }
        .onDisappear { bridge.setFocused(false) }
        .sheet(isPresented: Binding(get: { !sideBySide && bridge.selectedThreadID != nil },
                                    set: { if !$0 { bridge.select(nil) } })) {
            ThreadDetailView()
                .frame(minWidth: 520, idealWidth: 600, minHeight: 420, idealHeight: model.sheetHeight(640))
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { bridge.select(nil) } } }
        }
    }

    @ViewBuilder var content: some View {
        let snapshot = bridge.snapshot
        if snapshot.link == .keychainUnavailable {
            ContentUnavailableView {
                Label(snapshot.link.label, systemImage: snapshot.link.symbol)
            } description: {
                Text(snapshot.lastError ?? "").foregroundStyle(.hintInk)
            } actions: {
                Button("Retry Keychain Access") { bridge.reloadSavedConnection() }.buttonStyle(.borderedProminent)
            }
        } else if snapshot.link == .expired {
            ContentUnavailableView {
                Label("T3 Code sign-in ended", systemImage: "person.crop.circle.badge.exclamationmark")
            } description: {
                Text(BridgeText.reconnect).foregroundStyle(.hintInk)
            } actions: {
                Button("Reconnect…") { bridge.openConnect() }.buttonStyle(.borderedProminent)
            }
        } else if snapshot.connection?.scopeChosen == false || snapshot.scopedProjects.isEmpty && snapshot.connection != nil && snapshot.availableProjects.isEmpty == false && snapshot.connection?.projectScope.isEmpty == true {
            ContentUnavailableView {
                Label("Choose projects to share", systemImage: "checklist")
            } description: {
                Text("ShadowCode reads only the T3 Code projects you choose.").foregroundStyle(.hintInk)
            } actions: {
                Button("Choose Projects…") { bridge.chooseProjects() }.buttonStyle(.borderedProminent)
            }
        } else if snapshot.threads.isEmpty {
            ContentUnavailableView {
                Label("No threads yet", systemImage: "point.3.connected.trianglepath.dotted")
            } description: {
                Text("Threads started in \(ListFormatter.localizedString(byJoining: snapshot.scopedProjects.map(\.title))) appear here, with their status and model.").foregroundStyle(.hintInk)
            } actions: {
                Button("Refresh") { bridge.refresh() }
            }
        } else if sideBySide {
            HStack(spacing: 0) {
                ThreadList().frame(minWidth: 300, idealWidth: 360, maxWidth: 440)
                Divider()
                Group {
                    if bridge.selectedThreadID != nil { ThreadDetailView() } else { OverviewPane() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            ThreadList()
        }
    }
}

/// One line of real link state, the filter, and Refresh.
private struct StatusBar: View {
    @Environment(AppModel.self) private var model
    /// Side by side, a chosen thread replaces the overview; this brings it back (Esc).
    let showsOverviewButton: Bool

    var body: some View {
        @Bindable var bridge = model.bridge
        let snapshot = bridge.snapshot
        HStack(spacing: 10) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Label(BridgeText.status(snapshot, now: context.date), systemImage: snapshot.link.symbol)
                    .labelStyle(.titleAndIcon)
                    .foregroundStyle(linkTint(snapshot.link))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .font(.callout)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Connection: \(BridgeText.status(snapshot))")
            Spacer(minLength: 8)
            if showsOverviewButton {
                Button { bridge.select(nil) } label: { Label("Overview", systemImage: "square.grid.2x2") }
                    .keyboardShortcut(.cancelAction)
                    .help("Back to the overview (Esc)")
                    .accessibilityLabel("Back to the overview")
            }
            Picker("Show", selection: $bridge.filter) {
                ForEach(MissionFilter.allCases) { filter in
                    Text(filter == .all ? filter.rawValue : "\(filter.rawValue) \(bridge.count(filter))").tag(filter)
                }
            }
            .pickerStyle(.menu)
            .fixedSize()
            .accessibilityLabel("Show threads")
            Button { bridge.refresh() } label: { Label("Refresh", systemImage: "arrow.clockwise") }
                .labelStyle(.iconOnly)
                .help(snapshot.lastRefresh.map { "Refresh (last: \($0.formatted(date: .omitted, time: .standard)))" } ?? "Refresh")
                .accessibilityLabel("Refresh")
                .keyboardShortcut("r", modifiers: .command)
                .disabled(snapshot.link == .keychainUnavailable || snapshot.link == .expired)
        }
        .controlSize(.small)
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
    }

    func linkTint(_ link: BridgeLink) -> Color {
        switch link {
        case .live, .polling: .primary
        case .reconnecting, .expired, .keychainUnavailable: .warningInk
        default: .secondary
        }
    }
}

private struct ThreadList: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let bridge = model.bridge
        List(selection: Binding(get: { bridge.selectedThreadID }, set: { bridge.select($0) })) {
            ForEach(bridge.groups, id: \.project.id) { group in
                Section {
                    if group.threads.isEmpty {
                        Text("Nothing here right now.").foregroundStyle(.secondary).font(.callout)
                    }
                    ForEach(group.threads) { thread in
                        ThreadRow(thread: thread).tag(thread.id)
                    }
                } header: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(group.project.title)
                        Text(group.project.workspaceRoot).font(.caption2).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .listStyle(.inset)
        .overlay {
            if bridge.groups.allSatisfy(\.threads.isEmpty) && bridge.filter != .all {
                ContentUnavailableView("No \(bridge.filter.rawValue.lowercased()) threads", systemImage: "line.3.horizontal.decrease.circle",
                                       description: Text("Choose All to see every thread.").foregroundStyle(.hintInk))
            }
        }
    }
}

struct PhaseBadge: View {
    let phase: T3ThreadPhase
    var compact = false
    @Environment(\.backgroundProminence) private var prominence

    /// For the word, and for the symbol when it stands alone. Beside the word it keeps its vivid colour.
    var ink: Color {
        switch phase {
        case .needsInput: .warningInk
        case .working: .accentInk
        case .failed: .dangerInk
        case .done: .successInk
        case .stopped, .idle: .hintInk
        }
    }

    var tint: Color {
        switch phase {
        case .needsInput: .orange
        case .working: .blue
        case .failed: .red
        case .done: .green
        case .stopped, .idle: .secondary
        }
    }

    /// On the selected row of a focused list the ink would sink into the selection colour.
    private var loneSymbol: Color { prominence == .increased ? Color(nsColor: .alternateSelectedControlTextColor) : ink }

    var body: some View {
        InkLabel(phase.label, systemImage: phase.symbol, ink: ink, symbol: compact ? loneSymbol : tint)
            .labelStyle(compact ? AnyLabelStyle(.iconOnly) : AnyLabelStyle(.titleAndIcon))
            .accessibilityLabel(phase.label)
    }
}

/// Type-erased label style so a badge can switch between icon-only and title-and-icon.
struct AnyLabelStyle: LabelStyle {
    private let make: (Configuration) -> AnyView
    init<S: LabelStyle>(_ style: S) { make = { AnyView(style.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}

private struct ThreadRow: View {
    let thread: T3Thread

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            PhaseBadge(phase: thread.phase, compact: true).font(.body)
            VStack(alignment: .leading, spacing: 2) {
                Text(thread.title).lineLimit(1)
                HStack(spacing: 6) {
                    Text(thread.modelAssignment.isEmpty ? "No model" : thread.modelAssignment)
                    if let updated = thread.updatedAt {
                        Text("·")
                        Text(updated, format: .relative(presentation: .named))
                    }
                    if thread.openPullRequestCount > 0 {
                        Text("·")
                        Label("\(thread.openPullRequestCount)", systemImage: "arrow.triangle.pull")
                            .accessibilityLabel("\(thread.openPullRequestCount) open pull request\(thread.openPullRequestCount == 1 ? "" : "s")")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(thread.title), \(thread.phase.label), \(thread.modelAssignment)")
    }
}

/// Shown beside the list until a thread is chosen: what waits, and which models are at work.
private struct OverviewPane: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let bridge = model.bridge
        let waiting = bridge.snapshot.needsInput
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(spacing: 12) {
                    Tile(value: bridge.count(.needsInput), label: "Needs input", symbol: T3ThreadPhase.needsInput.symbol)
                    Tile(value: bridge.count(.working), label: "Working", symbol: T3ThreadPhase.working.symbol)
                    Tile(value: bridge.count(.failed), label: "Failed", symbol: T3ThreadPhase.failed.symbol)
                    Tile(value: bridge.count(.done), label: "Done", symbol: T3ThreadPhase.done.symbol)
                }
                GroupBox {
                    if waiting.isEmpty {
                        Text("Nothing is waiting for you in T3 Code.").foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(waiting) { thread in
                                Button { bridge.select(thread.id) } label: {
                                    Label(thread.title, systemImage: T3ThreadPhase.needsInput.symbol).foregroundStyle(.linkInk)
                                }
                                .buttonStyle(.link)
                                .accessibilityLabel("Open \(thread.title), waiting for input")
                            }
                            Text("Answer these in T3 Code. ShadowBridge is read-only.").font(.caption).foregroundStyle(.hintInk)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } label: {
                    Label("Pending approvals and questions", systemImage: "hand.raised")
                }
                GroupBox {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(bridge.modelAssignments, id: \.name) { item in
                            HStack {
                                Text(item.name)
                                Spacer()
                                Text(item.working > 0 ? "\(item.working) working · \(item.threads) total" : "\(item.threads) thread\(item.threads == 1 ? "" : "s")")
                                    .foregroundStyle(.secondary).monospacedDigit()
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                } label: {
                    Label("Model assignments", systemImage: "cpu")
                }
                GroupBox {
                    if bridge.snapshot.recentEvents.isEmpty {
                        Text("Events from T3 Code (a run finished, an agent is waiting, an answer arrived) appear here as they happen.")
                            .foregroundStyle(.hintInk).frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(bridge.snapshot.recentEvents.prefix(8)) { event in
                                EventRow(event: event, title: bridge.snapshot.threads.first { $0.id == event.threadID }?.title)
                            }
                        }
                    }
                } label: {
                    Label("Recent activity", systemImage: "clock.arrow.circlepath")
                }
                Text("Choose a thread to see its runs, latest messages and evidence.").font(.callout).foregroundStyle(.hintInk)
            }
            .padding(20)
            .frame(maxWidth: 640, alignment: .leading)
        }
    }
}

private struct Tile: View {
    let value: Int
    let label: String
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol).foregroundStyle(.secondary)
            Text("\(value)").font(.title2.weight(.semibold)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value)")
    }
}

private struct EventRow: View {
    let event: T3Milestone
    let title: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(event.summary)
            if let title { Text(title).foregroundStyle(.secondary).lineLimit(1) }
            Spacer()
            Text(event.occurredAt, format: .dateTime.hour().minute().second()).foregroundStyle(.secondary).monospacedDigit()
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}

/// One T3 Code thread: who works on it, its runs, the latest entries, and the evidence.
struct ThreadDetailView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let bridge = model.bridge
        if let thread = bridge.selectedThread {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header(thread)
                    if thread.phase == .needsInput {
                        Label("Waiting for a person in T3 Code. ShadowBridge is read-only, so answer it there.", systemImage: "hand.raised.fill")
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    }
                    facts(thread)
                    if let detail = bridge.detail {
                        GroupBox {
                            let lines = BridgeText.evidence(detail.thread.merging(thread), runs: detail.runs, events: bridge.threadEvents)
                            VStack(alignment: .leading, spacing: 4) {
                                if lines.isEmpty { Text("Nothing reported yet.").foregroundStyle(.secondary) }
                                ForEach(lines, id: \.self) { Text($0).textSelection(.enabled) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } label: { Label("Completion evidence (as T3 Code reports it)", systemImage: "checkmark.seal") }
                        GroupBox {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(detail.runs) { run in
                                    HStack {
                                        Text("Run \(run.ordinal)")
                                        Text(T3RunStatus.label(run.status)).foregroundStyle(.secondary)
                                        Spacer()
                                        if let started = run.startedAt ?? run.requestedAt {
                                            Text(started, format: .dateTime.hour().minute()).foregroundStyle(.secondary).monospacedDigit()
                                        }
                                    }
                                    .accessibilityElement(children: .combine)
                                }
                            }
                        } label: { Label("Runs", systemImage: "play.circle") }
                        GroupBox {
                            VStack(alignment: .leading, spacing: 10) {
                                if detail.items.isEmpty { Text("No messages yet.").foregroundStyle(.secondary) }
                                ForEach(detail.items) { item in
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.kindLabel).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                        Text(item.text.isEmpty ? (item.title ?? "") : item.text)
                                            .lineLimit(12)
                                            .textSelection(.enabled)
                                        if item.truncated { Text("Shortened by T3 Code.").font(.caption2).foregroundStyle(.hintInk) }
                                    }
                                    .accessibilityElement(children: .combine)
                                    .accessibilityAddTraits(.isStaticText) // in every style: see ToolCallRow
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } label: { Label("Latest in this thread", systemImage: "text.bubble") }
                    } else if let error = bridge.detailError {
                        Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.hintInk)
                        Button("Try Again") { bridge.select(thread.id) }
                    } else if bridge.detailLoading {
                        ProgressView("Reading the thread from T3 Code…").controlSize(.small)
                    }
                }
                .padding(20)
                .frame(maxWidth: 720, alignment: .leading)
            }
        } else {
            ContentUnavailableView("Thread not found", systemImage: "questionmark.circle",
                                   description: Text("It may have been removed in T3 Code, or its project is no longer shared.").foregroundStyle(.hintInk))
        }
    }

    func header(_ thread: T3Thread) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(thread.title).font(.title3.weight(.semibold)).textSelection(.enabled)
                PhaseBadge(phase: thread.phase).font(.callout)
            }
            Spacer()
            Menu {
                Button("Back to Overview") { model.bridge.select(nil) }
                Divider()
                Button("Copy Thread ID") { model.bridge.copyThreadID(thread.id) }
                if thread.link != nil { Button("Open Thread Link") { model.bridge.openThreadLink(thread) } }
            } label: {
                Label { Text("More") } icon: { Image(symbol: "ellipsis.circle", saying: "More actions for this thread") }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .accessibilityLabel("More actions for this thread")
        }
    }

    func facts(_ thread: T3Thread) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
            GridRow { Text("Project").foregroundStyle(.secondary); Text(model.bridge.snapshot.availableProjects.first { $0.id == thread.projectID }?.title ?? thread.projectID) }
            GridRow { Text("Model").foregroundStyle(.secondary); Text(thread.modelAssignment.isEmpty ? "—" : thread.modelAssignment) }
            GridRow { Text("Permission mode").foregroundStyle(.secondary); Text(BridgeText.runtimeMode(thread.runtimeMode)) }
            GridRow { Text("Started by").foregroundStyle(.secondary); Text(thread.createdBy.capitalized) }
            if let updated = thread.updatedAt {
                GridRow { Text("Updated").foregroundStyle(.secondary); Text(updated.formatted(date: .abbreviated, time: .standard)) }
            }
            GridRow { Text("T3 thread ID").foregroundStyle(.secondary); Text(thread.id).font(.caption.monospaced()).textSelection(.enabled).lineLimit(1).truncationMode(.middle) }
        }
        .font(.callout)
    }
}

extension T3RunStatus {
    static func label(_ status: T3RunStatus) -> String { status.raw.replacingOccurrences(of: "_", with: " ").capitalized }
}

extension T3Thread {
    /// The thread from `t3_thread_read` (branch, worktree) with the list's PR summary.
    func merging(_ listed: T3Thread) -> T3Thread {
        var merged = self
        if merged.pullRequests.isEmpty { merged.pullRequests = listed.pullRequests }
        return merged
    }
}

// MARK: Connect sheet

/// The guided connection: address → T3 Code's own sign-in page → genuine test → projects.
struct ConnectT3Sheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var bridge = model.bridge
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "point.3.connected.trianglepath.dotted").font(.title2).foregroundStyle(.secondary).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Connect T3 Code").font(.title3.weight(.semibold))
                    Text(stepTitle).font(.callout).foregroundStyle(.hintInk)
                }
            }
            .padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) { stepBody }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            HStack {
                Button(bridge.snapshot.connection == nil ? "Cancel" : "Not Now") { bridge.closeConnect() }.keyboardShortcut(.cancelAction)
                Spacer()
                primaryButton
            }
            .padding(16)
        }
        .frame(width: 560, height: model.sheetHeight(560))
    }

    var stepTitle: String {
        switch model.bridge.step {
        case .address, .starting: "Step 1 of 3: Where is T3 Code?"
        case .waitingForApproval: "Step 2 of 3: Approve in T3 Code"
        case .result: "Step 2 of 3: Connection test"
        case .chooseProjects: "Step 3 of 3: Choose projects to share"
        }
    }

    @ViewBuilder var stepBody: some View {
        @Bindable var bridge = model.bridge
        switch bridge.step {
        case .address, .starting:
            Text("ShadowCode connects through T3 Code's official MCP endpoint and sign-in. Nothing in T3 Code is changed.")
            VStack(alignment: .leading, spacing: 6) {
                TextField("MCP URL", text: $bridge.address, prompt: Text("http://localhost:3773/mcp"))
                    .textFieldStyle(.roundedBorder)
                    .disabled(bridge.step == .starting)
                    .onSubmit { if canStart { bridge.beginSignIn() } }
                    .accessibilityLabel("T3 Code MCP URL")
                Text("In T3 Code, open Settings › Sharing & access and copy the MCP URL.").font(.caption).foregroundStyle(.hintInk)
                if BridgeModel.t3Installed {
                    Button("Open T3 Code") { bridge.openT3Code() }.controlSize(.small)
                }
            }
            if let error = bridge.error {
                Label { VStack(alignment: .leading) { Text(error.message); if let next = error.nextStep { Text(next).foregroundStyle(.hintInk) } } }
                    icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                    .accessibilityElement(children: .combine)
            }
            GroupBox {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Read only. ShadowCode asks for T3 Code's Read only access.", systemImage: "eye")
                    Label("It sees project names and folders, and the threads, status, models and messages of the projects you choose next.", systemImage: "folder")
                    Label("It can't start, message or stop threads, or answer approvals.", systemImage: "nosign")
                    Label(BridgeText.signInStorage, systemImage: "key")
                }
                .font(.callout)
                .frame(maxWidth: .infinity, alignment: .leading)
            } label: { Text("What is shared") }
            if bridge.step == .starting { ProgressView("Contacting T3 Code…").controlSize(.small) }
        case .waitingForApproval(let url):
            Text("Your browser opened T3 Code's sign-in page. Choose **Read only** and approve. If T3 Code asks, enter a pairing code from T3 Code › Settings › Sharing & access.")
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Waiting for T3 Code…").foregroundStyle(.hintInk)
            }
            .accessibilityElement(children: .combine)
            Button("Open the Page Again") { bridge.openInBrowser(url) }
            Text(url.host.map { "Sign-in page on \($0)" } ?? "").font(.caption).foregroundStyle(.hintInk)
        case .result(let check):
            ForEach(check.steps) { step in
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.name)
                        Text(step.detail).font(.caption).foregroundStyle(.hintInk)
                    }
                } icon: {
                    Image(systemName: step.passed ? "checkmark.circle.fill" : "xmark.octagon.fill").foregroundStyle(step.passed ? .successInk : .dangerInk)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(step.name): \(step.passed ? "passed" : "failed"). \(step.detail)")
            }
            if !check.passed {
                Text("Nothing was saved. Fix the problem above, then try again.").foregroundStyle(.hintInk)
            } else if bridge.snapshot.connection?.needsPreviousCleanup == true {
                PreviousSignInCleanup()
            }
        case .chooseProjects:
            Text("ShadowCode reads only these projects. Others are never listed, streamed or stored.")
            if bridge.snapshot.availableProjects.isEmpty {
                ContentUnavailableView("No projects in T3 Code", systemImage: "folder",
                                       description: Text("Add a project in T3 Code, then choose Refresh.").foregroundStyle(.hintInk))
                Button("Refresh") { bridge.refresh() }
            }
            ForEach(bridge.snapshot.availableProjects) { project in
                Toggle(isOn: Binding(get: { bridge.chosenProjects.contains(project.id) },
                                     set: { on in if on { bridge.chosenProjects.insert(project.id) } else { bridge.chosenProjects.remove(project.id) } })) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(project.title)
                        Text(project.workspaceRoot).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)
                    }
                }
                .toggleStyle(.checkbox)
                .accessibilityLabel("Share \(project.title)")
            }
            if let error = bridge.error { Label(error.message, systemImage: "exclamationmark.triangle").foregroundStyle(.hintInk) }
        }
    }

    var canStart: Bool { !model.bridge.address.trimmingCharacters(in: .whitespaces).isEmpty }

    @ViewBuilder var primaryButton: some View {
        let bridge = model.bridge
        switch bridge.step {
        case .address, .starting:
            Button("Continue in Browser") { bridge.beginSignIn() }
                .keyboardShortcut(.defaultAction)
                .disabled(!canStart || bridge.step == .starting)
        case .waitingForApproval:
            Button("Start Over") { bridge.cancelSignIn() }
        case .result(let check):
            if check.passed {
                Button("Choose Projects…") { bridge.step = .chooseProjects }.keyboardShortcut(.defaultAction)
            } else {
                Button("Try Again") { bridge.step = .address }.keyboardShortcut(.defaultAction)
            }
        case .chooseProjects:
            let count = bridge.chosenProjects.intersection(bridge.snapshot.availableProjects.map { $0.id }).count
            Button(count == 0 ? "Share Projects" : "Share \(count) Project\(count == 1 ? "" : "s")") { bridge.saveScope() }
                .keyboardShortcut(.defaultAction)
                .disabled(count == 0)
        }
    }
}

// MARK: Settings

private struct PreviousSignInCleanup: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(BridgeText.previousCleanup).foregroundStyle(.warningInk).fixedSize(horizontal: false, vertical: true)
            Button("Retry Previous Sign-In Cleanup") { model.bridge.retryPreviousCleanup() }
        }
    }
}

struct BridgeSettings: View {
    @Environment(AppModel.self) private var model
    @State private var confirmDisconnect = false

    static func disconnectNote(hasCopies: Bool) -> String {
        "ShadowCode will remove its local token, clear projects and threads from the active library and ask T3 Code to revoke this token. Projects and threads in T3 Code stay intact."
            + (hasCopies ? LibraryCopyText.note : "")
    }

    var body: some View {
        let bridge = model.bridge
        let snapshot = bridge.snapshot
        Form {
            if let connection = snapshot.connection {
                Section("T3 Code") {
                    LabeledContent("Status", value: BridgeText.status(snapshot))
                    LabeledContent("Address", value: connection.mcpURL.absoluteString)
                    LabeledContent("Access", value: connection.access.label)
                    LabeledContent("Connected", value: connection.connectedAt.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Sign-in", value: snapshot.link == .expired ? "Sign-in ended" : BridgeText.expiry(connection))
                    if snapshot.link == .keychainUnavailable {
                        Text(snapshot.lastError ?? "").foregroundStyle(.warningInk)
                        Button("Retry Keychain Access") { bridge.reloadSavedConnection() }
                    }
                    if connection.needsPreviousCleanup { PreviousSignInCleanup() }
                    HStack {
                        Button("Reconnect…") { bridge.openConnect() }
                        Button("Disconnect…", role: .destructive) { confirmDisconnect = true }
                    }
                }
                Section("Shared projects") {
                    if snapshot.scopedProjects.isEmpty { Text("None yet.").foregroundStyle(.secondary) }
                    ForEach(snapshot.scopedProjects) { project in
                        LabeledContent(project.title, value: project.workspaceRoot)
                    }
                    Button("Change Projects…") { bridge.chooseProjects() }
                        .disabled(snapshot.link == .keychainUnavailable)
                }
                Section {
                    Text("ShadowBridge is read-only: it lists projects and threads, follows T3 Code's events and reads threads in the shared projects. It never starts, messages or stops threads. The sign-in token is kept only in your Keychain. Disconnecting clears the active library cache and requests token revocation from T3 Code. Earlier library copies may still contain projects and threads.")
                        .font(.caption).foregroundStyle(.hintInk)
                }
            } else {
                Section("T3 Code") {
                    if bridge.disconnecting {
                        ProgressView("Disconnecting T3 Code…")
                    } else {
                        if let result = bridge.disconnectResult {
                            Text(result.message).fixedSize(horizontal: false, vertical: true)
                        }
                        if bridge.disconnectResult?.needsRetry == true {
                            Button("Retry Local Cleanup") { bridge.disconnect() }
                        } else if let warning = snapshot.lastError {
                            Text(warning).foregroundStyle(.warningInk)
                            Button("Retry Loading Connection") { bridge.reloadSavedConnection() }
                        } else {
                            Text("Connect T3 Code to watch the projects you choose in Mission Control: which threads are working, on which model, what waits for you, and what finished.")
                            Button("Connect T3 Code…") { bridge.openConnect() }
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Disconnect T3 Code?", isPresented: $confirmDisconnect, titleVisibility: .visible) {
            Button("Disconnect", role: .destructive) { bridge.disconnect() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(Self.disconnectNote(hasCopies: LibraryCopyText.exist(model.coordinator.paths)))
        }
    }
}
