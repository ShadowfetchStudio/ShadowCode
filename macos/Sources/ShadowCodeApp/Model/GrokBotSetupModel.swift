import AppKit
import Observation
import ShadowCodeKit

/// Grok Bot setup (GROKBOT_SPEC): three guided steps in Grok Bot, then a real round trip.
/// The person pastes the webhook URL and key; the key goes straight to the Keychain and is
/// never shown again. Connected only when the test result file comes back with the right
/// task ID and nonce.
@MainActor @Observable
public final class GrokBotSetupModel {
    public enum State: Equatable {
        case editing
        case testing
        case connected(String)
        case failed(String)
    }

    let app: AppModel
    /// Called after a successful connection, with the new agent's ID.
    let onConnected: (String) -> Void
    public let agentID = newID()
    public var webhook = ""
    public var key = ""
    public private(set) var state = State.editing
    public private(set) var appInstalled = true
    private var test: Task<Void, Never>?
    private var retired = false

    init(app: AppModel, onConnected: @escaping (String) -> Void = { _ in }) {
        self.app = app
        self.onConnected = onConnected
    }

    public var canTest: Bool {
        !retired && state != .testing && !webhook.trimmingCharacters(in: .whitespaces).isEmpty && !key.trimmingCharacters(in: .whitespaces).isEmpty
    }

    public func refresh() async {
        appInstalled = await app.coordinator.detect(.grokBot).state == .ready
    }

    public func copyRoutineRequest() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(GrokBotAdapter.routineRequest, forType: .string)
    }

    /// Opens Grok Bot itself (a click by the person); nothing is sent to it.
    public func openGrokBot() {
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: GrokBotAdapter.appPath), configuration: .init())
    }

    public func startTest() {
        guard canTest else { return }
        state = .testing
        test = Task { await runTest() }
    }

    /// How a test ended: shown on the sheet and spoken once.
    private func finish(_ result: State) {
        state = result
        switch result {
        case .connected(let detail): app.announcer.announceResult("Connected. \(detail)")
        case .failed(let text): app.announcer.announceResult(text)
        case .editing, .testing: break
        }
    }

    func runTest() async {
        guard !retired, !Task.isCancelled else { return }
        let coordinator = app.coordinator
        do {
            try await coordinator.saveGrokBotRoutine(agentID: agentID, webhook: webhook, key: key)
        } catch {
            guard !Task.isCancelled else { return }
            finish(.failed(error.localizedDescription))
            return
        }
        guard !Task.isCancelled else { return }
        let detection = await coordinator.detect(.grokBot)
        guard !Task.isCancelled else { return }
        guard let executable = detection.executable else {
            finish(.failed("Grok Bot isn't installed on this Mac. Install it, sign in, then test again."))
            return
        }
        let check = await coordinator.checkConnection(kind: .grokBot, executable: executable, modelID: nil, agentID: agentID)
        guard !Task.isCancelled else { return }
        guard check.outcome == .passed else {
            finish(.failed(check.summary))
            return
        }
        do {
            let record = try await coordinator.connect(kind: .grokBot, name: "Grok Bot", executable: executable, modelID: nil,
                                                       agentID: agentID, check: check)
            guard !Task.isCancelled else { return }
            try await app.reloadAgents()
            guard !Task.isCancelled else { return }
            key = ""  // Kept only in the Keychain from here on.
            finish(.connected("Grok Bot ran your routine and its result came back to this Mac."))
            onConnected(record.id)
        } catch {
            guard !Task.isCancelled else { return }
            finish(.failed(error.localizedDescription))
        }
    }

    /// Stops waiting for the test result. Grok Bot may still finish the run in its own app.
    public func stopTest() {
        test?.cancel()
        test = nil
        finish(.failed("Stopped waiting. Grok Bot may still finish that run in its own app; test again when you're ready."))
    }

    func retire() {
        retired = true
        test?.cancel()
        key = ""
        webhook = ""
    }

    /// Closing without a connection forgets the pasted address and key.
    public func discardIfUnconnected() async {
        retire()
        await test?.value
        test = nil
        if case .connected = state { return }
        await app.coordinator.discardGrokBotRoutine(agentID: agentID)
    }
}
