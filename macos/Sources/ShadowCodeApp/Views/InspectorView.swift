import ShadowCodeKit
import SwiftUI

/// The floating pane covers part of the conversation. Keep a way back to the
/// approval cards in view even when someone has scrolled down a long task list.
struct CompactInspector: View {
    @Environment(AppModel.self) private var model
    @FocusState private var closeFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Inspector").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button {
                    model.inspectorVisible = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.hintInk)
                .focusable()
                .focused($closeFocused)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Close Inspector")
                .help("Close Inspector (Esc)")
                .background(InspectorFocus { closeFocused = true })
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 5)
            Divider()
            InspectorView(onRevealApproval: { model.inspectorVisible = false })
        }
    }
}

/// Remember the actual window's first responder. The composer is an AppKit
/// editor, so a SwiftUI FocusState alone cannot restore its selection.
private struct InspectorFocus: NSViewRepresentable {
    let focus: () -> Void

    func makeNSView(context: Context) -> Anchor { Anchor() }
    func updateNSView(_ view: Anchor, context: Context) { view.focus = focus }
    static func dismantleNSView(_ view: Anchor, coordinator: ()) { view.restore() }

    final class Anchor: NSView {
        var focus: (() -> Void)?
        private weak var previous: NSView?
        private weak var owner: NSWindow?
        private var selection: NSRange?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            DispatchQueue.main.async { [weak self, weak window] in
                guard let self, let window, self.window === window, self.focus != nil,
                      window.attachedSheet == nil else { return }
                let old = window.firstResponder as? NSView
                let text = old as? NSTextView
                guard text?.hasMarkedText() != true else { return }
                self.owner = window
                self.previous = old
                self.selection = text?.selectedRange()
                self.focus?()
            }
        }

        func restore() {
            focus = nil
            // Leave a newer selection or a different active editor alone.
            guard let previous, let window = owner, previous.window === window,
                  window.attachedSheet == nil, !(window.firstResponder is NSTextView) else { return }
            // A different control may now have focus, even if the draft
            // selection is unchanged. Hosting ancestors own SwiftUI focus.
            if let current = window.firstResponder as? NSView,
               !previous.isDescendant(of: current), !isDescendant(of: current) { return }
            if let editor = previous as? NSTextView {
                guard !editor.hasMarkedText(), let selection, editor.selectedRange() == selection else { return }
            }
            window.makeFirstResponder(previous)
        }
    }
}

/// Right pane: plan, approval requests, tasks, artifacts and what agents may do.
struct InspectorView: View {
    @Environment(AppModel.self) private var model
    var onRevealApproval: (() -> Void)? = nil

