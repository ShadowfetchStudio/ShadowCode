import ShadowCodeKit
import SwiftUI

/// Kit layout tokens (docs/ui-kit, spec 02). One place, so screens agree.
enum Layout {
    static let minWindow = CGSize(width: 760, height: 560)
    static let idealWindow = CGSize(width: 1160, height: 780)
    static let sidebar = (min: 196.0, ideal: 232.0, max: 320.0)
    static let inspector = (min: 248.0, ideal: 292.0, max: 380.0)
    static let transcriptMaxWidth = 760.0
    static func transcriptInset(compact: Bool) -> CGFloat { compact ? 16 : 24 }
    static let composerHeight = (min: 84.0, max: 180.0)
    /// Below this window width the inspector floats over the content instead of taking a
    /// column (it collapses first, before the sidebar).
    static let inspectorColumnMinWindow = 1040.0
}

/// Appears even when there is no usable store to back an AppModel.
public struct StartupFailureView: View {
    let failure: StartupFailure
    @State private var recovery: LibraryRecovery
    @State private var confirmQuarantine = false
    @State private var confirmRestore: LibraryBackup?
    @Environment(\.openURL) private var openURL

    public init(_ failure: StartupFailure) {
        self.failure = failure
        _recovery = State(initialValue: LibraryRecovery(failure))
    }

    private var title: String {
        switch recovery.result {
        case .restored: "Copy restored"
        case .movedAside: "Backup saved"
        case .failed, nil: "ShadowCode couldn’t start"
        }
    }

    private var finished: Bool {
        switch recovery.result {
        case .restored, .movedAside: true
        case .failed, nil: false
        }
    }

    public var body: some View {
        GeometryReader { space in
            ScrollView {
                VStack(spacing: 12) {
                    Image(systemName: finished ? "checkmark.circle" : "exclamationmark.triangle")
                        .font(.system(size: 34)).foregroundStyle(.secondary).accessibilityHidden(true)
                    Text(title)
                        .font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    switch recovery.result {
                    case .restored(let kept):
                        Text("Quit and reopen ShadowCode to use it. The unreadable library was kept as:")
                        Text(kept).textSelection(.enabled)
                    case .movedAside(let backupName):
                        Text(backupName).textSelection(.enabled)
                        Text("Quit and reopen ShadowCode to start with a new library.")
                    case .failed(let message):
                        Text(message).textSelection(.enabled)
                    case nil:
                        Text(failure.reason)
                        if let note = recovery.note {
                            Text(note).textSelection(.enabled)
                        } else if let step = failure.nextStep { Text(step) }
                    }
                    Text(failure.folder.path)
                        .font(.callout).foregroundStyle(.hintInk).textSelection(.enabled)
                    if let backup = recovery.backup {
                        Text(backup.url.lastPathComponent).font(.callout).textSelection(.enabled)
                        Text(LibraryRecovery.source(backup)).font(.callout)
                        Button("Restore Copy from \(LibraryRecovery.date(backup))…") { confirmRestore = backup }
                            .buttonStyle(.borderedProminent)
                        if recovery.backups.count > 1 {
                            Menu("Other Copies") {
                                ForEach(recovery.backups.dropFirst(), id: \.url) { candidate in
                                    Button(candidate.url.lastPathComponent) { confirmRestore = candidate }
                                }
                            }
                            .fixedSize()
                        }
                    }
                    HStack {
                        Button("Reveal Data Folder") {
                            NSWorkspace.shared.activateFileViewerSelecting([failure.folder])
                        }
                        // The Help menu's own items need an open library.
                        Button(HelpLink.problem.title) { openURL(HelpLink.problem.url) }
                        Button("Quit") { NSApp.terminate(nil) }
                    }
                    if recovery.canMoveAside {
                        Button("Move Damaged Database Aside…") { confirmQuarantine = true }
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: 430)
                .padding(24)
                .frame(maxWidth: .infinity, minHeight: space.size.height)
            }
        }
        .sheet(isPresented: Binding(get: { confirmRestore != nil }, set: { if !$0 { confirmRestore = nil } })) {
            if let backup = confirmRestore {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Restore the copy from \(LibraryRecovery.date(backup))?")
                        .font(.headline).accessibilityAddTraits(.isHeader)
                    Text(backup.url.lastPathComponent).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(LibraryRecovery.source(backup))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Check that this is your library. The copy may lack recent changes or belong to another library. ShadowCode keeps the unreadable files with a dated name.")
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Spacer()
                        Button("Cancel", role: .cancel) { confirmRestore = nil }
                            .keyboardShortcut(.cancelAction)
                        Button("Restore Copy") {
                            confirmRestore = nil
                            recovery.restore(backup)
                        }
                    }
                }
                .padding(24)
                .frame(width: 400)
            }
        }
        .sheet(isPresented: $confirmQuarantine) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Move the damaged database aside?")
                    .font(.headline).accessibilityAddTraits(.isHeader)
                Text("ShadowCode will keep a dated backup of the unreadable library and its related files. Your next launch will open a new library.")
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button("Cancel", role: .cancel) { confirmQuarantine = false }
                        .keyboardShortcut(.cancelAction)
                    Button("Move Aside & Keep Backup", role: .destructive) {
                        confirmQuarantine = false
                        recovery.moveAside()
                    }
                }
            }
            .padding(24)
            .frame(width: 400)
        }
        .frame(minWidth: 480, minHeight: 360)
        .background(.background)
    }
}

