import Darwin
import Foundation

/// What the gateway needs from a local inference backend. One implementation ships
/// (llama.cpp's llama-server with Metal); MLX LM was measured and not chosen (see
/// DESIGN_DECISIONS.md), and could be added behind this protocol without touching the
/// gateway or the agents.
public protocol InferenceProvider: Actor {
    var status: ProviderStatus { get }
    /// Loads the model if needed and returns the upstream endpoint and its private key.
    func ensureRunning(model: InstalledModel, file: URL) async throws -> UpstreamEndpoint
    /// Unloads the model and stops the backend.
    func stop() async
    /// Called when a request finishes, to restart the idle-unload timer.
    func noteActivity()
    func statusUpdates() -> AsyncStream<ProviderStatus>
    /// The model loaded now, if any.
    var loadedModelID: String? { get }
    /// How many tokens this chat request's prompt is for the loaded model (chat template and
    /// tools included), or nil when it can't be counted.
    func promptTokens(_ body: JSONValue) async -> Int?
    /// A request to `stale` couldn't connect or lost its connection before any reply. If the
    /// runtime behind it stopped, waits (bounded) for the restart and returns the endpoint to
    /// use now, or throws if the restart gave up. Nil when that runtime is still running, so
    /// the failure was something else.
    func upstreamFailed(_ stale: UpstreamEndpoint, model: InstalledModel, file: URL) async throws -> UpstreamEndpoint?
    /// Stops a load in progress that nobody waits for any more (the request that started it
    /// was cancelled and no one in line needs the model). A load otherwise outlives the
    /// request that started it, so the next request for the same model joins it.
    func cancelLoad() async
}

extension InferenceProvider {
    public func upstreamFailed(_ stale: UpstreamEndpoint, model: InstalledModel, file: URL) async throws -> UpstreamEndpoint? { nil }
    public func cancelLoad() async {}
}

public struct UpstreamEndpoint: Sendable, Equatable {
    public var baseURL: URL
    public var apiKey: String
    public var modelAlias: String
}

public enum ProviderStatus: Sendable, Equatable {
    case stopped
    case loading(modelID: String)
    case ready(modelID: String, pid: Int32)
    case restarting(modelID: String, attempt: Int, inSeconds: Int)
    case failed(reason: String)

    public var label: String {
        switch self {
        case .stopped: "Not loaded"
        case .loading: "Loading…"
        case .ready: "Ready"
        case .restarting(_, let attempt, let seconds): "Restarting (try \(attempt)) in \(seconds) s"
        case .failed(let reason): reason
        }
    }
}

