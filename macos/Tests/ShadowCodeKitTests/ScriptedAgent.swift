import Foundation
@testable import ShadowCodeKit

/// An in-process agent whose every step a test controls. It never starts a program.
actor ScriptedSession: AgentSession {
    typealias Behaviour = @Sendable (ScriptedSession, String) async throws -> Void

    let folder: URL
    /// False for an agent that ignores Stop: its open question stays open and its turn goes on.
    private let obeysCancel: Bool
    private let behaviour: Behaviour
    private var turn: AsyncThrowingStream<AgentEvent, Error>.Continuation?
    private var asks: [String: CheckedContinuation<String?, Never>] = [:]
    private var cancelWaiters: [CheckedContinuation<Void, Never>] = []
    private(set) var prompts: [String] = []
    private(set) var answers: [String?] = []
    private(set) var cancels = 0
    /// The running turn was told to stop. A session outlives its turns, so `cancels` doesn't say this.
    private var turnCancelled = false
    private(set) var closed = false
    /// The agent was told yes after the same turn had been told to stop. Never acceptable.
    private(set) var allowedAfterCancel = false
    private var onWithdraw: (@Sendable (String) async -> Void)?

    init(folder: URL, obeysCancel: Bool, behaviour: @escaping Behaviour) {
        self.folder = folder; self.obeysCancel = obeysCancel; self.behaviour = behaviour
    }

    var isAlive: Bool { !closed }

    func prompt(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        let (stream, continuation) = AsyncThrowingStream<AgentEvent, Error>.makeStream()
        prompts.append(text)
        turnCancelled = false
        turn = continuation
        // Scripts look at the new message only; `prompts` keeps everything that was sent.
        let message = text.components(separatedBy: "The user's new message:\n").last ?? text
        Task {
            do { try await behaviour(self, message); continuation.finish() } catch { continuation.finish(throwing: error) }
        }
        return stream
    }

    func say(_ text: String) { turn?.yield(.text(text)) }
    func emit(_ event: AgentEvent) { turn?.yield(event) }
    func finish(_ reason: String = "end_turn") { turn?.yield(.finished(stopReason: reason, inputTokens: 1, outputTokens: 1)) }

    /// Shows a card and waits for the answer, like an agent's tool call does.
    func ask(_ ask: PermissionAsk) async -> String? {
        await withCheckedContinuation { asks[ask.requestID] = $0; turn?.yield(.permission(ask)) }
    }

    /// Asks to write a whole file, and writes it only when told yes. `true` when it wrote.
    @discardableResult
    func edit(_ name: String, to text: String, dieBeforeWriting: Bool = false) async throws -> Bool {
        let file = folder.appendingPathComponent(name)
        let answer = await ask(.edit(file, old: try? String(contentsOf: file, encoding: .utf8), new: text))
        guard answer == "allow" else { return false }
        if dieBeforeWriting { throw ShadowError.processFailed("The agent stopped unexpectedly.") }
        try Data(text.utf8).write(to: file)
        return true
    }

    func untilCancelled() async {
        if cancels > 0 || closed { return }
        await withCheckedContinuation { cancelWaiters.append($0) }
    }

    func setWithdrawHandler(_ handler: @escaping @Sendable (String) async -> Void) { onWithdraw = handler }
    func withdraw(_ requestID: String) async { await onWithdraw?(requestID) }

    func answer(permission requestID: String, optionID: String?, gate: AnswerGate) async -> Bool {
        guard let waiter = asks.removeValue(forKey: requestID) else { return false }
        return gate.pass(optionID) { optionID in
            answers.append(optionID)
            if optionID == "allow", turnCancelled { allowedAfterCancel = true }
            waiter.resume(returning: optionID)
            return true
        }
    }

    /// Keeps the session from doing anything else until `free` is signalled, like a long message to read.
    func occupy(_ busy: DispatchSemaphore, until free: DispatchSemaphore) { busy.signal(); free.wait() }

    func cancel() async {
        cancels += 1
        turnCancelled = true
        guard obeysCancel else { return }
        release()
    }

    private var holdClose = false
    private var closing: CheckedContinuation<Void, Never>?
    func pauseClose() { holdClose = true }
    var closePaused: Bool { closing != nil }
    func resumeClose() {
        holdClose = false
        closing?.resume()
        closing = nil
    }

    func close() async {
        if holdClose { await withCheckedContinuation { closing = $0 } }
        closed = true
        turn?.finish(throwing: ShadowError.processFailed("The agent stopped unexpectedly."))
        release()
    }

    private func release() {
        for waiter in asks.values { waiter.resume(returning: nil) }
        asks.removeAll()
        for waiter in cancelWaiters { waiter.resume() }
        cancelWaiters.removeAll()
    }
}

extension PermissionAsk {
    static let onceOptions = [ApprovalOption(id: "allow", kind: "allow_once", name: "Allow once"),
                              ApprovalOption(id: "deny", kind: "reject_once", name: "Deny")]

    static func edit(_ file: URL, old: String?, new: String, options: [ApprovalOption] = onceOptions) -> PermissionAsk {
        PermissionAsk(requestID: newID(), kind: .edit, title: "write_file: \(file.lastPathComponent)", detail: "",
                      diffs: [FileDiff(path: file.path, oldText: old, newText: new, insideWorkspace: true)], options: options)
    }

    static func command(_ text: String, options: [ApprovalOption] = onceOptions) -> PermissionAsk {
        PermissionAsk(requestID: newID(), kind: .execute, title: "Run a command", detail: "$ \(text)", diffs: [], options: options)
    }
}

