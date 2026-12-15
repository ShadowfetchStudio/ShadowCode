import Foundation
import Network

/// The shared local inference gateway: one OpenAI-compatible endpoint on the loopback
/// interface that every connected agent can use, backed by one model loaded once.
///
/// * Listens on 127.0.0.1 only; each agent gets its own bearer token (kept in the
///   Keychain, compared in constant time) and can be cut off on its own.
/// * Implements the subset agents need: `GET /v1/models`, `POST /v1/chat/completions`
///   (streaming and not). Anything else is 404.
/// * Bounded: one request runs at a time (the model has one slot), a few wait, the rest
///   get 429 with Retry-After. Bodies over 4 MB are refused; `max_tokens` is capped.
/// * Cancellation: if the agent disconnects, the model stops generating for it.
/// * No cloud fallback: when the local model can't run, the agent gets an error.
public actor InferenceGateway {
    public struct Configuration: Sendable {
        public var port: UInt16 = 0
        public var maxWaiting = 4
        public var maxTokensCap = 8_192
        public init() {}
    }

    public struct Stats: Sendable, Equatable {
        public var served = 0
        public var rejectedBusy = 0
        public var rejectedAuth = 0
        public var cancelled = 0
        public var active = 0
        public var waiting = 0
    }

    private let provider: any InferenceProvider
    private let store: Store
    private let secrets: SecretStore
    private let modelsDirectory: URL
    private let configuration: Configuration
    private var listener: NWListener?
    private var tokens: [String: String] = [:]
    private var running: [UUID: Task<Void, Never>] = [:]
    private var busy = false
    private var waiters: [(id: UUID, continuation: CheckedContinuation<Void, Error>)] = []
    public private(set) var stats = Stats()
    public private(set) var baseURL: URL?
    private let log = Log("gateway")
    private let queue = DispatchQueue(label: "com.shadowfetch.shadowcode.gateway")

    public init(provider: any InferenceProvider, store: Store, secrets: SecretStore, modelsDirectory: URL,
                configuration: Configuration = Configuration()) {
        self.provider = provider
        self.store = store
        self.secrets = secrets
        self.modelsDirectory = modelsDirectory
        self.configuration = configuration
    }

    // MARK: Lifecycle

    /// Starts listening and returns the base URL agents use (`http://127.0.0.1:<port>/v1`).
    @discardableResult
    public func start() async throws -> URL {
        if let baseURL { return baseURL }
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: configuration.port) ?? .any)
        parameters.acceptLocalOnly = true
        let listener: NWListener
        do { listener = try NWListener(using: parameters) } catch {
            throw ShadowError.unavailable(reason: "The local model gateway couldn't open a port: \(error.localizedDescription)",
                                          nextStep: "Choose another port in Settings › Local Models.")
        }
        let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
            let once = OnceFlag()
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if once.take() { continuation.resume(returning: listener.port?.rawValue ?? 0) }
                case .failed(let error):
                    if once.take() { continuation.resume(throwing: ShadowError.processFailed("Gateway: \(error.localizedDescription)")) }
                case .cancelled:
                    if once.take() { continuation.resume(throwing: ShadowError.cancelled) }
                default: break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                guard let self else { connection.cancel(); return }
                Task { await self.accept(connection) }
            }
            listener.start(queue: queue)
        }
        self.listener = listener
        let url = URL(string: "http://127.0.0.1:\(port)/v1")!
        baseURL = url
        log.metric("gateway_listening_port", String(port))
        return url
    }

    public func stop() async {
        listener?.cancel()
        listener = nil
        baseURL = nil
        cancelAll()
        await provider.stop()
    }

    /// Stops every request in flight (the user pressed Stop for everything).
    public func cancelAll() {
        for task in running.values { task.cancel() }
        for waiter in waiters { waiter.continuation.resume(throwing: CancellationError()) }
        waiters.removeAll()
        stats.waiting = 0
    }

    // MARK: Agent tokens

    private static func account(_ agentID: String) -> String { "gateway-token.\(agentID)" }

    /// The agent's token, created on first use and stored only in the Keychain.
    public func token(for agentID: String) throws -> String {
        if let token = tokens[agentID] { return token }
        if let saved = try secrets.read(Self.account(agentID)) { tokens[agentID] = saved; return saved }
        let token = "sc-local-" + Tokens.random()
        try secrets.write(token, for: Self.account(agentID))
        tokens[agentID] = token
        return token
    }

    public func revoke(agentID: String) throws {
        tokens[agentID] = nil
        try secrets.delete(Self.account(agentID))
    }

    /// Loads tokens of known agents so they can authenticate after a restart.
    public func loadTokens(agentIDs: [String]) {
        for id in agentIDs where tokens[id] == nil {
            if let saved = try? secrets.read(Self.account(id)) { tokens[id] = saved }
        }
    }

    private func agent(forAuthorization header: String?) -> String? {
        guard let header, header.lowercased().hasPrefix("bearer ") else { return nil }
        let presented = String(header.dropFirst(7)).trimmingCharacters(in: .whitespaces)
        var match: String?
        for (agent, token) in tokens where Tokens.constantTimeEqual(token, presented) { match = agent }
        return match
    }

    // MARK: Admission (bounded queue)

    private func admit() async throws {
        if !busy { busy = true; stats.active = 1; return }
        guard waiters.count < configuration.maxWaiting else { throw GatewayError.busy }
        let id = UUID()
        stats.waiting = waiters.count + 1
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in waiters.append((id, continuation)) }
        } onCancel: {
            Task { await self.dropWaiter(id) }
        }
    }

    private func dropWaiter(_ id: UUID) {
        if let index = waiters.firstIndex(where: { $0.id == id }) {
            waiters.remove(at: index).continuation.resume(throwing: CancellationError())
            stats.waiting = waiters.count
        }
    }

    private func release() {
        if waiters.isEmpty { busy = false; stats.active = 0 } else {
            waiters.removeFirst().continuation.resume()
        }
        stats.waiting = waiters.count
    }

    // MARK: Connections

    private func accept(_ connection: NWConnection) {
        let id = UUID()
        let http = HTTPConnection(connection: connection, queue: queue)
        running[id] = Task { [weak self] in
            await self?.serve(http)
            await http.finish()
            await self?.finished(id)
        }
        http.onDisconnect = { [weak self] in Task { await self?.disconnected(id) } }
    }

    private func finished(_ id: UUID) { running[id] = nil }

    private func disconnected(_ id: UUID) {
        if let task = running[id] { task.cancel(); stats.cancelled += 1 }
    }

    private func serve(_ http: HTTPConnection) async {
        let request: HTTPRequest
        do { request = try await http.readRequest(bodyLimit: Limits.gatewayBodyBytes) } catch {
            await http.sendJSON(status: (error as? GatewayError)?.status ?? 400, Self.error(error))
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
            await chatCompletions(request, agentID: agentID, http: http)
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
        try await admit()
        defer { release() }
        _ = try await provider.ensureRunning(model: model, file: modelsDirectory.appendingPathComponent(model.fileName))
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
        try await admit()
        defer { release() }
        let clock = ContinuousClock()
        var loadSeconds: Double?
        if case .ready(let loaded, _) = await provider.status, loaded == model.id {} else {
            let started = clock.now
            _ = try await provider.ensureRunning(model: model, file: modelsDirectory.appendingPathComponent(model.fileName))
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
        let (data, response) = try await URLSession.shared.data(for: request)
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

    private func chatCompletions(_ request: HTTPRequest, agentID: String, http: HTTPConnection) async {
        guard case .object(var body) = (try? JSONValue.decode(request.body, limit: Limits.gatewayBodyBytes)) ?? .null else {
            await http.sendJSON(status: 400, Self.error(GatewayError.badRequest("The request body must be a JSON object.")))
            return
        }
        guard case .array(let messages) = body["messages"] ?? .null, !messages.isEmpty else {
            await http.sendJSON(status: 400, Self.error(GatewayError.badRequest("`messages` must be a non-empty array.")))
            return
        }
        let models = (try? await store.installedModels()) ?? []
        let requested = body["model"]?.string ?? ""
        let selected = (try? await store.setting("local_model_id")) ?? nil
        guard let model = models.first(where: { $0.id == requested }) ?? (requested.isEmpty ? models.first(where: { $0.id == selected }) : nil) else {
            await http.sendJSON(status: 404, Self.error(GatewayError.modelNotFound(requested)))
            return
        }
        let stream = body["stream"]?.bool ?? false
        let cap = configuration.maxTokensCap
        for key in ["max_tokens", "max_completion_tokens"] {
            if let value = body[key]?.int { body[key] = .number(Double(min(max(value, 1), cap))) }
        }
        if body["max_tokens"] == nil && body["max_completion_tokens"] == nil { body["max_tokens"] = .number(Double(cap)) }
        do {
            try await admit()
        } catch {
            if case GatewayError.busy = error { stats.rejectedBusy += 1 }
            await http.sendJSON(status: (error as? GatewayError)?.status ?? 499, Self.error(error),
                                extraHeaders: error is GatewayError ? ["Retry-After": "2"] : [:])
            return
        }
        defer { release() }
        let upstream: UpstreamEndpoint
        do {
            upstream = try await provider.ensureRunning(model: model, file: modelsDirectory.appendingPathComponent(model.fileName))
        } catch {
            await http.sendJSON(status: 503, Self.error(GatewayError.unavailable(error.localizedDescription)))
            return
        }
        body["model"] = .string(upstream.modelAlias)
        var forward = URLRequest(url: upstream.baseURL.appendingPathComponent("v1/chat/completions"))
        forward.httpMethod = "POST"
        forward.timeoutInterval = 600
        forward.setValue("application/json", forHTTPHeaderField: "Content-Type")
        forward.setValue("Bearer \(upstream.apiKey)", forHTTPHeaderField: "Authorization")
        forward.httpBody = try? JSONValue.object(body).encoded()
        log.info("gateway_request", "agent \(agentID) model \(model.id) stream \(stream)")
        do {
            let (bytes, response) = try await URLSession.shared.bytes(for: forward)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 502
            let type = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Type") ?? "application/json"
            if stream && status == 200 {
                try await http.startChunked(status: 200, contentType: "text/event-stream")
                var line = Data()
                for try await byte in bytes {
                    line.append(byte)
                    if byte == 0x0A {
                        try await http.sendChunk(line)
                        line.removeAll(keepingCapacity: true)
                    }
                }
                if !line.isEmpty { try await http.sendChunk(line) }
                try await http.endChunked()
            } else {
                var data = Data()
                for try await byte in bytes { data.append(byte) }
                await http.send(status: status, contentType: type, body: data)
            }
            stats.served += 1
        } catch {
            if Task.isCancelled || error is CancellationError || (error as? URLError)?.code == .cancelled {
                log.info("gateway_cancelled", "agent \(agentID)")
            } else {
                await http.sendJSON(status: 502, Self.error(GatewayError.unavailable(error.localizedDescription)))
            }
        }
        await provider.noteActivity()
    }

    static func error(_ error: Error) -> JSONValue {
        let gateway = error as? GatewayError
        return ["error": ["message": .string(Redactor.redact(gateway?.message ?? error.localizedDescription)),
                          "type": .string(gateway?.type ?? "server_error"), "code": gateway.map { .string($0.code) } ?? .null]]
    }
}

enum GatewayError: Error {
    case unauthorized, busy, tooLarge, notFound(String), modelNotFound(String), badRequest(String), unavailable(String)

    var status: Int {
        switch self {
        case .unauthorized: 401
        case .busy: 429
        case .tooLarge: 413
        case .notFound, .modelNotFound: 404
        case .badRequest: 400
        case .unavailable: 503
        }
    }
    var type: String {
        switch self {
        case .unauthorized: "authentication_error"
        case .busy: "rate_limit_error"
        case .unavailable: "server_error"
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
        }
    }
    var message: String {
        switch self {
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
