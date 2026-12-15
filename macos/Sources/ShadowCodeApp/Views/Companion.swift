import AppKit
import ShadowCodeKit
import SwiftUI

/// The menu bar companion: what agents are doing, what waits for you, and the Mac's
/// measured resources, without opening the main window.
public struct CompanionView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings

    public init() {}

    var working: [TaskRecord] { model.allTasks.filter { $0.state.isActive || $0.state == .queued } }
    var finishedToday: Int {
        model.allTasks.filter { $0.state == .succeeded && Calendar.current.isDateInToday($0.finishedAt ?? .distantPast) }.count
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("ShadowCode").font(.headline)
                Spacer()
                Label(model.statusLine.text, systemImage: model.statusLine.symbol)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            if model.inboxCount > 0 {
                Button {
                    model.open(.inbox)
                } label: {
                    Label("\(model.inboxCount) waiting for you", systemImage: "tray.full")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityHint("Opens the Inbox")
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(working.isEmpty ? "No agent is working" : "Working").font(.subheadline.weight(.semibold))
                ForEach(working.prefix(5)) { task in
                    Button { model.open(.room(task.roomID)) } label: { CompactTaskRow(task: task) }
                        .buttonStyle(.plain)
                }
                if working.count > 5 { Text("and \(working.count - 5) more").font(.caption).foregroundStyle(.secondary) }
                if finishedToday > 0 {
                    Text("\(finishedToday) \(finishedToday == 1 ? "task" : "tasks") finished today").font(.caption).foregroundStyle(.secondary)
                }
            }
            Divider()
            ResourceMonitorView(compact: true)
            Divider()
            HStack {
                Button("Quick Chat") { QuickChatController.shared.show(model: model) }
                    .help(QuickChatSettings.shortcut.map { "Quick Chat (\($0.displayString))" } ?? "Quick Chat")
                Button("Open ShadowCode") {
                    NSApp.activate()
                    NSApp.windows.first { $0.identifier?.rawValue == "main" || $0.title == "ShadowCode" }?.makeKeyAndOrderFront(nil)
                }
                Spacer()
                Menu {
                    Button("Settings…") { NSApp.activate(); openSettings() }
                    Divider()
                    Button("Quit ShadowCode") { NSApp.terminate(nil) }
                } label: { Image(systemName: "ellipsis.circle") }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .accessibilityLabel("More")
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 340)
        .onAppear { model.showResources("menu bar", visible: true) }
        .onDisappear { model.showResources("menu bar", visible: false) }
    }
}

