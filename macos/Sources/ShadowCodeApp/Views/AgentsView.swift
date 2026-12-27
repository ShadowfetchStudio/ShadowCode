import ShadowCodeKit
import SwiftUI
import UniformTypeIdentifiers

struct AgentsView: View {
    @Environment(AppModel.self) private var model
    @State private var detections: [AgentKind: Detection] = [:]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let warning = model.agentCleanupWarning {
                    Label(warning, systemImage: "exclamationmark.triangle").foregroundStyle(.warningInk)
                }
                ForEach(model.pendingAgentCleanups) { cleanup in
                    VStack(alignment: .leading, spacing: 8) {
                        Label(cleanup.message, systemImage: "exclamationmark.triangle").foregroundStyle(.warningInk)
                        Button("Retry Local Cleanup") { model.retryAgentCleanup(cleanup.id) }
                            .accessibilityHint(cleanup.message)
                    }
                }
                if !model.agents.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Your agents").font(.title3.weight(.semibold))
                        ForEach(model.agents) { agent in ConnectedAgentRow(agent: agent) }
                    }
                }
                DirectorySection(title: "Your subscriptions", note: "Agents you already pay for, with your own sign-in.",
                                 entries: AgentDirectory.subscriptions, detections: detections)
                DirectorySection(title: "Open source", note: "Ranked by GitHub stars (\(AgentDirectory.starsCheckedOn)). You can add more than one agent of the same kind, each with its own name, role and instructions.",
                                 entries: AgentDirectory.openSource, detections: detections)
            }
            .padding(24)
            .frame(maxWidth: 900, alignment: .leading)
        }
        .navigationTitle("Agents")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { model.showOnboarding = true } label: { Label("Set Up Agents", systemImage: "sparkles") }
                    .help("Choose and connect agents step by step")
            }
            ToolbarItem(placement: .primaryAction) {
                Button { model.showAddAgent = true } label: { Label("Add Agent", systemImage: "plus") }
                    .help("Add Agent (⇧⌘A)")
            }
        }
        .task {
            for entry in AgentDirectory.entries {
                guard let kind = entry.support.kind else { continue }
                guard !Task.isCancelled else { return }
                detections[kind] = await model.coordinator.detect(kind)
            }
        }
    }
}

struct ConnectedAgentRow: View {
    @Environment(AppModel.self) private var model
    let agent: AgentRecord

    var body: some View {
        Button { model.editingAgent = agent } label: {
            HStack(spacing: 12) {
                AgentAvatar(agent, size: 40)
                    .overlay(alignment: .bottomTrailing) {
                        if let accent = agent.accent { AccentDot(name: accent, size: 10) }
                    }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(agent.name).font(.headline)
                        Text(agent.kind.displayName).font(.caption).foregroundStyle(.secondary)
                    }
                    if !agent.role.isEmpty { Text(agent.role).font(.callout) }
                    Text(agent.lastCheckSummary).font(.caption).foregroundStyle(.hintInk).lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Label(agent.state == .connected ? "Connected" : "Needs attention",
                          systemImage: agent.state == .connected ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(agent.state == .connected ? .successInk : .warningInk)
                    Text(agent.kind == .grokBot ? "Permissions in Grok Bot" : agent.autonomy.label).foregroundStyle(.hintInk)
                    if model.liveAgentIDs.contains(agent.id) { Text("Running").foregroundStyle(.secondary) }
                }
                .font(.caption)
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .padding(12)
            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the agent's profile")
    }
}

struct AccentDot: View {
    let name: String
    var size: CGFloat = 12

