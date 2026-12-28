import AppKit
import Foundation
import Observation
import ShadowCodeKit

/// The guided "Connect T3 Code" sheet, one step at a time.
public enum ConnectStep: Equatable {
    case address
    /// Discovering and registering with T3 Code.
    case starting
    /// T3 Code's sign-in page is open in the browser.
    case waitingForApproval(URL)
    case result(BridgeCheck)
    case chooseProjects
}

/// Mission Control's filter (by phase, never by colour alone).
public enum MissionFilter: String, CaseIterable, Identifiable {
    case all = "All", needsInput = "Needs Input", working = "Working", failed = "Failed", done = "Done"
    public var id: String { rawValue }

    func includes(_ phase: T3ThreadPhase) -> Bool {
        switch self {
        case .all: true
        case .needsInput: phase == .needsInput
        case .working: phase == .working
        case .failed: phase == .failed
        case .done: phase == .done || phase == .stopped
        }
    }
}

/// Main-actor view model for ShadowBridge: mirrors the bridge's snapshot and runs the
/// connect sheet. All work happens in `ShadowBridge`; this only shows it.
@MainActor @Observable
public final class BridgeModel {
    public var snapshot = BridgeSnapshot()
    private(set) var disconnecting = false
    private(set) var disconnectResult: BridgeCleanup?
    public var showConnect = false
    public var step: ConnectStep = .address
    public var address = ""
    public var error: UserFacingError?
    /// Projects ticked in the "choose projects" step.
    public var chosenProjects: Set<String> = []
    public var filter: MissionFilter = .all
    public var selectedThreadID: String?
    public var detail: T3ThreadDetail?
    public var detailError: String?
    public var detailLoading = false
    public var threadEvents: [T3Milestone] = []

    private let bridge: ShadowBridge
    private let store: Store
    private var listener: Task<Void, Never>?
    private var signIn: Task<Void, Never>?
    private var detailTask: Task<Void, Never>?
    /// Called once the connect sheet finishes (the app selects Mission Control).
    public var onConnected: (() -> Void)?
    /// Tells VoiceOver how a step ended (the app's announcer).
    @ObservationIgnored var announce: (String) -> Void = { _ in }
    /// Opens T3 Code's sign-in page. Tests replace it so no real browser opens.
    public var openURL: (URL) -> Void = { url in
        // The sign-in URL contains private authorization parameters.
        guard ProcessInfo.processInfo.environment["SHADOWCODE_NO_BROWSER"] == nil else {
            FileHandle.standardError.write(Data("ShadowBridge: browser disabled\n".utf8))
            return
        }
        NSWorkspace.shared.open(url)
    }

    public init(bridge: ShadowBridge, store: Store) {
        self.bridge = bridge
        self.store = store
    }

    public func start() async {
        guard listener == nil else { return }
        let updates = await bridge.updates()
        listener = Task { [weak self] in
            for await snapshot in updates { self?.apply(snapshot) }
        }
    }

    func apply(_ new: BridgeSnapshot) {
        let previous = selectedThread
        let sessionChanged = snapshot.connection?.connectedAt != new.connection?.connectedAt
        snapshot = new
        if new.connection != nil { disconnectResult = nil }
        if let pending = new.pendingCleanup { disconnectResult = pending }
        guard let id = selectedThreadID else { return }
        guard !sessionChanged, let current = selectedThread,
              new.connection?.projectScope.contains(current.projectID) == true else {
            select(nil)
            return
        }
        if current != previous { loadDetail(id) }
    }

    public var isConnected: Bool { snapshot.isConnected }

    /// Threads in the shared projects that pass the filter, grouped by project.
    public var groups: [(project: T3Project, threads: [T3Thread])] {
        let visible = snapshot.threads.filter { filter.includes($0.phase) }
        let groups = snapshot.scopedProjects.compactMap { project -> (project: T3Project, threads: [T3Thread])? in
            let threads = visible.filter { $0.projectID == project.id }
            return threads.isEmpty && filter != .all ? nil : (project, threads)
        }
        // The project with the most urgent thread first (needs input, then working, then failed).
        let urgency = { (threads: [T3Thread]) in threads.map(\.phase.rank).min() ?? Int.max }
        return groups.enumerated()
            .sorted { (urgency($0.element.threads), $0.offset) < (urgency($1.element.threads), $1.offset) }
            .map(\.element)
    }

