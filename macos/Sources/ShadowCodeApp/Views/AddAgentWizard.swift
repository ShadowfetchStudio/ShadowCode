import ShadowCodeKit
import SwiftUI

/// A discovery can finish after the user has chosen an agent or another copy.
/// Resolve the current selection at display time and keep manual choices local.
struct AgentDiscovery {
    private(set) var kind: AgentKind?
    private(set) var results: [AgentKind: Detection] = [:]
    private(set) var manualCopy: URL?
    var probe: HealthCheck?
    var reply: HealthCheck?

    var detection: Detection? { kind.flatMap { results[$0] } }
    var executable: URL? { manualCopy ?? detection?.executable }
    var canProbe: Bool { executable != nil && (manualCopy != nil || detection?.state == .ready) }

    mutating func select(_ option: AgentKind) {
        kind = option
        manualCopy = nil
        probe = nil
        reply = nil
    }

    mutating func record(_ result: Detection, for option: AgentKind) {
        if option == kind && manualCopy == nil && detection != result {
            probe = nil
            reply = nil
        }
        results[option] = result
    }

    mutating func locate(_ url: URL) {
        manualCopy = url
        probe = nil
        reply = nil
    }
}

/// The model step before any local model is downloaded.
struct NoLocalModelPage: View {
    let limits: ModelLimits
    let openModels: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("No local model yet", systemImage: "cpu")
        } description: {
            Group {
                if let shortage = limits.shortage { ModelShortageText(shortage: shortage, limits: limits) }
                else { Text("Download a free model first. It stays on this Mac.") }
            }
            .foregroundStyle(.hintInk)
        } actions: {
            if limits.shortage == nil { Button("Open Models", action: openModels) }
        }
    }
}

/// Add Agent in seven small steps (kit spec 04): choose → discover → configure → model →
/// permissions → verify → finish. Nothing is saved until a real test reply came back.
struct AddAgentWizard: View {
    enum Step: Int, CaseIterable {
        case choose, discover, configure, model, permissions, verify, finish
        var title: String {
            switch self {
            case .choose: "Choose"
            case .discover: "Discover"
            case .configure: "Configure"
            case .model: "Model"
            case .permissions: "Permissions"
            case .verify: "Verify"
            case .finish: "Finish"
            }
        }
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = Step.choose
    @State private var discovery = AgentDiscovery()
    private var kind: AgentKind? { discovery.kind }
    private var executable: URL? { discovery.executable }
    private var probe: HealthCheck? { discovery.probe }
    private var reply: HealthCheck? { discovery.reply }
    @State private var working = false
    @State private var checkTask: Task<Void, Never>?
    @State private var modelID: String?
    @State private var name = ""
    @State private var role = ""
    @State private var instructions = ""
    @State private var accent: String?
    @State private var autonomy = Autonomy.supervised
    @State private var allowCommands = false
    @State private var roomIDs: Set<String> = []
    @State private var confirmCost = false
    @State private var agentID = newID()
    @State private var failure: UserFacingError?

    var capabilities: AdapterCapabilities { kind.map { model.coordinator.adapter($0).capabilities } ?? [] }

