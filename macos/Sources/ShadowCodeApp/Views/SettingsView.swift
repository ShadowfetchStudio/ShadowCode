import ShadowCodeKit
import SwiftUI

public struct SettingsView: View {
    public init() {}

    public var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettings() }
            Tab("Local Models", systemImage: "cpu") { LocalModelSettings() }
            Tab("Agents", systemImage: "person.2") { AgentSettings() }
            Tab("Permissions", systemImage: "lock.shield") { PermissionSettings() }
            Tab("ShadowBridge", systemImage: "point.3.connected.trianglepath.dotted") { BridgeSettings() }
            Tab("Privacy & Storage", systemImage: "hand.raised") { PrivacySettings() }
            Tab("Advanced", systemImage: "wrench.and.screwdriver") { AdvancedSettings() }
        }
        .scenePadding()
        .frame(width: 600, height: 560)
    }
}

/// A setting stored by the coordinator, loaded on appear and saved on change. A change that
/// can't be saved is undone and explained, so the control never shows a value not in force.
@MainActor @Observable final class StoredSetting {
    var value: String
    private(set) var failure: UserFacingError?
    private let key: String
    private let fallback: String
    /// The value in the library.
    private var saved: String
    private var saving = false

    init(_ key: String, default fallback: String) { self.key = key; self.fallback = fallback; value = fallback; saved = fallback }

    func load(_ coordinator: Coordinator) async {
        do {
            saved = try await coordinator.setting(key) ?? fallback
            value = saved
            failure = nil
        } catch {
            failure = UserFacingError(message: "This setting couldn't be read, so it may not show the value in use.",
                                      nextStep: "Close Settings and open it again. If that doesn't help, quit and reopen ShadowCode.")
        }
    }

    /// Saves the latest value. Changes made while a save runs are saved by that same call, in
    /// order. True when something was written.
    @discardableResult
    func save(_ coordinator: Coordinator) async -> Bool {
        guard !saving else { return false }
        saving = true
        defer { saving = false }
        var wrote = false
        while value != saved {
            let choice = value
            do {
                try await coordinator.setSetting(key, choice)
                saved = choice
                failure = nil
                wrote = true
            } catch {
                value = saved
                failure = UserFacingError(message: "That change wasn't saved, so the earlier setting is back. \(error.localizedDescription)",
                                          nextStep: "Check that this Mac has free space, then try again.")
            }
        }
        return wrote
    }
}

/// Why a setting in this section couldn't be read or saved.
struct SettingFailures: View {
    @Environment(AppModel.self) private var model
    let settings: [StoredSetting]

    private var failure: UserFacingError? { settings.lazy.compactMap(\.failure).first }

    var body: some View {
        if let failure {
            Label {
                Text([failure.message, failure.nextStep].compactMap { $0 }.joined(separator: " ")).foregroundStyle(.warningInk)
            } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            .font(.callout)
            .task(id: failure.id) { model.announcer.announce(failure.message) }
        }
    }
}

public enum AppearanceChoice: String, CaseIterable, Identifiable {
    case system, light, dark
    public var id: String { rawValue }

    /// Applies the saved choice at launch. `SHADOWCODE_APPEARANCE` overrides it (used for screenshots).
    @MainActor public static func restore() {
        let saved = ProcessInfo.processInfo.environment["SHADOWCODE_APPEARANCE"] ?? UserDefaults.standard.string(forKey: "appearance")
        (saved.flatMap(AppearanceChoice.init(rawValue:)) ?? .system).apply()
    }
    var label: String { rawValue.capitalized }