extension Store {
    /// A disk that refuses every write, until it is turned off again.
    func setWritesFail(_ fail: Bool) throws { try db.execute("PRAGMA query_only = \(fail ? 1 : 0)") }
    /// The task is deleted in the same step as writes start working again.
    func deleteTaskAsWritesReturn(_ id: String) throws {
        try setWritesFail(false)
        try db.run("DELETE FROM tasks WHERE id = ?", [id])
    }
}

/// Opens `ScriptedSession`s and keeps them, so a test can look at what each was told.
actor ScriptedAgent {
    private(set) var sessions: [ScriptedSession] = []
    private(set) var cleanups = 0
    private var holdNext = false
    private var opening: CheckedContinuation<Void, Never>?
    private(set) var cleanedWhileOpening = false
    func pauseNextOpen() { holdNext = true }
    func resumeOpening() {
        opening?.resume()
        opening = nil
    }
    var cleanupPaused: Bool { cleanup != nil }
    private var holdCleanup = false
    private var cleanup: CheckedContinuation<Void, Never>?
    func pauseNextCleanup() { holdCleanup = true }
    func resumeCleanup() {
        holdCleanup = false
        cleanup?.resume()
        cleanup = nil
    }
    func cleaned() async {
        if holdCleanup {
            holdCleanup = false
            await withCheckedContinuation { cleanup = $0 }
        }
        cleanups += 1
        if opening != nil { cleanedWhileOpening = true }
    }
    func add(_ session: ScriptedSession) async {
        sessions.append(session)
        if holdNext {
            holdNext = false
            await withCheckedContinuation { opening = $0 }
        }
    }
    var prompts: [String] { get async { var all: [String] = []; for s in sessions { all += await s.prompts }; return all } }
}

struct ScriptedAdapter: AgentAdapter {
    var kind = AgentKind.hermes
    let role = ConnectionRole.agent
    let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .plans, .usage]
    let profile = AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none, locality: .local)
    var agent = ScriptedAgent()
    var obeysCancel = true
    let behaviour: ScriptedSession.Behaviour

    func detect(home: URL) async -> Detection { Detection(state: .ready, executable: Fixtures.fakeAgent) }
    func explanation() -> AdapterExplanation {
        AdapterExplanation(whatItIs: "fixture", whatShadowCodeDoes: [], whatItCanDo: [], whatItCannotDo: [], costNote: "")
    }
    func check(_ config: ConnectionConfig) async -> HealthCheck { await ConnectionCheck.run(adapter: self, config: config) }
    func cleanUp(profileDirectory: URL) async { await agent.cleaned() }
    func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        let session = ScriptedSession(folder: workingDirectory, obeysCancel: obeysCancel, behaviour: behaviour)
        await agent.add(session)
        return session
    }
}

/// A coordinator with one project, one room and scripted agents.
struct ScriptedRoom {
    let coordinator: Coordinator
    let workspace: Workspace
    let room: Room
    let agents: [AgentRecord]
    let folder: URL
    let root: URL
    let adapters: [AgentKind: any AgentAdapter]

    static let passed = HealthCheck(outcome: .passed, summary: "ok", steps: [], reply: "ok", duration: .zero)

    /// `locksLibrary` opens the library the way the app does. The tests that abandon a coordinator
    /// to stand for a crash can't: the lock would still be held, because this process lives on.
    init(_ adapters: [any AgentAdapter], root: URL = temporaryDirectory(), title: String = "Room", locksLibrary: Bool = false) async throws {
        self.root = root
        folder = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.adapters = Dictionary(uniqueKeysWithValues: adapters.map { ($0.kind, $0) })
        coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                      home: root, llamaServer: nil, adapters: self.adapters, locksLibrary: locksLibrary)
        _ = try await coordinator.bootstrap()
        workspace = try await coordinator.addWorkspace(name: "Project", folder: folder)
        var made: [AgentRecord] = []
        for (index, adapter) in adapters.enumerated() {
            made.append(try await coordinator.connect(kind: adapter.kind, name: "Agent \(index + 1)", executable: Fixtures.fakeAgent,
                                                      modelID: nil, agentID: "scripted-\(index + 1)", check: Self.passed))
        }
        agents = made
        room = try await coordinator.createRoom(workspaceID: workspace.id, title: title, agentIDs: made.map(\.id))
    }

    /// The next launch on the same data, after the current one quit or was abandoned.
    func relaunched() async throws -> Coordinator {
        let next = try Coordinator(paths: coordinator.paths, secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: adapters)
        _ = try await next.bootstrap()
        return next
    }

    func send(_ text: String, budget: Budget? = nil) async throws -> TaskRecord {
        try await coordinator.send(text, roomID: room.id, budget: budget)[0]
    }

    func file(_ name: String) -> URL { folder.appendingPathComponent(name) }
    func text(_ name: String) -> String? { try? String(contentsOf: file(name), encoding: .utf8) }
}

extension Coordinator {
    /// The task once it has ended, or nil when it is still open after `timeout`.
    nonisolated func ended(_ id: String, _ timeout: Duration = .seconds(10)) async throws -> TaskRecord? {
        guard try await eventually(timeout, { try await self.store.task(id)?.state.isTerminal == true }) else { return nil }
        return try await store.task(id)
    }

    /// The task's open card, waiting for it to appear.
    nonisolated func card(for taskID: String, _ timeout: Duration = .seconds(10)) async throws -> ApprovalRequest? {
        var found: ApprovalRequest?
        _ = try await eventually(timeout) {
            found = try await self.store.approvals(taskID: taskID).first { $0.state == .pending }
            if found != nil { return true }
            return try await self.store.task(taskID)?.state.isTerminal == true
        }
        return found
    }
}