    var body: some View {
        if let room = model.currentRoom {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    let waiting = model.pendingApprovals.filter { $0.roomID == room.id }
                    if !model.editConflicts.isEmpty {
                        InspectorSection("Overlapping edits", systemImage: "arrow.triangle.merge") {
                            ForEach(model.editConflicts) { conflict in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(conflict.fileName).font(.callout.weight(.semibold))
                                    Text("\(conflict.firstLabel) and \(conflict.secondLabel) edited lines \(conflict.overlappingLines.lowerBound)–\(conflict.overlappingLines.upperBound).")
                                        .font(.caption).foregroundStyle(.hintInk)
                                    Button("Resolve Conflict…") { model.resolvingConflict = conflict }
                                        .controlSize(.small)
                                        .accessibilityLabel("Resolve overlapping edit in \(conflict.fileName) between \(conflict.firstLabel) and \(conflict.secondLabel)")
                                }
                                .accessibilityElement(children: .contain)
                            }
                        }
                    }
                    if model.editConflicts.isEmpty, let resolved = model.lastConflictResolution, resolved.roomID == room.id {
                        InspectorSection("Resolved overlap", systemImage: "arrow.triangle.merge") {
                            Text(resolved.fileName).font(.callout.weight(.semibold))
                            Text(verbatim: resolved.outcome)
                                .font(.caption).foregroundStyle(.hintInk)
                            Text(verbatim: resolved.contributors)
                                .font(.caption).foregroundStyle(.hintInk)
                            Button("Undo") { model.undoLastConflictResolution() }
                                .controlSize(.small)
                                .accessibilityLabel("Undo conflict resolution in \(resolved.fileName)")
                        }
                    }
                    if !waiting.isEmpty {
                        InspectorSection("Waiting for you", systemImage: "hand.raised") {
                            ForEach(ApprovalLink.requests(waiting, model: model)) { request in
                                Button {
                                    model.scrollTarget = request.id
                                    onRevealApproval?()
                                } label: {
                                    Label(request.label, systemImage: "arrow.down.to.line")
                                        .fixedSize(horizontal: false, vertical: true).foregroundStyle(.linkInk)
                                }
                                .buttonStyle(.link)
                                .accessibilityLabel(request.label)
                            }
                            Text("Approval cards are at the end of the conversation.").font(.caption).foregroundStyle(.hintInk)
                        }
                    }
                    if !room.objective.isEmpty || !room.instructions.isEmpty {
                        InspectorSection("Room", systemImage: "info.circle") {
                            if !room.objective.isEmpty { Text(room.objective).font(.callout) }
                            if !room.instructions.isEmpty { Text(room.instructions).font(.caption).foregroundStyle(.hintInk) }
                            Button("Edit Room…") { model.roomEditor = .edit(room) }.controlSize(.small)
                        }
                    }
                    PlanSection(room: room)
                    InspectorSection("Tasks", systemImage: "checklist") {
                        if model.roomTasks.isEmpty {
                            Text("No tasks yet. Each message to an agent becomes a task.").foregroundStyle(.hintInk).font(.callout)
                        }
                        ForEach(model.roomTasks.prefix(12)) { TaskCard(task: $0) }
                    }
                    ArtifactsSection(room: room)
                    PermissionsSection(room: room)
                }
                .padding(16)
            }
        } else {
            ContentUnavailableView("No room selected", systemImage: "sidebar.trailing",
                                   description: Text("Plans, approvals and changes for a room appear here.").foregroundStyle(.hintInk))
        }
    }
}

/// Use only the stored, redacted title. Number otherwise identical requests in
/// their card order so even repeated proposals from the same agent are distinct.
struct ApprovalLink: Identifiable {
    let id: String
    let label: String

    @MainActor static func requests(_ waiting: [ApprovalRequest], model: AppModel) -> [Self] {
        let names = waiting.map { model.agent($0.agentID)?.name ?? "An agent" }
        let labels = zip(names, waiting).map { "\($0) · \($1.title)" }
        let counts = labels.reduce(into: [String: Int]()) { $0[$1, default: 0] += 1 }
        var seen = [String: Int]()
        return zip(waiting, labels).map { approval, label in
            seen[label, default: 0] += 1
            let suffix = counts[label] == 1 ? "" : " (request \(seen[label, default: 0]))"
            return Self(id: approval.id, label: label + suffix)
        }
    }
}

struct InspectorSection<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let content: Content

    init(_ title: String, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = title; self.systemImage = systemImage; self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage).font(.subheadline.weight(.semibold)).foregroundStyle(.hintInk)
                .accessibilityAddTraits(.isHeader)
            content
        }
    }
}

struct PlanSection: View {
    @Environment(AppModel.self) private var model
    let room: Room

    var body: some View {
        let plans = room.agentIDs.compactMap { id in model.plans["\(room.id):\(id)"].map { (id, $0) } }
        if !plans.isEmpty {
            InspectorSection("Plan", systemImage: "list.bullet.clipboard") {
                ForEach(plans, id: \.0) { agentID, steps in
                    if let agent = model.agent(agentID) {
                        Label { Text(agent.name).font(.caption.weight(.semibold)) } icon: { AgentAvatar(agent, size: 14) }
                    }
                    ForEach(steps) { step in
                        Label(step.text, systemImage: step.status == "completed" ? "checkmark.circle.fill"
                              : step.status == "in_progress" ? "circle.dotted" : "circle")
                            .font(.callout)
                            .foregroundStyle(step.status == "completed" ? .secondary : .primary)
                            .accessibilityValue(step.status.replacingOccurrences(of: "_", with: " "))
                    }
                }
            }
        }
    }
}