    public func count(_ filter: MissionFilter) -> Int { snapshot.threads.filter { filter.includes($0.phase) }.count }

    /// Which provider and model each thread runs on, with how many threads use it.
    public var modelAssignments: [(name: String, threads: Int, working: Int)] {
        Dictionary(grouping: snapshot.threads, by: \.modelAssignment)
            .map { (name: $0.key.isEmpty ? "Unknown" : $0.key, threads: $0.value.count, working: $0.value.filter { $0.phase == .working }.count) }
            .sorted { ($0.working, $0.threads, $1.name) > ($1.working, $1.threads, $0.name) }
    }

    public var selectedThread: T3Thread? { snapshot.threads.first { $0.id == selectedThreadID } }

    // MARK: Connect sheet

    public func openConnect() {
        step = snapshot.link == .choosingProjects ? .chooseProjects : .address
        if let url = snapshot.connection?.mcpURL { address = url.absoluteString }
        chosenProjects = Set(snapshot.connection?.projectScope ?? [])
        error = nil
        showConnect = true
    }

    public func chooseProjects() {
        chosenProjects = Set(snapshot.connection?.projectScope ?? [])
        step = .chooseProjects
        error = nil
        showConnect = true
    }

    public func beginSignIn() {
        error = nil
        step = .starting
        signIn?.cancel()
        signIn = Task {
            do {
                let url = try await bridge.beginSignIn(address: address)
                try Task.checkCancellation()
                step = .waitingForApproval(url)
                openInBrowser(url)
                let check = try await bridge.finishSignIn()
                try Task.checkCancellation()
                step = .result(check)
                announce(BridgeText.result(check))
                chosenProjects.removeAll()
            } catch is CancellationError {
                if !Task.isCancelled { step = .address }
            } catch {
                guard !Task.isCancelled else { return }
                let failure = UserFacingError(error)
                self.error = failure
                step = .address
                if !Task.isCancelled { announce(failure.spoken) }
            }
        }
    }

    public func openInBrowser(_ url: URL) { openURL(url) }

    public func cancelSignIn() {
        signIn?.cancel()
        signIn = nil
        Task { await bridge.cancelSignIn() }
        step = .address
    }

    public func closeConnect() {
        if case .waitingForApproval = step { cancelSignIn() }
        if case .starting = step { cancelSignIn() }
        showConnect = false
    }

    public func saveScope() {
        let ids = snapshot.availableProjects.map(\.id).filter(chosenProjects.contains)
        Task {
            do {
                try await bridge.setScope(ids)
                showConnect = false
                onConnected?()
            } catch {
                let failure = UserFacingError(error)
                self.error = failure
                announce(failure.spoken)
            }
        }
    }

    func reloadSavedConnection() {
        Task { await bridge.start() }
    }

    func retryPreviousCleanup() {
        Task {
            await bridge.retryPreviousCleanup()
            let current = await bridge.current()
            guard let connection = current.connection else { return }
            announce(connection.needsPreviousCleanup ? BridgeText.previousCleanup : "Previous sign-in cleanup complete.")
        }
    }

    public func disconnect() {
        guard !disconnecting else { return }
        disconnecting = true
        Task {
            defer { disconnecting = false }
            guard let result = await bridge.disconnect() else { return }
            disconnectResult = result
            announce(result.message)
        }
    }

    public func refresh() {
        Task { await bridge.refreshNow() }
    }

    public func setFocused(_ focused: Bool) {
        Task { await bridge.setFocused(focused) }
    }

    // MARK: Detail

    public func select(_ id: String?) {
        detailTask?.cancel()
        detailTask = nil
        detailLoading = false
        selectedThreadID = id
        detail = nil
        detailError = nil
        threadEvents = []
        if let id { loadDetail(id) }
    }

    func loadDetail(_ id: String) {
        detailTask?.cancel()
        detailLoading = true
        detailTask = Task {
            do {
                let loaded = try await bridge.threadDetail(id)
                let events = (try? await store.bridgeEvents(threadID: id, projectID: loaded.thread.projectID, limit: 30)) ?? []
                guard selectedThreadID == id, selectedThread?.projectID == loaded.thread.projectID, !Task.isCancelled else { return }
                detail = loaded
                threadEvents = events
                detailError = nil
            } catch {
                guard selectedThreadID == id, !Task.isCancelled else { return }
                detailError = error.localizedDescription
            }
            detailLoading = false
        }
    }

