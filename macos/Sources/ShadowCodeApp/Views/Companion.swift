import AppKit
import ShadowCodeKit
import SwiftUI

/// The menu bar companion: what agents are doing, what waits for you, and the Mac's
/// measured resources, without opening the main window.
public struct CompanionView: View {
    @Environment(AppModel.self) private var model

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
                    MenuBarController.shared.close()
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
                    Button { MenuBarController.shared.close(); model.open(.room(task.roomID)) } label: { CompactTaskRow(task: task) }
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
                Button("Quick Chat") { MenuBarController.shared.close(); QuickChatController.shared.show(model: model) }
                    .help(QuickChatSettings.shortcut.map { "Quick Chat (\($0.displayString))" } ?? "Quick Chat")
                Button("Open ShadowCode") { MenuBarController.shared.close(); model.showMainWindow() }
                Spacer()
                Menu {
                    Button("Settings…") { MenuBarController.shared.close(); NSApp.activate(); model.openSettingsAction?() }
                    Divider()
                    Button("Quit ShadowCode") { MenuBarController.shared.close(); model.quit() }
                } label: { Image(systemName: "ellipsis.circle") }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .accessibilityLabel("More")
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 360)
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
            if let agent = model.agent(task.ownerAgentID) { AgentAvatar(agent, size: 18).accessibilityHidden(true) }
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(model.agent(task.ownerAgentID)?.name ?? "Removed agent").font(.caption.weight(.semibold))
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
                           detail: compact ? nil : modelName(snapshot))
                    legend("ShadowCode and agents", bytes(snapshot.appBytes + snapshot.agentBytes), color: .blue,
                           detail: compact || snapshot.agentProcesses == 0 ? nil
                               : "\(snapshot.agentProcesses) agent \(snapshot.agentProcesses == 1 ? "process" : "processes")")
                    legend("macOS and other apps", bytes(snapshot.otherBytes), color: .gray, detail: nil)
                    legend("Available", bytes(snapshot.availableBytes), color: .green.opacity(0.5), detail: nil)
                }
                .font(.caption)
                HStack(spacing: 16) {
                    stat("Generation", value: snapshot.generation.map { String(format: "%.1f tokens/s", $0.tokensPerSecond) } ?? "—",
                         note: snapshot.generation.map { $0.isCurrent ? "now" : $0.isAverageSinceLoad ? "since loaded" : "at \($0.measuredAt.formatted(date: .omitted, time: .shortened))" }
                            ?? (snapshot.modelBytes == nil ? "no model loaded" : "nothing generated yet"))
                    stat("Models loaded", value: "\(snapshot.loadedModels)", note: compact ? (modelName(snapshot) ?? "for all agents") : "shared by all agents")
                    stat("Queue", value: snapshot.queue.active.map { model.slotName($0) } ?? "Idle",
                         note: snapshot.queue.waiting.isEmpty ? "nobody waiting" : "\(snapshot.queue.waiting.count) waiting")
                }
                ModelQueueList(queue: snapshot.queue, compact: compact)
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

    func modelName(_ snapshot: ResourceSnapshot) -> String? {
        snapshot.modelID.flatMap { id in model.installedModels.first { $0.id == id }?.name }
    }

    @ViewBuilder
    func legend(_ title: String, _ value: String, color: Color, detail: String?) -> some View {
        GridRow {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8).accessibilityHidden(true)
                Text(title)
            }
            // A grid row isn't an accessibility container: the first cell speaks for the row.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel([title, value, detail].compactMap { $0 }.joined(separator: ", "))
            Text(value).monospacedDigit().gridColumnAlignment(.trailing).accessibilityHidden(true)
            Text(detail ?? "").foregroundStyle(.secondary).lineLimit(1).accessibilityHidden(true)
        }
    }

    func stat(_ title: String, value: String, note: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.callout.weight(.medium)).monospacedDigit()
            Text(note).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
        .accessibilityAddTraits(.isStaticText) // without a role the value is left empty: see ToolCallRow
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

    /// Registers the stored shortcut; returns what macOS said. A copy that must leave the
    /// shortcut alone (see `SystemPresence`) registers nothing and reports it as off.
    @MainActor @discardableResult
    public static func apply(model: AppModel, allowed: Bool = SystemPresence.isAllowed) -> HotKeyCenter.Outcome {
        guard allowed else { return .off }
        return HotKeyCenter.shared.register(shortcut) { QuickChatController.shared.toggle(model: model) }
    }
}

/// The two things a Mac has only one of for all copies of ShadowCode: the Quick Chat shortcut
/// (macOS gives it to every copy that asks, see `GlobalShortcut`) and the menu bar. A test
/// build that a script starts, and a probe build, would take the shortcut the person uses
/// and put a second item in their menu bar. Those starts leave both alone.
public enum SystemPresence {
    /// Set, to any value, by the scripts that start a test build on their own
    /// (check-start.sh and room-quit.py).
    public static let variable = "SHADOWCODE_SKIP_SYSTEM_UI"

    public static func allowed(probeBuild: Bool, environment: [String: String]) -> Bool {
        !probeBuild && environment[variable] == nil
    }

    /// The answer for this copy.
    public static let isAllowed: Bool = {
        #if SHADOWCODE_ROOM_PROBE
        let probeBuild = true
        #else
        let probeBuild = false
        #endif
        return allowed(probeBuild: probeBuild, environment: ProcessInfo.processInfo.environment)
    }()
}