    var body: some View {
        Circle().fill(AgentAccentColor.color(name)).frame(width: size, height: size)
            .overlay(Circle().strokeBorder(.background, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

enum AgentAccentColor {
    static func color(_ name: String) -> Color {
        switch AgentAccent(rawValue: name) {
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .teal: .teal
        case .graphite, nil: .gray
        }
    }
}

/// One agent's profile: identity (picture, name, role, accent), how it works (instructions,
/// model, autonomy, commands) and where (rooms). Saved together; reaches the agent from its
/// next session. Messages show the agent's current name and picture; a removed agent keeps
/// the last ones it had.
struct AgentProfileSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var agent: AgentRecord
    /// Asks for the agent's program. Replaced in tests.
    var chooseProgram: @MainActor (AgentKind) -> URL? = DetectionPanel.chooseProgram
    @State private var roomIDs: Set<String> = []
    @State private var commands = CommandChoice.inherit
    /// The default in Settings › Permissions, for a profile that follows it.
    @State private var standingCommands = false
    @State private var failure: UserFacingError?
    @State private var checking = false
    @State private var checkFailure: UserFacingError?
    @State private var confirmCheck = false
    @State private var replacingRoutineKey = false
    @State private var routineKey = ""
    @State private var replacement: Task<Void, Never>?
    /// The file chosen with Locate, for the next check.
    @State private var located: URL?
    @State private var confirmRemove = false
    @State private var saving = false
    @State private var contextBudget = 0

    /// 0 = the model's whole context.
    static let budgetChoices = [0, 8_192, 16_384, 32_768, 65_536]

    enum CommandChoice: String, CaseIterable, Identifiable {
        case inherit, allow, deny
        var id: String { rawValue }
        var label: String {
            switch self {
            case .inherit: "Follow Settings › Permissions"
            case .allow: "Allow running commands"
            case .deny: "Don't allow commands"
            }
        }
    }

    private var commandsAllowed: Bool {
        switch commands {
        case .inherit: standingCommands
        case .allow: true
        case .deny: false
        }
    }

    var usesLocalModel: Bool { model.coordinator.adapter(agent.kind).capabilities.contains(.localModel) }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                if current.state != .connected {
                    Section {
                        Label("\(current.name) needs attention", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.warningInk)
                        Text(current.lastCheckSummary).font(.callout).textSelection(.enabled)
                        checkAgain
                    }
                }
                Section {
                    HStack(spacing: 16) {
                        AgentAvatar(agent, size: 64)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Button("Choose Picture…") { choosePicture() }
                                if agent.avatarRef != nil { Button("Use Default") { resetPicture() } }
                            }
                            Text("ShadowCode keeps a private 512-pixel copy without the original's metadata. Your file isn't changed.")
                                .font(.caption).foregroundStyle(.hintInk)
                        }
                    }
                    .dropDestination(for: URL.self) { urls, _ in
                        guard let url = urls.first else { return false }
                        setPicture(url)
                        return true
                    }
                    TextField("Name", text: $agent.name).accessibilityLabel("Name")
                    TextField("Role", text: $agent.role, prompt: Text("For example, Reviewer")).accessibilityLabel("Role")
                    LabeledContent("Accent") {
                        HStack(spacing: 6) {
                            Button { agent.accent = nil } label: {
                                Image(systemName: agent.accent == nil ? "circle.slash.fill" : "circle.slash")
                            }
                            .buttonStyle(.borderless).accessibilityLabel("No accent")
                            ForEach(AgentAccent.allCases, id: \.self) { accent in
                                Button { agent.accent = accent.rawValue } label: {
                                    Circle().fill(AgentAccentColor.color(accent.rawValue)).frame(width: 16, height: 16)
                                        .overlay(Circle().strokeBorder(.primary, lineWidth: agent.accent == accent.rawValue ? 2 : 0))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(accent.rawValue.capitalized)
                                .accessibilityAddTraits(agent.accent == accent.rawValue ? .isSelected : [])
                            }
                        }
                    }
                }
                Section {
                    TextField("Instructions", text: $agent.instructions, prompt: Text("How this agent should work and sound"), axis: .vertical)
                        .labelsHidden()
                        .lineLimit(3...10)
                        .accessibilityLabel("Instructions")
                } header: { Text("Instructions") } footer: {
                    Text(agent.kind == .grokBot
                         ? "Grok Bot receives the message alone. Put instructions for it in the message."
                         : "Given to the agent when its next session starts, after the room's own instructions.")
                        .font(.caption).foregroundStyle(.hintInk)
                }
                if usesLocalModel {
                    Section {
                        Picker("Local model", selection: $agent.modelID) {
                            ForEach(model.installedModels) { Text($0.name).tag(Optional($0.id)) }
                        }
                        .accessibilityLabel("Local model")
                        if model.installedModels.isEmpty { Text("No local model installed.").foregroundStyle(.hintInk) }
                        Picker("Context budget", selection: $contextBudget) {
                            ForEach(Self.budgetChoices, id: \.self) { tokens in
                                Text(tokens == 0 ? "Whole model context" : "\(tokens / 1_024)K tokens").tag(tokens)
                            }
                        }
                        .accessibilityLabel("Context budget")
                    } header: { Text("Model") } footer: {
                        Text("The most this agent may send to the shared model in one request. A larger request is refused with a note in the room, so one agent can't crowd out the others.")
                            .font(.caption).foregroundStyle(.hintInk)
                    }
                }
                Section("Permissions") {
                    Picker("Autonomy", selection: $agent.autonomy) {
                        ForEach(Autonomy.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    .accessibilityLabel("Autonomy")
                    Text(agent.autonomy.explanation(for: agent.kind, commandsAllowed: commandsAllowed)).font(.caption).foregroundStyle(.hintInk)
                    if agent.autonomy == .supervised {
                        Picker("Commands", selection: $commands) {
                            ForEach(CommandChoice.allCases) { Text($0.label).tag($0) }
                        }
                        .accessibilityLabel("Commands")
                        Text((commands == .inherit ? "Settings › Permissions \(standingCommands ? "allows" : "doesn't allow") commands now. " : "") + agent.kind.commandRule)
                            .font(.caption).foregroundStyle(.hintInk)
                    }
                }
                Section("Rooms") {
                    ForEach(model.rooms.filter { !$0.isArchived }) { room in
                        Toggle(room.title, isOn: Binding(get: { roomIDs.contains(room.id) }, set: { on in
                            if on { roomIDs.insert(room.id) } else { roomIDs.remove(room.id) }
                        }))
                        .accessibilityLabel(room.title)
                    }
                    if model.rooms.isEmpty { Text("No rooms yet.").foregroundStyle(.secondary) }
                }
                Section("Connection") {
                    LabeledContent("Runtime", value: agent.kind.displayName)
                    LabeledContent("Program") { Text(current.executablePath).font(.caption).textSelection(.enabled).lineLimit(2).truncationMode(.middle) }
                    if let date = current.lastCheckAt {
                        LabeledContent("Last check", value: date.formatted(date: .abbreviated, time: .shortened))
                    }
                    if current.state == .connected {
                        Text(current.lastCheckSummary).font(.caption).foregroundStyle(.hintInk)
                        checkAgain
                    }
                    Button("Remove Agent…", role: .destructive) { confirmRemove = true }
                }
            }
            .formStyle(.grouped)
            if let failure {
                Label(failure.message + (failure.nextStep.map { " " + $0 } ?? ""), systemImage: "exclamationmark.triangle.fill")
                    .font(.callout).foregroundStyle(.warningInk).padding(.horizontal, 20)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") { save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(agent.name.trimmingCharacters(in: .whitespaces).isEmpty || saving)
            }
            .padding(16)
        }
        .frame(width: 520, height: model.sheetHeight(680))
        .onDisappear {
            replacement?.cancel()
            routineKey = ""
        }
        .onAppear {
            roomIDs = Set(model.rooms.filter { $0.agentIDs.contains(agent.id) }.map(\.id))
            commands = agent.allowCommands.map { $0 ? .allow : .deny } ?? .inherit
            contextBudget = model.contextBudgets[agent.id] ?? 0
        }
        .task { standingCommands = (try? await model.coordinator.setting("agents.allow_commands")) == "1" }
        .confirmationDialog("Remove \(agent.name)?", isPresented: $confirmRemove) {
            Button("Remove and Keep Its Folder") { model.removeAgent(agent); dismiss() }
            Button("Remove and Delete Its Folder", role: .destructive) { model.removeAgent(agent, deletingFolder: true); dismiss() }
        } message: {
            Text(Self.removalNote(folder: model.coordinator.paths.agentProfile(agent.id)))
        }
        .confirmationDialog("Check \(agent.name) with your \(agent.kind.displayName) account?", isPresented: $confirmCheck) {
            Button("Send Test Message") { check() }
        } message: {
            Text("ShadowCode sends one short message to the provider's cloud. It may be billed or count toward your plan.")
        }
    }

    /// The agent as it is stored now: a check or a failed start changes it while the profile
    /// is open, and must not touch what the person is editing.
    private var current: AgentRecord { model.agents.first { $0.id == agent.id } ?? agent }

    @ViewBuilder private var checkAgain: some View {
        HStack {
            Button("Check Again") { ask(nil) }.disabled(checking)
            if canLocate {
                Button("Locate \(agent.kind.displayName)…") { if let program = chooseProgram(agent.kind) { ask(program) } }
                    .disabled(checking)
            }
            if checking { ProgressView("Checking…").controlSize(.small) }
        }
        if agent.kind == .grokBot {
            if replacingRoutineKey {
                SecureField("New routine key", text: $routineKey)
                    .privacySensitive()
                    .disabled(checking)
                Text("One test message goes to your existing Grok Bot routine and may count toward your plan. Only a successful test replaces the saved key.")
                    .font(.caption).foregroundStyle(.hintInk)
                HStack {
                    Button("Test and Replace Key") { replaceKey() }
                        .disabled(checking || routineKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Button("Cancel Replacement") {
                        replacement?.cancel()
                        routineKey = ""
                        replacingRoutineKey = false
                    }
                }
            } else {
                Button("Replace Routine Key…") { replacingRoutineKey = true }
                    .disabled(checking)
            }
        }
        if let checkFailure {
            Text([checkFailure.message, checkFailure.nextStep].compactMap { $0 }.joined(separator: " ")).font(.callout).foregroundStyle(.warningInk)
        }
    }

    private func replaceKey() {
        guard !checking else { return }
        checking = true
        checkFailure = nil
        let proposed = routineKey
        routineKey = ""
        replacement = Task {
            defer { checking = false; replacement = nil }
            do {
                try await model.coordinator.replaceRoutineKey(for: agent.id, with: proposed)
                replacingRoutineKey = false
                do { try await model.reloadAgents() }
                catch {
                    throw ShadowError.unavailable(reason: "The new key was saved, but the agent list could not refresh.",
                                                  nextStep: "Reopen the profile to check the connection.")
                }
                model.announcer.announceResult("Grok Bot accepted the replacement key.")
            } catch {
                if Task.isCancelled, case ShadowError.cancelled = error { return }
                checkFailure = UserFacingError(error)
                model.announcer.announceResult(checkFailure?.message ?? "")
            }
        }
    }

    private var usesAccount: Bool { model.coordinator.adapter(agent.kind).capabilities.contains(.usesAccount) }

    /// The program is missing, or the last check failed and it may be the wrong one.
    private var canLocate: Bool {
        // Grok Bot is reached through its webhook, not a program on this Mac.
        model.coordinator.adapter(agent.kind).profile.transport != .rest
            && (current.state == .needsAttention || !FileManager.default.isExecutableFile(atPath: current.executablePath))
    }

    /// Checks at once, or asks first when the check uses an account.
    private func ask(_ program: URL?) {
        located = program
        if usesAccount { confirmCheck = true } else { check() }
    }

    private func check() {
        checking = true
        checkFailure = nil
        let program = located
        Task {
            defer { checking = false }
            do {
                let result = try await model.coordinator.checkAgent(agent.id, program: program)
                try await model.reloadAgents()
                model.announcer.announceResult(result.announcement)
            } catch {
                checkFailure = UserFacingError(error)
                model.announcer.announceResult(checkFailure?.message ?? "")
            }
        }
    }

    static func removalNote(folder: URL) -> String {
        "It leaves every room and loses gateway access. ShadowCode tries to remove its saved local keys and reports any incomplete cleanup in Agents. Messages it wrote stay, with its name and picture. "
            + "Its private folder may hold its settings and past sessions. If you keep it, it stays on this Mac until you delete it: "
            + (folder.path as NSString).abbreviatingWithTildeInPath
    }

    func choosePicture() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.message = "Choose a picture. ShadowCode keeps its own square copy."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        setPicture(url)
    }

    func setPicture(_ url: URL) {
        Task {
            do { agent.avatarRef = try await model.coordinator.setAvatar(agentID: agent.id, from: url).avatarRef }
            catch { failure = UserFacingError(error) }
        }
    }

    func resetPicture() {
        Task {
            do { try await model.coordinator.resetAvatar(agentID: agent.id); agent.avatarRef = nil }
            catch { failure = UserFacingError(error) }
        }
    }

    func save() {
        saving = true
        failure = nil
        var profile = agent
        profile.allowCommands = switch commands { case .inherit: nil; case .allow: true; case .deny: false }
        let chosen = roomIDs
        Task {
            defer { saving = false }
            var profileSaved = false
            do {
                try await model.coordinator.updateAgent(profile)
                profileSaved = true
                if usesLocalModel, (model.contextBudgets[profile.id] ?? 0) != contextBudget {
                    try await model.coordinator.setContextBudget(contextBudget == 0 ? nil : contextBudget, agentID: profile.id)
                }
                for room in model.rooms {
                    let member = room.agentIDs.contains(profile.id)
                    guard member != chosen.contains(room.id), var current = try await model.coordinator.room(room.id) else { continue }
                    current.agentIDs = member ? current.agentIDs.filter { $0 != profile.id } : current.agentIDs + [profile.id]
                    try await model.coordinator.updateRoom(current)
                }
                dismiss()
            } catch {
                var notice = UserFacingError(error)
                if profileSaved {
                    notice.message = "Profile saved. Some other changes could not be saved. " + notice.message
                    notice.nextStep = "Check the context budget and room membership, then save again."
                }
                failure = notice
            }
        }
    }
}

/// A section of the agent directory: logos, rank, whether it's on this Mac, and whether
/// ShadowCode can connect it yet. Supported and Preview entries open Add Agent (Grok Bot its
/// setup); a Preview says it is tested only against a stand-in; the others say why not.
struct DirectorySection: View {
    @Environment(AppModel.self) private var model
    let title: String
    let note: String
    let entries: [DirectoryEntry]
    let detections: [AgentKind: Detection]
    @State private var installed: [String: URL] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.weight(.semibold))
            Text(note).font(.callout).foregroundStyle(.hintInk)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12, alignment: .top)], spacing: 12) {
                ForEach(entries) { entry in DirectoryCard(entry: entry, found: found(entry)) }
            }
        }
        .task {
            let locator = AgentLocator(home: model.coordinator.home, runtimes: model.coordinator.paths.runtimes)
            installed = await locator.locateWithoutAdapters(entries)
        }
    }

    func found(_ entry: DirectoryEntry) -> Bool? {
        if let kind = entry.support.kind { return detections[kind].map { $0.state == .ready } }
        if entry.commands.isEmpty { return nil }
        return installed[entry.id] != nil
    }
}