/// A fresh backup protects current work, but cannot restore the old format.
struct UpgradeBackupWarning: View {
    @Environment(AppModel.self) private var model
    @Binding var isPresented: Bool
    private let title = "A library update went ahead without an automatic backup."
    private let instructions = "Keep any earlier backups. Older versions may no longer open this library. Quit ShadowCode, then copy the whole data folder to another disk."

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: "exclamationmark.triangle.fill")
                .font(.headline).accessibilityAddTraits(.isHeader)
            Text(instructions)
            HStack {
                Button("Reveal Data Folder") {
                    NSWorkspace.shared.activateFileViewerSelecting([model.coordinator.paths.root])
                }
                Button("Dismiss Warning") {
                    model.perform {
                        try await model.coordinator.acknowledgeBackupWarning()
                        isPresented = false
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.orange.opacity(0.12))
        .onAppear { model.announcer.announce(title + " " + instructions) }
    }
}

/// Sidebar (navigation), one content area, and an optional inspector.
public struct RootView: View {
    @Environment(AppModel.self) private var model
    // Wait for the first measured width before presenting either inspector.
    @State private var compact: Bool?
    @State private var inspectorColumn = false
    @State private var hasShownInspectorColumn = false
    @State private var showBackupWarning = false
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init() {}

    public var body: some View {
        @Bindable var model = model
        // Read here so Observation re-renders when these change from menus.
        let wantsColumn = model.inspectorVisible && compact == false
        NavigationSplitView(columnVisibility: Binding(
            get: { model.sidebarVisible ? .all : .detailOnly },
            set: { model.sidebarVisible = $0 != .detailOnly })) {
            SidebarView()
                .navigationSplitViewColumnWidth(min: Layout.sidebar.min, ideal: Layout.sidebar.ideal, max: Layout.sidebar.max)
        } detail: {
            DetailView()
                .environment(\.approvalCovered, model.inspectorVisible && compact != false)
                .safeAreaInset(edge: .top, spacing: 0) {
                    VStack(spacing: 0) {
                        if showBackupWarning { UpgradeBackupWarning(isPresented: $showBackupWarning) }
                        if let report = model.recovery, !report.isEmpty, !model.recoveryDismissed { RecoveryBanner(report: report) }
                        if model.exports.showingProgress {
                            ProgressView("Saving export…").controlSize(.small).padding(8)
                        }
                    }
                }
                .overlay(alignment: .trailing) {
                    // Narrow window: the inspector floats over the content and closes with Escape.
                    if model.inspectorVisible && compact == true {
                        CompactInspector()
                            .frame(width: Layout.inspector.ideal)
                            .frame(maxHeight: .infinity)
                            .background(.regularMaterial)
                            .overlay(alignment: .leading) { Divider() }
                            .shadow(color: .black.opacity(0.15), radius: 12, x: -2)
                            .transition(reduceMotion ? .opacity : .move(edge: .trailing))
                            .onExitCommand { model.inspectorVisible = false }
                    }
                }
                .overlay(alignment: .bottom) { UndoDeleteBanner() }
        }
        .inspector(isPresented: $inspectorColumn) {
            // AppKit may lay out a closed column. Wait for the first request,
            // then keep its disclosure and scroll state across later toggles.
            if wantsColumn || hasShownInspectorColumn {
                InspectorView()
                    .inspectorColumnWidth(min: Layout.inspector.min, ideal: Layout.inspector.ideal, max: Layout.inspector.max)
            }
        }
        .task(id: model.ready) {
            guard model.ready else { return }
            do { showBackupWarning = try await model.coordinator.needsBackupWarning() }
            catch { model.error = UserFacingError(error) }
        }
        .onChange(of: wantsColumn, initial: true) { _, visible in
            if visible { hasShownInspectorColumn = true }
            inspectorColumn = visible
        }
        .onChange(of: inspectorColumn) { _, visible in
            // AppKit can finish an earlier reveal after the user has closed
            // the inspector or the window has switched to an overlay.
            if visible && !wantsColumn {
                inspectorColumn = false
            } else if !visible && wantsColumn {
                model.inspectorVisible = false
            }
        }
        // Subscribe only to layout changes that affect the inspector or sheets.
        .onGeometryChange(for: Bool.self) { $0.size.width < Layout.inspectorColumnMinWindow } action: { compact = $0 }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { model.windowHeight = $0 }
        .sheet(isPresented: $model.showAddAgent) { AddAgentWizard() }
        .sheet(isPresented: $model.showOnboarding) { if let onboarding = model.onboarding { OnboardingView(onboarding: onboarding) } }
        .sheet(isPresented: Binding(get: { model.grokBotSetup != nil }, set: { if !$0 { model.grokBotSetup = nil } })) {
            if let setup = model.grokBotSetup { GrokBotSetupView(setup: setup) }
        }
        .sheet(item: $model.roomEditor) { request in RoomEditorSheet(request: request) }
        .sheet(item: $model.editingAgent) { agent in AgentProfileSheet(agent: agent) }
        .sheet(isPresented: $model.showCommandPalette) { CommandPalette() }
        .sheet(isPresented: Binding(get: { model.bridge.showConnect }, set: { if !$0 { model.bridge.closeConnect() } })) { ConnectT3Sheet() }
        .onChange(of: model.bridge.isConnected) { _, connected in
            if !connected && model.selection == .missionControl { model.selection = nil }
        }
        .alert(model.approvalWarning?.changes.title ?? "", isPresented: Binding(get: { model.approvalWarning != nil }, set: { if !$0 { model.approvalWarning = nil } }),
               presenting: model.approvalWarning) { warning in
            // Return and Escape both leave the request waiting. A button takes one key, so Escape is read below.
            Button("Cancel", role: .cancel) {}.keyboardShortcut(.defaultAction)
            Button("Deny") { model.decide(warning.approval, allow: false) }
            Button("Approve Anyway", role: .destructive) { model.approveAnyway(warning) }
        } message: { Text($0.changes.message) }
        .background(EscapeKey(active: model.approvalWarning != nil) { model.approvalWarning = nil })
        .alert(item: $model.error) { error in
            if let text = error.unsentText {
                return Alert(title: Text(error.message), message: error.nextStep.map(Text.init),
                             primaryButton: .default(Text("OK")),
                             secondaryButton: .default(Text("Copy Unsent Text")) {
                                 NSPasteboard.general.clearContents()
                                 NSPasteboard.general.setString(text, forType: .string)
                             })
            }
            if let id = error.recoveryID {
                return Alert(title: Text(error.message), message: Text("You can also find this copy in Activity → Log."),
                             primaryButton: .default(Text("Reveal in Finder")) { model.revealRecovery(id) },
                             secondaryButton: .cancel(Text("Later")))
            }
            return Alert(title: Text(error.message), message: error.nextStep.map(Text.init), dismissButton: .default(Text("OK")))
        }
        .overlay {
            if !model.ready {
                ProgressView("Opening your workspace…").controlSize(.large)
            }
        }
        .frame(minWidth: Layout.minWindow.width, minHeight: Layout.minWindow.height)
        .onAppear {
            model.openMainWindowAction = { openWindow(id: "main") }
            model.openSettingsAction = { openSettings() }
        }
    }
}