    @MainActor func apply() {
        NSApp.appearance = switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

struct GeneralSettings: View {
    @Environment(AppModel.self) private var model
    @AppStorage("appearance") private var appearance = AppearanceChoice.system.rawValue

    /// "3.0.2 (build 1213)": several builds share one version, so support needs both.
    static func versionText(_ info: [String: Any]) -> String {
        let version = info["CFBundleShortVersionString"] as? String ?? "3.0.2"
        return (info["CFBundleVersion"] as? String).map { "\(version) (build \($0))" } ?? version
    }

    var notificationNote: String {
        guard model.notifier.enabled else { return "Off. The Inbox badge and the menu bar still show what's waiting." }
        switch model.notifier.authorization {
        case .denied: return "macOS is blocking ShadowCode's notifications. Allow them in System Settings › Notifications."
        case .notDetermined: return "macOS will ask for permission."
        default: return "Shown only while you're in another app. Click one to open the room or the Inbox."
        }
    }

    var body: some View {
        Form {
            Picker("Appearance", selection: $appearance) {
                ForEach(AppearanceChoice.allCases) { Text($0.label).tag($0.rawValue) }
            }
            .accessibilityLabel("Appearance")
            .onChange(of: appearance) { AppearanceChoice(rawValue: appearance)?.apply() }
            Section("Menu bar and Quick Chat") {
                Toggle("Show ShadowCode in the menu bar", isOn: Binding(get: { model.menuBarEnabled }, set: { model.menuBarEnabled = $0 }))
                    .accessibilityLabel("Show ShadowCode in the menu bar")
                Text(model.menuBarEnabled ? "Agents keep working after you close the window; quit from the menu bar item or ShadowCode › Quit."
                             : "Closing the window quits ShadowCode.")
                    .font(.caption).foregroundStyle(.hintInk)
                ShortcutRecorder()
            }
            Section("Notifications") {
                Toggle("Notify me when a task finishes or an agent is waiting", isOn: Binding(
                    get: { model.notifier.enabled },
                    set: { on in Task { await model.notifier.setEnabled(on) } }))
                    .accessibilityLabel("Notify me when a task finishes or an agent is waiting")
                Text(notificationNote).font(.caption).foregroundStyle(.hintInk)
                if model.notifier.enabled && model.notifier.authorization == .denied {
                    Button("Open Notification Settings") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                    }
                }
            }
            LabeledContent("Data folder") {
                HStack {
                    Text(model.coordinator.paths.root.path).font(.caption).textSelection(.enabled).lineLimit(2).truncationMode(.middle)
                    Button("Show") { NSWorkspace.shared.activateFileViewerSelecting([model.coordinator.paths.root]) }
                }
            }
            LabeledContent("Version") { Text(Self.versionText(Bundle.main.infoDictionary ?? [:])).textSelection(.enabled) }
        }
        .formStyle(.grouped)
    }
}

struct LocalModelSettings: View {
    @Environment(AppModel.self) private var model
    @State private var budget = StoredSetting("models.memory_budget_gb", default: String(Double(MemoryBudget.defaultBudget()) / 1_073_741_824))
    @State private var idle = StoredSetting("models.idle_minutes", default: "15")

    var highestGB: Double { Double(MemoryBudget.maximumBudget()) / 1_073_741_824 }

    var body: some View {
        Form {
            Section {
                LabeledContent("Unified memory", value: ByteCountFormatter.string(fromByteCount: MemoryBudget.physicalBytes, countStyle: .memory))
                Slider(value: Binding(get: { Double(budget.value) ?? 8 }, set: { budget.value = String(($0 * 2).rounded() / 2) }),
                       in: 2...highestGB, step: 0.5) {
                    Text("Memory limit")
                } minimumValueLabel: { Text("2 GB") } maximumValueLabel: { Text("\(Int(highestGB)) GB") }
                .accessibilityLabel("Memory limit")
                Text("Local models may use up to \(budget.value) GB. A model that needs more isn't loaded; ShadowCode never switches to a cloud model instead.")
                    .font(.caption).foregroundStyle(.hintInk)
                SettingFailures(settings: [budget, idle])
            }
            Section {
                Picker("Unload after", selection: $idle.value) {
                    ForEach(["5", "15", "30", "60", "240"], id: \.self) { Text("\($0) minutes without requests").tag($0) }
                }
                .accessibilityLabel("Unload after")
                Text("Unloading returns the model's memory to macOS. It loads again, in a few seconds, when an agent needs it.")
                    .font(.caption).foregroundStyle(.hintInk)
            }
        }
        .formStyle(.grouped)
        .task { await budget.load(model.coordinator); await idle.load(model.coordinator) }
        .onChange(of: budget.value) { save(budget) }
        .onChange(of: idle.value) { save(idle) }
    }

