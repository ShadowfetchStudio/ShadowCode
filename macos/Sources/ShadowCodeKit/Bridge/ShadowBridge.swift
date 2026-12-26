import Foundation

/// What ShadowBridge may do in T3 Code. Stage 1 ships Read only; stage 2 adds Supervised
/// (launch, message, stop up to T3's Supervised permission mode), never Full access by default.
public enum BridgeAccess: String, Sendable, Codable, Equatable {
    case readOnly = "read-only"

    /// The OAuth scope T3 Code grants for this level (`mcpClientScopes` in T3's contracts).
    public var expectedScope: Set<String> { ["orchestration:read"] }
    public var label: String { "Read only" }
}

/// A saved connection to one T3 Code environment. The access token is not here: it lives
/// only in the Keychain (account `t3bridge.token`).
public struct BridgeConnection: Sendable, Codable, Equatable {
    public var mcpURL: URL
    public var server: T3OAuth.AuthorizationServer
    public var clientID: String
    public var access: BridgeAccess
    public var grantedScope: String
    public var expiresAt: Date
    public var connectedAt: Date
    public var serverName: String
    public var serverVersion: String
    public var supportsEvents: Bool
    /// T3 project IDs the user chose to share with ShadowCode. Nothing else is read.
    public var projectScope: [String]
    public var scopeChosen: Bool

    public var host: String {
        guard let host = mcpURL.host else { return mcpURL.absoluteString }
        return mcpURL.port.map { "\(host):\($0)" } ?? host
    }
}

/// How the live link to T3 Code is doing, in words for the status line.
public enum BridgeLink: Sendable, Equatable {
    case notConnected
    /// Signed in; the user hasn't chosen projects yet.
    case choosingProjects
    case connecting
    /// Following T3 Code's event stream.
    case live
    /// The server offers no events: ShadowBridge checks on a timer.
    case polling
    case reconnecting(attempt: Int, retryAt: Date, reason: String)
    /// T3 Code no longer accepts the sign-in (30 days passed, or it was revoked).
    case expired

    public var label: String {
        switch self {
        case .notConnected: "Not connected"
        case .choosingProjects: "Choose projects to share"
        case .connecting: "Connecting…"
        case .live: "Live"
        case .polling: "Checking every few seconds"
        case .reconnecting(let attempt, _, let reason): "Reconnecting (attempt \(attempt)): \(reason)"
        case .expired: "Sign-in ended. Reconnect to continue."
        }
    }

    public var symbol: String {
        switch self {
        case .notConnected: "bolt.horizontal.circle"
        case .choosingProjects: "checklist"
        case .connecting: "arrow.triangle.2.circlepath"
        case .live: "dot.radiowaves.left.and.right"
        case .polling: "clock.arrow.2.circlepath"
        case .reconnecting: "wifi.exclamationmark"
        case .expired: "person.crop.circle.badge.exclamationmark"
        }
    }
}

/// The result of a genuine connection test, one line per step, as it happened.
public struct BridgeCheck: Sendable, Equatable {
    public struct Step: Sendable, Equatable, Identifiable {
        public var id: String { name }
        public var name: String
        public var detail: String
        public var passed: Bool
    }
    public var steps: [Step]
    public var projects: [T3Project]
    public var passed: Bool { !steps.isEmpty && steps.allSatisfy(\.passed) }
}

/// Measured from T3 Code's own event time to ShadowCode having the new state.
public struct BridgeLatency: Sendable, Equatable {
    public var event: String
    /// T3 Code's `occurredAt` → the event arrived here.
    public var receivedMs: Double
    /// T3 Code's `occurredAt` → Mission Control's data was updated (thread re-read included).
    public var appliedMs: Double
}

public struct BridgeSnapshot: Sendable, Equatable {
    public var connection: BridgeConnection?
    public var link: BridgeLink = .notConnected
    /// Every project T3 Code lists (for choosing the scope); only titles and folders.
    public var availableProjects: [T3Project] = []
    /// Threads in the shared projects, newest first.
    public var threads: [T3Thread] = []
    public var recentEvents: [T3Milestone] = []
    public var lastRefresh: Date?
    public var lastError: String?
    public var latencies: [BridgeLatency] = []

    public init() {}

    public var isConnected: Bool { connection != nil }
    public var scopedProjects: [T3Project] {
        guard let scope = connection?.projectScope else { return [] }
        return availableProjects.filter { scope.contains($0.id) }
    }
    public var needsInput: [T3Thread] { threads.filter { $0.phase == .needsInput } }
}