/// The menu bar item: an NSStatusItem with a popover, so it behaves like the system's own
/// items (click or VoiceOver press opens it, a click elsewhere closes it). SwiftUI's
/// `MenuBarExtra` was tried first: its window could not be opened through Accessibility on
/// macOS 27 (VoiceOver users and UI automation), see FAILED_APPROACHES.
@MainActor
public final class MenuBarController: NSObject, NSPopoverDelegate {
    public static let shared = MenuBarController()
    private var item: NSStatusItem?
    private var popover: NSPopover?
    private weak var model: AppModel?

    public var isShown: Bool { popover?.isShown ?? false }

    /// Adds or removes the item to match the setting. A copy that must leave the menu bar
    /// alone (see `SystemPresence`) never adds one, and neither does a program outside an app
    /// bundle. Tests pass their own `makeItem`, so that none reaches the person's menu bar.
    public func update(model: AppModel, allowed: Bool = SystemPresence.isAllowed, bundle: URL = Bundle.main.bundleURL,
                       makeItem: () -> NSStatusItem? = { NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength) }) {
        self.model = model
        guard allowed, bundle.pathExtension == "app" else { return }
        if model.menuBarEnabled, item == nil, let item = makeItem() {
            item.button?.target = self
            item.button?.action = #selector(toggle)
            item.button?.imagePosition = .imageLeading
            self.item = item
            refreshLabel()
        } else if !model.menuBarEnabled, let item {
            popover?.performClose(nil)
            NSStatusBar.system.removeStatusItem(item)
            self.item = nil
        }
    }

    /// The code glyph (filled while an agent is working) and, when something needs you,
    /// how many. Re-run whenever the figures it reads change.
    private func refreshLabel() {
        guard let model, let button = item?.button else { return }
        let (busy, waiting) = withObservationTracking {
            (model.workingAgentCount > 0, model.inboxCount)
        } onChange: { [weak self] in
            Task { @MainActor in self?.refreshLabel() }
        }
        let image = NSImage(systemSymbolName: busy ? "curlybraces.square.fill" : "curlybraces.square", accessibilityDescription: nil)
        image?.isTemplate = true
        button.image = image
        button.title = waiting > 0 ? " \(waiting)" : ""
        var label = "ShadowCode"
        if busy { label += ", agents working" }
        if waiting > 0 { label += ", \(waiting) waiting for you" }
        button.setAccessibilityLabel(label)
        button.toolTip = label
    }

    @objc public func toggle() {
        guard let model, let button = item?.button else { return }
        if let popover, popover.isShown { popover.performClose(nil); return }
        let popover = NSPopover()
        popover.behavior = .transient
        // Follows Settings › Appearance (a status item popover otherwise takes the menu bar's).
        popover.appearance = NSApp.appearance
        popover.animates = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        popover.contentViewController = NSHostingController(rootView: CompanionView().environment(model))
        popover.delegate = self
        self.popover = popover
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    public func close() { popover?.performClose(nil) }

    nonisolated public func popoverDidClose(_ notification: Notification) {
        // Released so the view (and its 2-second resource polling) goes away with it.
        Task { @MainActor in self.popover?.contentViewController = nil; self.popover = nil }
    }
}

/// One line for a task: generating with the shared model, or waiting in its line.
struct ModelSlotLine: View {
    @Environment(AppModel.self) private var model
    let agentID: String
    var short = false

    var body: some View {
        if let state = model.modelSlotState(agentID: agentID) {
            let waiting: Bool = if case .waiting = state { true } else { false }
            InkLabel(short ? shortText(state) : state.text, systemImage: waiting ? "hourglass" : "cpu",
                     ink: waiting ? .warningInk : .secondary, symbol: waiting ? .orange : .secondary)
                .font(.caption)
                .help(state.text)
                .accessibilityLabel(state.text)
        }
    }

    func shortText(_ state: ModelSlotState) -> String {
        switch state {
        case .serving(let loading): loading ? "Loading model" : "Generating"
        case .waiting(let position, _): "Waiting for model · \(position.formatted())\(ModelSlotState.suffix(position))"
        }
    }
}

/// Who holds the shared model and who waits, in the order they'll be served, plus memory
/// pressure when macOS reports it.
struct ModelQueueList: View {
    @Environment(AppModel.self) private var model
    let queue: ModelQueueSnapshot
    var compact: Bool

    var body: some View {
        if queue.active != nil || !queue.waiting.isEmpty || queue.pressure != .normal {
            VStack(alignment: .leading, spacing: 4) {
                if queue.pressure != .normal {
                    InkLabel(queue.pressure == .critical ? "macOS reports critical memory pressure. No model will be loaded until it eases."
                                                      : "macOS reports memory pressure. No other model will be loaded until it eases.",
                          systemImage: "memorychip", ink: .warningInk, symbol: .orange)
                        .font(.caption)
                }
                if let active = queue.active {
                    row(active, symbol: "cpu", text: queue.loadingModelID == nil ? "using the model" : "loading the model")
                }
                ForEach(Array(queue.waiting.prefix(compact ? 3 : 12).enumerated()), id: \.element.id) { index, entry in
                    row(entry, symbol: "hourglass", text: "waiting, \(index + 1)\(ModelSlotState.suffix(index + 1)) in line")
                }
                if compact && queue.waiting.count > 3 {
                    Text("and \(queue.waiting.count - 3) more").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Model queue")
        }
    }

    func row(_ entry: ModelSlotEntry, symbol: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 14).accessibilityHidden(true)
            Text(model.slotName(entry)).fontWeight(.medium)
            Text(text).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            SpokenTimer(entry.startedAt == nil ? "waiting time" : "time with the model", since: entry.startedAt ?? entry.enqueuedAt)
                .foregroundStyle(.secondary)
        }
        .font(.caption)
        .accessibilityElement(children: .combine)
    }
}