struct DirectoryCard: View {
    @Environment(AppModel.self) private var model
    let entry: DirectoryEntry
    let found: Bool?

    var status: (String, String) {
        switch entry.support {
        case .supported where found == nil: ("Looking…", "magnifyingglass")
        case .supported: found == true ? ("Found on this Mac", "checkmark.circle") : ("Not installed", "arrow.down.circle")
        case .preview: (found == true ? "Found on this Mac · preview, not yet verified end to end" : "Preview · not yet verified end to end",
                        "testtube.2")
        case .comingSoon: (found == true ? "Installed · coming soon" : "Coming soon", "clock")
        case .notSupported: ("Not supported", "nosign")
        }
    }

    var body: some View {
        // Unsupported entries aren't disabled buttons: disabling would dim their official
        // logos (brand terms forbid altering them). Their state is said in words instead.
        if let kind = entry.support.kind {
            Button { model.addFromDirectory(kind) } label: { card }
                .buttonStyle(.plain)
                .help(helpText)
                .accessibilityLabel("\(entry.name), \(status.0)")
                .accessibilityHint("Opens setup for \(entry.name)")
        } else {
            card
                .help({ if case .notSupported(let reason) = entry.support { return reason }; return entry.summary }())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(entry.name), \(status.0)")
                .accessibilityAddTraits(.isStaticText)
        }
    }