    var body: some View {
        VStack(spacing: 0) {
            StepIndicator(current: step)
                .padding(.vertical, 14)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    Group {
                        switch step {
                        case .choose: chooseStep
                        case .discover: discoverStep
                        case .configure: configureStep
                        case .model: modelStep
                        case .permissions: permissionsStep
                        case .verify: verifyStep
                        case .finish: finishStep
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // Bring a new check result into view.
                .onChange(of: reply?.outcome) { withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo("result", anchor: .bottom) } }
                .onChange(of: working) { if working { proxy.scrollTo("result", anchor: .bottom) } }
            }
            Divider()
            HStack {
                Button("Cancel") {
                    cancelCheck()
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Spacer()
                if step != .choose {
                    Button("Back") { step = Step(rawValue: step.rawValue - 1) ?? .choose }
                        .disabled(working)
                }
                if step == .finish {
                    Button("Add Agent") { finish() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .disabled(reply?.outcome != .passed || working)
                } else if step != .choose {
                    Button("Continue") { step = Step(rawValue: step.rawValue + 1)! }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .disabled(!canContinue || working)
                }
            }
            .padding(16)
        }
        .frame(width: 620, height: model.sheetHeight(600))
        .task { await model.loadModelLimits() }
        .onDisappear { cancelCheck() }
        .onAppear {
            if let requested = model.requestedAgent, kind == nil { select(requested) }
        }
        .task(id: step) {
            if step == .discover, let kind, discovery.detection == nil {
                await detect(kind)
            } else if step == .choose {
                for option in AgentKind.allCases where discovery.results[option] == nil {
                    guard !Task.isCancelled else { return }
                    await detect(option)
                }
            }
        }
    }

    private func detect(_ option: AgentKind) async {
        let result = await model.coordinator.detect(option)
        guard !Task.isCancelled else { return }
        discovery.record(result, for: option)
    }

    var canContinue: Bool {
        switch step {
        case .choose: kind != nil
        case .discover: discovery.canProbe && probe?.outcome == .passed
        case .configure: !name.trimmingCharacters(in: .whitespaces).isEmpty
        case .model: !capabilities.contains(.localModel) || modelID != nil
        case .permissions: true
        case .verify: reply?.outcome == .passed
        case .finish: false
        }
    }

    // MARK: Steps

    var chooseStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Which agent do you want to add?").font(.title2.weight(.semibold))
            Text("Each agent keeps its own tools and identity. ShadowCode connects to it the way it officially supports. You can add the same kind more than once with different roles.")
                .foregroundStyle(.hintInk)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                ForEach(AgentKind.allCases) { option in
                    AgentGalleryCard(kind: option, detection: discovery.results[option]) { select(option) }
                }
            }
        }
    }