/// The approval card, inline at the end of the conversation: who asks, exactly what will
/// happen (diff or command), and three choices. Deny ⌘D, Review ⌘R (full diff), Approve once
/// ⌘Y; only the first waiting card takes the shortcuts. The page reads ⌘Y and ⌘D (`ApprovalKeys`),
/// so one press answers one card. Unanswered cards expire and are denied (Settings › Permissions).
struct ApprovalCard: View {
    @Environment(AppModel.self) private var model
    let approval: ApprovalRequest
    var primary = true
    @State private var reviewing = false
    @Environment(\.approvalGate) private var gate
    @Environment(\.approvalCovered) private var covered

    /// The full text and the engine's own verdict, read when the card appears.
    @State private var live: Coordinator.LiveApproval?

    /// Why this can only be denied, or nil.
    var denyOnly: String? {
        if approval.diffs.contains(where: { !$0.insideWorkspace }) { return "This change is outside the project folder, so it can only be denied." }
        return live?.denyOnlyReason
    }
    var canApprove: Bool { live != nil && denyOnly == nil }
    /// The stored title has credentials taken out; the waiting card shows what was asked.
    var title: String { live?.title ?? approval.title }
    var agentName: String { model.agent(approval.agentID)?.name ?? "An agent" }

    var body: some View {
        #if SHADOWCODE_ROOM_PROBE
        let _ = RoomTrace.mark("approval.body")
        #endif
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if let agent = model.agent(approval.agentID) { AgentAvatar(agent, size: 22).accessibilityHidden(true) }
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(agentName) wants to \(approval.kind.label.lowercased())").font(.headline)
                    // Never cut: a long title scrolls.
                    FittedScroll(maxHeight: 60, estimate: 14) {
                        Text(title).font(.caption).foregroundStyle(.hintInk).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 4)
                if let expires = approval.expiresAt, expires > .now {
                    HStack(spacing: 4) {
                        Image(systemName: "timer").accessibilityHidden(true)
                        SpokenTimer("Time left before it is denied automatically", until: expires)
                    }
                    .font(.caption).foregroundStyle(.hintInk)
                    .help("Denied automatically when the time runs out")
                }
            }
            ForEach(Array(approval.diffs.enumerated()), id: \.offset) { _, diff in DiffView(diff: diff, maxHeight: 180, preview: true) }
            let detail = live?.detail?.text ?? approval.detail
            if !detail.isEmpty {
                // All of it can be read here: longer text scrolls.
                FittedScroll(maxHeight: 160) {
                    Text(verbatim: detail)
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(8)
                }
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
            }
            if let denyOnly {
                InkLabel(denyOnly, systemImage: "exclamationmark.shield", ink: .warningInk, symbol: .orange).font(.callout)
            }
            if let conflict = model.editConflicts.first(where: { $0.first.approvalID == approval.id || $0.second.approvalID == approval.id }) {
                HStack(spacing: 8) {
                    InkLabel(conflict.accessibilitySummary, systemImage: "arrow.triangle.merge", ink: .warningInk, symbol: .orange)
                        .font(.callout)
                    Spacer(minLength: 4)
                    Button("Resolve Conflict…") { model.resolvingConflict = conflict }
                        .controlSize(.small)
                        .keyboardShortcut(primary ? KeyboardShortcut("c", modifiers: [.command, .shift]) : nil)
                        .help(primary ? "Resolve overlapping edits from both agents (⇧⌘C)" : "Resolve overlapping edits from both agents")
                }
            }
            HStack {
                // No destructive role: macOS can ignore a first click on such a button, and Deny is the safe answer.
                Button("Deny") { answer(false) }
                    .disabled(covered)
                    .help(primary ? "Deny (⌘D)" : "Deny")
                Spacer()
                Button("Review…") { reviewing = true }
                    .keyboardShortcut(primary ? KeyboardShortcut("r", modifiers: .command) : nil)
                    .help(primary ? "See the whole change before deciding (⌘R)" : "See the whole change before deciding")
                Button("Approve Once") { answer(true) }
                    .buttonStyle(.borderedProminent)
                    .disabled(covered || !canApprove)
                    .help(primary ? "Allow this one action (⌘Y)" : "Allow this one action")
            }
            Text("Approve Once allows this action only. The agent asks again next time.").font(.caption).foregroundStyle(.hintInk)
        }
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.orange.opacity(0.6), lineWidth: 1))
        .background(ApprovalCardPlace(id: approval.id, gate: gate))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { _ in
            gate?.samplePositions()
            gate?.hold()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Approval request from \(agentName)")
        .task(id: approval.id) { live = await model.coordinator.liveApproval(approval) }
        .sheet(isPresented: $reviewing) {
            ApprovalReviewSheet(approval: approval, title: title, detail: live?.detail?.text ?? approval.detail, canApprove: canApprove, denyOnly: denyOnly, gate: gate)
        }
    }

    private func answer(_ allow: Bool) {
        guard !covered, gate?.takesClick() ?? true else { return }
        model.decide(approval, allow: allow)
    }
}

