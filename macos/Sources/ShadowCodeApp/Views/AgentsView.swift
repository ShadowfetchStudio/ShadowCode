import ShadowCodeKit
import SwiftUI

struct AgentsView: View {
    @Environment(AppModel.self) private var model
    @State private var detections: [AgentKind: Detection] = [:]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if !model.agents.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Connected").font(.title3.weight(.semibold))
                        ForEach(model.agents) { agent in ConnectedAgentRow(agent: agent) }
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("Available agents").font(.title3.weight(.semibold))
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                        ForEach(AgentKind.allCases) { kind in
                            AgentGalleryCard(kind: kind, detection: detections[kind]) {
                                model.showAddAgent = true
                            }
                        }
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 900, alignment: .leading)
        }
        .navigationTitle("Agents")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { model.showAddAgent = true } label: { Label("Add Agent", systemImage: "plus") }
                    .help("Add Agent (⇧⌘A)")
            }
        }
        .task {
            for kind in AgentKind.allCases { detections[kind] = await model.coordinator.detect(kind) }
        }
    }
}

struct ConnectedAgentRow: View {
    @Environment(AppModel.self) private var model
    let agent: AgentRecord
    @State private var confirmRemove = false

    var body: some View {
        HStack(spacing: 12) {
            AgentAvatar(agent.kind, size: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(agent.name).font(.headline)
                Text(agent.lastCheckSummary).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                if let date = agent.lastCheckAt {
                    Text("Checked \(date.formatted(.relative(presentation: .named)))").font(.caption).foregroundStyle(.tertiary)
                }
            }
            Spacer()
            Label(agent.state == .connected ? "Connected" : "Needs attention",
                  systemImage: agent.state == .connected ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(agent.state == .connected ? .green : .orange)
                .font(.callout)
            Button("Remove…", role: .destructive) { confirmRemove = true }
        }
        .padding(12)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .confirmationDialog("Remove \(agent.name)?", isPresented: $confirmRemove) {
            Button("Remove", role: .destructive) { model.removeAgent(agent) }
        } message: {
            Text("It leaves every room and its gateway key is revoked. Messages it wrote stay.")
        }
    }
}

struct AgentGalleryCard: View {
    let kind: AgentKind
    let detection: Detection?
    let action: () -> Void

    var status: (String, String) {
        switch detection?.state {
        case .ready: ("Found on this Mac", "checkmark.circle")
        case .unsupported: (kind == .dot ? "Not available yet" : "Found, not connectable yet", "info.circle")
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
                    Label(status.0, systemImage: status.1).font(.caption).foregroundStyle(.secondary)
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