/// One task in a compact list: who, what, where and its real state.
struct CompactTaskRow: View {
    @Environment(AppModel.self) private var model
    let task: TaskRecord

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if let agent = model.agent(task.ownerAgentID) { AgentAvatar(agent, size: 18) }
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(model.agent(task.ownerAgentID)?.name ?? "Agent").font(.caption.weight(.semibold))
                    Text("·").foregroundStyle(.tertiary)
                    Text(model.rooms.first { $0.id == task.roomID }?.title ?? "Room").font(.caption).foregroundStyle(.secondary)
                }
                Text(task.objective).font(.caption).lineLimit(1)
                HStack(spacing: 6) {
                    TaskStateLabel(state: task.state)
                    if let progress = task.reportedProgress {
                        Text("Step \(min(progress.done + 1, progress.total)) of \(progress.total)").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Measured memory and inference figures (see `ResourceSnapshot` for what each one is).
struct ResourceMonitorView: View {
    @Environment(AppModel.self) private var model
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let snapshot = model.resources {
                HStack(alignment: .firstTextBaseline) {
                    Text("Unified memory").font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(bytes(snapshot.usedBytes)) of \(bytes(snapshot.totalBytes)) in use").font(.caption).monospacedDigit()
                }
                MemoryBar(snapshot: snapshot)
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 3) {
                    legend("Loaded model", snapshot.modelBytes.map(bytes) ?? "None", color: .purple,
                           detail: snapshot.modelID.flatMap { id in model.installedModels.first { $0.id == id }?.name })
                    legend("ShadowCode and agents", bytes(snapshot.appBytes + snapshot.agentBytes), color: .blue,
                           detail: snapshot.agentProcesses > 0 ? "\(snapshot.agentProcesses) agent \(snapshot.agentProcesses == 1 ? "process" : "processes")" : nil)
                    legend("macOS and other apps", bytes(snapshot.otherBytes), color: .gray, detail: nil)
                    legend("Available", bytes(snapshot.availableBytes), color: .green.opacity(0.5), detail: nil)
                }
                .font(.caption)
                HStack(spacing: 16) {
                    stat("Generation", value: snapshot.generation.map { String(format: "%.1f tokens/s", $0.tokensPerSecond) } ?? "—",
                         note: snapshot.generation.map { $0.isCurrent ? "now" : "at \($0.measuredAt.formatted(date: .omitted, time: .shortened))" }
                            ?? (snapshot.modelBytes == nil ? "no model loaded" : "nothing generated yet"))
                    stat("Models loaded", value: "\(snapshot.loadedModels)", note: "shared by all agents")
                    stat("Queue", value: "\(snapshot.activeRequests) active", note: "\(snapshot.waitingRequests) waiting")
                }
                if !compact {
                    Text("Measured every 2 seconds while shown: macOS's memory-free level, the model server's resident memory and each ShadowCode process's footprint.")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            } else {
                HStack { ProgressView().controlSize(.small); Text("Measuring…").font(.caption).foregroundStyle(.secondary) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Resources")
    }

    func bytes(_ value: Int64) -> String { value.formatted(.byteCount(style: .memory)) }

    @ViewBuilder
    func legend(_ title: String, _ value: String, color: Color, detail: String?) -> some View {
        GridRow {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8).accessibilityHidden(true)
                Text(title)
            }
            Text(value).monospacedDigit().gridColumnAlignment(.trailing)
            Text(detail ?? "").foregroundStyle(.secondary).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    func stat(_ title: String, value: String, note: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.callout.weight(.medium)).monospacedDigit()
            Text(note).font(.caption2).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Unified memory split into its measured parts.
struct MemoryBar: View {
    let snapshot: ResourceSnapshot

    var body: some View {
        GeometryReader { proxy in
            let total = max(Double(snapshot.totalBytes), 1)
            let parts: [(Double, Color)] = [
                (Double(snapshot.modelBytes ?? 0), .purple), (Double(snapshot.appBytes + snapshot.agentBytes), .blue),
                (Double(snapshot.otherBytes), .gray), (Double(snapshot.availableBytes), .green.opacity(0.35)),
            ]
            HStack(spacing: 1) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    Rectangle().fill(part.1).frame(width: max(0, proxy.size.width * part.0 / total - 1))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .frame(height: 10)
        .accessibilityElement()
        .accessibilityLabel("Memory in use")
        .accessibilityValue("\(snapshot.usedBytes.formatted(.byteCount(style: .memory))) of \(snapshot.totalBytes.formatted(.byteCount(style: .memory)))")
    }
}

/// The quick chat shortcut, stored as JSON in user defaults (nil = off).
public enum QuickChatSettings {
    static let key = "quickChat.shortcut"

    public static var shortcut: GlobalShortcut? {
        get {
            guard let stored = UserDefaults.standard.string(forKey: key) else { return .standard }
            if stored == "off" { return nil }
            return (try? JSONDecoder().decode(GlobalShortcut.self, from: Data(stored.utf8))) ?? .standard
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(String(decoding: data, as: UTF8.self), forKey: key)
            } else {
                UserDefaults.standard.set("off", forKey: key)
            }
        }
    }

    /// Registers the stored shortcut; returns what macOS said.
    @MainActor @discardableResult
    public static func apply(model: AppModel) -> HotKeyCenter.Outcome {
        HotKeyCenter.shared.register(shortcut) { QuickChatController.shared.toggle(model: model) }
    }
}

/// The menu bar item: the code glyph (filled while an agent is working) and, when
/// something needs you, how many.
public struct MenuBarLabel: View {
    @Environment(AppModel.self) private var model
    public init() {}

    public var body: some View {
        let busy = model.allTasks.contains { $0.state == .running }
        let symbol = busy ? "curlybraces.square.fill" : "curlybraces.square"
        if model.inboxCount > 0 {
            Label("\(model.inboxCount)", systemImage: symbol)
                .labelStyle(.titleAndIcon)
                .accessibilityLabel("ShadowCode, \(model.inboxCount) waiting for you")
        } else {
            Image(systemName: symbol).accessibilityLabel(busy ? "ShadowCode, agents working" : "ShadowCode")
        }
    }
}