/// The whole change, large, with the same three choices.
struct ApprovalReviewSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let approval: ApprovalRequest
    let title: String
    let detail: String
    let canApprove: Bool
    let denyOnly: String?
    var gate: ApprovalGate?

    private func answer(_ allow: Bool) {
        guard gate?.takesClick() ?? true else { return }
        model.decide(approval, allow: allow)
        dismiss()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let requester = model.agent(approval.agentID)?.name ?? "An agent"
            let room = model.rooms.first { $0.id == approval.roomID }?.title ?? "Unknown room"
            FittedScroll(maxHeight: 52) {
                Text("\(requester) in \(room)")
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            FittedScroll(maxHeight: 90) {
                Text(title).font(.title3.weight(.semibold)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(approval.diffs.enumerated()), id: \.offset) { _, diff in
                        Text(diff.path).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                        DiffView(diff: diff, maxHeight: min(388, model.sheetHeight(640) * 0.6))
                    }
                    if !detail.isEmpty {
                        Text(verbatim: detail).font(.system(.body, design: .monospaced)).textSelection(.enabled)
                    }
                }
            }
            if let denyOnly {
                InkLabel(denyOnly, systemImage: "exclamationmark.shield", ink: .warningInk, symbol: .orange).font(.callout)
            }
            HStack {
                Button("Deny") { answer(false) }
                Spacer()
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Approve Once") { answer(true) }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canApprove)
            }
        }
        .padding(20)
        .frame(width: 700, height: model.sheetHeight(640))
        // The buttons under the pointer change as the sheet opens and closes.
        .onAppear { gate?.hold() }
        .onDisappear { gate?.hold() }
    }
}

/// Keep previews short and start near the first change. The review and
/// conflict sheets allow scrolling through every line of the comparison.
struct DiffView: View {
    let diff: FileDiff
    var maxHeight: CGFloat = 220
    var preview = false
    var focusLine: Int?
    @State private var comparison: ReviewLines?

    var body: some View {
        #if SHADOWCODE_ROOM_PROBE
        let _ = RoomTrace.mark("diff.body")
        #endif
        let input = ReviewLines.Input(diff: diff, preview: preview, focusLine: focusLine)
        VStack(alignment: .leading, spacing: 4) {
            Label(URL(fileURLWithPath: diff.path).lastPathComponent + (diff.isNew ? " (new file)" : ""), systemImage: "doc.text")
                .font(.caption.weight(.semibold))
                .help(diff.path)
            if let unshown = diff.unshown {
                Text(unshown).font(.caption).fixedSize(horizontal: false, vertical: true)
            }
            if let comparison, comparison.input == input {
                ReviewRows(lines: comparison, maxHeight: maxHeight)
            } else {
                ProgressView("Preparing changes…").controlSize(.small)
            }
        }
        .task(id: input) {
            guard comparison?.input != input else { return }
            comparison = nil
            let job = Task.detached(priority: .userInitiated) { try ReviewLines(input) }
            let result = await withTaskCancellationHandler {
                try? await job.value
            } onCancel: {
                job.cancel()
            }
            if !Task.isCancelled { comparison = result }
        }
    }
}