    private func save(_ setting: StoredSetting) {
        Task {
            guard await setting.save(model.coordinator) else { return }
            await model.coordinator.applyModelSettings()
            await model.loadModelLimits()
        }
    }
}

struct AgentSettings: View {
    @Environment(AppModel.self) private var model
    @State private var allowCommands = StoredSetting("agents.allow_commands", default: "0")
    @State private var turns = StoredSetting("budget.max_turns", default: String(Budget.standard.maxTurns))
    @State private var tokens = StoredSetting("budget.max_tokens", default: String(Budget.standard.maxTokens))
    @State private var minutes = StoredSetting("budget.deadline_seconds", default: String(Budget.standard.deadlineSeconds))
    @State private var replacingKey: AgentRecord?
    @State private var issuingKey: String?
    @State private var keyResults: [String: KeyResult] = [:]

    var body: some View {
        Form {
            Section("Limits for each task") {
                Stepper("At most \(turns.value) turns", value: intBinding(turns), in: 1...200)
                    .accessibilityLabel("Turns per task")
                Picker("At most", selection: $tokens.value) {
                    ForEach(["100000", "200000", "400000", "1000000"], id: \.self) { Text("\(Int($0)!.formatted()) tokens").tag($0) }
                }
                .accessibilityLabel("Tokens per task")
                Picker("Time limit", selection: $minutes.value) {
                    ForEach(["300", "900", "1800", "3600"], id: \.self) { Text("\(Int($0)! / 60) minutes").tag($0) }
                }
                .accessibilityLabel("Time limit per task")
                Text("A task that reaches a limit is stopped and marked failed with the reason. A turn is one prompt or one tool use.")
                    .font(.caption).foregroundStyle(.hintInk)
                SettingFailures(settings: [turns, tokens, minutes])
            }
            Section("Agent keys") {
                ForEach(model.agents) { agent in
                    LabeledContent {
                        Button("Issue New Key…") { replacingKey = agent }.disabled(issuingKey != nil)
                    } label: {
                        Label { Text(agent.name); Text("Gateway key stored in your login Keychain") } icon: { AgentAvatar(agent.kind, size: 18) }
                    }
                    if let result = keyResults[agent.id] {
                        Label {
                            Text(result.text).foregroundStyle(result.issued ? .successInk : .warningInk)
                        } icon: {
                            Image(systemName: result.issued ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(result.issued ? .green : .orange)
                        }
                        .font(.callout)
                    }
                }
                if model.agents.isEmpty { Text("No agents connected.").foregroundStyle(.secondary) }
            }
        }
        .formStyle(.grouped)
        .task {
            for setting in [allowCommands, turns, tokens, minutes] { await setting.load(model.coordinator) }
        }
        .onChange(of: turns.value) { Task { await turns.save(model.coordinator) } }
        .onChange(of: tokens.value) { Task { await tokens.save(model.coordinator) } }
        .onChange(of: minutes.value) { Task { await minutes.save(model.coordinator) } }
        .confirmationDialog("Issue a new key for \(replacingKey?.name ?? "this agent")?",
                            isPresented: Binding(get: { replacingKey != nil }, set: { if !$0 { replacingKey = nil } }),
                            presenting: replacingKey) { agent in
            Button("Issue New Key") {
                issuingKey = agent.id
                Task {
                    let result = await Self.issueKey(for: agent, coordinator: model.coordinator)
                    keyResults[agent.id] = result
                    issuingKey = nil
                    model.announcer.announce(result.text)
                }
            }
        } message: { agent in
            Text("The old key stops working at once, and any work \(agent.name) is doing ends. ShadowCode gives it the new key by itself.")
        }
    }

    struct KeyResult: Equatable {
        var issued: Bool
        var text: String
    }

    static func issueKey(for agent: AgentRecord, coordinator: Coordinator) async -> KeyResult {
        do {
            try await coordinator.reissueGatewayKey(agentID: agent.id)
            return KeyResult(issued: true, text: "\(agent.name) has a new key.")
        } catch {
            return KeyResult(issued: false, text: "The new key wasn't issued. \(error.localizedDescription) Unlock your login Keychain, then try again.")
        }
    }

    func intBinding(_ setting: StoredSetting) -> Binding<Int> {
        Binding(get: { Int(setting.value) ?? 1 }, set: { setting.value = String($0) })
    }
}

struct PermissionSettings: View {
    static let fileEditScope = "ShadowCode refuses file edit requests outside the project folder. Commands and external tools can change files elsewhere."

    @Environment(AppModel.self) private var model
    @State private var allowCommands = StoredSetting("agents.allow_commands", default: "0")
    @State private var expiry = StoredSetting("approvals.expiry_minutes", default: "15")