    func select(_ option: AgentKind) {
        // Grok Bot has its own guided setup (a routine in Grok Bot, then a round trip).
        if option == .grokBot {
            model.showAddAgent = false
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                model.setUpGrokBot()
            }
            return
        }
        discovery.select(option)
        // A second agent of the same kind gets a distinct name.
        let base = option == .hermes ? "Hermes" : option.displayName
        let taken = Set(model.agents.map(\.name))
        var candidate = base
        var n = 2
        while taken.contains(candidate) { candidate = "\(base) \(n)"; n += 1 }
        name = candidate
        step = .discover
    }

    @ViewBuilder var discoverStep: some View {
        if let kind {
            let explanation = model.coordinator.adapterExplanation(kind)
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    AgentAvatar(kind, size: 52)
                    VStack(alignment: .leading) {
                        Text("Connect \(kind.displayName) to this Mac").font(.title2.weight(.semibold))
                        Text(kind.publisher).font(.callout)
                    }
                }
                Text(explanation.whatItIs)
                if !explanation.whatShadowCodeDoes.isEmpty {
                    Label {
                        Text(explanation.costNote)
                    } icon: {
                        Image(systemName: capabilities.contains(.usesAccount) ? "creditcard" : "leaf")
                            .foregroundStyle(capabilities.contains(.usesAccount) ? .orange : .secondary)
                    }
                }
                Divider()
                DetectionPanel(kind: kind, detection: discovery.detection, manualCopy: discovery.manualCopy,
                               chooseCopy: { discovery.locate($0) }, recheck: { Task { await detect(kind) } })
                    .disabled(working)
                if discovery.canProbe {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Check the connection").font(.headline)
                        Text("ShadowCode starts \(kind.displayName), checks that it responds and stops it. This check uses no model and sends no prompt.")
                            .font(.callout)
                        Button {
                            guard !working, let executable else { return }
                            working = true
                            checkTask = Self.startCheck {
                                await model.coordinator.probeConnection(kind: kind, executable: executable, agentID: agentID)
                            } publish: { check in
                                checkTask = nil
                                discovery.probe = check
                                model.announcer.announceResult(check.announcement)
                                working = false
                            }
                        } label: {
                            Label(probe == nil ? "Check Connection" : "Check Again", systemImage: "bolt.horizontal.circle")
                        }
                        .keyboardShortcut(.return, modifiers: .command)
                        .help("Check the connection (⌘↩)")
                        .accessibilityHint("Press Command-Return to check the connection without sending a prompt.")
                        .disabled(working || executable == nil)
                        if working { ProgressView("Starting \(kind.displayName)…").controlSize(.small) }
                        if let probe { CheckResultView(check: probe) }
                    }
                }
                if !explanation.whatShadowCodeDoes.isEmpty {
                    Divider()
                    BulletList(title: "What ShadowCode will do", items: explanation.whatShadowCodeDoes)
                    BulletList(title: "What \(kind.displayName) can do here", items: explanation.whatItCanDo)
                    BulletList(title: "What it can't do", items: explanation.whatItCannotDo)
                }
            }
        }
    }

    var configureStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Who is this agent?").font(.title2.weight(.semibold))
            Text("Its name and role appear in rooms and @mentions. Instructions are given to it when it starts; you can change all of this later in its profile.")
                .foregroundStyle(.hintInk)
            Form {
                TextField("Name", text: $name)
                TextField("Role", text: $role, prompt: Text("For example, Reviewer or Test writer"))
                TextField("Instructions", text: $instructions, prompt: Text("How it should work and sound (optional)"), axis: .vertical)
                    .lineLimit(3...8)
                Picker("Accent", selection: $accent) {
                    Text("None").tag(String?.none)
                    ForEach(AgentAccent.allCases, id: \.self) { Text($0.rawValue.capitalized).tag(Optional($0.rawValue)) }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            if model.agents.contains(where: { $0.name.caseInsensitiveCompare(name.trimmingCharacters(in: .whitespaces)) == .orderedSame }) {
                Label("Another agent already has this name; @mentions would be ambiguous.", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.warningInk).font(.callout)
            }
        }
    }

    @ViewBuilder var modelStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Choose a model").font(.title2.weight(.semibold))
            if capabilities.contains(.localModel) {
                Text("\(kind?.displayName ?? "The agent") thinks with a model on this Mac through ShadowCode's private gateway. Agents need at least 64K tokens of context.")
                    .foregroundStyle(.hintInk)
                if model.installedModels.isEmpty {
                    NoLocalModelPage(limits: model.modelLimits) { model.selection = .models; dismiss() }
                }
                Picker("Model", selection: $modelID) {
                    ForEach(model.installedModels) { installed in
                        let entry = ModelCatalog.entry(installed.id)
                        Text("\(installed.name) — about \(ByteCountFormatter.string(fromByteCount: entry?.estimatedMemoryBytes ?? installed.sizeBytes, countStyle: .memory)) of memory, \(installed.contextLength / 1024)K context")
                            .tag(Optional(installed.id))
                    }
                }
                .pickerStyle(.radioGroup)
                .onAppear { modelID = modelID ?? model.selectedModelID ?? model.installedModels.first?.id }
                Text("This Mac has \(ByteCountFormatter.string(fromByteCount: model.modelLimits.physicalBytes, countStyle: .memory)) of unified memory; local models may use up to \(ByteCountFormatter.string(fromByteCount: model.modelLimits.budget, countStyle: .memory)).")
                    .font(.caption).foregroundStyle(.hintInk)
            } else {
                Label("\(kind?.displayName ?? "This agent") uses its own provider's models, not a model on this Mac.", systemImage: "cloud")
                Text("There is nothing to choose here. Usage is billed by the provider as described earlier.").foregroundStyle(.hintInk)
            }
        }
    }

    var permissionsStep: some View {
        AgentPermissionChoices(kind: kind, autonomy: $autonomy, allowCommands: $allowCommands)
    }

    var verifyStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("A real test reply").font(.title2.weight(.semibold))
            Text(capabilities.contains(.usesAccount)
                 ? "ShadowCode asks \(kind?.displayName ?? "the agent") for one short sentence. This uses your account and may count toward your plan or be billed."
                 : "ShadowCode asks \(kind?.displayName ?? "the agent") for one short sentence using the local model. It's free and stays on this Mac.")
                .foregroundStyle(.hintInk)
            Button {
                if capabilities.contains(.usesAccount) { confirmCost = true } else { runReplyCheck() }
            } label: { Label(reply == nil ? "Send Test Reply" : "Send Again", systemImage: "text.bubble") }
            .buttonStyle(.borderedProminent)
            .disabled(working)
            if working { ProgressView("Waiting for \(kind?.displayName ?? "the agent")… the first reply loads the model and can take a minute.").controlSize(.small) }
            if let reply { CheckResultView(check: reply) }
            Color.clear.frame(height: 1).id("result")
        }
        .confirmationDialog("Send a test message with your \(kind?.displayName ?? "") account?", isPresented: $confirmCost) {
            Button("Send Test Reply") { runReplyCheck() }
        } message: {
            Text("This message goes to the provider's cloud and may be billed or count toward your plan.")
        }
    }

    var finishStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                if let kind { AgentAvatar(kind, size: 44) }
                VStack(alignment: .leading) {
                    Text(name).font(.title2.weight(.semibold))
                    Text([role, kind?.displayName ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")).foregroundStyle(.secondary)
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                GridRow { Text("Autonomy").foregroundStyle(.secondary); Text(autonomy.label) }
                if kind == .hermes && autonomy == .supervised {
                    GridRow { Text("Commands").foregroundStyle(.secondary); Text(allowCommands ? "Allowed" : "Not allowed") }
                }
                if let modelID, let installed = model.installedModels.first(where: { $0.id == modelID }) {
                    GridRow { Text("Model").foregroundStyle(.secondary); Text(installed.name) }
                }
                if let reply { GridRow { Text("Test reply").foregroundStyle(.secondary); Text(reply.summary).lineLimit(2) } }
            }
            .font(.callout)
            Form {
                Section("Rooms it can work in") {
                    if model.rooms.isEmpty { Text("No rooms yet. You can add it to a room later.").foregroundStyle(.hintInk) }
                    ForEach(model.rooms.filter { !$0.isArchived }) { room in
                        Toggle(isOn: Binding(get: { roomIDs.contains(room.id) }, set: { on in
                            if on { roomIDs.insert(room.id) } else { roomIDs.remove(room.id) }
                        })) {
                            Text(room.title)
                            Text(model.workspaces.first { $0.id == room.workspaceID }?.name ?? "").font(.caption)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .frame(minHeight: 160)
            if let failure {
                Label(failure.message + (failure.nextStep.map { " " + $0 } ?? ""), systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.warningInk).font(.callout)
            }
        }
        .onAppear { roomIDs = roomIDs.isEmpty ? Set(model.currentRoom.map { [$0.id] } ?? []) : roomIDs }
    }

    private func cancelCheck() {
        guard let checkTask else { return }
        checkTask.cancel()
        self.checkTask = nil
        working = false
    }

    static func startCheck(_ operation: @escaping @MainActor () async -> HealthCheck,
                           publish: @escaping @MainActor (HealthCheck) -> Void) -> Task<Void, Never> {
        Task { @MainActor in
            guard !Task.isCancelled else { return }
            let result = await operation()
            // A cancelled adapter can still return a result. Do not change
            // the next check's state or announce anything after dismissal.
            guard !Task.isCancelled else { return }
            publish(result)
        }
    }

    func runReplyCheck() {
        guard !working, let kind, let executable else { return }
        working = true
        checkTask = Self.startCheck {
            await model.coordinator.checkConnection(kind: kind, executable: executable, modelID: modelID, agentID: agentID)
        } publish: { check in
            checkTask = nil
            discovery.reply = check
            model.announcer.announceResult(check.announcement)
            working = false
        }
    }

    func finish() {
        guard let kind, let executable, let reply else { return }
        let rooms = model.rooms.filter { roomIDs.contains($0.id) }
        let id = agentID
        working = true
        Task {
            defer { working = false }
            do {
                var record = try await model.coordinator.connect(kind: kind, name: name, executable: executable, modelID: modelID, agentID: id, check: reply)
                record.role = role
                record.instructions = instructions
                record.accent = accent
                record.autonomy = autonomy
                record.allowCommands = kind == .hermes && autonomy == .supervised ? allowCommands : nil
                try await model.coordinator.updateAgent(record)
                for room in rooms {
                    try await model.coordinator.setParticipant(true, agentID: id, roomID: room.id)
                }
                await model.reloadAll()
                dismiss()
            } catch {
                failure = UserFacingError(error)
            }
        }
    }
}

/// Add Agent's Permissions step: what the agent may do, in words that match how it behaves.
struct AgentPermissionChoices: View {
    let kind: AgentKind?
    @Binding var autonomy: Autonomy
    @Binding var allowCommands: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("What may it do?").font(.title2.weight(.semibold))
            Text("ShadowCode never approves anything on your behalf. File edits outside the room's project folder are refused.")
                .foregroundStyle(.hintInk)
            Picker("Autonomy", selection: $autonomy) {
                ForEach(Autonomy.allCases, id: \.self) { level in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(level.label)
                        Text(level.explanation(for: kind, commandsAllowed: kind == .hermes && allowCommands)).font(.caption).foregroundStyle(.hintInk)
                    }
                    .tag(level)
                }
            }
            .pickerStyle(.radioGroup)
            if autonomy == .supervised && kind == .hermes {
                Toggle("Allow running commands", isOn: $allowCommands)
                Text("Off: it reads and searches the project and asks before every file change. On: it can also run commands inside your user account. \(AgentKind.hermes.commandRule)")
                    .font(.caption).foregroundStyle(.hintInk)
            }
        }
    }
}

