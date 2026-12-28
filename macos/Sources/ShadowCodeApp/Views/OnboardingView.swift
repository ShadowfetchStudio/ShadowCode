import AppKit
import ShadowCodeKit
import SwiftUI

/// First-launch setup: one screen per step, Skip everywhere (see `OnboardingModel`).
struct OnboardingView: View {
    @Environment(AppModel.self) private var app
    let onboarding: OnboardingModel

    var body: some View {
        VStack(spacing: 0) {
            // The welcome screen has no title; it gets no empty header strip either.
            if onboarding.step != .welcome {
                header
                Divider()
            }
            Group {
                switch onboarding.step {
                case .welcome: WelcomeStep()
                case .choose:
                    ChooseAgentsStep(onboarding: onboarding)
                        .task { if !onboarding.located { await onboarding.locate() } }
                case .model: LocalModelStep(onboarding: onboarding)
                case .connect: OnboardingConnectStep(onboarding: onboarding)
                case .room: FirstRoomStep(onboarding: onboarding).disabled(onboarding.working)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            footer
        }
        .frame(width: 760, height: app.sheetHeight(680))
        .sheet(isPresented: Binding(get: { onboarding.grokBotSetup != nil }, set: { if !$0 { onboarding.grokBotSetup = nil } })) {
            if let setup = onboarding.grokBotSetup { GrokBotSetupView(setup: setup) }
        }
    }

    private var downloading: Bool { app.downloads.values.contains(where: \.isUnderWay) }

    var visibleSteps: [OnboardingModel.Step] {
        OnboardingModel.Step.allCases.filter { $0 != .model || onboarding.showsModelStep }
    }

    var header: some View {
        HStack {
            Text(onboarding.step == .welcome ? "" : onboarding.step.title).font(.title2.weight(.semibold))
            Spacer()
            let steps = visibleSteps
            if let index = steps.firstIndex(of: onboarding.step), onboarding.step != .welcome {
                Text("Step \(index) of \(steps.count - 1)").font(.callout).foregroundStyle(.hintInk)
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 14)
    }

    var footer: some View {
        HStack {
            Button("Skip Setup") { Task { await onboarding.finish() } }
                .help("Close setup. To return, choose Agents in the sidebar, then Set Up Agents.")
            Spacer()
            if onboarding.step != .welcome {
                Button("Back") { onboarding.back() }
            }
            switch onboarding.step {
            case .welcome:
                Button("Get Started") { onboarding.next() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            case .choose:
                Button(onboarding.chosen.isEmpty ? "Continue Without Agents" : "Continue") { onboarding.next() }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            case .model:
                Button(!app.installedModels.isEmpty ? "Continue" : downloading ? "Continue While Downloading" : "Continue Without a Model") { onboarding.next() }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            case .connect:
                Button("Continue") { onboarding.next() }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                    .disabled(!onboarding.canContinue)
            case .room:
                openRoom
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 12)
        .disabled(onboarding.working)
    }

    private var openRoom: some View {
        let ids = onboarding.connectedAgentIDs
        let needsFolder = app.workspaces.isEmpty
        let missing = ids.count < onboarding.chosen.count
        let without = ids.isEmpty ? "Open Empty Room" : "Open With Connected Agents Only"
        let title = missing ? without + (needsFolder ? "…" : "")
                            : (needsFolder ? "Choose Project Folder…" : "Open First Room")
        return Button(title) {
            let folder = needsFolder ? FirstRoomStep.choose() : nil
            guard !needsFolder || folder != nil else { return }
            Task { await onboarding.createRoom(folder: folder, confirmedAgentIDs: ids) }
        }
        .buttonStyle(.borderedProminent).keyboardShortcut(missing ? nil : .defaultAction)
        .disabled(!onboarding.canContinue)
    }
}

private struct WelcomeStep: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage ?? NSImage()).resizable().frame(width: 96, height: 96)
                .accessibilityHidden(true)
            Text("Different agents. One workspace.").font(.largeTitle.weight(.semibold))
            Text("ShadowCode puts your agents in one room on this Mac. Check each agent’s permissions before you share a task or allow changes.")
                .font(.title3).foregroundStyle(.hintInk).multilineTextAlignment(.center).frame(maxWidth: 520)
        }
        .padding(32)
    }
}

// MARK: Choose

private struct ChooseAgentsStep: View {
    let onboarding: OnboardingModel
    // Three compact columns: the whole lineup fits without scrolling at 1200 × 760.
    let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                section("Your subscriptions", note: "These agents use your own sign-in. If you choose Grok, setup checks your sign-in and asks before sending a test message.",
                        AgentDirectory.subscriptions)
                section("Open source", note: "Ranked by GitHub stars (\(AgentDirectory.starsCheckedOn)). They think with a model on this Mac.",
                        AgentDirectory.openSource)
                if !onboarding.located { ProgressView("Looking for agents on this Mac…").controlSize(.small) }
            }
            .padding(.horizontal, 24).padding(.vertical, 18)
        }
    }

    func section(_ title: String, note: String, _ entries: [DirectoryEntry]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(note).font(.callout).foregroundStyle(.hintInk)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(entries) { entry in AgentTile(entry: entry, onboarding: onboarding) }
            }
        }
    }
}

