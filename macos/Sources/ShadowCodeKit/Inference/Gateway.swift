import Foundation
import Network

/// The shared local inference gateway: one OpenAI-compatible endpoint on the loopback
/// interface that every connected agent can use, backed by one model loaded once.
///
/// * Listens on 127.0.0.1 only; each agent gets its own bearer token (kept in the
///   Keychain, compared in constant time) and can be cut off on its own.
/// * Implements the subset agents need: `GET /v1/models`, `POST /v1/chat/completions`
///   (streaming and not). Anything else is 404.
/// * One model slot, shared fairly: one request runs at a time, the others wait in a line per
///   agent and the slot goes to the agents in turn (`FairQueue`). Past the per-agent and
///   total bounds a request gets 429 with Retry-After. Bodies over 4 MB are refused;
///   `max_tokens` is capped.
/// * Context budget: a prompt larger than the agent's budget (never more than the model's
///   context) is refused with `context_length_exceeded` and a notice the room shows.
/// * Memory pressure: while macOS reports memory pressure, no model is loaded (a loaded
///   model keeps serving); the agent gets 503 and the room a notice saying why.
/// * Cancellation: if the agent disconnects, the model stops generating for it and the slot
///   is freed; a waiting request that is cancelled leaves the line.
/// * No cloud fallback: when the local model can't run, the agent gets an error.
public actor InferenceGateway {
    /// A model id agents may use for "the model selected in Models" (resolved when served).
    public static let selectedModelAlias = "shadowcode-selected"
    /// A complete server-sent event is the unit of delivery. A socket can
    /// close halfway through a token or stay open long after the last one.
    private struct CompletionEvents {
        private static let marker = Data("[DONE]".utf8)
        private static let prefix = Data("data:".utf8)
        private static let bareData = Data("data".utf8)
        private var buffer = Data()
        private var afterCR = false
        private var lineEnded = false

        mutating func append(_ byte: UInt8) throws -> Data? {
            // A CR ends the line immediately, even on a socket that stays open.
            // Send it as CRLF, consuming an optional LF that arrives later.
            // This preserves LF and CRLF streams and supports mixed separators.
            if afterCR && byte == 10 { afterCR = false; return nil }
            afterCR = byte == 13
            guard buffer.count <= Limits.gatewayBodyBytes - (afterCR ? 2 : 1) else {
                throw GatewayError.unavailable("The local model sent an oversized event.")
            }
            buffer.append(byte)
            if afterCR { buffer.append(10) }
            let wasEnd = lineEnded
            lineEnded = afterCR || byte == 10
            guard wasEnd && lineEnded else { return nil }
            defer { buffer = Data(); lineEnded = false }
            return buffer
        }

        static func isDone(_ event: Data) -> Bool {
            guard event.range(of: marker) != nil else { return false }
            var found = false
            for line in event.split(whereSeparator: { $0 == 10 || $0 == 13 }) {
                if line == bareData { return false }
                guard line.starts(with: prefix) else { continue }
                // A second data field adds another line to this event.
                let value = line.dropFirst(prefix.count)
                let payload = value.first == 32 ? value.dropFirst() : value
                guard !found, payload == marker else { return false }
                found = true
            }
            return found
        }
    }

    public struct Configuration: Sendable {
        public var port: UInt16 = 0
        /// Requests that may wait in total (all agents).
        public var maxWaiting = 12
        /// Requests one agent may have waiting.
        public var maxWaitingPerAgent = 3
        public var maxTokensCap = 8_192
        /// Open connections at once. Agents need a few each (a request, a tool approval, MCP
        /// calls); past this new ones are refused, so a client that opens connections and
        /// never uses them can't use up ShadowCode's open files (256 for an app by default).
        public var maxConnections = 64
        /// Time a client has to send its whole request (headers and body). Over loopback a
        /// real request takes milliseconds; a connection that sends nothing is closed.
        public var requestReadTimeout: Duration = .seconds(30)
        public init() {}
    }

    public struct Stats: Sendable, Equatable {
        public var served = 0
        public var rejectedBusy = 0
        public var rejectedAuth = 0
        public var cancelled = 0
        public var active = 0
        public var waiting = 0
        public var rejectedContext = 0
        public var refusedLoads = 0
        public var refusedConnections = 0
    }

    private let provider: any InferenceProvider
    private let store: Store
    private let secrets: SecretStore
    private let modelsDirectory: URL
    private let configuration: Configuration
    private var listener: NWListener?
    private var pendingPort: AsyncThrowingStream<UInt16, Error>.Continuation?
    private var tokens: [String: String] = [:]
    private var checkTokens: [String: (token: String, users: Int)] = [:]
    private var running: [UUID: Task<Void, Never>] = [:]
    private var activeConnections: [UUID: HTTPConnection] = [:]
    private var draining: [UUID: Task<Void, Never>] = [:]
    private var queue: FairQueue
    private var waiters: [UUID: CheckedContinuation<Void, Error>] = [:]
    /// The connection task serving each slot entry, so a cancel by agent can stop it.
    private var slotTasks: [UUID: UUID] = [:]
    private var loadingModelID: String?
    public private(set) var pressure: MemoryPressureLevel = .normal
    private var contextBudgets: [String: Int] = [:]
    private var queueWatchers: [UUID: AsyncStream<ModelQueueSnapshot>.Continuation] = [:]
    private var noticeWatchers: [UUID: AsyncStream<GatewayNotice>.Continuation] = [:]
    /// Answers tool-approval requests from agent plugins (see `ToolApprovalRequest`).
    private var toolApprovalHandler: (@Sendable (String, JSONValue) async -> ToolApprovalDecision)?
    /// Answers MCP requests for ShadowCode's own tools (see `ActionServer`), with its own
    /// per-session tokens: a model token doesn't open it, and its tokens don't reach the model.
    private var actionHandler: (@Sendable (String?, Data) async -> (status: Int, reply: JSONValue?))?
    public private(set) var stats = Stats()
    /// Connections whose reply is complete (see `markDelivered`).
    private var delivered: Set<UUID> = []
    public private(set) var baseURL: URL?
    private let log = Log("gateway")
    private let dispatchQueue = DispatchQueue(label: "com.shadowfetch.shadowcode.gateway")
    private var upstreamSession: URLSession?

    private func session() -> URLSession {
        if let upstreamSession { return upstreamSession }
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.connectionProxyDictionary = [:]
        let created = URLSession(configuration: config)
        upstreamSession = created
        return created
    }

    public init(provider: any InferenceProvider, store: Store, secrets: SecretStore, modelsDirectory: URL,
                configuration: Configuration = Configuration()) {
        self.provider = provider
        self.store = store
        self.secrets = secrets
        self.modelsDirectory = modelsDirectory
        self.configuration = configuration
        queue = FairQueue(perAgentLimit: configuration.maxWaitingPerAgent, totalLimit: configuration.maxWaiting)
    }

    // MARK: Lifecycle

    private static func portUnavailable(_ error: Error) -> ShadowError {
        .unavailable(reason: "The local model gateway couldn't open a port: \(error.localizedDescription)",
                     nextStep: "Quit and reopen ShadowCode. If that doesn't help, restart your Mac.")
    }

    /// Starts listening and returns the base URL agents use (`http://127.0.0.1:<port>/v1`).
    @discardableResult
    public func start() async throws -> URL {
        try await start(timeout: .seconds(10)) { $0.start(queue: $1) }
    }

    func start(timeout: Duration, bind: @Sendable (NWListener, DispatchQueue) -> Void) async throws -> URL {
        guard !Task.isCancelled else { throw ShadowError.cancelled }
        if let baseURL { return baseURL }
        guard listener == nil else { throw ShadowError.cancelled }
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: configuration.port) ?? .any)
        parameters.acceptLocalOnly = true
        let listener: NWListener
        do { listener = try NWListener(using: parameters) } catch {
            throw Self.portUnavailable(error)
        }
        // A listener can remain in .waiting without a terminal callback.
        // Let quit finish the same wait and never publish a retired listener.
        let (ports, ready) = AsyncThrowingStream<UInt16, Error>.makeStream(bufferingPolicy: .bufferingOldest(1))
        listener.stateUpdateHandler = { [weak listener] state in
            switch state {
            case .ready:
                guard let port = listener?.port?.rawValue, port != 0 else {
                    ready.finish(throwing: Self.portUnavailable(NWError.posix(.EADDRNOTAVAIL)))
                    return
                }
                ready.yield(port)
                ready.finish()
            case .failed(let error): ready.finish(throwing: Self.portUnavailable(error))
            case .cancelled: ready.finish(throwing: ShadowError.cancelled)
            default: break
            }
        }
        listener.newConnectionHandler = { [weak self, weak listener] connection in
            guard let self, let listener else { connection.cancel(); return }
            Task { await self.accept(connection, from: listener) }
        }
        self.listener = listener
        pendingPort = ready
        let expiry = Task {
            try await Task.sleep(for: timeout)
            ready.finish(throwing: Self.portUnavailable(NWError.posix(.ETIMEDOUT)))
        }
        defer {
            expiry.cancel()
            ready.finish()
            if self.listener === listener {
                pendingPort = nil
                if baseURL == nil {
                    listener.cancel()
                    self.listener = nil
                }
            }
        }
        bind(listener, dispatchQueue)
        var replies = ports.makeAsyncIterator()
        guard let port = try await replies.next(), !Task.isCancelled, self.listener === listener else {
            throw ShadowError.cancelled
        }
        let url = URL(string: "http://127.0.0.1:\(port)/v1")!
        baseURL = url
        log.metric("gateway_listening_port", String(port))
        return url
    }

    func cancelPendingStart() {
        guard let pendingPort else { return }
        self.pendingPort = nil
        listener?.cancel()
        listener = nil
        pendingPort.finish(throwing: ShadowError.cancelled)
    }

    public func stop() async {
        cancelPendingStart()
        listener?.cancel()
        listener = nil
        baseURL = nil
        checkTokens.removeAll()
        cancelAll()
        for task in running.values { task.cancel() }
        for task in draining.values { task.cancel() }
        for http in activeConnections.values { http.close() }
        upstreamSession?.invalidateAndCancel()
        upstreamSession = nil
        await provider.stop()
    }

    /// Stops every request in flight (the user pressed Stop for everything).
    public func cancelAll() {
        for (id, task) in running where !delivered.contains(id) { task.cancel() }
        for (id, waiter) in waiters {
            queue.remove(id)
            waiter.resume(throwing: CancellationError())
        }
        waiters.removeAll()
        publishQueue()
    }

    /// Stops one agent's requests: the one holding the slot (if it's this agent's) and those
    /// waiting. Used when the user stops the agent's work and the agent doesn't drop its
    /// request by itself.
    public func cancel(agentID: String) {
        if let active = queue.active, active.agentID == agentID, let connection = slotTasks[active.id], !delivered.contains(connection) {
            running[connection]?.cancel()
            stats.cancelled += 1
        }
        for id in queue.waitingIDs(of: agentID) {
            queue.remove(id)
            waiters.removeValue(forKey: id)?.resume(throwing: CancellationError())
            stats.cancelled += 1
        }
        publishQueue()
    }

    // MARK: Queue, budgets, pressure (read by the UI and the coordinator)

    public func queueSnapshot() -> ModelQueueSnapshot {
        ModelQueueSnapshot(active: queue.active, waiting: queue.waitingInOrder, pressure: pressure, loadingModelID: loadingModelID)
    }

    /// The model slot's state now and after every change.
    public func queueUpdates() -> AsyncStream<ModelQueueSnapshot> {
        let (stream, continuation) = AsyncStream.makeStream(of: ModelQueueSnapshot.self, bufferingPolicy: .bufferingNewest(1))
        let id = UUID()
        queueWatchers[id] = continuation
        continuation.yield(queueSnapshot())
        continuation.onTermination = { [weak self] _ in Task { await self?.removeQueueWatcher(id) } }
        return stream
    }

    deinit {
        for stream in queueWatchers.values { stream.finish() }
        for stream in noticeWatchers.values { stream.finish() }
    }

    private func removeQueueWatcher(_ id: UUID) { queueWatchers[id] = nil }

    /// Refusals the user should see in the room of the agent that sent the request.
    public func notices() -> AsyncStream<GatewayNotice> {
        let (stream, continuation) = AsyncStream.makeStream(of: GatewayNotice.self, bufferingPolicy: .bufferingNewest(32))
        let id = UUID()
        noticeWatchers[id] = continuation
        continuation.onTermination = { [weak self] _ in Task { await self?.removeNoticeWatcher(id) } }
        return stream
    }

    private func removeNoticeWatcher(_ id: UUID) { noticeWatchers[id] = nil }

    private func notify(_ notice: GatewayNotice) {
        for watcher in noticeWatchers.values { watcher.yield(notice) }
    }

    private func publishQueue() {
        stats.active = queue.active == nil ? 0 : 1
        stats.waiting = queue.waitingCount
        guard !queueWatchers.isEmpty else { return }
        let snapshot = queueSnapshot()
        for watcher in queueWatchers.values { watcher.yield(snapshot) }
    }

    /// The agent's context budget in tokens (nil: the model's whole context).
    public func setContextBudget(_ tokens: Int?, for agentID: String) {
        contextBudgets[agentID] = tokens.flatMap { $0 > 0 ? $0 : nil }
    }

    public func contextBudget(for agentID: String) -> Int? { contextBudgets[agentID] }

    /// macOS memory pressure, from `MemoryPressureWatcher`.
    public func setPressure(_ level: MemoryPressureLevel) {
        guard pressure != level else { return }
        pressure = level
        log.info("memory_pressure", level.rawValue)
        publishQueue()
    }

    public func setToolApprovalHandler(_ handler: (@Sendable (String, JSONValue) async -> ToolApprovalDecision)?) {
        toolApprovalHandler = handler
    }

    public func setActionHandler(_ handler: (@Sendable (String?, Data) async -> (status: Int, reply: JSONValue?))?) {
        actionHandler = handler
    }

    // MARK: Agent tokens

    private static func account(_ agentID: String) -> String { "gateway-token.\(agentID)" }

    /// The agent's token, created on first use and stored only in the Keychain.
    public func token(for agentID: String) throws -> String {
        if let token = tokens[agentID] { return token }
        let token = try storedToken(for: agentID).token
        tokens[agentID] = token
        return token
    }

    /// Prepare a durable credential without authorizing an unsaved agent in memory.
    func storedToken(for agentID: String) throws -> (token: String, created: Bool) {
        let account = Self.account(agentID)
        if let saved = try secrets.read(account) { return (saved, false) }
        let token = "sc-local-" + Tokens.random()
        try secrets.write(token, for: account)
        return (token, true)
    }

    /// Roll back only the credential created for a failed save, never a replacement.
    func discardNewToken(_ token: String, for agentID: String) throws {
        if tokens[agentID] == token { tokens[agentID] = nil }
        let account = Self.account(agentID)
        do {
            if try secrets.read(account) == token { try secrets.delete(account) }
        } catch {
            throw ShadowError.storage("The agent wasn't saved. Couldn't verify removal of its new gateway key. Check Keychain access and retry setup.")
        }
    }

    /// Overlapping checks of one profile can share a helper process (OpenClaw).
    /// Keep its key valid until the last check returns, including cancellation.
    func withCheckToken<T: Sendable>(for agentID: String, _ use: @Sendable (String) async -> T) async throws -> T {
        try Keychain.validate(Self.account(agentID))
        let token = checkTokens[agentID]?.token ?? "sc-local-" + Tokens.random()
        checkTokens[agentID, default: (token, 0)].users += 1
        defer {
            // A stop or revocation may already have invalidated this group of checks.
            if let active = checkTokens[agentID], active.token == token {
                checkTokens[agentID] = active.users == 1 ? nil : (token, active.users - 1)
            }
        }
        return await use(token)
    }

    public func revoke(agentID: String) throws {
        tokens[agentID] = nil
        checkTokens[agentID] = nil
        try secrets.delete(Self.account(agentID))
    }

    /// Loads tokens of known agents so they can authenticate after a restart.
    public func loadTokens(agentIDs: [String]) {
        for id in agentIDs where tokens[id] == nil {
            if let saved = try? secrets.read(Self.account(id)) { tokens[id] = saved }
        }
    }

    func agent(forAuthorization header: String?) -> String? {
        guard let header, header.lowercased().hasPrefix("bearer ") else { return nil }
        let presented = String(header.dropFirst(7)).trimmingCharacters(in: .whitespaces)
        var match: String?
        for (agent, token) in tokens where Tokens.constantTimeEqual(token, presented) { match = agent }
        for (agent, check) in checkTokens where Tokens.constantTimeEqual(check.token, presented) { match = agent }
        return match
    }

    // MARK: Admission (fair, bounded line for the one model slot)

    /// Waits for the slot. `connection` is the HTTP connection task serving the request.
    private func admit(_ entry: ModelSlotEntry, connection: UUID? = nil) async throws {
        let immediate: Bool
        do { immediate = try queue.arrive(entry) } catch {
            throw GatewayError.busy
        }
        if let connection { slotTasks[entry.id] = connection }
        publishQueue()
        if immediate { return }
        let id = entry.id
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                self.park(id, continuation)
            }
        } onCancel: {
            Task { await self.dropWaiter(id) }
        }
    }

    /// Stores the waiter, unless its request was cancelled before it got here.
    private func park(_ id: UUID, _ continuation: CheckedContinuation<Void, Error>) {
        if Task.isCancelled {
            queue.remove(id)
            slotTasks[id] = nil
            continuation.resume(throwing: CancellationError())
            publishQueue()
        } else {
            waiters[id] = continuation
        }
    }

    private func dropWaiter(_ id: UUID) {
        guard let waiter = waiters.removeValue(forKey: id) else { return }
        queue.remove(id)
        slotTasks[id] = nil
        waiter.resume(throwing: CancellationError())
        publishQueue()
    }

    private func release(_ entry: ModelSlotEntry) {
        slotTasks[entry.id] = nil
        guard queue.active?.id == entry.id else { return }
        loadingModelID = nil
        // Hand the slot on; skip entries whose waiter is already gone.
        while let next = queue.release() {
            if let waiter = waiters.removeValue(forKey: next.id) { waiter.resume(); break }
        }
        publishQueue()
    }

    /// Loads `model` for the slot holder, unless memory pressure forbids a new load.
    private func ensureModel(_ model: InstalledModel, agentID: String) async throws -> UpstreamEndpoint {
        if await provider.loadedModelID != model.id {
            guard pressure.allowsLoading else {
                stats.refusedLoads += 1
                let notice = GatewayNotice(agentID: agentID, kind: .loadRefused(pressure: pressure, modelID: model.name))
                notify(notice)
                throw GatewayError.memoryPressure(notice.message)
            }
            loadingModelID = model.id
            publishQueue()
        }
        defer { if loadingModelID != nil { loadingModelID = nil; publishQueue() } }
        do {
            return try await provider.ensureRunning(model: model, file: modelsDirectory.appendingPathComponent(model.fileName))
        } catch is CancellationError {
            guard Task.isCancelled else {
                // The model was unloaded (or switched) while it was loading for this request.
                throw ShadowError.unavailable(reason: "\(model.name) was unloaded before it finished loading.", nextStep: "Try again.")
            }
            // The slot holder left during the load (Stop, or the agent gave up). The load goes on
            // when someone in line needs this model, who then joins it instead of starting the
            // runtime again (KNOWN_ISSUES 47); otherwise the half-loaded runtime is stopped.
            if await !someoneWaits(for: model) { await provider.cancelLoad() }
            throw CancellationError()
        }
    }

    /// Whether a request in line will use `model` (one that names no model gets the selected one).
    private func someoneWaits(for model: InstalledModel) async -> Bool {
        let waiting = queue.waitingInOrder
        guard !waiting.isEmpty else { return false }
        let selected = (try? await store.setting("local_model_id")) ?? nil
        return waiting.contains { ($0.modelID ?? selected) == model.id }
    }

    // MARK: Connections

    private func accept(_ connection: NWConnection, from source: NWListener) {
        guard listener === source else { connection.cancel(); return }
        guard activeConnections.count < configuration.maxConnections else {
            connection.cancel()
            stats.refusedConnections += 1
            if stats.refusedConnections % 100 == 1 { log.info("gateway_connection_refused", "\(activeConnections.count) open") }
            return
        }
        let id = UUID()
        let http = HTTPConnection(connection: connection, queue: dispatchQueue)
        activeConnections[id] = http
        let task = Task { [weak self] in
            await self?.serve(http, connection: id)
            await self?.finishedServing(id)
            await http.finish()
            await self?.closedConnection(id)
        }
        running[id] = task
        draining[id] = task
        http.onDisconnect = { [weak self] in Task { await self?.disconnected(id) } }
    }

    private func finishedServing(_ id: UUID) {
        running[id] = nil
        delivered.remove(id)
    }

    private func closedConnection(_ id: UUID) {
        running[id] = nil
        draining[id] = nil
        activeConnections[id] = nil
        delivered.remove(id)
    }

    /// Marks a reply as complete. Called on the actor, with no suspension, *before* the last
    /// bytes (`data: [DONE]` or the whole body) are written: a client can only see those bytes
    /// after this ran, so a client that hangs up on them can never be taken for a
    /// cancellation, and nothing cancels the connection's work from then on. Idempotent.
    private func markDelivered(_ id: UUID) {
        guard delivered.insert(id).inserted else { return }
        stats.served += 1
    }

    /// Open connections (served or not yet). Tests wait for it to reach 0.
    public var openConnections: Int { running.count }
    /// Total open sockets including those draining TCP FIN in `HTTPConnection.finish()`.
    var openSockets: Int { activeConnections.count }

    private func disconnected(_ id: UUID) {
        // A client leaving after its reply was delivered is normal, not a cancellation.
        guard !delivered.contains(id), let task = running[id] else { return }
        task.cancel()
        stats.cancelled += 1
    }

    private func serve(_ http: HTTPConnection, connection: UUID) async {
        let request: HTTPRequest
        let timeout = configuration.requestReadTimeout
        let deadline = Task {
            try await Task.sleep(for: timeout)
            http.close()  // the pending read fails and the connection is released
        }
        do {
            request = try await http.readRequest(bodyLimit: Limits.gatewayBodyBytes)
            deadline.cancel()
        } catch {
            deadline.cancel()
            if !http.isClosed {
                await http.sendJSON(status: (error as? GatewayError)?.status ?? 400, Self.error(error))
            }
            return
        }
        if request.path == ActionServer.path {
            await actions(request, http: http)
            return
        }
        guard let agentID = agent(forAuthorization: request.headers["authorization"]) else {
            stats.rejectedAuth += 1
            log.info("gateway_auth_rejected", "\(request.method) \(request.path)")
            await http.sendJSON(status: 401, Self.error(GatewayError.unauthorized))
            return
        }
        switch (request.method, request.path) {
        case ("GET", "/v1/models"):
            await http.sendJSON(status: 200, await modelList())
        case ("POST", "/v1/chat/completions"):
            await chatCompletions(request, agentID: agentID, http: http, connection: connection)
        case ("POST", ToolApprovalRequest.path):
            await toolApproval(request, agentID: agentID, http: http)
        default:
            await http.sendJSON(status: 404, Self.error(GatewayError.notFound(request.path)))
        }
    }

    private func modelList() async -> JSONValue {
        let models = (try? await store.installedModels()) ?? []
        return ["object": "list", "data": .array(models.map { model in
            ["id": .string(model.id), "object": "model", "created": .number(model.installedAt.timeIntervalSince1970.rounded()),
             "owned_by": "local", "context_length": .number(Double(model.contextLength))]
        })]
    }

    // MARK: Load and benchmark (user actions from Models)

    /// Loads a model now (waits its turn behind agent requests). Refused while busy.
    public func load(_ model: InstalledModel) async throws {
        let entry = ModelSlotEntry(agentID: ModelSlotEntry.user, modelID: model.id, purpose: .load)
        try await admit(entry)
        defer { release(entry) }
        _ = try await ensureModel(model, agentID: ModelSlotEntry.user)
        await provider.noteActivity()
    }

    /// The fixed benchmark prompt: ordinary prose (about 400 tokens), asked to continue for
    /// `maxTokens`. Temperature 0 and no prompt cache, so runs are comparable.
    public static let benchmarkPrompt: String = {
        let paragraph = "ShadowCode runs several coding agents in one workspace on a Mac. Each agent keeps its own tools and memory, while a single local model serves them one request at a time through a private gateway. The user approves every change to a file, and every approval is recorded with the agent, the task and the time. "
        return String(repeating: paragraph, count: 6) + "\n\nContinue this description in plain prose."
    }()

    public struct BenchmarkSample: Sendable, Equatable {
        public var loadSeconds: Double?
        public var promptTokens: Int
        public var promptTokensPerSecond: Double
        public var generatedTokens: Int
        public var generatedTokensPerSecond: Double
        public var totalSeconds: Double
        public var timingSource: String
    }

    /// Runs the benchmark prompt once through the same queue agents use and measures it.
    /// Timings come from llama-server's own report when present, else from the wall clock.
    public func benchmark(_ model: InstalledModel, maxTokens: Int = 128) async throws -> BenchmarkSample {
        let entry = ModelSlotEntry(agentID: ModelSlotEntry.user, modelID: model.id, purpose: .benchmark)
        try await admit(entry)
        defer { release(entry) }
        let clock = ContinuousClock()
        var loadSeconds: Double?
        if case .ready(let loaded, _) = await provider.status, loaded == model.id {} else {
            let started = clock.now
            _ = try await ensureModel(model, agentID: ModelSlotEntry.user)
            loadSeconds = (clock.now - started).seconds
        }
        let upstream = try await provider.ensureRunning(model: model, file: modelsDirectory.appendingPathComponent(model.fileName))
        var request = URLRequest(url: upstream.baseURL.appendingPathComponent("v1/chat/completions"))
        request.httpMethod = "POST"
        request.timeoutInterval = 600
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(upstream.apiKey)", forHTTPHeaderField: "Authorization")
        let body: JSONValue = ["model": .string(upstream.modelAlias), "stream": false, "temperature": 0, "cache_prompt": false,
                               "max_tokens": .number(Double(maxTokens)),
                               "messages": [["role": "user", "content": .string(Self.benchmarkPrompt)]]]
        request.httpBody = try body.encoded()
        let started = clock.now
        let (data, response) = try await session().data(for: request)
        let total = (clock.now - started).seconds
        await provider.noteActivity()
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw ShadowError.processFailed("The model runtime answered \((response as? HTTPURLResponse)?.statusCode ?? 0) to the benchmark.")
        }
        let reply = try JSONValue.decode(data)
        let timings = reply["timings"]
        if let promptRate = timings["prompt_per_second"].number, let genRate = timings["predicted_per_second"].number {
            return BenchmarkSample(loadSeconds: loadSeconds, promptTokens: timings["prompt_n"].int ?? 0, promptTokensPerSecond: promptRate,
                                   generatedTokens: timings["predicted_n"].int ?? 0, generatedTokensPerSecond: genRate,
                                   totalSeconds: total, timingSource: "llama-server")
        }
        let promptTokens = reply["usage"]["prompt_tokens"].int ?? 0
        let generated = reply["usage"]["completion_tokens"].int ?? 0
        return BenchmarkSample(loadSeconds: loadSeconds, promptTokens: promptTokens, promptTokensPerSecond: 0,
                               generatedTokens: generated, generatedTokensPerSecond: total > 0 ? Double(generated) / total : 0,
                               totalSeconds: total, timingSource: "wall clock")
    }

    private func chatCompletions(_ request: HTTPRequest, agentID: String, http: HTTPConnection, connection: UUID) async {
        guard case .object(var body) = (try? JSONValue.decode(request.body, limit: Limits.gatewayBodyBytes)) ?? .null else {
            await http.sendJSON(status: 400, Self.error(GatewayError.badRequest("The request body must be a JSON object.")))
            return
        }
        guard case .array(let messages) = body["messages"] ?? .null, !messages.isEmpty else {
            await http.sendJSON(status: 400, Self.error(GatewayError.badRequest("`messages` must be a non-empty array.")))
            return
        }
        var requested = body["model"]?.string ?? ""
        if requested == Self.selectedModelAlias { requested = "" }
        // An unknown model is refused before it takes a place in line.
        if !requested.isEmpty, !((try? await store.installedModels()) ?? []).contains(where: { $0.id == requested }) {
            await http.sendJSON(status: 404, Self.error(GatewayError.modelNotFound(requested)))
            return
        }
        let stream = body["stream"]?.bool ?? false
        let cap = configuration.maxTokensCap
        for key in ["max_tokens", "max_completion_tokens"] {
            if let value = body[key]?.int { body[key] = .number(Double(min(max(value, 1), cap))) }
        }
        if body["max_tokens"] == nil && body["max_completion_tokens"] == nil { body["max_tokens"] = .number(Double(cap)) }
        let entry = ModelSlotEntry(agentID: agentID, modelID: requested.isEmpty ? nil : requested)
        // Nothing is written while a request waits in line, for the model (a load or a
        // restart) or for the model's answer, so a client that leaves then is noticed by
        // watching for it to close. Once the answer starts, a failed write notices instead.
        let leaving = Task { [weak self] in
            await http.waitForPeerClose()
            if !Task.isCancelled { await self?.disconnected(connection) }
        }
        defer { leaving.cancel() }
        do {
            try await admit(entry, connection: connection)
        } catch {
            if case GatewayError.busy = error {
                stats.rejectedBusy += 1
                notify(GatewayNotice(agentID: agentID, kind: .busy))
            }
            await http.sendJSON(status: (error as? GatewayError)?.status ?? 499, Self.error(error),
                                extraHeaders: error is GatewayError ? ["Retry-After": "2"] : [:])
            return
        }
        defer { release(entry) }
        // Resolved when served, not when queued: a model switched or removed while the request
        // waited is handled here, by the slot holder, so two models are never loaded at once.
        let models = (try? await store.installedModels()) ?? []
        let selected = (try? await store.setting("local_model_id")) ?? nil
        guard let model = models.first(where: { $0.id == requested }) ?? (requested.isEmpty ? models.first(where: { $0.id == selected }) : nil) else {
            await http.sendJSON(status: 404, Self.error(GatewayError.modelNotFound(requested)))
            return
        }
        let upstream: UpstreamEndpoint
        do {
            upstream = try await ensureModel(model, agentID: agentID)
        } catch let error as GatewayError {
            await http.sendJSON(status: error.status, Self.error(error), extraHeaders: ["Retry-After": "30"])
            return
        } catch {
            // The model couldn't load, or its restart after a crash gave up.
            await http.sendJSON(status: 503, Self.error(GatewayError.unavailable(error.localizedDescription)), extraHeaders: ["Retry-After": "30"])
            return
        }
        body["model"] = .string(upstream.modelAlias)
        // The context budget: count the prompt as the model will see it (chat template and tools
        // included). If the runtime can't count, the model's own context limit still applies.
        let budgetTokens = ContextBudget.effective(agentBudget: contextBudgets[agentID], modelContext: model.contextLength)
        if let promptTokens = await provider.promptTokens(.object(body)) {
            let budget = ContextBudget(budgetTokens: budgetTokens, promptTokens: promptTokens)
            guard budget.fits else {
                stats.rejectedContext += 1
                let notice = GatewayNotice(agentID: agentID, kind: .contextTooLarge(promptTokens: promptTokens, budgetTokens: budgetTokens))
                notify(notice)
                log.info("gateway_context_refused", "agent \(agentID) prompt \(promptTokens) budget \(budgetTokens)")
                await http.sendJSON(status: 400, Self.error(GatewayError.contextTooLarge(notice.message)))
                return
            }
            for key in ["max_tokens", "max_completion_tokens"] {
                if let value = body[key]?.int, value > budget.maxReplyTokens { body[key] = .number(Double(max(1, budget.maxReplyTokens))) }
            }
        }
        log.info("gateway_request", "agent \(agentID) model \(model.id) stream \(stream)")
        // The agent's own bytes go to the model with only these members changed: re-encoding
        // the whole body would sort every key, tool schemas included (D38).
        let changed = ["model", "max_tokens", "max_completion_tokens"].compactMap { key in body[key].map { (key: key, value: $0) } }
        let forwardBody = JSONObjectEdit.setting(changed, in: request.body) ?? (try? JSONValue.object(body).encoded())
        var current = upstream
        var reconnects = 0
        var responseStarted = false
        forwarding: while true {
            var forward = URLRequest(url: current.baseURL.appendingPathComponent("v1/chat/completions"))
            forward.httpMethod = "POST"
            forward.timeoutInterval = 600
            forward.setValue("application/json", forHTTPHeaderField: "Content-Type")
            forward.setValue("Bearer \(current.apiKey)", forHTTPHeaderField: "Authorization")
            forward.httpBody = forwardBody
            do {
                let (bytes, response) = try await session().bytes(for: forward)
                leaving.cancel()
                let status = (response as? HTTPURLResponse)?.statusCode ?? 502
                let type = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Type") ?? "application/json"
                if stream && status == 200 {
                    try await http.startChunked(status: 200, contentType: "text/event-stream")
                    responseStarted = true
                    var events = CompletionEvents()
                    defer { bytes.task.cancel() }
                    for try await byte in bytes {
                        guard let event = try events.append(byte) else { continue }
                        let done = CompletionEvents.isDone(event)
                        if done { markDelivered(connection) }
                        try await http.sendChunk(event)
                        if done { break }
                    }
                    guard delivered.contains(connection) else {
                        throw GatewayError.unavailable("The local model stopped before the reply was complete. Check the partial text before retrying.")
                    }
                    try await http.endChunked()
                } else {
                    var data = Data()
                    defer { bytes.task.cancel() }
                    for try await byte in bytes {
                        guard data.count < Limits.gatewayBodyBytes else {
                            throw GatewayError.unavailable("The local model sent an oversized response.")
                        }
                        data.append(byte)
                    }
                    markDelivered(connection)
                    responseStarted = true
                    await http.send(status: status, contentType: type, body: data)
                }
            } catch {
                if delivered.contains(connection) {
                    // The whole reply was produced; the client left while the last bytes went out.
                    log.info("gateway_client_left_after_reply", "agent \(agentID)")
                } else if Task.isCancelled || error is CancellationError || (error as? URLError)?.code == .cancelled {
                    log.info("gateway_cancelled", "agent \(agentID)")
                } else if let urlError = error as? URLError, !responseStarted {
                    // The model runtime may have stopped. Wait for its restart (the slot is held, so
                    // other requests wait in line) instead of answering 502.
                    let recovered: UpstreamEndpoint?
                    do {
                        recovered = try await provider.upstreamFailed(current, model: model,
                                                                     file: modelsDirectory.appendingPathComponent(model.fileName))
                    } catch {
                        log.info("gateway_runtime_gave_up", "agent \(agentID)")
                        await http.sendJSON(status: 503, Self.error(GatewayError.unavailable(error.localizedDescription)),
                                            extraHeaders: ["Retry-After": "30"])
                        break forwarding
                    }
                    guard let recovered else {
                        await http.sendJSON(status: 502, Self.error(GatewayError.unavailable(urlError.localizedDescription)))
                        break forwarding
                    }
                    if urlError.code == .cannotConnectToHost, reconnects < 2 {
                        // The request never reached the stopped runtime: send it to the restarted one.
                        reconnects += 1
                        log.info("gateway_resent_after_restart", "agent \(agentID)")
                        current = recovered
                        continue forwarding
                    }
                    // The runtime stopped while working on this request. Retrying could stop it again,
                    // so the agent decides; the model is back.
                    log.info("gateway_runtime_stopped_mid_request", "agent \(agentID)")
                    await http.sendJSON(status: 503, Self.error(GatewayError.unavailable(
                        "The local model stopped while answering this request and has restarted. Try again.")),
                        extraHeaders: ["Retry-After": "1"])
                } else if responseStarted {
                    // Mid-stream: the status has gone out, so end the stream with an error event.
                    let failure = error as? GatewayError ?? .unavailable(error.localizedDescription)
                    let event = (try? Self.error(failure).encoded()) ?? Data()
                    try? await http.sendChunk(Data("data: ".utf8) + event + Data("\n\n".utf8))
                    try? await http.endChunked()
                } else {
                    let failure = error as? GatewayError ?? .unavailable(error.localizedDescription)
                    await http.sendJSON(status: 502, Self.error(failure))
                }
            }
            break forwarding
        }
        await provider.noteActivity()
    }

    /// A plugin inside the agent (ShadowCode's OpenClaw guard) asks before a tool changes
    /// something. Answered when the user decides, so the request stays open; if the plugin
    /// gives up (the agent's turn was cancelled), the question is withdrawn.
    private func toolApproval(_ request: HTTPRequest, agentID: String, http: HTTPConnection) async {
        guard let body = try? JSONValue.decode(request.body, limit: Limits.gatewayBodyBytes), body.object != nil else {
            await http.sendJSON(status: 400, Self.error(GatewayError.badRequest("The request body must be a JSON object.")))
            return
        }
        guard let handler = toolApprovalHandler else {
            await http.sendJSON(status: 200, ToolApprovalDecision.deny("ShadowCode isn't taking approvals right now.").json)
            return
        }
        let work = Task { await handler(agentID, body) }
        let watcher = Task {
            await http.waitForPeerClose()
            work.cancel()
        }
        let decision = await withTaskCancellationHandler {
            await work.value
        } onCancel: {
            work.cancel()
            watcher.cancel()
            http.close()
        }
        watcher.cancel()
        if !Task.isCancelled { await http.sendJSON(status: 200, decision.json) }
    }

    /// Checks that a browser `Origin` header names only loopback (strict RFC 6454 origin, never `null` or pathful URLs).
    static func isAllowedLoopbackOrigin(_ raw: String) -> Bool {
        let lower = raw.trimmingCharacters(in: .whitespaces).lowercased()
        guard let parts = URLComponents(string: lower),
              let scheme = parts.scheme, scheme == "http" || scheme == "https",
              parts.user == nil, parts.password == nil,
              parts.path.isEmpty, parts.query == nil, parts.fragment == nil,
              let host = parts.host else { return false }
        let bareHost = host.hasPrefix("[") && host.hasSuffix("]") ? String(host.dropFirst().dropLast()) : host
        return bareHost == "127.0.0.1" || bareHost == "localhost" || bareHost == "::1"
    }

    /// ShadowCode's tool server. POST only (no server-sent stream); a browser page can't call
    /// it (any Origin other than this Mac is refused, as MCP's transport rules ask).
    private func actions(_ request: HTTPRequest, http: HTTPConnection) async {
        if let origin = request.headers["origin"], !Self.isAllowedLoopbackOrigin(origin) {
            await http.sendJSON(status: 403, Self.error(GatewayError.unauthorized))
            return
        }
        guard request.method == "POST" else {
            await http.send(status: 405, contentType: "application/json", body: Data(), extraHeaders: ["Allow": "POST"])
            return
        }
        guard let handler = actionHandler else {
            await http.sendJSON(status: 503, Self.error(GatewayError.unavailable("ShadowCode's tools aren't available right now.")))
            return
        }
        // A tool call waits for the person's answer; if the agent hangs up, it is withdrawn.
        let body = request.body
        let authorization = request.headers["authorization"]
        let work = Task { await handler(authorization, body) }
        let watcher = Task {
            await http.waitForPeerClose()
            work.cancel()
        }
        let (status, reply) = await withTaskCancellationHandler {
            await work.value
        } onCancel: {
            work.cancel()
            watcher.cancel()
            http.close()
        }
        watcher.cancel()
        guard !Task.isCancelled else { return }
        if status == 401 { stats.rejectedAuth += 1 }
        if let reply {
            await http.sendJSON(status: status, reply)
        } else {
            await http.send(status: status, contentType: "application/json", body: Data())
        }
    }

    static func error(_ error: Error) -> JSONValue {
        let gateway = error as? GatewayError
        return ["error": ["message": .string(Redactor.redact(gateway?.message ?? error.localizedDescription)),
                          "type": .string(gateway?.type ?? "server_error"), "code": gateway.map { .string($0.code) } ?? .null]]
    }
}