    var body: some View {
        Form {
            Section("Approvals") {
                Picker("Unanswered requests are denied after", selection: $expiry.value) {
                    ForEach(["5", "15", "30", "60", "240"], id: \.self) { Text("\($0) minutes").tag($0) }
                }
                .accessibilityLabel("Deny unanswered requests after")
                Text("The agent is told no and continues without the change. Nothing is ever approved automatically.")
                    .font(.caption).foregroundStyle(.hintInk)
                SettingFailures(settings: [expiry])
            }
            Section("Requests handled by ShadowCode") {
                Label("Review proposed file edits before approving them.", systemImage: "doc.badge.ellipsis")
                Label(Self.fileEditScope, systemImage: "folder.badge.minus")
                Label("Each approval covers one action. “Always allow” choices from an agent are treated as “allow once”.", systemImage: "1.circle")
                Label("Agents never get a cloud model behind your back.", systemImage: "icloud.slash")
            }
            Section("Commands") {
                Toggle("Allow running commands", isOn: Binding(get: { allowCommands.value == "1" }, set: { allowCommands.value = $0 ? "1" : "0" }))
                    .accessibilityLabel("Allow running commands")
                Text("This is the default for all agents, and each agent's profile can override it. Most agents then ask before each command. Grok and goose follow their own rules. Changes apply to the next turn. Stop any work already in progress to end that turn.")
                    .font(.caption).foregroundStyle(.hintInk)
                Text("\(AgentKind.hermes.commandRule) Commands run inside your user account, in any folder, and macOS doesn't sandbox Hermes further. Leave this off unless you need it.")
                    .font(.caption).foregroundStyle(.hintInk)
                SettingFailures(settings: [allowCommands])
            }
        }
        .formStyle(.grouped)
        .task { await allowCommands.load(model.coordinator); await expiry.load(model.coordinator) }
        .onChange(of: allowCommands.value) { Task { await allowCommands.save(model.coordinator) } }
        .onChange(of: expiry.value) { Task { await expiry.save(model.coordinator) } }
    }
}

struct PrivacySettings: View {
    @Environment(AppModel.self) private var model
    /// Names the version and the build in the diagnostics file. Replaced in tests.
    var appInfo: [String: Any] = Bundle.main.infoDictionary ?? [:]
    @State private var report: StorageReport?
    @State private var diagnostics: String?