/// Show both limits on Undo while the deletion is pending.
struct UndoDeleteBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let deletion = model.deletionInBanner {
            HStack(spacing: 12) {
                Label("Deleted “\(deletion.room.title)”", systemImage: "trash")
                VStack(spacing: 2) {
                    SpokenTimer("Time left to undo", until: deletion.end).foregroundStyle(.secondary)
                    Text("Quitting ends Undo").font(.caption).fixedSize()
                }
                // No ⌘Z: it would take text undo away from the composer for 30 seconds.
                Button("Undo") { model.undoDelete(deletion) }
                Button { model.closeDeletionBanner(deletion) } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Dismiss")
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.separator))
            .padding(.bottom, 96)
            .accessibilityElement(children: .contain)
        }
    }
}

struct DetailView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.selection {
        case .room(let id):
            if model.rooms.contains(where: { $0.id == id }) {
                RoomView().id(id)
            } else {
                ContentUnavailableView("Room not found", systemImage: "bubble.left.and.bubble.right",
                                       description: Text("It may have been deleted.").foregroundStyle(.hintInk))
            }
        case .inbox: InboxView()
        case .activity: ActivityView()
        case .agents: AgentsView()
        case .models: ModelsView()
        case .projects: ProjectsView()
        case .memory: MemoryView()
        case .missionControl:
            if model.bridge.isConnected { MissionControlView() } else { WelcomeView() }
        case nil:
            WelcomeView()
        }
    }
}

struct WelcomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let step = model.workspaceSetup
        ContentUnavailableView {
            Label("Different agents. One workspace.", systemImage: "person.3.sequence")
        } description: {
            Text(step.guidance).foregroundStyle(.hintInk)
        } actions: {
            Group {
                switch step {
                case .choose:
                    Button("Choose Agents…") { model.showOnboarding = true }
                case .add:
                    Button("Add an Agent…") { model.showAddAgent = true }
                case .download:
                    Button("Get a Local Model…") { model.selection = .models }
                case .reconnect:
                    Button("Review Agents") { model.selection = .agents }
                case .project:
                    Button("Open a Project Folder…") { model.chooseProjectFolder() }
                case .conversation:
                    Button("New Conversation…") { model.roomEditor = .create(workspaceID: nil) }
                }
            }
            .buttonStyle(.borderedProminent)
            if step == .choose {
                Button("Get a Local Model…") { model.selection = .models }
            }
        }
    }
}