enum GatewayError: Error {
    case unauthorized, busy, tooLarge, notFound(String), modelNotFound(String), badRequest(String), unavailable(String)
    case contextTooLarge(String), memoryPressure(String)

    var status: Int {
        switch self {
        case .unauthorized: 401
        case .busy: 429
        case .tooLarge: 413
        case .notFound, .modelNotFound: 404
        case .badRequest, .contextTooLarge: 400
        case .unavailable, .memoryPressure: 503
        }
    }
    var type: String {
        switch self {
        case .unauthorized: "authentication_error"
        case .busy: "rate_limit_error"
        case .unavailable, .memoryPressure: "server_error"
        default: "invalid_request_error"
        }
    }
    var code: String {
        switch self {
        case .unauthorized: "invalid_api_key"
        case .busy: "busy"
        case .tooLarge: "request_too_large"
        case .notFound: "not_found"
        case .modelNotFound: "model_not_found"
        case .badRequest: "invalid_request"
        case .unavailable: "local_model_unavailable"
        case .contextTooLarge: "context_length_exceeded"
        case .memoryPressure: "memory_pressure"
        }
    }
    var message: String {
        switch self {
        case .contextTooLarge(let text), .memoryPressure(let text): text
        case .unauthorized: "This key isn't valid for the ShadowCode gateway."
        case .busy: "The local model is busy. Try again in a moment."
        case .tooLarge: "The request is too large."
        case .notFound(let path): "Not found: \(path)"
        case .modelNotFound(let id): "No local model named \"\(id)\" is installed."
        case .badRequest(let text): text
        case .unavailable(let text): "The local model isn't available: \(text)"
        }
    }
}

final class OnceFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var taken = false
    func take() -> Bool { lock.withLock { defer { taken = true }; return !taken } }
}

extension Duration {
    var seconds: Double { Double(components.seconds) + Double(components.attoseconds) / 1e18 }
}