    var body: some View {
        Form {
            Section("What leaves this Mac") {
                Label("Model and agent downloads contact their publishers.", systemImage: "arrow.down.circle")
                Label("Agents using online services can send prompts, room history and file context to their provider.", systemImage: "cloud")
                Label("Local models process prompts on this Mac. Tools, web requests and connected services can still send data over the network.", systemImage: "network")
            }
            Section {
                if let report {
                    ForEach(report.items) { item in
                        LabeledContent {
                            Text(ByteCountFormatter.string(fromByteCount: item.bytes, countStyle: .file)).monospacedDigit()
                        } label: {
                            Text(item.name)
                            Text(item.detail)
                        }
                    }
                    LabeledContent("Total", value: ByteCountFormatter.string(fromByteCount: report.total, countStyle: .file))
                        .fontWeight(.semibold)
                    if report.linkedModelBytes > 0 {
                        LabeledContent {
                            Text(ByteCountFormatter.string(fromByteCount: report.linkedModelBytes, countStyle: .file)).monospacedDigit()
                        } label: {
                            Text("Models used where they are")
                            Text("Your own files, linked rather than copied. Not counted above and never deleted by ShadowCode.")
                        }
                    }
                    Text("Measured \(report.measuredAt.formatted(date: .omitted, time: .shortened)) in \(report.root)")
                        .font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                } else {
                    ProgressView("Measuring…").controlSize(.small)
                }
                HStack {
                    Button("Measure Again") { Task { report = await model.coordinator.storageReport() } }
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([model.coordinator.paths.root]) }
                }
            } header: { Text("Storage on this Mac") }
            Section("Protection") {
                Label("ShadowCode stores agent gateway keys and API keys in your login Keychain.", systemImage: "key")
                Label("ShadowCode filters known key and token formats. Other private details may remain in Activity and logs.", systemImage: "eye.slash")
                Label("The data folder is readable only by you.", systemImage: "internaldrive")
            }
            Section {
                Button("Export Diagnostics…") {
                    Task {
                        do { diagnostics = try await model.coordinator.diagnostics(appVersion: GeneralSettings.versionText(appInfo)) }
                        catch { model.error = UserFacingError(error) }
                    }
                }
                Text("You see the whole file before saving it. Check for private details the filters may have missed. Saving does not send a report.")
                    .font(.caption).foregroundStyle(.hintInk)
                Text("To report a problem, choose Help › Report a Problem. Reports are public. Share only the details needed to reproduce the problem.")
                    .font(.caption).foregroundStyle(.hintInk)
            } header: { Text("Diagnostics") }
        }
        .formStyle(.grouped)
        .task { report = await model.coordinator.storageReport() }
        .sheet(isPresented: Binding(get: { diagnostics != nil }, set: { if !$0 { diagnostics = nil } })) {
            DiagnosticsPreview(text: diagnostics ?? "")
        }
    }
}

/// The sanitized diagnostics file, shown in full before it is saved.
struct DiagnosticsPreview: View {
    @Environment(AppModel.self) private var model
    @State private var saving = false
    @State private var failure: UserFacingError?
    @Environment(\.dismiss) private var dismiss
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Diagnostics preview").font(.title3.weight(.semibold))
            Text("This is exactly what will be saved. Redacted values show as \(Redactor.placeholder).")
                .font(.callout).foregroundStyle(.hintInk)
            ScrollView {
                Text(text).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(8)
            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 6))
            HStack {
                Text("\(text.components(separatedBy: Redactor.placeholder).count - 1) values removed").font(.caption).foregroundStyle(.secondary)
                Spacer()
                if saving && model.exports.showingProgress { ProgressView("Saving diagnostics…").controlSize(.small) }
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save…") { save() }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
            }
            .disabled(saving)
        }
        .padding(20)
        .frame(width: 640, height: 520)
        .interactiveDismissDisabled(saving)
        .alert(item: $failure) { error in
            Alert(title: Text(error.message), message: Text(error.nextStep ?? "Choose another folder and try again."))
        }
    }

    func save() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "ShadowCode diagnostics \(Date.now.formatted(.iso8601.year().month().day())).txt"
        panel.allowedContentTypes = [.plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        saving = true
        let job = model.exports.save(to: url) { [text] in
            Data(text.utf8)
        } onFailure: { error in
            failure = error
        }
        Task {
            if await job.value { dismiss() }
            saving = false
        }
    }
}

struct AdvancedSettings: View {
    @Environment(AppModel.self) private var model
    @State private var stats: InferenceGateway.Stats?
    @State private var gateway: URL?

    var body: some View {
        Form {
            Section("Gateway") {
                LabeledContent("Address", value: gateway?.absoluteString ?? "Not running")
                if let stats {
                    LabeledContent("Requests served", value: "\(stats.served)")
                    LabeledContent("Refused (busy / bad key)", value: "\(stats.rejectedBusy) / \(stats.rejectedAuth)")
                    LabeledContent("Stopped by the agent disconnecting", value: "\(stats.cancelled)")
                }
            }
            Section("Runtime") {
                LabeledContent("Model runtime", value: "llama.cpp b13331 (Metal)")
                LabeledContent("Helpers", value: HelperLocator.url("llama-server")?.deletingLastPathComponent().path ?? "Missing")
                    .font(.caption)
            }
        }
        .formStyle(.grouped)
        .task {
            stats = await model.coordinator.gatewayStats()
            gateway = await model.coordinator.gateway.baseURL
        }
    }
}

/// Whether the menu bar companion is shown (on by default).
public enum MenuBarSetting {
    public static let key = "menuBar.enabled"
    public static let defaultValue = true
    public static var enabled: Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? defaultValue
    }
}

/// Records the Quick Chat shortcut: click, then press the keys. Escape cancels, Delete
/// turns it off. Says so when macOS refuses the combination. macOS does not refuse one that
/// another app holds (see `GlobalShortcut`), so the everyday text says what to do when Quick
/// Chat stays closed or the other app responds as well.
struct ShortcutRecorder: View {
    @Environment(AppModel.self) private var model
    @State private var shortcut = QuickChatSettings.shortcut
    @State private var capture = ShortcutCapture()
    private var recording: Bool { capture.recording }
    @State private var outcome: HotKeyCenter.Outcome?

