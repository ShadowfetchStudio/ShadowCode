import ShadowCodeKit
import SwiftUI

/// Add Agent, one small step at a time (blueprint p4): choose → find → check connection →
/// choose a model → finish. The agent is saved only after a real reply came back.
struct AddAgentWizard: View {
    enum Step: Int, CaseIterable { case choose, find, check, model, finish
        var title: String {
            switch self {
            case .choose: "Choose"
            case .find: "Find"
            case .check: "Check"
            case .model: "Model"
            case .finish: "Finish"
            }
        }
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = Step.choose
    @State private var kind: AgentKind?
    @State private var detection: Detection?
    @State private var detections: [AgentKind: Detection] = [:]
    @State private var executable: URL?
    @State private var probe: HealthCheck?
    @State private var reply: HealthCheck?
    @State private var working = false
    @State private var modelID: String?
    @State private var name = ""
    @State private var roomIDs: Set<String> = []
    @State private var allowCommands = false
    @State private var confirmCost = false
    @State private var agentID = newID()

    var adapterCapabilities: AdapterCapabilities {
        guard let kind else { return [] }
        return switch kind {
        case .hermes: HermesAdapter().capabilities
        case .grok: GrokBuildAdapter().capabilities
        default: []
        }
    }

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
                        case .find: findStep
                        case .check: checkStep
                        case .model: modelStep
                        case .finish: finishStep
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // Bring a new check result into view; it can land below the fold on the last step.
                .onChange(of: reply?.outcome) { withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo("result", anchor: .bottom) } }
                .onChange(of: working) { if working { proxy.scrollTo("result", anchor: .bottom) } }
            }
            Divider()
            HStack {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                if step != .choose {
                    Button("Back") { step = Step(rawValue: step.rawValue - 1) ?? .choose }
                        .disabled(working)
                }
                if step == .finish {
                    Button("Finish") { finish() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .disabled(reply?.outcome != .passed || name.trimmingCharacters(in: .whitespaces).isEmpty || working)
                } else if step != .choose {
                    Button("Continue") { step = Step(rawValue: step.rawValue + 1)! }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                        .disabled(!canContinue || working)
                }
            }
            .padding(16)
        }
        .frame(width: 600, height: 560)
        .task {
            for kind in AgentKind.allCases { detections[kind] = await model.coordinator.detect(kind) }
        }
    }

    var canContinue: Bool {
        switch step {
        case .choose: kind != nil
        case .find: detection?.state == .ready && executable != nil
        case .check: probe?.outcome == .passed
        case .model: !adapterCapabilities.contains(.localModel) || modelID != nil
        case .finish: false
        }
    }

    // MARK: Steps

    var chooseStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Which agent do you want to connect?").font(.title2.weight(.semibold))
            Text("Each agent keeps its own tools and identity. ShadowCode connects to it the way it officially supports.")
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12)], spacing: 12) {
                ForEach(AgentKind.allCases) { option in
                    AgentGalleryCard(kind: option, detection: detections[option]) { select(option) }
                }
            }
        }
    }

    func select(_ option: AgentKind) {
        kind = option
        detection = detections[option]
        executable = detection?.executable
        name = option == .hermes ? "Hermes" : option.displayName
        probe = nil
        reply = nil
        step = .find
    }

    @ViewBuilder var findStep: some View {
        if let kind {
            let explanation = model.coordinator.adapterExplanation(kind)
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 14) {
                    AgentAvatar(kind, size: 52)
                    VStack(alignment: .leading) {
                        Text("Connect \(kind.displayName) to this Mac").font(.title2.weight(.semibold))
                        Text(kind.publisher).foregroundStyle(.secondary)
                    }
                }
                Text(explanation.whatItIs)
                if !explanation.whatShadowCodeDoes.isEmpty {
                    BulletList(title: "What ShadowCode will do", items: explanation.whatShadowCodeDoes)
                    BulletList(title: "What \(kind.displayName) can do here", items: explanation.whatItCanDo)
                    BulletList(title: "What it can't do", items: explanation.whatItCannotDo)
                    Label(explanation.costNote, systemImage: adapterCapabilities.contains(.usesAccount) ? "creditcard" : "leaf")
                        .foregroundStyle(adapterCapabilities.contains(.usesAccount) ? .orange : .secondary)
                }
                Divider()
                DetectionPanel(kind: kind, detection: detection, executable: $executable) {
                    Task {
                        detection = await model.coordinator.detect(kind)
                        executable = detection?.executable ?? executable
                    }
                }
            }
        }
    }

    @ViewBuilder var checkStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Check the connection").font(.title2.weight(.semibold))
            Text("ShadowCode starts \(kind?.displayName ?? "the agent"), completes the protocol handshake and stops it again. No model is used and nothing is sent anywhere.")
                .foregroundStyle(.secondary)
            Button {
                guard let kind, let executable else { return }
                working = true
                Task {
                    probe = await model.coordinator.probeConnection(kind: kind, executable: executable, agentID: agentID)
                    working = false
                }
            } label: {
                Label(probe == nil ? "Check Connection" : "Check Again", systemImage: "bolt.horizontal.circle")
            }
            .buttonStyle(.borderedProminent)
            .disabled(working)
            if working { ProgressView("Starting \(kind?.displayName ?? "agent")…").controlSize(.small) }
            if let probe { CheckResultView(check: probe) }
        }
    }

    @ViewBuilder var modelStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Choose a model").font(.title2.weight(.semibold))
            if adapterCapabilities.contains(.localModel) {
                Text("\(kind?.displayName ?? "The agent") thinks with a model on this Mac through ShadowCode's private gateway. Agents need at least 64K tokens of context.")
                    .foregroundStyle(.secondary)
                if model.installedModels.isEmpty {
                    ContentUnavailableView {
                        Label("No local model yet", systemImage: "cpu")
                    } description: {
                        Text("Download a free model first. It stays on this Mac.")
                    } actions: {
                        Button("Open Models") { model.selection = .models; dismiss() }
                    }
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
                Text("This Mac has \(ByteCountFormatter.string(fromByteCount: MemoryBudget.physicalBytes, countStyle: .memory)) of unified memory; local models may use up to \(ByteCountFormatter.string(fromByteCount: MemoryBudget.defaultBudget(), countStyle: .memory)).")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Label("\(kind?.displayName ?? "This agent") uses its own provider's models, not a model on this Mac.", systemImage: "cloud")
                Text("There is nothing to choose here. Usage is billed by the provider as described earlier.").foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder var finishStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Finish").font(.title2.weight(.semibold))
            Form {
                TextField("Name in rooms", text: $name)
                    .accessibilityLabel("Name in rooms")
                Section("Rooms it can work in") {
                    if model.rooms.isEmpty { Text("No rooms yet. You can add it to a room later.").foregroundStyle(.secondary) }
                    ForEach(model.rooms) { room in
                        Toggle(isOn: Binding(get: { roomIDs.contains(room.id) }, set: { on in
                            if on { roomIDs.insert(room.id) } else { roomIDs.remove(room.id) }
                        })) {
                            Text(room.title)
                            Text(model.workspaces.first { $0.id == room.workspaceID }?.rootPath ?? "").font(.caption)
                        }
                    }
                }
                if kind == .hermes {
                    Section("Permissions") {
                        Toggle("Allow running commands", isOn: $allowCommands)
                        Text("Off: Hermes reads and searches the project and asks before every file change. On: it can also run commands; Hermes asks before commands it considers dangerous, but runs others without asking.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .frame(minHeight: 200)
            VStack(alignment: .leading, spacing: 8) {
                Text("Last step: a real test reply").font(.headline)
                Text(adapterCapabilities.contains(.usesAccount)
                     ? "ShadowCode asks \(kind?.displayName ?? "the agent") for one short sentence. This uses your account and may count toward your plan or be billed."
                     : "ShadowCode asks \(kind?.displayName ?? "the agent") for one short sentence using the local model. It's free and stays on this Mac.")
                    .foregroundStyle(.secondary)
                Button {
                    if adapterCapabilities.contains(.usesAccount) { confirmCost = true } else { runReplyCheck() }
                } label: { Label(reply == nil ? "Send Test Reply" : "Send Again", systemImage: "text.bubble") }
                .disabled(working)
                if working { ProgressView("Waiting for \(kind?.displayName ?? "the agent")… the first reply loads the model and can take a minute.").controlSize(.small) }
                if let reply { CheckResultView(check: reply) }
                Color.clear.frame(height: 1).id("result")
            }
        }
        .confirmationDialog("Send a test message with your \(kind?.displayName ?? "") account?", isPresented: $confirmCost) {
            Button("Send Test Reply") { runReplyCheck() }
        } message: {
            Text("This message goes to the provider's cloud and may be billed or count toward your plan.")
        }
        .onAppear { roomIDs = roomIDs.isEmpty ? Set(model.currentRoom.map { [$0.id] } ?? []) : roomIDs }
    }

    func runReplyCheck() {
        guard let kind, let executable else { return }
        working = true
        Task {
            try? await model.coordinator.setSetting("agents.allow_commands", allowCommands ? "1" : "0")
            reply = await model.coordinator.checkConnection(kind: kind, executable: executable, modelID: modelID, agentID: agentID)
            working = false
        }
    }

    func finish() {
        guard let kind, let executable, let reply else { return }
        let rooms = model.rooms.filter { roomIDs.contains($0.id) }
        let id = agentID
        model.perform {
            _ = try await model.coordinator.connect(kind: kind, name: name, executable: executable, modelID: modelID, agentID: id, check: reply)
            for room in rooms {
                var updated = room
                if !updated.agentIDs.contains(id) { updated.agentIDs.append(id) }
                try await model.coordinator.updateRoom(updated)
            }
            await model.reloadAll()
        }
        dismiss()
    }
}

struct StepIndicator: View {
    let current: AddAgentWizard.Step

    var body: some View {
        HStack(spacing: 6) {
            ForEach(AddAgentWizard.Step.allCases, id: \.self) { step in
                HStack(spacing: 4) {
                    Image(systemName: step.rawValue < current.rawValue ? "checkmark.circle.fill" : step == current ? "\(step.rawValue + 1).circle.fill" : "\(step.rawValue + 1).circle")
                    Text(step.title).font(.callout.weight(step == current ? .semibold : .regular))
                }
                .foregroundStyle(step.rawValue <= current.rawValue ? .primary : .secondary)
                if step != .finish { Rectangle().fill(.quaternary).frame(width: 18, height: 1) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(current.rawValue + 1) of 5: \(current.title)")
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
    @Binding var executable: URL?
    let recheck: () -> Void
    @State private var stepIndex = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch detection?.state {
            case .ready:
                Label("Found \(kind.displayName)", systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.headline)
                if let executable { Text(executable.path).font(.system(.callout, design: .monospaced)).textSelection(.enabled) }
                ForEach(detection?.notes ?? [], id: \.self) { Text($0).font(.callout).foregroundStyle(.secondary) }
                Button("Use a Different Copy…") { locate() }.controlSize(.small)
            case .unsupported(let reason):
                Label("ShadowCode can't connect to \(kind.displayName) yet", systemImage: "info.circle").font(.headline)
                Text(reason)
                ForEach(detection?.notes ?? [], id: \.self) { Text($0).font(.callout).foregroundStyle(.secondary) }
            case .notInstalled, nil:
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
                ForEach(detection?.notes ?? [], id: \.self) { Text($0).font(.callout).foregroundStyle(.secondary) }
                HStack {
                    Button("Check Again", action: recheck)
                    if kind == .hermes || kind == .grok { Button("Locate \(kind.displayName)…") { locate() } }
                }
            }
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
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.treatsFilePackagesAsDirectories = true
        panel.message = "Choose the \(kind == .hermes ? "hermes" : "grok") program."
        guard panel.runModal() == .OK, let url = panel.url else { return }
        executable = url
    }
}

struct CheckResultView: View {
    let check: HealthCheck

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(check.summary, systemImage: check.outcome == .passed ? "checkmark.seal.fill" : "xmark.octagon.fill")
                .foregroundStyle(check.outcome == .passed ? .green : .red)
                .font(.headline)
            ForEach(Array(check.steps.enumerated()), id: \.offset) { _, step in
                Label {
                    VStack(alignment: .leading) {
                        Text(step.name)
                        Text(step.detail).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                } icon: {
                    Image(systemName: step.passed ? "checkmark" : "xmark").foregroundStyle(step.passed ? .green : .red)
                }
            }
            if let reply = check.reply {
                Text("Reply: “\(reply)”").font(.callout).textSelection(.enabled)
            }
            Text("Took \(check.duration.formatted(.units(allowed: [.seconds], fractionalPart: .show(length: 1))))")
                .font(.caption).foregroundStyle(.tertiary)
            if check.outcome == .failed {
                Text("Check the path and that the agent runs in Terminal, then try again. Details are in Activity.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