/// llama.cpp `llama-server`, built with Metal for arm64 and shipped in the app bundle.
/// Started under the watchdog on a random loopback port with a random key (passed in the
/// environment, not on the command line), health-checked, restarted with backoff if it
/// crashes, and unloaded after a quiet period so the model's memory goes back to macOS.
public actor LlamaServerProvider: InferenceProvider {
    public private(set) var status: ProviderStatus = .stopped {
        didSet { for continuation in watchers.values { continuation.yield(status) } }
    }
    private var process: ManagedProcess?
    private var endpoint: UpstreamEndpoint?
    private var current: (model: InstalledModel, file: URL)?
    private var supervisor: Task<Void, Never>?
    private var idleTask: Task<Void, Never>?
    private var watchers: [UUID: AsyncStream<ProviderStatus>.Continuation] = [:]
    private var failures: [Date] = []
    /// Requests waiting for a crash restart in progress; resumed when it ends either way.
    private var restartWaiters: [UUID: CheckedContinuation<Void, Never>] = [:]
    /// From a crash until its restart has loaded (or given up), backoff and load included.
    private var restartInProgress = false
    /// A load in progress. It belongs to the provider, not to the request that started it:
    /// a request cancelled during the load stops waiting, and the next request for the same
    /// model joins the load instead of starting the runtime again (KNOWN_ISSUES 47).
    private var load: (id: UUID, modelID: String, task: Task<Void, Never>)?
    /// Each waiter with the load it waits for (a stop or a switch can start another meanwhile).
    private var loadWaiters: [UUID: (load: UUID, waiter: CheckedContinuation<UpstreamEndpoint, Error>)] = [:]
    public private(set) var lastLoadDuration: Duration?
    private let log = Log("inference")
    private let binary: URL?
    private let logDirectory: URL
    public private(set) var memoryBudget: Int64
    public var idleUnloadAfter: Duration
    private let backoffUnit: Duration

    public init(binary: URL? = HelperLocator.url("llama-server"), logDirectory: URL,
                memoryBudget: Int64 = MemoryBudget.defaultBudget(), idleUnloadAfter: Duration = .seconds(15 * 60),
                backoffUnit: Duration = .seconds(1)) {
        self.backoffUnit = backoffUnit
        self.binary = binary
        self.logDirectory = logDirectory
        self.memoryBudget = memoryBudget
        self.idleUnloadAfter = idleUnloadAfter
    }

    deinit {
        for stream in watchers.values { stream.finish() }
    }

    public func statusUpdates() -> AsyncStream<ProviderStatus> {
        let (stream, continuation) = AsyncStream.makeStream(of: ProviderStatus.self, bufferingPolicy: .bufferingNewest(1))
        let id = UUID()
        watchers[id] = continuation
        continuation.yield(status)
        continuation.onTermination = { [weak self] _ in Task { await self?.removeWatcher(id) } }
        return stream
    }

    private func removeWatcher(_ id: UUID) { watchers[id] = nil }

    public func setIdleUnload(_ duration: Duration) { idleUnloadAfter = duration }
    public func setMemoryBudget(_ bytes: Int64) { memoryBudget = max(0, bytes) }

    public func ensureRunning(model: InstalledModel, file: URL) async throws -> UpstreamEndpoint {
        idleTask?.cancel()
        // A crash restart is in progress: wait for it rather than start a second runtime (and
        // reset the crash count). Bounded by the backoff (at most 16 s a try) and the load
        // timeout of each try; the supervisor gives up after 5 crashes in 10 minutes.
        var waited = false
        while restartPending(for: model) {
            waited = true
            try await waitForRestart()
        }
        if let endpoint, current?.model.id == model.id, process?.isRunning == true, case .ready = status { return endpoint }
        if let load, load.modelID == model.id, current?.model.id == model.id { return try await waitForLoad() }
        if waited, current?.model.id == model.id {
            let reason = if case .failed(let reason) = status { reason } else { "The model runtime stopped and didn't restart." }
            throw ShadowError.unavailable(reason: reason, nextStep: "Try again in a moment, or choose the model again in Models.")
        }
        if current?.model.id != model.id { await stop() }
        if let need = ModelCatalog.entry(model.id)?.estimatedMemoryBytes, need > memoryBudget {
            throw ShadowError.unavailable(
                reason: "\(model.name) needs about \(Self.gb(need)) of memory, more than the \(Self.gb(memoryBudget)) set aside for local models.",
                nextStep: "Raise the memory limit in Settings › Local Models, or choose a smaller model.")
        }
        current = (model, file)
        failures.removeAll()
        let loadID = UUID()
        let task = Task { [weak self] in
            guard let self else { return }
            let result: Result<UpstreamEndpoint, Error>
            do { result = .success(try await self.launch()) } catch { result = .failure(error) }
            await self.loadEnded(loadID, result)
        }
        load = (loadID, model.id, task)
        return try await waitForLoad()
    }

    /// Waits for the load in progress. A cancelled caller stops waiting at once; the load goes
    /// on (see `cancelLoad`).
    private func waitForLoad() async throws -> UpstreamEndpoint {
        let id = UUID()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (waiter: CheckedContinuation<UpstreamEndpoint, Error>) in
                if Task.isCancelled { waiter.resume(throwing: CancellationError()); return }
                guard let load else {
                    waiter.resume(throwing: ShadowError.unavailable(reason: "The model was unloaded before it finished loading.", nextStep: "Try again."))
                    return
                }
                loadWaiters[id] = (load.id, waiter)
            }
        } onCancel: {
            Task { await self.stopWaitingForLoad(id) }
        }
    }

    private func stopWaitingForLoad(_ id: UUID) { loadWaiters.removeValue(forKey: id)?.waiter.resume(throwing: CancellationError()) }

    private func loadEnded(_ loadID: UUID, _ result: Result<UpstreamEndpoint, Error>) {
        if load?.id == loadID { load = nil }
        let ids = loadWaiters.filter { $0.value.load == loadID }.map(\.key)
        for id in ids { loadWaiters.removeValue(forKey: id)?.waiter.resume(with: result) }
    }

    public func cancelLoad() async {
        guard let load else { return }
        log.info("model_load_abandoned", load.modelID)
        load.task.cancel()
        await load.task.value
    }

    /// The runtime exited and the supervisor is handling it (or is about to: the process has
    /// seen its exit before the supervisor's task ran).
    private func restartPending(for model: InstalledModel) -> Bool {
        guard current?.model.id == model.id else { return false }
        if restartInProgress { return true }
        if let process, !process.isRunning { return true }
        return false
    }

    private func endRestartWait() {
        let waiting = restartWaiters.values
        restartWaiters.removeAll()
        for waiter in waiting { waiter.resume() }
    }

    /// Waits for the restart to end; a cancelled request (the agent left) stops waiting at once,
    /// so it doesn't hold the model slot until the restart is over.
    private func waitForRestart() async throws {
        let id = UUID()
        await withTaskCancellationHandler {
            await withCheckedContinuation { (waiter: CheckedContinuation<Void, Never>) in
                if Task.isCancelled { waiter.resume() } else { restartWaiters[id] = waiter }
            }
        } onCancel: {
            Task { await self.stopWaiting(id) }
        }
        try Task.checkCancellation()
    }

    private func stopWaiting(_ id: UUID) { restartWaiters.removeValue(forKey: id)?.resume() }

    public func upstreamFailed(_ stale: UpstreamEndpoint, model: InstalledModel, file: URL) async throws -> UpstreamEndpoint? {
        if endpoint == stale, let child = process {
            // Give the runtime's exit a moment to be noticed: a refused connection can come
            // just before the process reports that it has gone.
            let deadline = ContinuousClock.now + .seconds(2)
            while child.isRunning && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(20)) }
            if child.isRunning, process === child { return nil }
        }
        return try await ensureRunning(model: model, file: file)
    }

    private static func gb(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .memory)
    }

    private func launch() async throws -> UpstreamEndpoint {
        // Stopped before the load began: start nothing.
        try Task.checkCancellation()
        guard let (model, file) = current else { throw ShadowError.notFound("No model is selected.") }
        guard let binary else {
            throw ShadowError.unavailable(reason: "The local model runtime is missing from this copy of ShadowCode.",
                                          nextStep: "Reinstall ShadowCode.")
        }
        guard FileManager.default.fileExists(atPath: file.path) else {
            throw ShadowError.unavailable(reason: "\(model.name) isn't on this Mac any more.",
                                          nextStep: "Download it again in Models.")
        }
        status = .loading(modelID: model.id)
        let port = try Self.freeLoopbackPort()
        let key = Tokens.random()
        var environment = LaunchSpec.baseEnvironment(home: NSHomeDirectory())
        environment["LLAMA_API_KEY"] = key
        let threads = max(2, ProcessInfo.processInfo.activeProcessorCount / 2)
        let spec = LaunchSpec(executable: binary, arguments: [
            "--model", file.path, "--alias", model.id, "--host", "127.0.0.1", "--port", String(port),
            "--n-gpu-layers", "999", "--ctx-size", String(model.contextLength), "--flash-attn", "on",
            "--cache-type-k", "q8_0", "--cache-type-v", "q8_0", "--parallel", "1", "--threads", String(threads),
            "--no-webui", "--jinja", "--metrics",
        ], environment: environment, grace: 5)
        try FileManager.default.createDirectory(at: logDirectory, withIntermediateDirectories: true)
        let started = ContinuousClock.now
        let child = try ManagedProcess(spec: spec, stderrLog: logDirectory.appendingPathComponent("llama-server.log"))
        process = child
        let upstream = UpstreamEndpoint(baseURL: URL(string: "http://127.0.0.1:\(port)")!, apiKey: key, modelAlias: model.id)
        do {
            try await waitUntilHealthy(upstream, child: child, timeout: .seconds(180))
            // Unloaded (or switched) while it came up: that stop already set the status.
            guard process === child else { throw CancellationError() }
        } catch {
            await child.stop()
            guard process === child else { throw error }
            process = nil
            // Abandoned on purpose (nobody waits for it any more): a stop, not a failure.
            status = error is CancellationError ? .stopped : .failed(reason: "\(model.name) didn't start: \(error.localizedDescription)")
            throw error
        }
        endpoint = upstream
        status = .ready(modelID: model.id, pid: child.pid)
        lastLoadDuration = ContinuousClock.now - started
        log.metric("model_loaded", "\(lastLoadDuration ?? .zero)")
        supervise(child)
        scheduleIdleUnload()
        return upstream
    }

    private func waitUntilHealthy(_ upstream: UpstreamEndpoint, child: ManagedProcess, timeout: Duration) async throws {
        let deadline = ContinuousClock.now + timeout
        var request = URLRequest(url: upstream.baseURL.appendingPathComponent("health"))
        request.timeoutInterval = 2
        while ContinuousClock.now < deadline {
            guard child.isRunning else {
                let detail = child.recentErrors.split(separator: "\n").suffix(3).joined(separator: " ")
                throw ShadowError.processFailed("The model runtime exited. \(detail)")
            }
            if let (data, response) = try? await URLSession.shared.data(for: request),
               (response as? HTTPURLResponse)?.statusCode == 200,
               (try? JSONValue.decode(data))?["status"].string == "ok" {
                return
            }
            try await Task.sleep(for: .milliseconds(200))
        }
        throw ShadowError.timeout("The model took longer than \(timeout) to load.")
    }

    /// Restarts after an unexpected exit: 1, 2, 4, 8, 16 s; gives up after 5 crashes in 10 minutes.
    private func supervise(_ child: ManagedProcess) {
        supervisor?.cancel()
        supervisor = Task { [weak self] in
            let code = await child.waitForExit()
            await self?.childExited(child, code: code)
        }
    }

    private func childExited(_ child: ManagedProcess, code: Int32) async {
        guard process === child, let model = current?.model else { return } // a deliberate stop
        restartInProgress = true
        defer { restartInProgress = false; endRestartWait() }
        process = nil
        endpoint = nil
        let now = Date.now
        failures = failures.filter { now.timeIntervalSince($0) < 600 } + [now]
        log.error("model_runtime_exited", "code \(code) \(child.recentErrors.suffix(300))")
        guard failures.count <= 5 else {
            status = .failed(reason: "The model runtime keeps stopping (exit \(code)). It won't be restarted automatically.")
            return
        }
        let delay = 1 << (failures.count - 1)
        status = .restarting(modelID: model.id, attempt: failures.count, inSeconds: delay)
        try? await Task.sleep(for: backoffUnit * delay)
        guard current?.model.id == model.id, process == nil else { return }
        _ = try? await launch()
    }

    public func noteActivity() { scheduleIdleUnload() }

    private func scheduleIdleUnload() {
        idleTask?.cancel()
        let after = idleUnloadAfter
        idleTask = Task { [weak self] in
            try? await Task.sleep(for: after)
            guard !Task.isCancelled else { return }
            await self?.unloadForIdle()
        }
    }

    private func unloadForIdle() async {
        log.info("model_idle_unload")
        await stop()
    }

    public func stop() async {
        idleTask?.cancel()
        supervisor?.cancel()
        // The load's own waiters hear when it ends; a new request starts a new load.
        load?.task.cancel()
        load = nil
        let child = process
        process = nil
        endpoint = nil
        await child?.stop()
        status = .stopped
        endRestartWait()
    }

    /// Physical memory of the runtime (weights, KV cache and Metal buffers), for the usage display.
    /// Memory the loaded model uses: the server's physical footprint (KV cache, compute buffers)
    /// plus its weights. llama.cpp maps the weights from the model file for Metal, and mapped
    /// file pages are not part of the footprint, so they are added from the file size.
    /// Measured on an M6: Qwen3 4B at 64K 4.92 GB footprint + 2.50 GB weights (estimate 7.68);
    /// Muse Glimmer 30B IQ3_M at 64K 0.95 GB footprint + 12.82 GB weights (estimate 12.95).
    /// llama-server's resident memory (Metal buffers, KV cache and the mapped weights it has
    /// touched), for the resource monitor.
    public func residentBytes() -> Int64? {
        guard let pid = process?.programPID else { return nil }
        return SystemMemory.resident(pid)
    }

    public var loadedModelID: String? {
        if case .ready(let id, _) = status { return id }
        return nil
    }

    /// llama-server's `/metrics` counters, when a model is loaded.
    public func metrics() async -> ServerMetrics? {
        guard let endpoint, case .ready = status else { return nil }
        var request = URLRequest(url: endpoint.baseURL.appendingPathComponent("metrics"), timeoutInterval: 2)
        request.setValue("Bearer \(endpoint.apiKey)", forHTTPHeaderField: "Authorization")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return ServerMetrics.parse(String(decoding: data.prefix(256_000), as: UTF8.self))
    }

    /// Counts with llama-server itself: `/apply-template` renders the request the way the
    /// model sees it, `/tokenize` counts it. Only while a model is loaded; a few ms.
    public func promptTokens(_ body: JSONValue) async -> Int? {
        guard let endpoint, case .ready = status else { return nil }
        func post(_ path: String, _ payload: JSONValue) async -> JSONValue? {
            var request = URLRequest(url: endpoint.baseURL.appendingPathComponent(path), timeoutInterval: 15)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(endpoint.apiKey)", forHTTPHeaderField: "Authorization")
            request.httpBody = try? payload.encoded()
            guard let (data, response) = try? await URLSession.shared.data(for: request),
                  (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return try? JSONValue.decode(data, limit: 64 << 20)
        }
        var templated: [String: JSONValue] = [:]
        for key in ["messages", "tools", "tool_choice", "chat_template_kwargs"] where !body[key].isNull { templated[key] = body[key] }
        guard let prompt = await post("apply-template", .object(templated))?["prompt"].string,
              let tokens = await post("tokenize", ["content": .string(prompt), "add_special": true])?["tokens"].array else { return nil }
        return tokens.count
    }

    public func footprintBytes() -> Int64? {
        guard let footprint = process?.footprintBytes else { return nil }
        return footprint + (current?.model.sizeBytes ?? 0)
    }

    static func freeLoopbackPort() throws -> UInt16 {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { throw ShadowError.processFailed("Couldn't reserve a local port.") }
        defer { close(fd) }
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        address.sin_port = 0
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, length) }
        }
        guard bound == 0 else { throw ShadowError.processFailed("Couldn't reserve a local port.") }
        _ = withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &length) }
        }
        return UInt16(bigEndian: address.sin_port)
    }
}