struct StepIndicator: View {
    let current: AddAgentWizard.Step

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AddAgentWizard.Step.allCases, id: \.self) { step in
                HStack(spacing: 3) {
                    Image(systemName: step.rawValue < current.rawValue ? "checkmark.circle.fill" : step == current ? "\(step.rawValue + 1).circle.fill" : "\(step.rawValue + 1).circle")
                    if step == current { Text(step.title).font(.callout.weight(.semibold)) }
                }
                .foregroundStyle(step.rawValue <= current.rawValue ? .primary : .secondary)
                .help(step.title)
                if step != .finish { Rectangle().fill(.quaternary).frame(width: 14, height: 1) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current.rawValue + 1) of \(AddAgentWizard.Step.allCases.count): \(current.title)")
    }
}

struct BulletList: View {
    let title: String
    let items: [String]

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                ForEach(items, id: \.self) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("•").foregroundStyle(.secondary)
                        Text(item)
                    }
                }
            }
        }
    }
}

struct DetectionPanel: View {
    let kind: AgentKind
    let detection: Detection?
    let manualCopy: URL?
    let chooseCopy: (URL) -> Void
    let recheck: () -> Void
    @State private var stepIndex = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let manualCopy {
                Label("Selected \(kind.displayName)", systemImage: "doc").font(.headline)
                Text(manualCopy.path).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
                Button("Use a Different Copy…") { locate() }.controlSize(.small)
            } else {
                automatic
            }
        }
    }

    @ViewBuilder private var automatic: some View {
        switch detection?.state {
        case .ready:
            Label {
                Text("Found \(kind.displayName)")
            } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
            .font(.headline)
            if let executable = detection?.executable {
                Text(executable.path).font(.system(.callout, design: .monospaced)).textSelection(.enabled)
            }
            ForEach(detection?.notes ?? [], id: \.self) { Text($0).font(.callout).foregroundStyle(.hintInk) }
            Button("Use a Different Copy…") { locate() }.controlSize(.small)
        case .unsupported(let reason):
            Label("ShadowCode can't connect to \(kind.displayName) yet", systemImage: "info.circle").font(.headline)
            Text(reason)
            ForEach(detection?.notes ?? [], id: \.self) { Text($0).font(.callout).foregroundStyle(.hintInk) }
            if kind == .openclaw { OpenClawSetupPanel(done: recheck) }
        case nil:
            ProgressView("Looking for \(kind.displayName)…").controlSize(.small)
        case .notInstalled:
            Label("\(kind.displayName) isn't on this Mac", systemImage: "magnifyingglass").font(.headline)
            let steps = detection?.installSteps ?? []
            if !steps.isEmpty {
                let index = min(stepIndex, steps.count - 1)
                Text("Step \(index + 1) of \(steps.count)").font(.caption).foregroundStyle(.secondary)
                Text(steps[index]).textSelection(.enabled)
                HStack {
                    if let command = Self.command(in: steps[index]) {
                        Button("Copy Command") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(command, forType: .string)
                        }
                        Button("Open Terminal") {
                            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app"), configuration: .init())
                        }
                    }
                    if index + 1 < steps.count { Button("Next Step") { stepIndex += 1 } }
                }
                .controlSize(.small)
            }
            ForEach(detection?.notes ?? [], id: \.self) { Text($0).font(.callout).foregroundStyle(.hintInk) }
            HStack {
                Button("Check Again", action: recheck)
                if kind == .hermes || kind == .grok || kind == .opencode { Button("Locate \(kind.displayName)…") { locate() } }
            }
            if kind == .openclaw { OpenClawSetupPanel(done: recheck) }
            if let release = RuntimeInstall.release(for: kind) { RuntimeInstallPanel(release: release, done: recheck) }
        }
    }

    static func command(in text: String) -> String? {
        if let range = text.range(of: "curl -fsSL ") { return String(text[range.lowerBound...]) }
        if let open = text.firstIndex(of: "`"), let close = text[text.index(after: open)...].firstIndex(of: "`") {
            return String(text[text.index(after: open)..<close])
        }
        return nil
    }

    func locate() {
        if let url = Self.chooseProgram(kind) { chooseCopy(url) }
    }

    /// Asks for an agent's program. Nil when the panel is cancelled.
    static func chooseProgram(_ kind: AgentKind) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.treatsFilePackagesAsDirectories = true
        panel.message = kind == .openclaw ? "Choose OpenClaw's openclaw.mjs (in node_modules/openclaw)." : "Choose the \(kind.displayName) program."
        return panel.runModal() == .OK ? panel.url : nil
    }
}

