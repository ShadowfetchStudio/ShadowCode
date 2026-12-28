import AppKit
import Foundation
import Observation
import ShadowCodeKit

extension AgentLocator {
    /// The adapter is authoritative for every connectable agent. Only look
    /// for the remaining commands on disk, off the main actor.
    func locateWithoutAdapters(_ entries: [DirectoryEntry]) async -> [String: URL] {
        let others = entries.filter { $0.support.kind == nil && !$0.commands.isEmpty }
        guard !others.isEmpty else { return [:] }
        return await Task.detached(priority: .utility) { locateAll(others) }.value
    }
}

/// First-launch setup (ONBOARDING_SPEC, owner 2026-12-15): Welcome, Choose your agents,
/// Local model, Connect, Your first room. One screen per step, no Terminal, Skip everywhere.
///
/// The spec lists "set up each choice" before "local model"; here the model comes first
/// because agents that think with the local model can only answer the connection check once
/// a model exists, and an agent is shown as Connected only after a real reply (D32). The
/// model step is left out when no chosen agent needs it or a model is already installed.
@MainActor @Observable
public final class OnboardingModel {
    public enum Step: Int, CaseIterable, Sendable {
        case welcome, choose, model, connect, room
        public var title: String {
            switch self {
            case .welcome: "Welcome"
            case .choose: "Choose Your Agents"
            case .model: "Local Model"
            case .connect: "Connect"
            case .room: "Your First Room"
            }
        }
    }

    public enum SetupState: Equatable, Sendable {
        case waiting
        case checking(String)
        case connected(agentID: String, detail: String)
        case notInstalled([String])
        case needsModel
        case needsSignIn(String)
        case needsConfirmation
        /// Grok Bot: its routine has to be set up in Grok Bot first.
        case needsSetup
        case failed(String)

        public var isConnected: Bool { if case .connected = self { true } else { false } }
        public var isFinished: Bool {
            switch self {
            case .waiting, .checking: false
            default: true
            }
        }
    }

    let app: AppModel
    public var step: Step = .welcome
    /// Where each entry was found on this Mac (no program is run to find it).
    public private(set) var installed: [String: URL] = [:]
    public var selection: Set<String> = [] {
        didSet {
            if selection != oldValue { routeIncludesModel = nil }
            for id in oldValue.subtracting(selection) { invalidateCheck(id) }
        }
    }
    /// The Grok Bot setup sheet, while it is open.
    public var grokBotSetup: GrokBotSetupModel?
    public private(set) var states: [String: SetupState] = [:]
    public private(set) var located = false
    private var madeChoice = false
    public var roomWorkspaceID: String?
    public var starterPrompt = "Say hello, and tell me in one sentence how you can help with this project."
    public private(set) var working = false
    public var failure: String?
    /// Replaced in tests: starts Grok Build's own sign-in (it opens the browser itself).
    var startSignIn: (URL) throws -> Void

    public init(app: AppModel) {
        self.app = app
        let home = app.coordinator.home
        startSignIn = { try GrokBuildAdapter.startSignIn($0, home: home) }
    }

    // MARK: Step 2: choose

    /// Finds installed agents and preselects Hermes and OpenClaw when they're installed (and
    /// any supported agent that is already connected).
    public func locate() async {
        await app.loadModelLimits()
        let locator = AgentLocator(home: app.coordinator.home, runtimes: app.coordinator.paths.runtimes)
        var found = await locator.locateWithoutAdapters(AgentDirectory.entries)
        // Supported agents: their adapter decides (it knows extra places, such as OpenClaw set
        // up from an archive, and checks versions), so the tile and the connect step agree.
        for entry in AgentDirectory.entries {
            guard let kind = entry.support.kind else { continue }
            let detection = await app.coordinator.detect(kind)
            found[entry.id] = detection.state == .ready ? detection.executable : nil
        }
        installed = found
        // A late result must not reselect a dismissed agent or add an
        // unstarted connection after Continue Without Agents.
        if !located, !madeChoice, step == .welcome || step == .choose {
            for entry in AgentDirectory.entries where entry.support.kind != nil {
                if (AgentDirectory.preselected.contains(entry.id) && found[entry.id] != nil) || connectedAgent(entry) != nil {
                    selection.insert(entry.id)
                }
            }
        }
        located = true
    }

    public func connectedAgent(_ entry: DirectoryEntry) -> AgentRecord? {
        guard let kind = entry.support.kind else { return nil }
        return app.agents.first { $0.kind == kind && !$0.isRemoved && $0.state == .connected }
    }

