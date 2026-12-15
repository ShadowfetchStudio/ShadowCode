import ShadowCodeKit
import SwiftUI

/// Right pane: plan, approval requests, tasks, artifacts and what agents may do.
struct InspectorView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let room = model.currentRoom {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    let waiting = model.pendingApprovals.filter { $0.roomID == room.id }
                    if !waiting.isEmpty {
                        InspectorSection("Approval needed", systemImage: "hand.raised") {
                            ForEach(waiting) { ApprovalCard(approval: $0) }
                        }
                    }
                    PlanSection(room: room)
                    InspectorSection("Tasks", systemImage: "checklist") {
                        if model.roomTasks.isEmpty {
                            Text("No tasks yet. Each message to an agent becomes a task.").foregroundStyle(.secondary).font(.callout)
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
                                   description: Text("Plans, approvals and changes for a room appear here."))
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
            Label(title, systemImage: systemImage).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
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
                        Label { Text(agent.name).font(.caption.weight(.semibold)) } icon: { AgentAvatar(agent.kind, size: 14) }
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

/// The approval card: who asks, what exactly will happen (diff or command), and two
/// clear buttons. Approve: ⌘Y. Deny: ⌘N is taken by New Room, so Deny is ⌘⌫.
struct ApprovalCard: View {
    @Environment(AppModel.self) private var model
    let approval: ApprovalRequest

    var outside: Bool { approval.diffs.contains { !$0.insideWorkspace } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                if let agent = model.agent(approval.agentID) { AgentAvatar(agent.kind, size: 22) }
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(model.agent(approval.agentID)?.name ?? "An agent") wants to \(approval.kind.label.lowercased())")
                        .font(.headline)
                    Text(approval.title).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            ForEach(Array(approval.diffs.enumerated()), id: \.offset) { _, diff in DiffView(diff: diff) }
            if !approval.detail.isEmpty {
                Text(approval.detail)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
            }
            if outside {
                Label("This change is outside the project folder, so it can only be denied.", systemImage: "exclamationmark.shield")
                    .font(.callout).foregroundStyle(.orange)
            }
            HStack {
                Button("Deny", role: .destructive) { model.decide(approval, allow: false) }
                    .keyboardShortcut(.delete, modifiers: .command)
                    .help("Deny (⌘⌫)")
                Spacer()
                Button("Approve") { model.decide(approval, allow: true) }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut("y", modifiers: .command)
                    .disabled(outside)
                    .help("Approve this one action (⌘Y)")
            }
            Text("Approving allows this one action only.").font(.caption2).foregroundStyle(.secondary)
        }
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.orange.opacity(0.6), lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Approval request")
    }
}

/// A native line diff: removed lines on a red tint with "−", added on green with "+".
struct DiffView: View {
    let diff: FileDiff

    var lines: [(String, String)] {
        let old = diff.oldText.map { $0.components(separatedBy: "\n") } ?? []
        let new = diff.newText.components(separatedBy: "\n")
        let changes = new.difference(from: old)
        var removed = Set<Int>(), inserted = Set<Int>()
        for change in changes {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }
        var result: [(String, String)] = []
        var o = 0, n = 0
        while o < old.count || n < new.count {
            if o < old.count, removed.contains(o) { result.append(("−", old[o])); o += 1 }
            else if n < new.count, inserted.contains(n) { result.append(("+", new[n])); n += 1 }
            else { if n < new.count { result.append((" ", new[n])) }; o += 1; n += 1 }
        }
        return Array(result.prefix(400))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label(URL(fileURLWithPath: diff.path).lastPathComponent + (diff.oldText == nil ? " (new file)" : ""), systemImage: "doc.text")
                .font(.caption.weight(.semibold))
                .help(diff.path)
                .padding(.bottom, 4)
            ScrollView([.horizontal, .vertical]) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        HStack(spacing: 6) {
                            Text(line.0).frame(width: 10)
                            Text(line.1.isEmpty ? " " : line.1)
                        }
                        .font(.system(.caption, design: .monospaced))
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(line.0 == "+" ? Color.green.opacity(0.16) : line.0 == "−" ? Color.red.opacity(0.16) : .clear)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel((line.0 == "+" ? "Added: " : line.0 == "−" ? "Removed: " : "") + line.1)
                    }
                }
            }
            // Short diffs would otherwise be centred in the two-way scroll view.
            .defaultScrollAnchor(.topLeading)
            .frame(maxHeight: 220)
            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
        }
    }
}

struct TaskCard: View {
    @Environment(AppModel.self) private var model
    let task: TaskRecord
    @State private var expanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 4) {
                LabeledContent("Owner", value: model.agent(task.ownerAgentID)?.name ?? "Removed agent")
                LabeledContent("Turns", value: "\(task.turnsUsed) of \(task.budget.maxTurns)")
                LabeledContent("Tokens", value: "\(task.tokensUsed.formatted()) of \(task.budget.maxTokens.formatted())")
                LabeledContent("Time limit", value: Duration.seconds(task.budget.deadlineSeconds).formatted(.units(allowed: [.minutes, .seconds])))
                if let reason = task.failureReason { Text(reason).foregroundStyle(.red).font(.caption) }
                HStack {
                    if task.state == .paused { Button("Resume") { model.resume(task) } }
                    if !task.state.isTerminal { Button("Stop") { model.stop(task) } }
                    if task.state.isTerminal { Button("Retry") { model.retry(task) } }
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
                Text("Files agents change with your approval appear here.").foregroundStyle(.secondary).font(.callout)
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
            Text("Agents ask before changing any file, and changes outside the project folder are always refused. Hermes can read and search the project; commands, web and other tools stay off unless you allow commands in Settings › Permissions.")
                .font(.caption).foregroundStyle(.secondary)
            SettingsLink { Text("Agent Permissions…") }.controlSize(.small)
        }
    }
}