    public func copyThreadID(_ id: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(id, forType: .string)
    }

    /// T3 Code's own link to the thread (it opens in T3 Code's web app).
    public func openThreadLink(_ thread: T3Thread) {
        guard let link = thread.link, let url = URL(string: link), url.scheme == "https" else { return }
        openInBrowser(url)
    }

    public static var t3Installed: Bool { NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.t3tools.t3code") != nil }

    public func openT3Code() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.t3tools.t3code") else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}

/// Plain-language descriptions for the views (kept here so they can be tested).
public enum BridgeText {
    static let previousCleanup = "Local cleanup for a previous sign-in is incomplete. Check Keychain access and local storage, then retry. This keeps your current connection."
    static let signInStorage = "Your sign-in is saved in Keychain. T3 Code sets when it expires, and you can revoke it there at any time."
    static let reconnect = "Reconnect to see threads in Mission Control. T3 Code sets when sign-ins expire and can revoke access earlier."

    /// The connection test's result as VoiceOver says it: the step that failed, not only that one did.
    static func result(_ check: BridgeCheck) -> String {
        guard !check.passed else { return "Connection test passed." }
        let failed = check.steps.first { !$0.passed }.map { " \($0.name): \($0.detail)" } ?? ""
        return "Connection test failed." + failed
    }

    public static func status(_ snapshot: BridgeSnapshot, now: Date = .now) -> String {
        guard let connection = snapshot.connection else { return "Not connected" }
        if connection.expiresAt <= now { return "Sign-in ended · reconnect to continue" }
        let server = "\(connection.serverName) \(connection.serverVersion) at \(connection.host)"
        switch snapshot.link {
        case .live: return "Live · \(server)"
        case .polling: return "Connected · \(server) · no live events, checked on a timer"
        case .reconnecting(_, let retryAt, _):
            let seconds = max(0, Int(retryAt.timeIntervalSince(now).rounded()))
            return "Can't reach T3 Code · trying again in \(seconds) s"
        case .expired: return "Sign-in ended · reconnect to continue"
        case .keychainUnavailable: return snapshot.link.label
        case .choosingProjects: return "Connected · choose projects to share"
        case .connecting: return "Connecting to \(server)…"
        case .notConnected: return "Not connected"
        }
    }

    public static func expiry(_ connection: BridgeConnection, now: Date = .now) -> String {
        let days = Int((connection.expiresAt.timeIntervalSince(now) / 86_400).rounded(.down))
        if connection.expiresAt <= now { return "Sign-in ended" }
        if days < 1 { return "Sign-in ends \(connection.expiresAt.formatted(date: .abbreviated, time: .shortened))" }
        return "Sign-in ends in \(days) day\(days == 1 ? "" : "s") (\(connection.expiresAt.formatted(date: .abbreviated, time: .omitted)))"
    }

    public static func runtimeMode(_ raw: String) -> String {
        switch raw {
        case "approval-required": "Supervised"
        case "auto-accept-edits": "Auto-accept edits"
        case "auto": "Auto"
        case "full-access": "Full access"
        default: raw.isEmpty ? "—" : raw
        }
    }

    /// The thread's completion evidence as T3 Code reported it, never more.
    public static func evidence(_ thread: T3Thread, runs: [T3Run], events: [T3Milestone]) -> [String] {
        var lines: [String] = []
        if [.needsInput, .working, .idle].contains(thread.phase) { lines.append("Not finished yet.") }
        if let settled = events.first(where: { $0.type == "thread.run_settled" }) {
            lines.append("Run \(settled.outcome ?? "ended") at \(settled.occurredAt.formatted(date: .omitted, time: .standard)) (T3 Code event)")
        } else if let run = runs.first, let done = run.completedAt {
            lines.append("Run \(run.status.raw) at \(done.formatted(date: .omitted, time: .standard))")
        }
        if !thread.pullRequests.isEmpty {
            lines += thread.pullRequests.map { "Pull request \($0.state ?? "linked"): \($0.url)" }
        }
        if let branch = thread.branch { lines.append("Branch \(branch)\(thread.worktreePath.map { " in worktree \($0)" } ?? "")") }
        return lines
    }
}