    public func isSelectable(_ entry: DirectoryEntry) -> Bool { entry.support.kind != nil }

    public func toggle(_ entry: DirectoryEntry) {
        guard isSelectable(entry) else { return }
        madeChoice = true
        if selection.contains(entry.id) { selection.remove(entry.id) } else { selection.insert(entry.id) }
    }

    /// Chosen entries in display order: subscriptions first, then by rank.
    public var chosen: [DirectoryEntry] {
        (AgentDirectory.subscriptions + AgentDirectory.openSource).filter { selection.contains($0.id) && isSelectable($0) }
    }

    func needsLocalModel(_ entry: DirectoryEntry) -> Bool {
        guard let kind = entry.support.kind else { return false }
        return app.coordinator.adapter(kind).capabilities.contains(.localModel)
    }

    public var modelStepNeeded: Bool { chosen.contains(where: needsLocalModel) && app.installedModels.isEmpty }

    // Keep the route the person chose, even if installation finishes on a later step.
    private var routeIncludesModel: Bool?
    var showsModelStep: Bool { step == .model || (routeIncludesModel ?? modelStepNeeded) }

    public var recommendedModel: CatalogModel? { app.modelLimits.recommendedModel }

    // MARK: Navigation

    public func next() {
        switch step {
        case .welcome: step = .choose
        case .choose:
            madeChoice = true
            routeIncludesModel = showsModelStep
            step = showsModelStep ? .model : .connect
            if step == .connect { connectAll() }
        case .model:
            step = .connect
            connectAll()
        case .connect:
            guard canContinue else { return }
            step = .room
            modelsChanged()
        case .room: break
        }
    }

    public func back() {
        switch step {
        case .welcome: break
        case .choose: step = .welcome
        case .model: step = .choose
        case .connect:
            cancelChecks()
            step = showsModelStep ? .model : .choose
        case .room:
            step = .connect
            modelsChanged()
        }
    }

    public var canContinue: Bool {
        switch step {
        case .welcome, .choose, .model: true
        case .connect, .room:
            (connectingRun == nil || chosen.isEmpty) && chosen.allSatisfy { (states[$0.id] ?? .waiting).isFinished }
        }
    }

    public var connectedAgentIDs: [String] {
        chosen.compactMap { entry in
            if case .connected(let id, _) = states[entry.id] { return id }
            return nil
        }
    }

    // MARK: Step 4: connect (a real reply for every agent)

    private var connecting: Task<Void, Never>?
    private var retired = false
    private var checks: [String: UUID] = [:]

    private var retries: [String: Task<Void, Never>] = [:]

    private func cancelChecks() {
        connecting?.cancel()
        connectingRun = nil
        for id in Set(checks.keys).union(retries.keys) { invalidateCheck(id) }
    }

    private func invalidateCheck(_ id: String) {
        retries.removeValue(forKey: id)?.cancel()
        checks[id] = nil
        if case .checking = states[id] { states[id] = nil }
    }

    func retire() {
        retired = true
        cancelChecks()
    }
    /// Which `connecting` task is still working through its agents; nil when none is.
    private var connectingRun: Int?
    private var runs = 0

    public func connectAll() {
        connecting?.cancel()
        startConnecting { setup in
            for entry in setup.chosen {
                if Task.isCancelled { return }
                guard setup.selection.contains(entry.id), setup.retries[entry.id] == nil,
                      setup.states[entry.id]?.isConnected != true else { continue }
                await setup.connect(entry)
            }
        }
    }

    /// Runs `work`, then the agents that were waiting for a model if one has arrived since.
    private func startConnecting(_ work: @escaping @MainActor (OnboardingModel) async -> Void) {
        runs += 1
        let run = runs
        connectingRun = run
        connecting = Task { [weak self] in
            guard let self else { return }
            await work(self)
            await self.connectWaitingForModel()
            // A newer run may have replaced this one while it was finishing.
            if self.connectingRun == run { self.connectingRun = nil }
        }
    }

    private func readyForModelCheck(_ entry: DirectoryEntry) -> Bool {
        selection.contains(entry.id) && states[entry.id] == .needsModel && needsLocalModel(entry) && !app.installedModels.isEmpty
    }

    private func connectWaitingForModel() async {
        for entry in chosen where readyForModelCheck(entry) {
            if Task.isCancelled { return }
            await connect(entry)
        }
    }

    /// A model was installed or removed. Agents waiting for one connect now: after the checks
    /// in progress if there are any, and without touching those or a failed one.
    func modelsChanged() {
        guard !retired, !working, step == .connect || step == .room, connectingRun == nil,
              chosen.contains(where: readyForModelCheck) else { return }
        startConnecting { _ in }
    }

