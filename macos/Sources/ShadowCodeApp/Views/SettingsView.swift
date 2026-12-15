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
            Tab("Privacy", systemImage: "hand.raised") { PrivacySettings() }
            Tab("Advanced", systemImage: "wrench.and.screwdriver") { AdvancedSettings() }
        }
        .scenePadding()
        .frame(width: 560, height: 520)
    }
}

/// A setting stored by the coordinator, loaded on appear and saved on change.
@MainActor @Observable final class StoredSetting {
    var value: String
    private let key: String
    private let fallback: String
    init(_ key: String, default fallback: String) { self.key = key; self.fallback = fallback; value = fallback }
    func load(_ coordinator: Coordinator) async { value = (try? await coordinator.setting(key)) ?? nil ?? fallback }
    func save(_ coordinator: Coordinator) async { try? await coordinator.setSetting(key, value) }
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

    var body: some View {
        Form {
            Picker("Appearance", selection: $appearance) {
                ForEach(AppearanceChoice.allCases) { Text($0.label).tag($0.rawValue) }
            }
            .onChange(of: appearance) { AppearanceChoice(rawValue: appearance)?.apply() }
            LabeledContent("Data folder") {
                HStack {
                    Text(model.coordinator.paths.root.path).font(.caption).textSelection(.enabled).lineLimit(2).truncationMode(.middle)
                    Button("Show") { NSWorkspace.shared.activateFileViewerSelecting([model.coordinator.paths.root]) }
                }
            }
            LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "3.0.0")
        }
        .formStyle(.grouped)
    }
}

struct LocalModelSettings: View {
    @Environment(AppModel.self) private var model
    @State private var budget = StoredSetting("models.memory_budget_gb", default: String(Double(MemoryBudget.defaultBudget()) / 1_073_741_824))
    @State private var idle = StoredSetting("models.idle_minutes", default: "15")

    var physicalGB: Double { Double(MemoryBudget.physicalBytes) / 1_073_741_824 }

    var body: some View {
        Form {
            Section {
                LabeledContent("Unified memory", value: ByteCountFormatter.string(fromByteCount: MemoryBudget.physicalBytes, countStyle: .memory))
                Slider(value: Binding(get: { Double(budget.value) ?? 8 }, set: { budget.value = String(($0 * 2).rounded() / 2) }),
                       in: 2...max(4, physicalGB - 4), step: 0.5) {
                    Text("Memory limit")
                } minimumValueLabel: { Text("2 GB") } maximumValueLabel: { Text("\(Int(max(4, physicalGB - 4))) GB") }
                Text("Local models may use up to \(budget.value) GB. A model that needs more isn't loaded; ShadowCode never switches to a cloud model instead.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section {
                Picker("Unload after", selection: $idle.value) {
                    ForEach(["5", "15", "30", "60", "240"], id: \.self) { Text("\($0) minutes without requests").tag($0) }
                }
                Text("Unloading returns the model's memory to macOS. It loads again, in a few seconds, when an agent needs it.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .task { await budget.load(model.coordinator); await idle.load(model.coordinator) }
        .onChange(of: budget.value) { Task { await budget.save(model.coordinator); await model.coordinator.applyModelSettings() } }
        .onChange(of: idle.value) { Task { await idle.save(model.coordinator); await model.coordinator.applyModelSettings() } }
    }
}

struct AgentSettings: View {
    @Environment(AppModel.self) private var model
    @State private var allowCommands = StoredSetting("agents.allow_commands", default: "0")
    @State private var turns = StoredSetting("budget.max_turns", default: String(Budget.standard.maxTurns))
    @State private var tokens = StoredSetting("budget.max_tokens", default: String(Budget.standard.maxTokens))
    @State private var minutes = StoredSetting("budget.deadline_seconds", default: String(Budget.standard.deadlineSeconds))

    var body: some View {
        Form {
            Section("Limits for each task") {
                Stepper("At most \(turns.value) turns", value: intBinding(turns), in: 1...200)
                Picker("At most", selection: $tokens.value) {
                    ForEach(["100000", "200000", "400000", "1000000"], id: \.self) { Text("\(Int($0)!.formatted()) tokens").tag($0) }
                }
                Picker("Time limit", selection: $minutes.value) {
                    ForEach(["300", "900", "1800", "3600"], id: \.self) { Text("\(Int($0)! / 60) minutes").tag($0) }
                }
                Text("A task that reaches a limit is stopped and marked failed with the reason. A turn is one prompt or one tool use.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Agent keys") {
                ForEach(model.agents) { agent in
                    LabeledContent {
                        Button("Issue New Key") { Task { try? await model.coordinator.reissueGatewayKey(agentID: agent.id) } }
                    } label: {
                        Label { Text(agent.name); Text("Gateway key stored in your login Keychain") } icon: { AgentAvatar(agent.kind, size: 18) }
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
    }

    func intBinding(_ setting: StoredSetting) -> Binding<Int> {
        Binding(get: { Int(setting.value) ?? 1 }, set: { setting.value = String($0) })
    }
}

struct PermissionSettings: View {
    @Environment(AppModel.self) private var model
    @State private var allowCommands = StoredSetting("agents.allow_commands", default: "0")

    var body: some View {
        Form {
            Section("Always on") {
                Label("Agents ask before changing any file, and you see the change first.", systemImage: "doc.badge.ellipsis")
                Label("Changes outside the room's project folder are refused.", systemImage: "folder.badge.minus")
                Label("Each approval covers one action. “Always allow” choices from an agent are treated as “allow once”.", systemImage: "1.circle")
                Label("Agents never get a cloud model behind your back.", systemImage: "icloud.slash")
            }
            Section("Hermes") {
                Toggle("Allow running commands", isOn: Binding(get: { allowCommands.value == "1" }, set: { allowCommands.value = $0 ? "1" : "0" }))
                Text("Hermes asks before commands it considers dangerous but runs other commands without asking, inside your user account. macOS doesn't sandbox it further in this release. Leave this off unless you need it. Applies the next time Hermes starts.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .task { await allowCommands.load(model.coordinator) }
        .onChange(of: allowCommands.value) { Task { await allowCommands.save(model.coordinator) } }
    }
}

struct PrivacySettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            Section("What leaves this Mac") {
                Label("Model downloads you agree to, from the source shown before downloading.", systemImage: "arrow.down.circle")
                Label("Messages to agents that use their own cloud provider (for example Grok Build), and only when you send them.", systemImage: "cloud")
                Label("Nothing else. Hermes with a local model runs entirely on this Mac.", systemImage: "lock")
            }
            Section("Stored on this Mac") {
                Label("Rooms, tasks, approvals, memory and activity in ShadowCode's data folder, readable only by you.", systemImage: "internaldrive")
                Label("Agent gateway keys in your login Keychain, never in files or logs.", systemImage: "key")
                Label("Activity and logs have keys and tokens removed before they're written.", systemImage: "eye.slash")
                Button("Show Logs Folder") { NSWorkspace.shared.activateFileViewerSelecting([model.coordinator.paths.logs]) }
            }
        }
        .formStyle(.grouped)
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