private struct ReviewRows: View {
    let lines: ReviewLines
    let maxHeight: CGFloat
    @State private var viewportWidth: CGFloat = 0
    @State private var contentHeight: CGFloat?
    @State private var change = 0

    var body: some View {
        if lines.isExcerpt {
            Text(lines.hidesReplacement
                 ? "This preview omits added lines. Choose Review to see the replacement."
                 : "Preview · Choose Review for the full comparison.")
                .font(.caption).foregroundStyle(.hintInk)
        }
        if lines.grouped {
            Text("Large replacement · The removed block is followed by the new block.")
                .font(.caption).foregroundStyle(.hintInk)
        }
        if lines.rows.isEmpty {
            Text("Empty file").font(.caption).foregroundStyle(.secondary)
        } else {
            ScrollViewReader { reader in
                if !lines.input.preview && !lines.changeStarts.isEmpty {
                    HStack(spacing: 8) {
                        Button("First change") { move(0, in: reader) }
                        if lines.changeStarts.count > 1 {
                            Button("Previous change", systemImage: "chevron.up") { move(change - 1, in: reader) }
                                .labelStyle(.iconOnly).disabled(change == 0)
                            Text("Change \(change + 1) of \(lines.changeStarts.count)").monospacedDigit()
                            Button("Next change", systemImage: "chevron.down") { move(change + 1, in: reader) }
                                .labelStyle(.iconOnly).disabled(change + 1 >= lines.changeStarts.count)
                        }
                    }
                    .controlSize(.small)
                    .font(.caption)
                }
                ScrollView([.horizontal, .vertical]) {
                    if short {
                        VStack(alignment: .leading, spacing: 0) { rows }
                            .frame(width: viewportWidth > 0 ? viewportWidth : nil, alignment: .leading)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                    } else {
                        LazyVStack(alignment: .leading, spacing: 0) { rows }
                            .frame(minWidth: viewportWidth, alignment: .leading)
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
                .defaultScrollAnchor(.topLeading)
                // The lines' own height, so the box ends with the last one. The first guess is one row a line.
                .frame(height: short ? min(maxHeight, contentHeight?.rounded(.up) ?? 14 * CGFloat(lines.rows.count)) : maxHeight)
                .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
                .onAppear {
                    change = lines.initialChange
                    if lines.initialRow > 3 {
                        reader.scrollTo(lines.initialRow - 3, anchor: .topLeading)
                    }
                }
            }
        }
    }

    /// A lazy stack only estimates its height. Few lines are laid out in full, so the box fits
    /// them exactly; more than this always fill it.
    private var short: Bool { lines.rows.count <= 100 }

    private var rows: some View {
        ForEach(lines.rows.indices, id: \.self) { i in line(lines.rows[i]).id(i) }
    }

    private func move(_ index: Int, in reader: ScrollViewProxy) {
        guard lines.changeStarts.indices.contains(index) else { return }
        change = index
        reader.scrollTo(max(0, lines.changeStarts[index] - 3), anchor: .topLeading)
    }

    private func line(_ row: ReviewLines.Row) -> some View {
        let text = String(row.text)
        let prefix = row.kind == .added ? "Added " : row.kind == .removed ? "Removed " : ""
        return HStack(spacing: 6) {
            Text(row.mark).frame(width: 10)
            Text(verbatim: text.isEmpty ? " " : text)
            if let ending = row.ending { Text(ending).foregroundStyle(.secondary) }
        }
        .font(.system(.caption, design: .monospaced))
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(row.kind == .added ? Color.green.opacity(0.16) : row.kind == .removed ? Color.red.opacity(0.16) : .clear)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(prefix + (text.isEmpty ? "blank line" : text) + (row.ending.map { ", " + $0 } ?? ""))
    }
}

struct TaskCard: View {
    @Environment(AppModel.self) private var model
    let task: TaskRecord
    @State private var expanded = false
    @State private var pendingRetry: RepeatRequest?

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 4) {
                LabeledContent("Owner", value: model.agent(task.ownerAgentID)?.name ?? "Removed agent")
                LabeledContent("Turns", value: "\(task.turnsUsed) of \(task.budget.maxTurns)")
                LabeledContent("Tokens", value: "\(task.tokensUsed.formatted()) of \(task.budget.maxTokens.formatted())")
                LabeledContent("Time limit", value: Duration.seconds(task.budget.deadlineSeconds).formatted(.units(allowed: [.minutes, .seconds])))
                if let reason = task.failureReason { Text(reason).foregroundStyle(.dangerInk).font(.caption) }
                HStack {
                    if model.onOtherVersion(task) { OpenTaskVersionButton(task: task) }
                    else if task.state == .paused { Button("Resume") { model.resume(task) } }
                    else if task.state.isTerminal { RepeatRequestButton(request: .retry(task), pending: $pendingRetry) }
                    if !task.state.isTerminal { Button("Stop") { model.stop(task) } }
                }
                .controlSize(.small)
            }
            .font(.caption)
            .padding(.top, 4)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                TaskStateLabel(state: task.state)
                Text(task.objective).lineLimit(2).font(.callout)
            }
        }
        .confirmGrokBotRepeat($pendingRetry, model: model)
    }
}

