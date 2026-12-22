import ShadowCodeKit
import SwiftUI

/// Create or edit a room: name, project, a template to start from, purpose, instructions,
/// participants and (under Advanced) its own limits. Edits apply to future requests only.
struct RoomEditorSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let request: RoomEditorRequest

    @State private var title = ""
    @State private var workspaceID = ""
    @State private var objective = ""
    @State private var instructions = ""
    @State private var chosen: Set<String> = []
    @State private var templates: [RoomTemplate] = []
    @State var templateID = ""
    @State private var ownLimits = false
    @State private var budget = Budget.standard
    @State private var deletingTemplate: RoomTemplate?
    @State private var saving = false
    @State private var failure: UserFacingError?

    var editing: Room? { if case .edit(let room) = request { room } else { nil } }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextField("Name", text: $title, prompt: Text("For example, Release checklist"))
                        .accessibilityLabel("Name")
                    if editing == nil {
                        if model.workspaces.isEmpty {
                            LabeledContent("Project") {
                                Button("Open a Project Folder…") { dismiss(); model.chooseProjectFolder() }
                            }
                        } else {
                            Picker("Project", selection: $workspaceID) {
                                ForEach(model.workspaces) { Text($0.name).tag($0.id) }
                            }
                            .accessibilityLabel("Project")
                        }
                        Picker("Start from", selection: $templateID) {
                            Text("Blank").tag("")
                            ForEach(templates) { template in
                                Text(template.name + (template.builtIn ? "" : " (yours)")).tag(template.id)
                            }
                        }
                        .accessibilityLabel("Start from")
                        .onChange(of: templateID) { apply(templates.first { $0.id == templateID }) }
                        if let template = templates.first(where: { $0.id == templateID }), !template.builtIn {
                            Button("Delete Template…") { deletingTemplate = template }
                                .accessibilityLabel("Delete template \(template.name)")
                        }
                    } else if let workspace = model.workspaces.first(where: { $0.id == workspaceID }) {
                        LabeledContent("Project", value: workspace.name)
                    }
                }
                Section {
                    TextField("Purpose", text: $objective, prompt: Text("What this room is for"), axis: .vertical)
                        .lineLimit(2...4)
                        .accessibilityLabel("Purpose")
                    TextField("Instructions", text: $instructions, prompt: Text("How agents should work here"), axis: .vertical)
                        .lineLimit(3...8)
                        .accessibilityLabel("Instructions")
                } footer: {
                    Text("Agents get the purpose and instructions when they start in this room. Changing them later affects new requests only.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Participants") {
                    if model.agents.isEmpty {
                        Text("No agents are connected yet. You can add one now and invite it later.")
                            .foregroundStyle(.secondary)
                        Button("Add an Agent…") { dismiss(); model.showAddAgent = true }
                    }
                    ForEach(model.agents) { agent in
                        Toggle(isOn: Binding(get: { chosen.contains(agent.id) }, set: { on in
                            if on { chosen.insert(agent.id) } else { chosen.remove(agent.id) }
                        })) {
                            Label {
                                Text(agent.name)
                                if !agent.role.isEmpty { Text(agent.role) }
                            } icon: { AgentAvatar(agent, size: 18) }
                        }
                        .accessibilityLabel(agent.name)
                    }
                }
                Section {
                    Toggle("Use its own limits", isOn: $ownLimits)
                        .accessibilityLabel("Use its own limits")
                    if ownLimits {
                        Stepper("At most \(budget.maxTurns) turns per task", value: $budget.maxTurns, in: 1...500)
                        Picker("Tokens", selection: $budget.maxTokens) {
                            ForEach([50_000, 100_000, 200_000, 400_000, 1_000_000, 2_000_000], id: \.self) {
                                Text("\($0.formatted()) per task").tag($0)
                            }
                        }
                        .accessibilityLabel("Tokens")
                        Picker("Time limit", selection: $budget.deadlineSeconds) {
                            ForEach([300, 900, 1800, 3600, 7200], id: \.self) { Text("\($0 / 60) minutes per task").tag($0) }
                        }
                        .accessibilityLabel("Time limit")
                    }
                } header: { Text("Advanced") } footer: {
                    Text(ownLimits ? "A task that reaches a limit stops with the reason." : "Tasks here use the limits in Settings › Agents.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            if let failure {
                Label { Text(failure.message) + Text(failure.nextStep.map { " " + $0 } ?? "") } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                .font(.callout)
                .padding(.horizontal, 20)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button(editing == nil ? "Create Room" : "Save") { save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || workspaceID.isEmpty || saving)
            }
            .padding(16)
        }
        .frame(width: 480, height: model.sheetHeight(600))
        .navigationTitle(editing == nil ? "New Conversation" : "Edit Room")
        .task { await load() }
        .confirmationDialog(deletingTemplate.map { "Delete the template “\($0.name)”?" } ?? "",
                            isPresented: Binding(get: { deletingTemplate != nil }, set: { if !$0 { deletingTemplate = nil } }),
                            titleVisibility: .visible, presenting: deletingTemplate) { template in
            Button("Delete Template", role: .destructive) { delete(template) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Rooms made from it keep their settings. This can't be undone.")
        }
    }

    func load() async {
        templates = (try? await model.coordinator.roomTemplates()) ?? RoomTemplate.builtIns
        switch request {
        case .create(let workspace):
            workspaceID = workspace ?? model.currentWorkspace?.id ?? model.workspaces.first?.id ?? ""
            chosen = Set(model.agents.map(\.id))
        case .edit(let room):
            // Read it fresh: the sheet must save against the current revision.
            let current = (try? await model.coordinator.room(room.id)) ?? room
            title = current.title
            workspaceID = current.workspaceID
            objective = current.objective
            instructions = current.instructions
            chosen = Set(current.agentIDs)
            ownLimits = current.budget != nil
            budget = current.budget ?? .standard
        }
    }

    func apply(_ template: RoomTemplate?) {
        guard let template else { return }
        if title.isEmpty { title = template.name }
        objective = template.objective
        instructions = template.instructions
        ownLimits = template.budget != nil
        budget = template.budget ?? .standard
    }

    func delete(_ template: RoomTemplate) {
        Task {
            do {
                try await model.coordinator.deleteTemplate(template.id)
                templates.removeAll { $0.id == template.id }
                // The text it filled in stays; only the choice goes back to Blank.
                templateID = ""
            } catch { failure = UserFacingError(error) }
        }
    }

    func save() {
        saving = true
        failure = nil
        let agentIDs = model.agents.map(\.id).filter(chosen.contains)
        Task {
            defer { saving = false }
            do {
                if let editing, var room = try await model.coordinator.room(editing.id) {
                    room.title = title
                    room.objective = objective
                    room.instructions = instructions
                    // Keep removed agents' IDs out; keep order of the user's agents.
                    room.agentIDs = agentIDs
                    room.budget = ownLimits ? budget : nil
                    try await model.saveRoom(room)
                } else {
                    try await model.createRoom(title: title, workspaceID: workspaceID, agentIDs: agentIDs, objective: objective,
                                               instructions: instructions, budget: ownLimits ? budget : nil)
                }
                dismiss()
            } catch {
                failure = UserFacingError(error)
            }
        }
    }
}