extension HealthCheck {
    /// The result as VoiceOver says it.
    var announcement: String { (outcome == .passed ? "Check passed. " : "Check failed. ") + summary }
}

struct CheckResultView: View {
    let check: HealthCheck

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text(check.summary)
            } icon: {
                Image(systemName: check.outcome == .passed ? "checkmark.seal.fill" : "xmark.octagon.fill")
                    .foregroundStyle(check.outcome == .passed ? .successInk : .dangerInk)
            }
            .font(.headline)
            ForEach(Array(check.steps.enumerated()), id: \.offset) { _, step in
                Label {
                    VStack(alignment: .leading) {
                        Text(step.name)
                        Text(step.detail).font(.caption).textSelection(.enabled)
                    }
                } icon: {
                    Image(systemName: step.passed ? "checkmark" : "xmark").foregroundStyle(step.passed ? .successInk : .dangerInk)
                }
                // The tick or cross is the only sign of how the step went, so say it.
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(step.name): \(step.passed ? "passed" : "failed"). \(step.detail)")
                .accessibilityAddTraits(.isStaticText) // in every style: see ToolCallRow
            }
            if let reply = check.reply {
                Text("Reply: “\(reply)”").font(.callout).textSelection(.enabled)
            }
            Text("Took \(check.duration.formatted(.units(allowed: [.seconds], fractionalPart: .show(length: 1))))")
                .font(.caption)
            if check.outcome == .failed {
                Text("Check the path and that the agent runs in Terminal, then try again. Details are in Activity.")
                    .font(.caption)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// Sets OpenClaw up from the owner's offline archive: checks Node.js and OpenClaw against
/// their pinned SHA-256 checksums, unpacks them into ShadowCode's data folder, and checks
/// that they run. Nothing is downloaded; the archive is only read.
struct OpenClawSetupPanel: View {
    @Environment(AppModel.self) private var model
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider().padding(.vertical, 4)
            Text("Set up from your offline archive").font(.headline)
            Text("Choose the “OpenClaw v2026.12.8” folder. ShadowCode checks Node.js 24.24.0 and OpenClaw 2026.12.8 against their published checksums, then unpacks them into its own data folder (about 900 MB). Nothing is downloaded and the archive isn't changed.")
                .font(.callout).foregroundStyle(.hintInk)
                .fixedSize(horizontal: false, vertical: true)
            if let setup = model.openClawSetup {
                if let failure = setup.failure {
                    Label(failure.message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.warningInk)
                    if let next = failure.nextStep { Text(next).font(.callout).foregroundStyle(.hintInk) }
                    HStack {
                        Button("Choose Another Folder…") { choose() }
                        Button("Dismiss") { model.openClawSetup = nil }
                    }
                    .controlSize(.small)
                } else {
                    progress(setup.step)
                    Text("From \(setup.folder.path)").font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
            } else {
                Button("Set Up from Archive…") { choose() }
                    .help("Choose the offline archive folder. Every file is checked against its published checksum before anything is unpacked.")
            }
            DisclosureGroup("Checksums ShadowCode expects") {
                ForEach(OpenClawInstall.pinned, id: \.relativePath) { file in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(file.label).font(.caption.weight(.medium))
                        Text(file.relativePath).font(.caption2).foregroundStyle(.secondary)
                        Text(file.sha256).font(.system(.caption2, design: .monospaced)).textSelection(.enabled)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isStaticText) // in every style: see ToolCallRow
                }
            }
            .font(.caption)
        }
    }

    @ViewBuilder
    func progress(_ step: OpenClawInstall.SetupStep?) -> some View {
        switch step {
        case .verifying(let label, let fraction):
            ProgressView(value: fraction) { Text("Checking \(label)…") }
                .accessibilityValue("\(Int(fraction * 100)) percent")
        case .extracting(let label):
            ProgressView { Text("Unpacking \(label)…") }
        case .checking:
            ProgressView { Text("Checking that OpenClaw runs…") }
        case nil:
            ProgressView { Text("Starting…") }
        }
    }

    func choose() {
        model.openClawSetup = nil
        let folder: URL
        // UI tests can't drive the open panel; the test build may name the folder instead.
        if Bundle.main.bundleIdentifier?.hasSuffix(".test") == true,
           let path = ProcessInfo.processInfo.environment["SHADOWCODE_TEST_OPENCLAW_ARCHIVE"], path.hasPrefix("/") {
            folder = URL(fileURLWithPath: path, isDirectory: true)
        } else {
            let panel = NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = false
            panel.prompt = "Set Up"
            panel.message = "Choose the folder named “OpenClaw v2026.12.8”."
            guard panel.runModal() == .OK, let url = panel.url else { return }
            folder = url
        }
        model.setUpOpenClaw(from: folder) { _ in done() }
    }
}