// PlainButtonStyle dims the entire disabled card, including the explanation.
// Let the button carry its disabled state while leaving the status readable.
private struct AgentTileStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct AgentTile: View {
    let entry: DirectoryEntry
    let onboarding: OnboardingModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var selected: Bool { onboarding.selection.contains(entry.id) }
    var installed: Bool { onboarding.installed[entry.id] != nil }
    var selectable: Bool { onboarding.isSelectable(entry) }

    var body: some View {
        Button { withAnimation(reduceMotion ? nil : .snappy) { onboarding.toggle(entry) } } label: {
            HStack(alignment: .top, spacing: 10) {
                DirectoryLogo(entry, size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.name).font(.headline).lineLimit(1)
                    if let rank = entry.rank, let stars = entry.starsLabel {
                        Text("#\(rank) · \(stars) stars").font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text(entry.publisher).font(.caption).foregroundStyle(.secondary)
                    }
                    Badge(text: badge.text, tint: badge.tint)
                }
                Spacer(minLength: 0)
                if selectable {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(selected ? Color.accentColor : .secondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(.background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(selected ? Color.accentColor : Color(nsColor: .separatorColor), lineWidth: selected ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(AgentTileStyle())
        .disabled(!selectable)
        .help(help)
        // No `.accessibilityElement(children: .ignore)` here: on a Button it drops the press
        // action, so VoiceOver couldn't choose an agent (found by the AX driver).
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(selected ? [.isSelected, .isButton] : .isButton)
        .accessibilityHint(selectable ? "Chooses this agent" : help)
    }

    /// One status per tile, so it always fits.
    var badge: (text: String, tint: Color) {
        switch entry.support {
        case .supported: installed ? ("Installed", .successInk) : ("Not installed", .secondary)
        case .preview: installed ? ("Installed · preview", .warningInk) : ("Preview", .warningInk)
        case .comingSoon: installed ? ("Installed · coming soon", .secondary) : ("Coming soon", .secondary)
        case .notSupported: ("Not supported", .secondary)
        }
    }

    var help: String {
        switch entry.support {
        case .supported: entry.summary
        case .preview: "\(entry.summary) \(DirectoryEntry.previewNote)"
        case .comingSoon: "\(entry.summary) ShadowCode can't connect it yet: coming soon."
        case .notSupported(let reason): reason
        }
    }

    var accessibilityText: String {
        var parts = [entry.name]
        if let rank = entry.rank, let stars = entry.starsLabel { parts.append("rank \(rank), \(stars) GitHub stars") }
        if entry.support.kind != nil { parts.append(installed ? "installed" : "not installed") }
        if case .preview = entry.support { parts.append("preview, not yet verified end to end") }
        parts.append(selectable ? (selected ? "selected" : "not selected") : entry.support.label)
        return parts.joined(separator: ", ")
    }
}

struct Badge: View {
    let text: String
    let tint: Color
    /// A neutral badge's words are as small as a coloured one's, and the system's secondary
    /// colour is about 3.4:1 on the wash, so they take the hint ink.
    private var ink: Color { tint == .secondary ? .hintInk : tint }
    var body: some View {
        Text(text).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .foregroundStyle(ink)
            .background(ink.opacity(badgeWash), in: Capsule())
    }
}

// MARK: Local model

private struct LocalModelStep: View {
    @Environment(AppModel.self) private var app
    let onboarding: OnboardingModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let installed = app.installedModels.first(where: { $0.id == app.selectedModelID }) ?? app.installedModels.first {
                Label("\(installed.name) is installed. Continue to connect your agents.", systemImage: "checkmark.circle.fill")
            } else if let model = onboarding.recommendedModel {
                Text("A model on this Mac processes prompts for \(onboarding.chosen.filter { onboarding.needsLocalModel($0) }.map(\.name).formatted()). Tools and connected services can still use the network.")
                    .font(.title3).fixedSize(horizontal: false, vertical: true)
                RecommendedModelCard(model: model)
            } else if let shortage = app.modelLimits.shortage {
                Text(shortage == .mac ? "This Mac doesn't have enough memory for a local model." : "The memory limit is too low for a local model.")
                    .font(.title3).fixedSize(horizontal: false, vertical: true)
                ModelShortageText(shortage: shortage, limits: app.modelLimits)
                if shortage == .limit { SettingsLink { Text("Open Settings…") } }
                Text("You can also go back and choose Grok, which uses an online service, or continue without a model.")
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
    }
}

/// The model setup recommends, with its download. Shown on the Local Model step, and on
/// Connect while an agent waits for it.
private struct RecommendedModelCard: View {
    @Environment(AppModel.self) private var app
    let model: CatalogModel

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.name).font(.headline)
                        Text("Recommended for this Mac (\(ByteCountFormatter.string(fromByteCount: app.modelLimits.physicalBytes, countStyle: .memory)) memory)")
                            .font(.callout).foregroundStyle(.hintInk)
                    }
                    Spacer()
                    action
                }
                Text(model.summary).font(.callout)
                Text("\(ByteCountFormatter.string(fromByteCount: model.sizeBytes, countStyle: .file)) from Hugging Face (\(model.publisher)), \(model.license). ShadowCode checks its SHA-256 before using it.")
                    .font(.caption).foregroundStyle(.hintInk)
                if let progress = app.downloads[model.id] { DownloadProgressRow(progress: progress) }
            }
            .padding(6)
        }
    }

    private var failed: Bool { if case .failed = app.downloads[model.id]?.phase { true } else { false } }

    @ViewBuilder private var action: some View {
        if app.installedModels.contains(where: { $0.id == model.id }) {
            Label { Text("Installed").foregroundStyle(.successInk) } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
        } else if app.canCancelDownload(model) {
            Button("Cancel") { app.cancelDownload(model) }
        } else if app.downloads[model.id]?.isUnderWay != true {
            Button(failed ? "Download Again" : "Download") { app.download(model) }.buttonStyle(.borderedProminent)
                .help("Downloads \(ByteCountFormatter.string(fromByteCount: model.sizeBytes, countStyle: .file)) after you click.")
        }
    }
}

