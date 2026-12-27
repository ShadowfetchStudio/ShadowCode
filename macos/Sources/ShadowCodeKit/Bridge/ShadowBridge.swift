import CryptoKit
import Foundation
import Synchronization

/// Scope changes cross two actors. Check the session on the writer as well as the
/// bridge so a late or queued reply cannot write after the old scope is retired.
final class BridgeSession: Sendable {
    private let retired = Mutex(false)
    func retire() { retired.withLock { $0 = true } }
    func check() throws {
        try Task.checkCancellation()
        if retired.withLock({ $0 }) { throw CancellationError() }
    }
}

/// What ShadowBridge may do in T3 Code. Stage 1 ships Read only; stage 2 adds Supervised
/// (launch, message, stop up to T3's Supervised permission mode), never Full access by default.
public enum BridgeAccess: String, Sendable, Codable, Equatable {
    case readOnly = "read-only"

    /// The OAuth scope T3 Code grants for this level (`mcpClientScopes` in T3's contracts).
    public var expectedScope: Set<String> { ["orchestration:read"] }
    public var label: String { "Read only" }
}

/// A saved connection to one T3 Code environment. The access token is not here: it lives
/// only in the Keychain. Earlier, unbound profiles must sign in again before contacting a server.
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

    /// Restoring an older database must never send a newer token to its saved address.
    /// A random, non-secret identifier selects this grant in the Keychain.
    var grantID: UUID?
    /// Local deletion selectors only. Never read or revoke a superseded token.
    var retiredAccounts: [String]?
    public var needsPreviousCleanup: Bool { retiredAccounts?.isEmpty == false }
    var credentialAccount: String {
        guard let grantID else { return ShadowBridge.tokenAccount }
        // Include every destination that can receive the credential. A changed or
        // restored database must not redirect either the sign-in or its revocation.
        let fields = [grantID.uuidString, mcpURL.absoluteString, server.issuer, server.resource,
                      server.revocationEndpoint?.absoluteString ?? "", clientID]
        var digest = SHA256()
        for text in fields {
            digest.update(data: Data("\(text.utf8.count):".utf8))
            digest.update(data: Data(text.utf8))
        }
        return ShadowBridge.tokenAccount + "." + digest.finalize().map { String(format: "%02x", $0) }.joined()
    }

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
    /// The saved sign-in is missing, expired or no longer accepted.
    case expired
    case keychainUnavailable

    public var label: String {
        switch self {
        case .notConnected: "Not connected"
        case .choosingProjects: "Choose projects to share"
        case .connecting: "Connecting…"
        case .live: "Live"
        case .polling: "Checking every few seconds"
        case .reconnecting(let attempt, _, let reason): "Reconnecting (attempt \(attempt)): \(reason)"
        case .expired: "Sign-in ended. Reconnect to continue."
        case .keychainUnavailable: "Couldn't read the saved sign-in from Keychain."
        }
    }

    /// Public metrics must never contain a server-supplied reconnect reason.
    var metricName: String {
        switch self {
        case .notConnected: "notConnected"
        case .choosingProjects: "choosingProjects"
        case .connecting: "connecting"
        case .live: "live"
        case .polling: "polling"
        case .reconnecting: "reconnecting"
        case .expired: "expired"
        case .keychainUnavailable: "keychainUnavailable"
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
        case .keychainUnavailable: "key"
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

/// A retry can only delete a local item. It never stores a token, server address or project.
public struct BridgeCleanup: Sendable, Codable, Equatable {
    fileprivate var account: String
    fileprivate var retiredAccounts: [String]?
    fileprivate var unsaved: Bool? = nil
    public fileprivate(set) var credentialRemoved = false
    public fileprivate(set) var cacheRemoved = false
    public fileprivate(set) var revocation: T3OAuth.Revocation = .unconfirmed
    public var needsRetry: Bool { !credentialRemoved || !cacheRemoved || retiredAccounts?.isEmpty == false }

    // Only a confirmed absence can produce a stored cache-only receipt.
    // A failed lookup has no selector and cannot be written as a receipt.
    fileprivate var needsLookup: Bool { account.isEmpty && !credentialRemoved }

    var validReceipt: Bool {
        guard needsRetry, unsaved != true, retiredAccounts?.allSatisfy(Self.validAccount) != false else { return false }
        if account.isEmpty { return credentialRemoved }
        return Self.validAccount(account)
    }

    fileprivate static func validAccount(_ account: String) -> Bool {
        let prefix = ShadowBridge.tokenAccount + "."
        let suffix = account.dropFirst(prefix.count)
        return account == ShadowBridge.tokenAccount || (account.hasPrefix(prefix) && suffix.utf8.count == 64
            && suffix.allSatisfy { $0.isASCII && $0.isHexDigit })
    }

    fileprivate func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }

    public var message: String {
        if needsLookup {
            return "Couldn't read the saved connection. The local token and cache are unchanged. ShadowCode may reconnect on restart. Check storage and retry before quitting. Check access in T3 Code."
        }
        let key = retiredAccounts?.isEmpty == false ? "Local token removal is incomplete, including a previous sign-in."
            : account.isEmpty ? "No saved connection found."
            : credentialRemoved ? "No local token remains for this connection." : "Local token removal is incomplete."
        let cache = cacheRemoved ? "Active library cache cleared." : "Active library cleanup is incomplete."
        let warning = unsaved == true
            ? " Couldn't save cleanup status. ShadowCode may reconnect on restart. Check storage and retry before quitting." : ""
        return "\(key) \(cache) \(revocation.message)\(warning)"
    }
}

public struct BridgeSnapshot: Sendable, Equatable {
    public var pendingCleanup: BridgeCleanup?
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
    private var currentSession = BridgeSession()
    private var transitioning = false
    // Serialize connection writes without suspending reads on the still-active grant.
    private var cleaningPrevious = false
    private var removal: Task<BridgeCleanup, Never>?
    private var latestListing: BridgeSession? {
        willSet { latestListing?.retire() }
    }
    private var signInID = UUID()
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
        log.metric("bridge_link", link.metricName)
        publish()
    }

    // MARK: Lifecycle

    /// Loads a saved connection and, if its token is still in the Keychain, starts monitoring.
    public func start() async {
        guard !transitioning, snapshot.pendingCleanup == nil else { return }
        if let connection = snapshot.connection {
            if snapshot.link == .keychainUnavailable { restoreClient(connection) }
            return
        }
        let session = currentSession
        let saved: Store.SavedBridge
        do { saved = try await store.savedBridge() }
        catch {
            guard currentSession === session, !Task.isCancelled else { return }
            snapshot.lastError = "Couldn't load the saved T3 Code connection. Check local storage, then retry."
            publish()
            return
        }
        guard session === currentSession, !Task.isCancelled else { return }
        snapshot.lastError = nil
        let connection: BridgeConnection
        switch saved {
        case .absent:
            publish()
            return
        case .cleanup(let cleanup):
            snapshot.pendingCleanup = cleanup
            publish()
            return
        case .connection(let found): connection = found
        }
        let available = (try? await store.bridgeProjects()) ?? []
        let threads = (try? await store.bridgeThreads()) ?? []
        let events = (try? await store.bridgeEvents(limit: 50)) ?? []
        guard session === currentSession, !Task.isCancelled, snapshot.connection == nil else { return }
        let allowed = Set(connection.projectScope)
        snapshot.connection = connection
        snapshot.availableProjects = available
        snapshot.threads = Self.ordered(threads.filter { allowed.contains($0.projectID) })
        snapshot.recentEvents = events.filter { $0.projectID.map(allowed.contains) ?? false }
        restoreClient(connection)
    }

    private func restoreClient(_ connection: BridgeConnection) {
        snapshot.lastError = nil
        guard connection.grantID != nil else {
            snapshot.link = .expired
            snapshot.lastError = "Sign in again to confirm the T3 Code server and projects for this library."
            publish()
            return
        }
        let token: String
        do {
            guard connection.expiresAt > .now, let saved = try secrets.read(connection.credentialAccount) else {
                snapshot.link = .expired
                publish()
                return
            }
            token = saved
        } catch {
            snapshot.link = .keychainUnavailable
            snapshot.lastError = "Check access to your login keychain, then retry. Your saved connection is unchanged."
            publish()
            return
        }
        client = MCPClient(url: connection.mcpURL, token: token)
        snapshot.link = connection.scopeChosen ? .connecting : .choosingProjects
        publish()
        if connection.scopeChosen { startMonitoring() }
    }

    public func stop() async {
        if let removal {
            // Readers have already retired. Cancel the network wait, but let local
            // cleanup finish and publish its outcome before releasing the library.
            removal.cancel()
            _ = await removal.value
            return
        }
        retireReaders()
    }

    private func retireReaders() {
        monitor?.cancel()
        monitor = nil
        currentSession.retire()
        currentSession = BridgeSession()
        latestListing = nil
        transitioning = false
        cleaningPrevious = false
        wakePoller()
        cancelSignIn()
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
        guard !transitioning, !cleaningPrevious else { throw CancellationError() }
        if snapshot.connection == nil, snapshot.lastError != nil {
            throw ShadowError.invalidInput("Retry loading the connection in Settings › ShadowBridge before connecting again.")
        }
        guard snapshot.pendingCleanup == nil else {
            throw ShadowError.invalidInput("In Settings › ShadowBridge, retry local cleanup before connecting again.")
        }
        cancelSignIn()
        let request = signInID
        let mcpURL = try T3OAuth.normalize(address)
        let server = try await T3OAuth.discover(mcpURL: mcpURL, session: session)
        guard request == signInID, !Task.isCancelled else { throw CancellationError() }
        let receiver = LoopbackReceiver()
        try await receiver.start()
        do {
            let clientID = try await T3OAuth.register(server, redirectURI: receiver.redirectURI, session: session)
            guard request == signInID, !Task.isCancelled else { throw CancellationError() }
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
        signInID = UUID()
        pending?.receiver.stop()
        pending = nil
    }

    /// Step 2: waits for T3 Code's page to send the browser back, exchanges the code,
    /// stores the token in the Keychain and runs the genuine connection test.
    public func finishSignIn(timeout: Duration = .seconds(600)) async throws -> BridgeCheck {
        guard let pending else { throw ShadowError.invalidInput("No sign-in is in progress.") }
        defer { if self.pending?.signIn.state == pending.signIn.state { self.pending = nil } }
        let request = signInID
        let query = try await pending.receiver.waitForCallback(timeout: timeout)
        guard request == signInID, !Task.isCancelled else { throw CancellationError() }
        let code = try T3OAuth.code(fromCallbackQuery: query, state: pending.signIn.state, issuer: pending.signIn.server.issuer)
        let token = try await T3OAuth.exchange(pending.signIn, code: code, session: session)
        guard request == signInID, !Task.isCancelled else {
            await T3OAuth.revoke(pending.signIn.server, token: token.accessToken, session: session)
            throw CancellationError()
        }
        // Least privilege: ShadowBridge asked for Read only. A broader grant is handed back.
        let granted = Set(token.scope.split(separator: " ").map(String.init))
        guard granted == BridgeAccess.readOnly.expectedScope else {
            let result = await T3OAuth.revoke(pending.signIn.server, token: token.accessToken, session: session)
            return BridgeCheck(steps: [.init(name: "Access level",
                                             detail: "ShadowBridge declined this access. \(result.message) Sign in again and choose Read only.",
                                             passed: false)], projects: [])
        }
        let client = MCPClient(url: pending.mcpURL, token: token.accessToken)
        let check = await Self.test(client)
        guard request == signInID, !Task.isCancelled else {
            await T3OAuth.revoke(pending.signIn.server, token: token.accessToken, session: session)
            throw CancellationError()
        }
        guard check.result.passed, let info = check.serverInfo else {
            await T3OAuth.revoke(pending.signIn.server, token: token.accessToken, session: session)
            return check.result
        }
        let previous = snapshot.connection
        // Matching URLs do not establish account identity. Confirm sharing for a new grant.
        var connection = BridgeConnection(mcpURL: pending.mcpURL, server: pending.signIn.server, clientID: pending.signIn.clientID,
                                          access: .readOnly, grantedScope: token.scope, expiresAt: token.expiresAt, connectedAt: .now,
                                          serverName: info.name, serverVersion: info.version, supportsEvents: info.supportsEvents,
                                          projectScope: [], scopeChosen: false, grantID: UUID())
        // Commit the local retry with the replacement grant before retiring the old one.
        if let previous {
            connection.retiredAccounts = (previous.retiredAccounts ?? []) + [previous.credentialAccount]
        }
        retireReaders()
        let generation = currentSession
        transitioning = true
        do {
            try secrets.write(token.accessToken, for: connection.credentialAccount)
            try await store.commitBridgeConnection(connection, projects: check.result.projects, session: generation)
            guard generation === currentSession else { throw CancellationError() }
        } catch {
            // A stopped or superseded operation owns only its own grant.
            try? secrets.delete(connection.credentialAccount)
            if generation === currentSession {
                transitioning = false
                if previous?.scopeChosen == true, snapshot.link != .expired { startMonitoring() }
            }
            await T3OAuth.revoke(pending.signIn.server, token: token.accessToken, session: session)
            throw error
        }
        transitioning = false
        self.client = client
        snapshot = BridgeSnapshot()
        snapshot.connection = connection
        snapshot.availableProjects = check.result.projects
        snapshot.link = .choosingProjects
        if connection.needsPreviousCleanup {
            await retryPreviousCleanup()
            guard generation === currentSession else { throw CancellationError() }
        } else { publish() }
        log.metric("bridge_connected", "events=\(info.supportsEvents)")
        return check.result
    }

    /// Never use disconnect for this retry. The new grant, cache, scope and event cursors stay live.
    public func retryPreviousCleanup() async {
        await retryPreviousCleanup(beforeSave: nil)
    }

    // Tests can hold the receipt write while the live stream delivers a milestone.
    func retryPreviousCleanup(beforeSave: (@Sendable () async -> Void)?) async {
        guard !transitioning, !cleaningPrevious, let connection = snapshot.connection, connection.needsPreviousCleanup else { return }
        let session = currentSession
        cleaningPrevious = true
        defer {
            if session === currentSession {
                cleaningPrevious = false
                publish()
            }
        }
        let remaining = removeRetired(connection.retiredAccounts, excluding: connection.credentialAccount)
        guard remaining != connection.retiredAccounts else { return }
        do {
            await beforeSave?()
            try await Self.saveCleanup(remaining, for: connection, in: store, session: session)
            guard session === currentSession else { return }
            snapshot.connection?.retiredAccounts = remaining
        } catch {
            // Keep the receipt for an idempotent retry. No raw storage or Keychain errors in the UI.
            log.error("bridge_previous_cleanup_record_failed")
        }
    }

    private static func saveCleanup(_ remaining: [String]?, for connection: BridgeConnection,
                                    in store: isolated Store, session: BridgeSession) throws {
        try session.check()
        guard case .connection(var saved) = try store.savedBridge(),
              saved.credentialAccount == connection.credentialAccount,
              saved.retiredAccounts == connection.retiredAccounts else { throw CancellationError() }
        saved.retiredAccounts = remaining
        try store.setSetting(connectionKey, String(decoding: JSONEncoder().encode(saved), as: UTF8.self))
    }

    private func removeRetired(_ accounts: [String]?, excluding active: String) -> [String]? {
        let remaining = (accounts ?? []).filter { account in
            guard BridgeCleanup.validAccount(account), account.lowercased() != active else { return true }
            do { try secrets.delete(account); return false }
            catch { log.error("bridge_previous_credential_cleanup_failed"); return true }
        }
        return remaining.isEmpty ? nil : remaining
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

    static func listProjects(_ client: MCPClient, session: BridgeSession? = nil) async throws -> [T3Project] {
        let projects: [T3Project] = try await pages(client, project: nil, session: session) { T3Project($0) }
        return projects.filter { !$0.archived }
    }

    /// T3 pages can shift. Keep the order of the first encounter and the last version
    /// of each identity, including a later archival. Never commit a partial page set.
    private static func pages<Item: Identifiable & Sendable>(_ client: MCPClient, project: String?,
                                                            session: BridgeSession?, decode: (JSONValue) -> Item?) async throws -> [Item]
    where Item.ID == String {
        // A numbered page can slide past an item when a deletion occurs earlier in
        // the list. When the server reports totals, confirm a multi-page identity set
        // before pruning. The latest complete pass supplies the displayed content.
        var previous: Set<String>?
        for _ in 0..<3 {
            let (rows, total, paged, changed) = try await pageSet(client, project: project, session: session, decode: decode)
            if changed || total.map({ $0 != rows.count }) == true {
                previous = nil
                continue
            }
            guard total != nil && paged else { return rows }
            let current = Set(rows.map(\.id))
            if current == previous { return rows }
            previous = current
        }
        throw MCPError.malformed("project or thread listing kept changing")
    }

    private static func pageSet<Item: Identifiable & Sendable>(_ client: MCPClient, project: String?,
                                                               session: BridgeSession?, decode: (JSONValue) -> Item?) async throws
        -> ([Item], Int?, Bool, Bool) where Item.ID == String {
        var total: Int?
        var changed = false
        var results: [Item] = []
        var positions: [String: Int] = [:]
        var cursor: Int?
        var seen: Set<Int> = []
        let name = project == nil ? "projects" : "threads"
        let method = project == nil ? "t3_project_list" : "t3_thread_list"
        for _ in 0..<200 {
            try Task.checkCancellation()
            try session?.check()
            var args: [String: JSONValue] = ["limit": project == nil ? 100 : 50]
            if let cursor { args["cursor"] = .number(Double(cursor)) }
            if let project { args["projectId"] = .string(project) }
            let page = try await client.callTool(method, args)
            try Task.checkCancellation()
            try session?.check()
            guard let values = page[name].array, values.count <= 100,
                  project == nil || page["projectId"].isNull || page["projectId"].string == project else {
                throw MCPError.malformed("invalid \(name) page")
            }
            if !page["total"].isNull {
                guard let count = page["total"].int, count >= 0 else { throw MCPError.malformed("invalid listing total") }
                if let total, total != count { changed = true }
                total = count
            }
            for value in values {
                guard let item = decode(value), !item.id.isEmpty else { throw MCPError.malformed("invalid \(name) entry") }
                if let index = positions[item.id] {
                    results[index] = item
                } else {
                    positions[item.id] = results.count
                    results.append(item)
                }
            }
            if page["nextCursor"].isNull { return (results, total, !seen.isEmpty, changed) }
            guard let next = page["nextCursor"].int, next >= 0, seen.insert(next).inserted else {
                throw MCPError.malformed("invalid or repeated \(name) cursor")
            }
            cursor = next
        }
        throw MCPError.malformed("\(name) exceeded 200 pages")
    }

    // MARK: Scope

    /// The projects ShadowCode may read. Only these are listed, streamed and stored.
    public func setScope(_ projectIDs: [String]) async throws {
        guard !transitioning, !cleaningPrevious, snapshot.link != .keychainUnavailable, var connection = snapshot.connection else {
            throw ShadowError.invalidInput("T3 Code isn't connected.")
        }
        let known = Set(snapshot.availableProjects.map(\.id))
        var chosen: Set<String> = []
        connection.projectScope = projectIDs.filter { known.contains($0) && chosen.insert($0).inserted }
        connection.scopeChosen = true
        retireReaders()
        let session = currentSession
        transitioning = true
        defer {
            if currentSession === session {
                transitioning = false
                if snapshot.link != .expired && snapshot.connection?.scopeChosen == true { startMonitoring() }
            }
        }
        try await store.commitBridgeConnection(connection, session: session)
        guard currentSession === session else { throw CancellationError() }
        snapshot.connection = connection
        snapshot.threads.removeAll { !chosen.contains($0.projectID) }
        snapshot.recentEvents.removeAll { !($0.projectID.map(chosen.contains) ?? false) }
        snapshot.latencies.removeAll()
        snapshot.lastError = nil
        snapshot.lastRefresh = nil
        if snapshot.link != .expired { snapshot.link = .connecting }
        publish()
    }

    /// Retire local readers before waiting on revocation. A late network reply cannot
    /// repopulate a disconnected view or cache.
    @discardableResult
    public func disconnect() async -> BridgeCleanup? {
        if let removal { return await removal.value }
        guard !transitioning || snapshot.connection != nil else { return nil }
        retireReaders()
        transitioning = true
        let connection = snapshot.connection
        let retry = snapshot.pendingCleanup
        client = nil
        snapshot = BridgeSnapshot()
        publish()
        let work = Task { await self.finishDisconnect(connection: connection, retry: retry) }
        removal = work
        defer {
            removal = nil
            transitioning = false
        }
        return await work.value
    }

    private func finishDisconnect(connection: BridgeConnection?, retry: BridgeCleanup?) async -> BridgeCleanup {
        var connection = connection
        var retry = retry
        if connection == nil, retry == nil || retry?.needsLookup == true {
            do {
                switch try await store.savedBridge() {
                case .connection(let saved):
                    if retry?.needsLookup == true {
                        // Retry Local Cleanup never reuses an issuer token.
                        retry = BridgeCleanup(account: saved.credentialAccount, retiredAccounts: saved.retiredAccounts,
                                              revocation: .noBoundToken)
                    } else {
                        connection = saved
                    }
                case .cleanup(let pending): retry = pending
                case .absent: retry = nil
                }
            } catch {
                // The saved selector might be the only link to this grant. Leave
                // both it and the legacy item untouched until the lookup succeeds.
                let blocked = BridgeCleanup(account: "", revocation: .noBoundToken)
                snapshot.pendingCleanup = blocked
                publish()
                return blocked
            }
        }
        var result = retry ?? BridgeCleanup(account: connection?.credentialAccount ?? "",
                                            retiredAccounts: connection?.retiredAccounts, credentialRemoved: connection == nil)
        result.unsaved = nil
        // Never send an unbound legacy token or read a credential to retry local cleanup.
        var token: String?
        if !result.credentialRemoved, !result.account.isEmpty {
            let account = result.account
            if connection?.grantID != nil { token = try? secrets.read(account) }
            do {
                try secrets.delete(account)
                result.credentialRemoved = true
            } catch { log.error("bridge_credential_cleanup_failed") }
        }
        // Save the removal intent independently of clearing the cache. A
        // persisted receipt has no server or token and cannot start a session.
        result.retiredAccounts = removeRetired(result.retiredAccounts, excluding: result.account)
        if !result.cacheRemoved {
            do { try await store.setSetting(Self.connectionKey, result.encoded()) }
            catch { log.error("bridge_cleanup_record_failed") }
        }
        do {
            if result.cacheRemoved {
                if !result.needsRetry { try await store.setSetting(Self.connectionKey, nil) }
            } else {
                var cleared = result
                cleared.cacheRemoved = true
                try await store.clearBridgeData(pendingCleanup: cleared.needsRetry ? cleared.encoded() : nil)
                result = cleared
            }
        } catch {
            result.cacheRemoved = false
            log.error("bridge_cache_cleanup_failed")
        }
        if let connection, let token {
            result.revocation = await T3OAuth.revoke(connection.server, token: token, session: session)
        } else if retry == nil {
            result.revocation = .noBoundToken
        }
        if result.needsRetry {
            do { try await store.setSetting(Self.connectionKey, result.encoded()) }
            catch { result.unsaved = true }
            snapshot.pendingCleanup = result
            publish()
        }
        log.metric("bridge_disconnected", "1")
        return result
    }

    // MARK: Reading

    public func threadDetail(_ id: String, view: String = "messages") async throws -> T3ThreadDetail {
        guard !transitioning, let client, let connection = snapshot.connection else {
            throw ShadowError.invalidInput("T3 Code isn't connected.")
        }
        guard let known = snapshot.threads.first(where: { $0.id == id }), connection.projectScope.contains(known.projectID) else {
            throw ShadowError.denied("That thread belongs to a project you haven't shared with ShadowCode.")
        }
        let session = currentSession
        let result = try await client.callTool("t3_thread_read", ["threadId": .string(id), "view": .string(view), "limit": 40,
                                                                  "maxCharsPerItem": 4_000, "runLimit": 5])
        try session.check()
        guard let detail = T3ThreadDetail(result), detail.thread.id == id, detail.thread.projectID == known.projectID,
              snapshot.threads.contains(where: { $0.id == id && $0.projectID == known.projectID }) else {
            throw MCPError.malformed("thread does not match request")
        }
        return detail
    }

    public func refreshNow() async {
        let session = currentSession
        do { try await refreshAll() } catch {
            guard currentSession === session, !Task.isCancelled, !(error is CancellationError) else { return }
            handle(error)
        }
    }

    func refreshAll() async throws {
        _ = try await refreshListing()
    }

    /// False means some other operation took precedence. A truncated stream
    /// cannot acknowledge its replacement cursor until we publish a full view.
    private func refreshListing() async throws -> Bool {
        guard !transitioning, let client, let connection = snapshot.connection else { return false }
        let session = currentSession
        let request = BridgeSession()
        latestListing = request
        let projects = try await Self.listProjects(client, session: session)
        let known = Set(projects.map(\.id))
        var threads: [T3Thread] = []
        var seen: Set<String> = []
        for id in connection.projectScope where known.contains(id) {
            let rows: [T3Thread] = try await Self.pages(client, project: id, session: session) { value in
                guard let row = T3Thread(value), row.projectID == id else { return nil }
                return row
            }
            guard rows.allSatisfy({ seen.insert($0.id).inserted }) else { throw MCPError.malformed("thread in two projects") }
            threads += rows
        }
        try session.check()
        guard latestListing === request else { return false }
        do {
            try await store.commitBridgeListing(projects, threads: threads, session: request)
        } catch is CancellationError {
            try session.check()
            return false
        }
        try session.check()
        guard latestListing === request else { return false }
        snapshot.availableProjects = projects
        snapshot.threads = Self.ordered(threads)
        snapshot.lastRefresh = .now
        snapshot.lastError = nil
        publish()
        return true
    }

    private static func ordered(_ threads: [T3Thread]) -> [T3Thread] {
        threads.sorted { ($0.phase.rank, -($0.updatedAt?.timeIntervalSince1970 ?? 0), $0.id)
                       < ($1.phase.rank, -($1.updatedAt?.timeIntervalSince1970 ?? 0), $1.id) }
    }

    private func eventThread(_ id: String, in project: String, session: BridgeSession) async throws -> T3Thread {
        guard let client else { throw CancellationError() }
        let result = try await client.callTool("t3_thread_read", ["threadId": .string(id), "limit": 1, "runLimit": 1])
        try session.check()
        guard var thread = T3ThreadDetail(result)?.thread, thread.id == id, thread.projectID == project else {
            throw MCPError.malformed("thread does not match event")
        }
        // t3_thread_read does not include the PR summary. Keep what the list said.
        if let old = snapshot.threads.first(where: { $0.id == id }) {
            guard old.projectID == project else { throw MCPError.malformed("thread changed projects") }
            if let seen = old.updatedAt, let incoming = thread.updatedAt, incoming < seen { return old }
            if thread.pullRequests.isEmpty { thread.pullRequests = old.pullRequests }
            thread.openPullRequestCount = max(thread.openPullRequestCount, old.openPullRequestCount)
        }
        return thread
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
                try Task.checkCancellation()
                guard let connection = snapshot.connection else { return }
                setLink(connection.supportsEvents ? .live : .polling)
                try await withThrowingTaskGroup(of: Void.self) { group in
                    if connection.supportsEvents && !connection.projectScope.isEmpty {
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
                if Task.isCancelled { return }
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
                log.metric("bridge_reconnect", "attempt=\(attempt)")
                try? await Task.sleep(for: delay)
            }
        }
    }

    private func handle(_ error: Error) {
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
        guard let client, let connection = snapshot.connection, !connection.projectScope.isEmpty else { return }
        let session = currentSession
        let key = Self.cursorKey(event)
        let cursor = try await store.setting(key)
        try session.check()
        let arguments: [String: JSONValue] = ["projectIds": .array(connection.projectScope.map(JSONValue.string))]
        for try await item in client.stream(event: event, arguments: arguments, cursor: cursor) {
            try session.check()
            switch item {
            case .active(let cursor, let truncated, _):
                if truncated {
                    var refreshed = false
                    for _ in 0..<3 {
                        try session.check()
                        if try await refreshListing() {
                            refreshed = true
                            break
                        }
                    }
                    guard refreshed else { throw MCPError.malformed("event recovery was interrupted") }
                }
                if let cursor { try await store.commitBridgeCursor(key, cursor, session: session) }
            case .event(let milestone, let cursor):
                guard milestone.type == event else { throw MCPError.malformed("unexpected milestone type") }
                try await receive(milestone, receivedAt: .now, cursor: cursor.map { (key, $0) })
            case .heartbeat:
                break
            }
        }
    }

    func receive(_ milestone: T3Milestone, receivedAt: Date, cursor: (String, String)? = nil) async throws {
        guard !transitioning, let scope = snapshot.connection?.projectScope,
              let project = milestone.projectID, scope.contains(project) else { return }
        let session = currentSession
        // Do not read an already delivered thread again. It may have since been removed.
        if try await store.resumeDuplicateBridgeEvent(milestone, cursor: cursor, session: session) { return }
        try session.check()
        var changed: T3Thread?
        if let thread = milestone.threadID {
            changed = try await eventThread(thread, in: project, session: session)
        }
        try session.check()
        latestListing = nil
        let inserted = try await store.commitBridgeEvent(milestone, thread: changed, receivedAt: receivedAt,
                                                        cursor: cursor, session: session)
        try session.check()
        guard inserted else { return }
        latestListing = nil
        if let changed {
            snapshot.threads = Self.ordered(snapshot.threads.filter { $0.id != changed.id } + [changed])
        }
        snapshot.recentEvents = Array(([milestone] + snapshot.recentEvents).prefix(50))
        let applied = Date.now
        let latency = BridgeLatency(event: milestone.type,
                                    receivedMs: receivedAt.timeIntervalSince(milestone.occurredAt) * 1000,
                                    appliedMs: applied.timeIntervalSince(milestone.occurredAt) * 1000)
        snapshot.latencies = Array((snapshot.latencies + [latency]).suffix(50))
        log.metric("bridge_event_latency_ms", String(format: "%@ received=%.0f applied=%.0f", milestone.type, latency.receivedMs, latency.appliedMs))
        publish()
    }
}