    public func retry(_ entry: DirectoryEntry) {
        startRetry(entry, confirmed: false)
    }

    /// Only the Send Test Message action can authorize a single account prompt.
    func confirmAccountTest(_ entry: DirectoryEntry) {
        guard entry.support.kind == .grok, states[entry.id] == .needsConfirmation else { return }
        startRetry(entry, confirmed: true)
    }

    private func startRetry(_ entry: DirectoryEntry, confirmed: Bool) {
        guard !retired, step == .connect, selection.contains(entry.id),
              let state = states[entry.id], state.isFinished, !state.isConnected else { return }
        // Reserve the row synchronously, before a second click or Return can advance setup.
        states[entry.id] = .checking("Looking for \(entry.name)…")
        retries[entry.id] = Task { await connect(entry, confirmed: confirmed) }
    }

    /// What a row says about its agent.
    func note(for state: SetupState) -> String {
        switch state {
        case .waiting: "Waiting…"
        case .checking(let text), .failed(let text): text
        case .connected(_, let detail): "Connected. \(detail)"
        case .notInstalled: "Not installed on this Mac."
        case .needsModel: modelNote
        case .needsSignIn(let text): "Sign in to Grok to continue. \(text)"
        case .needsConfirmation: "A test message goes to xAI’s cloud using your Grok account. It may count toward your plan or be billed. You can continue without Grok."
        case .needsSetup: "Set up a routine in Grok Bot: three short steps, then a test."
        }
    }

    /// Why an agent waits for a model, matching what the step can offer.
    private var modelNote: String {
        if !app.installedModels.isEmpty { return "A model is installed. Waiting to connect." }
        if app.downloads.values.contains(where: \.isUnderWay) { return "Connects when the model is ready. Keep setup open until then, or add it later in Agents." }
        return switch app.modelLimits.shortage {
        case .mac: "Needs more memory than this Mac has. Go back to choose another agent, or continue without it."
        case .limit: "Needs a higher memory limit. Raise it in Settings › Local Models."
        case nil: "Needs a local model. Download it above to connect."
        }
    }

    /// How a check ended: shown in the agent's row and spoken once. A check that ended because
    /// setup closed is not news.
    private func finish(_ entry: DirectoryEntry, _ state: SetupState) {
        guard !retired else { return }
        states[entry.id] = state
        if !Task.isCancelled { app.announcer.announceResult("\(entry.name): \(note(for: state))") }
    }

    public func connect(_ entry: DirectoryEntry) async {
        await connect(entry, confirmed: false)
    }

    private func connect(_ entry: DirectoryEntry, confirmed: Bool) async {
        guard !retired, !Task.isCancelled, let kind = entry.support.kind else { return }
        let attempt = UUID()
        checks[entry.id] = attempt
        var isCurrent: Bool { !retired && !Task.isCancelled && checks[entry.id] == attempt }
        defer {
            if checks[entry.id] == attempt {
                retries[entry.id] = nil
                invalidateCheck(entry.id)
            }
        }
        if let existing = connectedAgent(entry) {
            finish(entry, .connected(agentID: existing.id, detail: "Already connected as \(existing.name)."))
            return
        }
        states[entry.id] = .checking("Looking for \(entry.name)…")
        let detection = await app.coordinator.detect(kind)
        guard isCurrent else { return }
        // Grok Bot connects through a routine the person creates in Grok Bot (its own sheet).
        if kind == .grokBot, detection.state == .ready {
            finish(entry, .needsSetup)
            return
        }
        guard detection.state == .ready, let executable = detection.executable else {
            switch detection.state {
            case .unsupported(let reason): finish(entry, .failed(reason))
            default: finish(entry, .notInstalled(detection.installSteps))
            }
            return
        }
        var modelID: String?
        if needsLocalModel(entry) {
            let selected = app.installedModels.first { $0.id == app.selectedModelID }
            guard let model = selected?.id ?? app.installedModels.first?.id else {
                finish(entry, .needsModel)
                return
            }
            modelID = model
        }
        func failed(_ summary: String) {
            if kind == .grok, Self.looksSignedOut(summary) {
                finish(entry, .needsSignIn(summary))
            } else {
                finish(entry, .failed(summary))
            }
        }
        if kind == .grok && !confirmed {
            // The handshake can report a missing sign-in without sending a prompt.
            states[entry.id] = .checking("Checking Grok sign-in without sending a message…")
            let check = await app.coordinator.probeGrokSignIn(executable: executable, attempt: attempt)
            guard isCurrent else { return }
            if check.outcome == .passed { finish(entry, .needsConfirmation) }
            else { failed(check.summary) }
            return
        }
        states[entry.id] = .checking("Asking \(entry.name) for a reply…")
        let agentID = newID()
        let check = await app.coordinator.checkConnection(kind: kind, executable: executable, modelID: modelID, agentID: agentID)
        guard isCurrent else { return }
        guard check.outcome == .passed else {
            failed(check.summary)
            return
        }
        do {
            if let modelID {
                // A reply can arrive after a removal. Recheck the store before
                // registering a connection to a model that may no longer exist.
                let models = try await app.coordinator.installedModels()
                guard isCurrent else { return }
                guard models.contains(where: { $0.id == modelID }) else {
                    finish(entry, .needsModel)
                    return
                }
            }
            let record = try await app.coordinator.connect(kind: kind, name: entry.name, executable: executable, modelID: modelID,
                                                           agentID: agentID, check: check)
            try await app.reloadAgents()
            guard isCurrent else { return }
            let seconds = Double(check.duration.components.seconds) + Double(check.duration.components.attoseconds) / 1e18
            finish(entry, .connected(agentID: record.id, detail: "It replied in \(seconds.formatted(.number.precision(.fractionLength(1)))) s."))
        } catch {
            guard isCurrent else { return }
            finish(entry, .failed(error.localizedDescription))
        }
    }