extension DownloadProgress {
    /// Still on its way: downloading, or being checked.
    var isUnderWay: Bool { phase == .downloading || phase == .verifying }
}

private struct DownloadProgressRow: View {
    let progress: DownloadProgress
    var body: some View {
        switch progress.phase {
        case .downloading:
            ProgressView(value: Double(progress.received), total: Double(max(progress.total, 1))) {
                Text("Downloading…")
            } currentValueLabel: {
                Text("\(ByteCountFormatter.string(fromByteCount: progress.received, countStyle: .file)) of \(ByteCountFormatter.string(fromByteCount: progress.total, countStyle: .file))")
            }
        case .verifying: ProgressView("Checking the file…").controlSize(.small)
        case .installed: Label("Ready", systemImage: "checkmark.circle.fill").foregroundStyle(.successInk)
        case .failed(let message): Label(message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.warningInk)
        default: EmptyView()
        }
    }
}

// MARK: Connect

private struct OnboardingConnectStep: View {
    let onboarding: OnboardingModel

    var body: some View {
        if onboarding.chosen.isEmpty {
            ContentUnavailableView("No agents chosen", systemImage: "person.crop.circle.badge.questionmark",
                                   description: Text("Go back to choose agents, or continue and add them later in Agents.").foregroundStyle(.hintInk))
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Each agent is connected only after it answers ShadowCode for real.")
                        .font(.callout).foregroundStyle(.hintInk)
                    if let model = onboarding.recommendedModel, onboarding.chosen.contains(where: { onboarding.states[$0.id] == .needsModel }) {
                        RecommendedModelCard(model: model)
                    }
                    ForEach(onboarding.chosen) { entry in ConnectRow(entry: entry, onboarding: onboarding) }
                }
                .padding(24)
            }
        }
    }
}

private struct ConnectRow: View {
    @Environment(AppModel.self) private var app
    let entry: DirectoryEntry
    let onboarding: OnboardingModel

    @State private var confirmTest = false