    var helpText: String {
        if case .preview = entry.support { return "\(entry.summary) \(DirectoryEntry.previewNote)" }
        return entry.summary
    }

    private var card: some View {
        HStack(alignment: .top, spacing: 12) {
            DirectoryLogo(entry, size: 44)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.name).font(.headline)
                if let rank = entry.rank, let stars = entry.starsLabel {
                    Text("#\(rank) · \(stars) stars · \(entry.licence)").font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(entry.publisher).font(.caption).foregroundStyle(.secondary)
                }
                Label(status.0, systemImage: status.1).font(.caption).foregroundStyle(.hintInk)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        // Fill the row before the background is drawn, so cards in a row match.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
    }
}

struct AgentGalleryCard: View {
    let kind: AgentKind
    let detection: Detection?
    let action: () -> Void

    var status: (String, String) {
        switch detection?.state {
        case .ready: ("Found on this Mac", "checkmark.circle")
        case .unsupported: (kind == .dot || kind == .muse ? "Arrives with ShadowACP" : "Found, not connectable yet", "info.circle")
        case .notInstalled: ("Not installed", "arrow.down.circle")
        case nil: ("Looking…", "magnifyingglass")
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                AgentAvatar(kind, size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(kind.displayName).font(.headline)
                    Text(kind.publisher).font(.caption).foregroundStyle(.secondary)
                    Label(status.0, systemImage: status.1).font(.caption).foregroundStyle(.hintInk)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(kind.displayName), \(status.0)")
        .accessibilityHint("Opens Add Agent")
    }
}
