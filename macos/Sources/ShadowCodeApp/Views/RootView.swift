import ShadowCodeKit
import SwiftUI

/// Three panes: rooms, projects and agents on the left; the room in the centre; the
/// collapsible inspector (plan, approvals, tasks, artifacts, permissions) on the right.
public struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var columns = NavigationSplitViewVisibility.all

    public init() {}

    public var body: some View {
        @Bindable var model = model
        // Read here, not only inside the binding, so Observation re-renders the body when the
        // selection changes from code (Finder open, menu commands), not just from clicks.
        let inspectorShown = model.showInspector && model.currentRoom != nil
        NavigationSplitView(columnVisibility: $columns) {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 340)
        } detail: {
            DetailView()
        }
        // The inspector belongs to rooms; other pages use the full width.
        .inspector(isPresented: Binding(get: { inspectorShown },
                                        // Hiding it because another page is shown must not close it for rooms.
                                        set: { if model.currentRoom != nil { model.showInspector = $0 } })) {
            InspectorView()
                .inspectorColumnWidth(min: 280, ideal: 320, max: 460)
        }
        .sheet(isPresented: $model.showAddAgent) { AddAgentWizard() }
        .sheet(isPresented: $model.showNewRoom) { NewRoomSheet() }
        .sheet(isPresented: $model.showCommandPalette) { CommandPalette() }
        .alert(item: $model.error) { error in
            Alert(title: Text(error.message), message: error.nextStep.map(Text.init), dismissButton: .default(Text("OK")))
        }
        .overlay {
            if let failure = model.startupFailure {
                ContentUnavailableView {
                    Label("ShadowCode couldn't start", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(failure)
                } actions: {
                    Button("Quit") { NSApp.terminate(nil) }
                }
                .background(.background)
            } else if !model.ready {
                ProgressView("Opening your workspace…").controlSize(.large)
            }
        }
        .frame(minWidth: 860, minHeight: 520)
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
        case .agents: AgentsView()
        case .models: ModelsView()
        case .tasks: TasksView()
        case .memory: MemoryView()
        case .activity: ActivityView()
        case nil:
            WelcomeView()
        }
    }
}

/// First run and "nothing selected": one clear next step at a time.
struct WelcomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ContentUnavailableView {
            Label("Different agents. One workspace.", systemImage: "person.3.sequence")
        } description: {
            Text(stepText)
        } actions: {
            if model.installedModels.isEmpty {
                Button("Get a Local Model…") { model.selection = .models }.buttonStyle(.borderedProminent)
            } else if model.agents.isEmpty {
                Button("Add an Agent…") { model.showAddAgent = true }.buttonStyle(.borderedProminent)
            } else if model.workspaces.isEmpty {
                Button("Open a Project Folder…") { model.chooseProjectFolder() }.buttonStyle(.borderedProminent)
            } else {
                Button("New Room…") { model.showNewRoom = true }.buttonStyle(.borderedProminent)
            }
        }
    }

    var stepText: String {
        if model.installedModels.isEmpty {
            return "Step 1 of 3: download a free model that runs on this Mac. Agents share it, and nothing is sent to the cloud."
        }
        if model.agents.isEmpty { return "Step 2 of 3: connect an agent such as Hermes." }
        if model.workspaces.isEmpty { return "Step 3 of 3: open the project folder your agents will work in." }
        return "Choose a room in the sidebar, or start a new one."
    }
}