struct ArtifactsSection: View {
    @Environment(AppModel.self) private var model
    let room: Room

    var body: some View {
        // One row per file (the newest change first); each row keeps every approved change.
        let files = ChangedFiles.summarize(model.approvals.filter { $0.roomID == room.id })
        InspectorSection("Changed files", systemImage: "doc.on.doc") {
            if files.isEmpty {
                Text("Files agents change with your approval appear here.").foregroundStyle(.hintInk).font(.callout)
            }
            ForEach(files) { file in ChangedFileRow(file: file) }
        }
    }
}

struct ChangedFileRow: View {
    @Environment(AppModel.self) private var model
    let file: ChangedFile
    @State private var expanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(file.changes) { change in
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(change.created ? "Created" : "Changed") by \(model.agent(change.agentID)?.name ?? "an agent"), \(change.at.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                        if let task = model.roomTasks.first(where: { $0.id == change.taskID }) ?? model.allTasks.first(where: { $0.id == change.taskID }) {
                            Text(task.objective).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: file.path)])
                }
                .controlSize(.small)
            }
            .padding(.top, 2)
        } label: {
            HStack(spacing: 6) {
                Label(file.name, systemImage: file.latest.created ? "doc.badge.plus" : "doc")
                    .lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 4)
                if file.changes.count > 1 {
                    Text("\(file.changes.count) changes").font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
            }
            .help(file.path)
            .accessibilityElement(children: .combine)
        }
    }
}

struct PermissionsSection: View {
    @Environment(AppModel.self) private var model
    let room: Room

    var body: some View {
        InspectorSection("Permissions", systemImage: "lock.shield") {
            if let workspace = model.workspaces.first(where: { $0.id == room.workspaceID }) {
                Label(workspace.rootPath, systemImage: "folder").font(.caption).lineLimit(2).truncationMode(.middle)
            }
            Text("\(PermissionSettings.fileEditScope) Most agents can't run commands unless you allow them. \(AgentKind.hermes.commandRule)")
                .font(.caption).foregroundStyle(.hintInk)
            SettingsLink { Text("Agent Permissions…") }.controlSize(.small)
        }
    }
}

/// Top-of-room banner announcing overlapping agent edits or offering surgical Undo right after resolution.
struct ConflictBanner: View {
    @Environment(AppModel.self) private var model
    let room: Room

