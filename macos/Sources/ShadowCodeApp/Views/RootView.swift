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

/// Sidebar (navigation), one content area, and an optional inspector.
public struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var windowWidth = Layout.idealWindow.width
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var confirmQuarantine = false

    public init() {}

    var compact: Bool { windowWidth < Layout.inspectorColumnMinWindow }

    public var body: some View {
        @Bindable var model = model
        // Read here so Observation re-renders when these change from menus.
        let roomShown = model.currentRoom != nil
        let inspectorColumn = model.showInspector && roomShown && !compact && !model.presentationMode
        NavigationSplitView(columnVisibility: Binding(
            get: { model.sidebarHidden || model.presentationMode ? .detailOnly : .all },
            set: { model.sidebarHidden = $0 == .detailOnly })) {
            SidebarView()
                .navigationSplitViewColumnWidth(min: Layout.sidebar.min, ideal: Layout.sidebar.ideal, max: Layout.sidebar.max)
        } detail: {
            DetailView()
                .safeAreaInset(edge: .top, spacing: 0) {
                    VStack(spacing: 0) {
                        if let report = model.recovery, !report.isEmpty, !model.recoveryDismissed { RecoveryBanner(report: report) }
                        if model.exports.showingProgress {
                            ProgressView("Saving export…").controlSize(.small).padding(8)
                        }
                    }
                }
                .overlay(alignment: .trailing) {
                    // Narrow window: the inspector floats over the content and closes with Escape.
                    if model.showInspector && roomShown && compact && !model.presentationMode {
                        InspectorView()
                            .frame(width: Layout.inspector.ideal)
                            .frame(maxHeight: .infinity)
                            .background(.regularMaterial)
                            .overlay(alignment: .leading) { Divider() }
                            .shadow(color: .black.opacity(0.15), radius: 12, x: -2)
                            .transition(reduceMotion ? .opacity : .move(edge: .trailing))
                            .onExitCommand { model.showInspector = false }
                    }
                }
                .overlay(alignment: .bottom) { UndoDeleteBanner() }
        }
        .inspector(isPresented: Binding(get: { inspectorColumn },
                                        // Hiding it because another page is shown must not close it for rooms.
                                        set: { if roomShown && !compact { model.showInspector = $0 } })) {
            InspectorView()
                .inspectorColumnWidth(min: Layout.inspector.min, ideal: Layout.inspector.ideal, max: Layout.inspector.max)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            windowWidth = size.width
            model.windowHeight = size.height
        }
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
            if let failure = model.startupFailure {
                ContentUnavailableView {
                    Label("ShadowCode couldn't start", systemImage: "exclamationmark.triangle")
                } description: {
                    VStack(spacing: 8) {
                        Text(failure)
                        if let result = model.quarantineResult {
                            Text(result).foregroundStyle(.secondary)
                        }
                    }
                } actions: {
                    if let folder = model.dataDirectoryURL {
                        Button("Reveal Data Folder") { NSWorkspace.shared.activateFileViewerSelecting([folder]) }
                    }
                    if model.failedDatabaseURL != nil && model.quarantineResult == nil {
                        Button("Move Damaged Database Aside…") { confirmQuarantine = true }
                            .buttonStyle(.borderedProminent)
                    }
                    Button("Quit") { NSApp.terminate(nil) }
                }
                .confirmationDialog("Move the damaged database aside?", isPresented: $confirmQuarantine) {
                    Button("Move Aside & Keep Backup") {
                        guard let db = model.failedDatabaseURL else { return }
                        do {
                            let backup = try Store.quarantineDatabase(at: db)
                            model.quarantineResult = "Moved aside to \(backup.lastPathComponent). Quit and reopen ShadowCode to start fresh."
                        } catch {
                            model.quarantineResult = "Couldn't move the database: \(error.localizedDescription)"
                        }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("Your damaged database file and any WAL/SHM sidecars will be renamed with a timestamped backup suffix (nothing is deleted). Quit and reopen ShadowCode afterwards to start with a fresh database.")
                }
                .background(.background)
            } else if !model.ready {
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

/// "Room deleted. Undo" for the 30 seconds the engine keeps it.
struct UndoDeleteBanner: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let deletion = model.pendingDeletion {
            HStack(spacing: 12) {
                Label("Deleted “\(deletion.room.title)”", systemImage: "trash")
                Text(timerInterval: Date.now...deletion.deadline, countsDown: true)
                    .monospacedDigit().foregroundStyle(.secondary)
                    .accessibilityLabel("Time left to undo")
                // No ⌘Z: it would take text undo away from the composer for 30 seconds.
                Button("Undo") { model.undoDelete() }
                Button { model.pendingDeletion = nil } label: { Image(systemName: "xmark") }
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
                                       description: Text("It may have been deleted."))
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
            Text(step.guidance)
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