/// ShadowBridge: a connection to T3 Code through its official MCP endpoint and OAuth,
/// read-only in this stage. It keeps a read model of the shared projects' threads,
/// follows T3 Code's milestone events (reconnecting with backoff and resuming from the
/// last cursor) and stores each thread under its T3 ID. It never scrapes T3 Code, reads its
/// files, or calls a tool outside `T3ToolPolicy.readOnly`.
public actor ShadowBridge {
    public static let tokenAccount = "t3bridge.token"
    static let connectionKey = "bridge.connection"
    static func cursorKey(_ event: String) -> String { "bridge.cursor.\(event)" }

    private let store: Store
    private let secrets: SecretStore
    private let session: URLSession
    private let log = Log("bridge")
    private var snapshot = BridgeSnapshot()
    private var subscribers: [UUID: AsyncStream<BridgeSnapshot>.Continuation] = [:]
    private var client: MCPClient?
    private var monitor: Task<Void, Never>?
    private var pending: (signIn: T3OAuth.PendingSignIn, receiver: LoopbackReceiver, mcpURL: URL)?
    private var focused = false
    private var wake: CheckedContinuation<Void, Never>?
    /// Backoff before reconnect attempt n (1-based): 1, 2, 4, 8, 16, 32, then 60 s, ±20%.
    public nonisolated static func backoff(attempt: Int, jitter: Double = Double.random(in: -0.2...0.2)) -> Duration {
        let base = min(60.0, pow(2.0, Double(max(0, attempt - 1))))
        return .milliseconds(Int(base * (1 + jitter) * 1000))
    }
    /// How often thread lists are re-read: T3 Code sends no event when a thread starts, so
    /// new work appears within this time (sooner while Mission Control is open).
    public var pollInterval: Duration { focused ? .seconds(20) : .seconds(120) }
    var pollIntervalOverride: Duration?
    var backoffOverride: Duration?

    /// Tests: shorter timers.
    func configureForTests(poll: Duration?, backoff: Duration?) {
        pollIntervalOverride = poll
        backoffOverride = backoff
    }

    public init(store: Store, secrets: SecretStore) {
        self.store = store
        self.secrets = secrets
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCache = nil
        session = URLSession(configuration: config)
    }

    // MARK: Observing

    public func updates() -> AsyncStream<BridgeSnapshot> {
        let id = UUID()
        let (stream, continuation) = AsyncStream.makeStream(of: BridgeSnapshot.self, bufferingPolicy: .bufferingNewest(1))
        subscribers[id] = continuation
        continuation.yield(snapshot)
        continuation.onTermination = { [weak self] _ in Task { await self?.unsubscribe(id) } }
        return stream
    }

    deinit {
        for stream in subscribers.values { stream.finish() }
        session.invalidateAndCancel()
    }

    private func unsubscribe(_ id: UUID) { subscribers[id] = nil }

    public func current() -> BridgeSnapshot { snapshot }

    private func publish() {
        for continuation in subscribers.values { continuation.yield(snapshot) }
    }

    private func setLink(_ link: BridgeLink) {
        guard snapshot.link != link else { return }
        snapshot.link = link
        log.metric("bridge_link", "\(link)")
        publish()
    }

    // MARK: Lifecycle

    /// Loads a saved connection and, if its token is still in the Keychain, starts monitoring.
    public func start() async {
        guard let text = try? await store.setting(Self.connectionKey), let data = text.data(using: .utf8),
              let connection = try? JSONDecoder().decode(BridgeConnection.self, from: data) else { return }
        snapshot.connection = connection
        snapshot.availableProjects = (try? await store.bridgeProjects()) ?? []
        snapshot.threads = ((try? await store.bridgeThreads()) ?? []).filter { connection.projectScope.contains($0.projectID) }
        snapshot.recentEvents = (try? await store.bridgeEvents(limit: 50)) ?? []
        guard let token = try? secrets.read(Self.tokenAccount), connection.expiresAt > .now else {
            snapshot.link = .expired
            publish()
            return
        }
        client = MCPClient(url: connection.mcpURL, token: token)
        snapshot.link = connection.scopeChosen ? .connecting : .choosingProjects
        publish()
        if connection.scopeChosen { startMonitoring() }
    }

    public func stop() {
        monitor?.cancel()
        monitor = nil
        pending?.receiver.stop()
        pending = nil
    }

    /// Mission Control is on screen: check more often, and right away.
    public func setFocused(_ value: Bool) {
        guard focused != value else { return }
        focused = value
        if value { wakePoller() }
    }

    private func wakePoller() {
        wake?.resume()
        wake = nil
    }

    // MARK: Sign-in

    /// Step 1: checks the address, discovers T3 Code's sign-in server, registers ShadowCode
    /// and opens a loopback listener. Returns the page to open in the browser.
    public func beginSignIn(address: String) async throws -> URL {
        pending?.receiver.stop()
        pending = nil
        let mcpURL = try T3OAuth.normalize(address)
        let server = try await T3OAuth.discover(mcpURL: mcpURL, session: session)
        let receiver = LoopbackReceiver()
        try await receiver.start()
        do {
            let clientID = try await T3OAuth.register(server, redirectURI: receiver.redirectURI, session: session)
            let (verifier, challenge) = T3OAuth.pkce()
            let state = Tokens.random()
            let url = T3OAuth.authorizeURL(server, clientID: clientID, redirectURI: receiver.redirectURI, challenge: challenge, state: state)
            pending = (T3OAuth.PendingSignIn(server: server, clientID: clientID, redirectURI: receiver.redirectURI, state: state,
                                             verifier: verifier, authorizeURL: url), receiver, mcpURL)
            log.info("bridge_sign_in_started", mcpURL.host ?? "")
            return url
        } catch {
            receiver.stop()
            throw error
        }
    }

    /// The loopback redirect URI of the sign-in in progress (tests and diagnostics).
    public func pendingRedirectURI() -> String? { pending?.signIn.redirectURI }

    public func cancelSignIn() {
        pending?.receiver.stop()
        pending = nil
    }

    /// Step 2: waits for T3 Code's page to send the browser back, exchanges the code,
    /// stores the token in the Keychain and runs the genuine connection test.
    public func finishSignIn(timeout: Duration = .seconds(600)) async throws -> BridgeCheck {
        guard let pending else { throw ShadowError.invalidInput("No sign-in is in progress.") }
        defer { if self.pending?.signIn.state == pending.signIn.state { self.pending = nil } }
        let query = try await pending.receiver.waitForCallback(timeout: timeout)
        let code = try T3OAuth.code(fromCallbackQuery: query, state: pending.signIn.state, issuer: pending.signIn.server.issuer)
        let token = try await T3OAuth.exchange(pending.signIn, code: code, session: session)
        // Least privilege: ShadowBridge asked for Read only. A broader grant is handed back.
        let granted = Set(token.scope.split(separator: " ").map(String.init))
        guard granted == BridgeAccess.readOnly.expectedScope else {
            await T3OAuth.revoke(pending.signIn.server, token: token.accessToken, session: session)
            return BridgeCheck(steps: [.init(name: "Access level",
                                             detail: "T3 Code granted \(granted.sorted().joined(separator: ", ")). ShadowBridge asks for Read only, so this sign-in was ended. Sign in again and choose Read only.",
                                             passed: false)], projects: [])
        }
        let client = MCPClient(url: pending.mcpURL, token: token.accessToken)
        let check = await Self.test(client)
        guard check.result.passed, let info = check.serverInfo else {
            await T3OAuth.revoke(pending.signIn.server, token: token.accessToken, session: session)
            return check.result
        }
        stop()
        try secrets.write(token.accessToken, for: Self.tokenAccount)
        let previous = snapshot.connection
        let keepScope = previous?.mcpURL == pending.mcpURL ? previous?.projectScope.filter { id in check.result.projects.contains { $0.id == id } } : nil
        let connection = BridgeConnection(mcpURL: pending.mcpURL, server: pending.signIn.server, clientID: pending.signIn.clientID,
                                          access: .readOnly, grantedScope: token.scope, expiresAt: token.expiresAt, connectedAt: .now,
                                          serverName: info.name, serverVersion: info.version, supportsEvents: info.supportsEvents,
                                          projectScope: keepScope ?? [], scopeChosen: keepScope.map { !$0.isEmpty } ?? false)
        if previous?.mcpURL != pending.mcpURL { try await store.clearBridgeData() }
        try await save(connection)
        try await store.saveBridgeProjects(check.result.projects)
        self.client = client
        snapshot.connection = connection
        snapshot.availableProjects = check.result.projects
        snapshot.lastError = nil
        snapshot.link = connection.scopeChosen ? .connecting : .choosingProjects
        publish()
        if connection.scopeChosen { startMonitoring() }
        log.metric("bridge_connected", "\(info.name) \(info.version) events=\(info.supportsEvents)")
        return check.result
    }

    struct TestOutcome { var result: BridgeCheck; var serverInfo: MCPServerInfo? }

    /// The genuine check: the server answers, offers the read tools, lists projects, and
    /// (when it has the Events extension) lists the milestone types Mission Control follows.
    static func test(_ client: MCPClient) async -> TestOutcome {
        var steps: [BridgeCheck.Step] = []
        var info: MCPServerInfo
        do {
            info = try await client.discover()
            steps.append(.init(name: "Reach T3 Code", detail: "\(info.name) \(info.version), MCP \(info.protocolVersion)", passed: true))
        } catch {
            steps.append(.init(name: "Reach T3 Code", detail: error.localizedDescription, passed: false))
            return TestOutcome(result: BridgeCheck(steps: steps, projects: []), serverInfo: nil)
        }
        do {
            let tools = Set(try await client.listTools().map(\.name))
            let missing = T3ToolPolicy.required.subtracting(tools)
            let usable = T3ToolPolicy.readOnly.intersection(tools).count
            steps.append(.init(name: "Read tools", detail: missing.isEmpty ? "\(usable) read tools available" : "Missing: \(missing.sorted().joined(separator: ", "))",
                               passed: missing.isEmpty))
            guard missing.isEmpty else { return TestOutcome(result: BridgeCheck(steps: steps, projects: []), serverInfo: info) }
        } catch {
            steps.append(.init(name: "Read tools", detail: error.localizedDescription, passed: false))
            return TestOutcome(result: BridgeCheck(steps: steps, projects: []), serverInfo: info)
        }
        var projects: [T3Project] = []
        do {
            projects = try await listProjects(client)
            steps.append(.init(name: "List projects", detail: "\(projects.count) project\(projects.count == 1 ? "" : "s") in T3 Code", passed: true))
        } catch {
            steps.append(.init(name: "List projects", detail: error.localizedDescription, passed: false))
            return TestOutcome(result: BridgeCheck(steps: steps, projects: []), serverInfo: info)
        }
        if info.supportsEvents {
            do {
                let names = Set(try await client.listEvents())
                let missing = Set(T3ToolPolicy.events).subtracting(names)
                // Save the mode we can actually use, including when the connection is restored.
                info.supportsEvents = missing.isEmpty
                steps.append(.init(name: "Live events", detail: missing.isEmpty ? "Thread finished, needs input and answered" : "Not offered: \(missing.sorted().joined(separator: ", ")); ShadowBridge will check on a timer",
                                   passed: true))
            } catch {
                steps.append(.init(name: "Live events", detail: error.localizedDescription, passed: false))
            }
        } else {
            steps.append(.init(name: "Live events", detail: "Not offered by this server; ShadowBridge will check on a timer", passed: true))
        }
        return TestOutcome(result: BridgeCheck(steps: steps, projects: projects), serverInfo: info)
    }

    static func listProjects(_ client: MCPClient) async throws -> [T3Project] {
        var projects: [T3Project] = []
        var cursor: Int?
        var seenCursors: Set<Int> = []
        // Empty or undecodable pages do not advance the project count. Limit requests separately.
        for _ in 0..<200 {
            try Task.checkCancellation()
            var args: [String: JSONValue] = ["limit": 100]
            if let cursor { args["cursor"] = .number(Double(cursor)) }
            let page = try await client.callTool("t3_project_list", args)
            try Task.checkCancellation()
            projects += (page["projects"].array ?? []).compactMap(T3Project.init)
            if page["nextCursor"].isNull { return projects.filter { !$0.archived } }
            guard let next = page["nextCursor"].int, next >= 0, seenCursors.insert(next).inserted else {
                throw MCPError.malformed("invalid or repeated project cursor")
            }
            if projects.count >= 1_000 { return projects.filter { !$0.archived } }
            cursor = next
        }
        throw MCPError.malformed("project list exceeded 200 pages")
    }

    private func save(_ connection: BridgeConnection) async throws {
        let data = try JSONEncoder().encode(connection)
        try await store.setSetting(Self.connectionKey, String(decoding: data, as: UTF8.self))
    }

    // MARK: Scope

    /// The projects ShadowCode may read. Only these are listed, streamed and stored.
    public func setScope(_ projectIDs: [String]) async throws {
        guard var connection = snapshot.connection else { throw ShadowError.invalidInput("T3 Code isn't connected.") }
        let known = Set(snapshot.availableProjects.map(\.id))
        connection.projectScope = projectIDs.filter(known.contains)
        connection.scopeChosen = true
        try await save(connection)
        snapshot.connection = connection
        snapshot.threads = snapshot.threads.filter { connection.projectScope.contains($0.projectID) }
        for event in T3ToolPolicy.events { try await store.setSetting(Self.cursorKey(event), nil) }
        publish()
        if snapshot.link != .expired {
            stop()
            startMonitoring()
        }
    }

    /// Ends the sign-in in T3 Code (revocation), deletes the token from the Keychain and
    /// removes ShadowCode's copy of T3 Code's data.
    public func disconnect() async {
        stop()
        if let connection = snapshot.connection, let token = try? secrets.read(Self.tokenAccount) {
            await T3OAuth.revoke(connection.server, token: token, session: session)
        }
        try? secrets.delete(Self.tokenAccount)
        try? await store.clearBridgeData()
        client = nil
        snapshot = BridgeSnapshot()
        publish()
        log.metric("bridge_disconnected", "1")
    }

    // MARK: Reading

    /// A thread's recent runs and latest items. Only threads in shared projects.
    public func threadDetail(_ id: String, view: String = "messages") async throws -> T3ThreadDetail {
        guard let client, let connection = snapshot.connection else { throw ShadowError.invalidInput("T3 Code isn't connected.") }
        // Asked only for threads already known to be in a shared project.
        guard let known = snapshot.threads.first(where: { $0.id == id }), connection.projectScope.contains(known.projectID) else {
            throw ShadowError.denied("That thread belongs to a project you haven't shared with ShadowCode.")
        }
        let result = try await client.callTool("t3_thread_read", ["threadId": .string(id), "view": .string(view), "limit": 40,
                                                                  "maxCharsPerItem": 4_000, "runLimit": 5])
        guard let detail = T3ThreadDetail(result) else { throw MCPError.malformed("thread") }
        guard connection.projectScope.contains(detail.thread.projectID) else {
            throw ShadowError.denied("That thread belongs to a project you haven't shared with ShadowCode.")
        }
        return detail
    }

    public func refreshNow() async {
        do { try await refreshAll() } catch { await handle(error) }
    }

    func refreshAll() async throws {
        guard let client, let connection = snapshot.connection else { return }
        let projects = try await Self.listProjects(client)
        try await store.saveBridgeProjects(projects)
        var threads: [T3Thread] = []
        for projectID in connection.projectScope where projects.contains(where: { $0.id == projectID }) {
            let page = try await client.callTool("t3_thread_list", ["projectId": .string(projectID), "limit": 50])
            threads += (page["threads"].array ?? []).compactMap(T3Thread.init).filter { $0.projectID == projectID }
        }
        try await store.saveBridgeThreads(threads)
        snapshot.availableProjects = projects
        snapshot.threads = threads.sorted { ($0.phase.rank, -($0.updatedAt?.timeIntervalSince1970 ?? 0)) < ($1.phase.rank, -($1.updatedAt?.timeIntervalSince1970 ?? 0)) }
        snapshot.lastRefresh = .now
        snapshot.lastError = nil
        publish()
    }

    /// Re-reads one thread after an event about it.
    private func refreshThread(_ id: String) async throws {
        guard let client, let connection = snapshot.connection else { return }
        let result = try await client.callTool("t3_thread_read", ["threadId": .string(id), "limit": 1, "runLimit": 1])
        guard let thread = T3ThreadDetail(result)?.thread, connection.projectScope.contains(thread.projectID) else { return }
        try await store.saveBridgeThreads([thread])
        var threads = snapshot.threads.filter { $0.id != id }
        // `t3_thread_read` has no PR summary; keep what the list said.
        var merged = thread
        if let old = snapshot.threads.first(where: { $0.id == id }) {
            if merged.pullRequests.isEmpty { merged.pullRequests = old.pullRequests }
            merged.openPullRequestCount = max(merged.openPullRequestCount, old.openPullRequestCount)
        }
        threads.append(merged)
        snapshot.threads = threads.sorted { ($0.phase.rank, -($0.updatedAt?.timeIntervalSince1970 ?? 0)) < ($1.phase.rank, -($1.updatedAt?.timeIntervalSince1970 ?? 0)) }
        publish()
    }

    // MARK: Monitoring

    func startMonitoring() {
        guard monitor == nil, client != nil else { return }
        monitor = Task { [weak self] in await self?.superviseLoop() }
    }

    private func superviseLoop() async {
        var attempt = 0
        while !Task.isCancelled {
            do {
                try await refreshAll()
                attempt = 0
                guard let connection = snapshot.connection else { return }
                setLink(connection.supportsEvents ? .live : .polling)
                try await withThrowingTaskGroup(of: Void.self) { group in
                    if connection.supportsEvents {
                        for event in T3ToolPolicy.events {
                            group.addTask { try await self.follow(event) }
                        }
                    }
                    group.addTask { try await self.pollLoop() }
                    _ = try await group.next()
                    group.cancelAll()
                }
            } catch is CancellationError {
                return
            } catch MCPError.unauthorized {
                setLink(.expired)
                snapshot.lastError = MCPError.unauthorized.localizedDescription
                publish()
                return
            } catch {
                if Task.isCancelled { return }
                attempt += 1
                let delay = backoffOverride ?? Self.backoff(attempt: attempt)
                let reason = (error as? MCPError)?.errorDescription ?? error.localizedDescription
                snapshot.lastError = reason
                setLink(.reconnecting(attempt: attempt, retryAt: Date.now.addingTimeInterval(delay.seconds), reason: reason))
                log.info("bridge_reconnect", "attempt \(attempt): \(reason)")
                try? await Task.sleep(for: delay)
            }
        }
    }

    private func handle(_ error: Error) async {
        if case MCPError.unauthorized = error { setLink(.expired) }
        snapshot.lastError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        publish()
    }

    private func pollLoop() async throws {
        while !Task.isCancelled {
            let interval = pollIntervalOverride ?? pollInterval
            await withTaskGroup(of: Void.self) { group in
                group.addTask { try? await Task.sleep(for: interval) }
                group.addTask { await self.waitForWake() }
                _ = await group.next()
                group.cancelAll()
                self.wakePoller()
            }
            try Task.checkCancellation()
            try await refreshAll()
        }
    }

    private func waitForWake() async {
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if Task.isCancelled { continuation.resume(); return }
                wake?.resume()
                wake = continuation
            }
        } onCancel: {
            Task { await self.wakePoller() }
        }
    }

    /// Follows one milestone type from the saved cursor until the stream ends or fails.
    private func follow(_ event: String) async throws {
        guard let client, let connection = snapshot.connection else { return }
        let cursor = try await store.setting(Self.cursorKey(event))
        let arguments: [String: JSONValue] = ["projectIds": .array(connection.projectScope.map(JSONValue.string))]
        for try await item in client.stream(event: event, arguments: arguments, cursor: cursor) {
            switch item {
            case .active(let cursor, let truncated, _):
                if let cursor { try await store.setSetting(Self.cursorKey(event), cursor) }
                // Events were lost while away (the buffer keeps 1,000): read everything again.
                if truncated { try await refreshAll() }
            case .event(let milestone, let cursor):
                try await receive(milestone, receivedAt: .now)
                if let cursor { try await store.setSetting(Self.cursorKey(event), cursor) }
            case .heartbeat:
                break
            }
        }
    }

    func receive(_ milestone: T3Milestone, receivedAt: Date) async throws {
        guard let scope = snapshot.connection?.projectScope, milestone.projectID.map(scope.contains) ?? false else { return }
        guard try await store.recordBridgeEvent(milestone, receivedAt: receivedAt) else { return }
        snapshot.recentEvents = Array(([milestone] + snapshot.recentEvents).prefix(50))
        if let thread = milestone.threadID { try await refreshThread(thread) }
        let applied = Date.now
        let latency = BridgeLatency(event: milestone.type,
                                    receivedMs: receivedAt.timeIntervalSince(milestone.occurredAt) * 1000,
                                    appliedMs: applied.timeIntervalSince(milestone.occurredAt) * 1000)
        snapshot.latencies = Array((snapshot.latencies + [latency]).suffix(50))
        log.metric("bridge_event_latency_ms", String(format: "%@ received=%.0f applied=%.0f", milestone.type, latency.receivedMs, latency.appliedMs))
        publish()
    }
}