    var body: some View {
        if let conflict = model.editConflicts.first(where: { $0.roomID == room.id }) {
            HStack(spacing: 10) {
                Image(systemName: "arrow.triangle.merge").foregroundStyle(.orange).accessibilityHidden(true)
                Text(conflict.accessibilitySummary).font(.callout).lineLimit(2)
                Spacer()
                Button("Resolve…") { model.resolvingConflict = conflict }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                    .accessibilityLabel("Resolve conflict between \(conflict.firstLabel) and \(conflict.secondLabel)")
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(.bar)
            .overlay(alignment: .bottom) { Divider() }
            .accessibilityElement(children: .contain)
        } else if let resolved = model.lastConflictResolution, resolved.roomID == room.id, resolved.id != model.dismissedConflictUndo {
            // No ⌘Z: it belongs to the text being written.
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityHidden(true)
                Text(verbatim: resolved.outcomeSummary)
                    .font(.callout).lineLimit(2)
                    .help(resolved.contributors)
                Spacer()
                Button("Undo") { model.undoLastConflictResolution() }
                    .controlSize(.small)
                    .accessibilityLabel("Undo conflict resolution in \(resolved.fileName)")
                    .accessibilityHint("Reverts the resolved conflict while preserving unrelated edits")
                Button { model.dismissedConflictUndo = resolved.id } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
                    .help("Close this message. Undo stays in the inspector.")
                    .accessibilityLabel("Dismiss")
                    .accessibilityHint("Undo stays in the inspector")
            }
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(.bar)
            .overlay(alignment: .bottom) { Divider() }
            .accessibilityElement(children: .contain)
        }
    }
}

/// Keyboard-driven, VoiceOver-attributed sheet for resolving overlapping edits from two agents.
struct ConflictResolutionSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let conflict: EditConflict
    var gate: ApprovalGate?

    /// Each choice answers both agents' requests.
    private func resolve(_ choice: EditConflictResolution) {
        guard gate?.takesClick() ?? true else { return }
        model.resolveConflict(conflict, choice: choice)
        dismiss()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Label("Resolve Overlapping Edit", systemImage: "arrow.triangle.merge")
                    .font(.title3.weight(.semibold))
                Text(conflict.accessibilitySummary)
                    .font(.callout)
                    .foregroundStyle(.hintInk)
                Text("Non-overlapping edits from both agents and any unrelated edits on disk are preserved.")
                    .font(.caption)
                    .foregroundStyle(.hintInk)
            }
            .accessibilityElement(children: .combine)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    authorSection(candidate: conflict.first, name: conflict.firstLabel, shortcutLabel: "⌘1")
                    authorSection(candidate: conflict.second, name: conflict.secondLabel, shortcutLabel: "⌘2")
                }
            }

            HStack(spacing: 8) {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Keep Both") { resolve(.keepBoth) }
                    .keyboardShortcut("3", modifiers: .command)
                    .help("Keep both agents' changes in order (⌘3)")
                    .accessibilityLabel(conflict.sameAuthorNames ? "Keep both edits by \(conflict.first.agentName)"
                                         : "Keep both \(conflict.first.agentName) and \(conflict.second.agentName)")
                Button("Keep \(conflict.secondLabel)") { resolve(.keepSecond) }
                    .keyboardShortcut("2", modifiers: .command)
                    .help("Keep the second edit by \(conflict.second.agentName) for the conflicting lines (⌘2)")
                Button("Keep \(conflict.firstLabel)") { resolve(.keepFirst) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut("1", modifiers: .command)
                    .help("Keep the first edit by \(conflict.first.agentName) for the conflicting lines (⌘1)")
            }
        }
        .padding(20)
        .frame(width: 720, height: model.sheetHeight(620))
        .onAppear { gate?.hold() }
        .onDisappear { gate?.hold() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Conflict resolution for \(conflict.fileName) between \(conflict.firstLabel) and \(conflict.secondLabel)")
    }

    @ViewBuilder
    private func authorSection(candidate: EditConflict.Candidate, name: String, shortcutLabel: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                if let agent = model.agent(candidate.agentID) { AgentAvatar(agent, size: 18) }
                Text(name).font(.headline)
                Text("Lines \(candidate.changedLineRange.lowerBound)–\(candidate.changedLineRange.upperBound)")
                    .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                Spacer()
                Text(shortcutLabel).font(.caption).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(name), lines \(candidate.changedLineRange.lowerBound) to \(candidate.changedLineRange.upperBound)")
            DiffView(diff: candidate.diff, maxHeight: 200, focusLine: conflict.overlappingLines.lowerBound)
                .accessibilityLabel("Diff from \(name) for \(conflict.fileName)")
        }
        .padding(10)
        .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
    }
}
