import ShadowCodeKit
import SwiftUI

/// Grok Bot setup: three guided steps in Grok Bot, then a real round trip (GROKBOT_SPEC).
struct GrokBotSetupView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Bindable var setup: GrokBotSetupModel

    private var testNotice: String {
        isFailed
            ? "The previous run may still finish. Testing again sends another remote request to your Grok Bot routine and may count toward your plan."
            : "Each test sends a remote request to your Grok Bot routine and may count toward your plan."
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                AgentAvatar(.grokBot, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Connect Grok Bot").font(.title2.weight(.semibold))
                    Text("Your Grok app runs a routine for ShadowCode and saves the result on this Mac.")
                        .font(.callout).foregroundStyle(.hintInk)
                }
                Spacer()
            }
            .padding(.horizontal, 24).padding(.vertical, 14)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !setup.appInstalled {
                        Label("Grok Bot isn't installed on this Mac. Install it from xAI and sign in first.", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.warningInk)
                    }
                    step(1, "In Grok Bot, ask for a routine") {
                        Text(GrokBotAdapter.routineRequest)
                            .font(.callout)
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        HStack {
                            Button("Copy Request") { setup.copyRoutineRequest() }
                            Button("Open Grok Bot") { setup.openGrokBot() }.disabled(!setup.appInstalled)
                        }
                    }
                    step(2, "Paste the routine's webhook address and key") {
                        Form {
                            TextField("Webhook URL", text: $setup.webhook, prompt: Text("https://…"))
                                .textContentType(.URL)
                            SecureField("Key", text: $setup.key, prompt: Text("Shown once by Grok Bot"))
                        }
                        .formStyle(.columns)
                        .disabled(setup.state == .testing)
                        Text("The key is kept in your Keychain and never shown again.").font(.caption).foregroundStyle(.hintInk)
                    }
                    step(3, "Let Grok Bot save results on this Mac") {
                        Text("In Grok Bot, open Settings › Computer › Your computer and choose **Ask every time**. Grok Bot will ask you before it saves anything.")
                            .font(.callout)
                        Text("Results arrive in \(GrokBotAdapter.dropRoot(home: app.coordinator.home).path).")
                            .font(.caption).foregroundStyle(.hintInk).textSelection(.enabled)
                    }
                    status
                }
                .padding(24)
            }
            Divider()
            HStack(spacing: 16) {
                Button(isConnected ? "Done" : "Cancel") { close() }
                    .keyboardShortcut(.cancelAction)
                if !isConnected && setup.state != .testing {
                    Text(testNotice)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .layoutPriority(-1)
                } else {
                    Spacer()
                }
                if setup.state == .testing {
                    Button("Stop Waiting") { setup.stopTest() }
                } else if !isConnected {
                    Button(isFailed ? "Test Again" : "Test Connection") { setup.startTest() }
                        .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                        .disabled(!setup.canTest || !setup.appInstalled)
                        .help(testNotice)
                        .accessibilityHint(testNotice)
                }
            }
            .padding(.horizontal, 24).padding(.vertical, 12)
        }
        .frame(width: 620, height: app.sheetHeight(640))
        .task { await setup.refresh() }
    }

    var isConnected: Bool { if case .connected = setup.state { true } else { false } }
    var isFailed: Bool { if case .failed = setup.state { true } else { false } }

    func close() {
        Task {
            await setup.discardIfUnconnected()
            dismiss()
        }
    }

    @ViewBuilder var status: some View {
        switch setup.state {
        case .editing:
            EmptyView()
        case .testing:
            HStack(alignment: .top, spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Sent a test task to your routine. Waiting for Grok Bot's result… Approve the run in Grok Bot if it asks.")
            }
            .accessibilityElement(children: .combine)
        case .connected(let detail):
            Label { Text("Connected. \(detail)") } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
        case .failed(let text):
            Label { Text(text).textSelection(.enabled) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
        }
    }

    func step(_ number: Int, _ title: String, @ViewBuilder content: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.headline).monospacedDigit()
                .frame(width: 24, height: 24)
                .background(Circle().fill(.quaternary))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.headline)
                content()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Step \(number): \(title)")
    }
}