    /// Opens the Grok Bot setup; a successful round trip marks it connected here.
    public func setUpGrokBot(_ entry: DirectoryEntry) {
        grokBotSetup = GrokBotSetupModel(app: app) { [weak self] agentID in
            guard let self, !retired else { return }
            states[entry.id] = .connected(agentID: agentID, detail: "Its routine's result came back to this Mac.")
        }
    }

    static func looksSignedOut(_ text: String) -> Bool {
        let lower = text.lowercased()
        return ["auth", "sign in", "signed in", "log in", "login", "logged in", "credential", "unauthorized"].contains { lower.contains($0) }
    }

    /// Grok: starts Grok Build's own sign-in (`grok login`, which opens the browser). The person
    /// signs in there; Check Again checks the sign-in without sending a prompt.
    public func signIn(_ entry: DirectoryEntry) {
        guard let executable = installed[entry.id] else { return }
        do {
            try startSignIn(executable)
            finish(entry, .needsSignIn("Finish signing in in your browser, then choose Check Again."))
        } catch {
            finish(entry, .failed("Grok's sign-in didn't start: \(error.localizedDescription)"))
        }
    }

    // MARK: Step 5: first room

    /// Creates the room with every connected agent, leaves the starter prompt in its composer
    /// (not sent: the person sends it), and closes onboarding.
    public func createRoom(folder: URL? = nil, confirmedAgentIDs: [String]? = nil) async {
        guard !retired, !working, confirmedAgentIDs == nil || step == .room else { return }
        modelsChanged()
        let agentIDs = connectedAgentIDs
        // The folder panel runs a nested event loop. A check may have started or
        // changed the displayed roster since the person chose to open the room.
        let reviewed = confirmedAgentIDs.map { $0 == agentIDs } ?? (agentIDs.count == chosen.count)
        guard canContinue, reviewed else {
            failure = "Review the connections before opening your room."
            return
        }
        working = true
        failure = nil
        defer {
            working = false
            modelsChanged()
        }
        do {
            var workspaceID = roomWorkspaceID ?? app.workspaces.first?.id
            if let folder {
                let workspace = try await app.project(for: folder)
                workspaceID = workspace.id
            }
            guard let workspaceID else {
                failure = "Choose the project folder your agents will work in."
                return
            }
            app.workspaces = try await app.coordinator.workspaces()
            let room = try await app.coordinator.createRoom(workspaceID: workspaceID, title: "First Room", agentIDs: agentIDs,
                                                            starterPrompt: starterPrompt)
            // The room and draft are committed. The roomsChanged event refreshes the full list.
            if !app.rooms.contains(where: { $0.id == room.id }) { app.rooms.append(room) }
            app.selection = .room(room.id)
            await finish()
        } catch {
            failure = error.localizedDescription
        }
    }

    public static let completedKey = "onboarding.completed"

    /// Marks onboarding done (also on Skip). Settings › Agents reopens it.
    public func finish() async {
        retire()
        try? await app.coordinator.setSetting(Self.completedKey, "1")
        if app.onboarding === self { app.showOnboarding = false }
    }
}