    var body: some View {
        LabeledContent("Quick Chat shortcut") {
            HStack {
                Button(recording ? "Press keys…" : (shortcut?.displayString ?? "Off")) {
                    if recording { capture.cancel() }
                    else { start() }
                }
                    .background(ShortcutAnchor(capture: capture))
                    .onDisappear { capture.cancel() }
                    .accessibilityLabel("Quick Chat shortcut")
                    .accessibilityValue(recording ? "Recording" : (shortcut?.displayString ?? "Off"))
                    .accessibilityHint("Press to record a new shortcut")
                if shortcut != nil && !recording {
                    Button("Turn Off") { save(nil) }
                }
                if shortcut != .standard && !recording {
                    Button("Reset") { save(.standard) }
                }
            }
        }
        if !recording, case .unavailable = outcome {
            Text(Self.problemText(shortcut))
                .font(.caption).foregroundStyle(.dangerInk)
        } else {
            Text(Self.helpText(recording: recording))
                .font(.caption).foregroundStyle(.hintInk)
        }
    }

    /// For a registration macOS refused. It gives no reason, so the text names none.
    static func problemText(_ shortcut: GlobalShortcut?) -> String {
        "macOS couldn't set up \(shortcut?.displayString ?? "this shortcut"). Choose another."
    }

    static func helpText(recording: Bool) -> String {
        recording
            ? "Use ⌘, ⌥ or ⌃ with a key. Escape cancels, Delete turns the shortcut off."
            : "Opens Quick Chat from any app. Another app can use the same shortcut without a warning: if Quick Chat doesn't open, or the other app responds too, choose another. Also in the menu bar item and Window › Quick Chat."
    }

    func start() {
        capture.start { result in
            switch result {
            case .cancel: outcome = QuickChatSettings.apply(model: model)
            case .save(let value): save(value)
            }
        }
    }

    func save(_ value: GlobalShortcut?) {
        QuickChatSettings.shortcut = value
        shortcut = value
        outcome = QuickChatSettings.apply(model: model)
    }
}

/// Read the window containing the actual control, even when activated via accessibility.
private struct ShortcutAnchor: NSViewRepresentable {
    let capture: ShortcutCapture
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        capture.anchor = view
        return view
    }
    func updateNSView(_ view: NSView, context: Context) {}
}

/// The local monitor receives events from every window. Only the owning key window
/// can record a shortcut, and cancellation restores the saved binding exactly once.
@MainActor @Observable final class ShortcutCapture: NSObject {
    enum Result: Equatable { case cancel, save(GlobalShortcut?) }

    @ObservationIgnored weak var anchor: NSView?
    @ObservationIgnored private weak var owner: NSWindow?
    @ObservationIgnored private var completion: ((Result) -> Void)?
    private var monitor: Any?
    var recording: Bool { monitor != nil }

    func start(allowed: Bool = SystemPresence.isAllowed, completion: @escaping (Result) -> Void) {
        guard !recording, let window = anchor?.window, window.isKeyWindow else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handle(event) == true ? nil : event
        }
        guard recording else { return }
        self.completion = completion
        owner = window
        if allowed { HotKeyCenter.shared.unregister() }
        let center = NotificationCenter.default
        for name in [NSWindow.didResignKeyNotification, NSWindow.willCloseNotification] {
            center.addObserver(self, selector: #selector(interrupted), name: name, object: window)
        }
        center.addObserver(self, selector: #selector(interrupted), name: NSApplication.willResignActiveNotification, object: nil)
    }

    @objc private func interrupted(_ notification: Notification) { cancel() }
    func cancel() { finish(.cancel) }

    func handle(_ event: NSEvent) -> Bool {
        guard recording else { return false }
        guard let owner, owner.isKeyWindow, anchor?.window === owner, event.window === owner else {
            cancel()
            return false
        }
        switch event.keyCode {
        case 53: cancel() // Escape
        case 51, 117: finish(.save(nil)) // Delete
        default:
            if let shortcut = GlobalShortcut(event: event) { finish(.save(shortcut)) }
        }
        return true
    }

    private func finish(_ result: Result) {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        NotificationCenter.default.removeObserver(self)
        owner = nil
        let callback = completion
        completion = nil
        callback?(result)
    }
}