    var state: OnboardingModel.SetupState { onboarding.states[entry.id] ?? .waiting }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            DirectoryLogo(entry, size: 36)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.name).font(.headline)
                status
            }
            Spacer(minLength: 8)
            action
        }
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color(nsColor: .separatorColor)))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(entry.name) setup")
    }

    @ViewBuilder var status: some View {
        let note = onboarding.note(for: state)
        switch state {
        case .waiting, .needsSetup, .needsConfirmation: Text(note).foregroundStyle(.hintInk)
        case .checking: HStack(spacing: 6) { ProgressView().controlSize(.small); Text(note) }.foregroundStyle(.secondary)
        case .connected:
            Label { Text(note) } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
        case .notInstalled(let steps):
            VStack(alignment: .leading, spacing: 2) {
                Text(note).foregroundStyle(.hintInk)
                ForEach(Array(steps.prefix(2).enumerated()), id: \.offset) { _, step in Text(step).font(.caption).foregroundStyle(.hintInk) }
            }
        case .needsModel: Text(note).foregroundStyle(.warningInk)
        case .needsSignIn: Text(note).foregroundStyle(.warningInk).lineLimit(3)
        case .failed: Text(note).foregroundStyle(.warningInk).lineLimit(3).textSelection(.enabled)
        }
    }

    @ViewBuilder var action: some View {
        switch state {
        case .needsConfirmation:
            Button("Check Connection…") { confirmTest = true }
                .confirmationDialog("Send a test message with your Grok account?", isPresented: $confirmTest, titleVisibility: .visible) {
                    Button("Send Test Message") { onboarding.confirmAccountTest(entry) }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("ShadowCode sends one short message to xAI’s cloud. It may count toward your plan or be billed.")
                }
        case .needsSignIn:
            VStack(alignment: .trailing) {
                Button("Sign in to Grok") { onboarding.signIn(entry) }.buttonStyle(.borderedProminent)
                Button("Check Again") { onboarding.retry(entry) }
            }
        case .needsSetup:
            Button("Set Up Grok Bot…") { onboarding.setUpGrokBot(entry) }.buttonStyle(.borderedProminent)
        case .needsModel:
            if !app.installedModels.isEmpty {
                Button("Check Again") { onboarding.retry(entry) }
            } else if app.modelLimits.shortage == .limit { SettingsLink { Text("Open Settings…") } }
        case .notInstalled:
            if let kind = entry.support.kind, let release = RuntimeInstall.release(for: kind) {
                RuntimeInstallPanel(release: release, compact: true) { onboarding.retry(entry) }
            } else {
                Button("Check Again") { Task { await onboarding.locate(); onboarding.retry(entry) } }
            }
        case .failed:
            Button("Check Again") { Task { await onboarding.locate(); onboarding.retry(entry) } }
        default:
            EmptyView()
        }
    }
}

// MARK: First room

struct FirstRoomStep: View {
    @Environment(AppModel.self) private var app
    @Bindable var onboarding: OnboardingModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            let connected = onboarding.connectedAgentIDs.compactMap { app.agent($0) }
            HStack(spacing: -6) { ForEach(connected) { AgentAvatar($0, size: 32) } }
            if !onboarding.canContinue {
                ProgressView("Checking connections before opening the room…").controlSize(.small)
            } else {
                Text(connected.isEmpty ? "Your first room starts empty. Add agents to it any time."
                                       : "Your first room has \(connected.map(\.name).formatted()).")
                    .font(.title3)
                if let notice = connectionNotice {
                    Text(notice).foregroundStyle(.hintInk).fixedSize(horizontal: false, vertical: true)
                }
            }
            if app.workspaces.isEmpty {
                Text("Agents work in a project folder you choose.").foregroundStyle(.hintInk)
            } else {
                Picker("Project", selection: Binding(get: { onboarding.roomWorkspaceID ?? app.workspaces.first?.id ?? "" },
                                                     set: { onboarding.roomWorkspaceID = $0 })) {
                    ForEach(app.workspaces) { Text($0.name).tag($0.id) }
                }
                .frame(maxWidth: 360)
                .accessibilityLabel("Project folder")
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Starter prompt").font(.headline)
                TextField("Starter prompt", text: $onboarding.starterPrompt, axis: .vertical)
                    .lineLimit(2...4).textFieldStyle(.roundedBorder)
                Text("It waits in the room's message box; nothing is sent until you press Send.").font(.caption).foregroundStyle(.hintInk)
            }
            if let failure = onboarding.failure {
                Label(failure, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.warningInk)
            }
            Spacer()
        }
        .padding(24)
    }

    private var connectionNotice: String? {
        let unconnected = onboarding.chosen.filter { onboarding.states[$0.id]?.isConnected != true }
        guard !unconnected.isEmpty else { return nil }
        let names = unconnected.map(\.name).formatted()
        let failed = unconnected.filter { if case .failed = onboarding.states[$0.id] { true } else { false } }
        let waiting = unconnected.filter { onboarding.states[$0.id] == .needsModel }
        var advice: [String] = []
        if !failed.isEmpty {
            advice.append("The connection check failed for \(failed.map(\.name).formatted()). Go back to retry.")
        }
        if !waiting.isEmpty, app.downloads.values.contains(where: \.isUnderWay) {
            advice.append("Wait here for \(waiting.map(\.name).formatted()) to connect after the download.")
        }
        if !advice.isEmpty {
            advice.append("You can also open the room without \(names).")
            return advice.joined(separator: " ")
        }
        return "Go back to review or retry connections, or open the room without \(names)."
    }

    static func choose() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Open Project"
        panel.message = "Choose the folder your agents will work in."
        return panel.runModal() == .OK ? panel.url : nil
    }
}
