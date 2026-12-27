import Foundation

/// Grok Bot (the person's Grok app, Anysphere's "Grok Bot.app") through its official routes
/// only (GROKBOT_SPEC, docs.grok.com/grok-bot, read 2026-12-15):
/// * ShadowCode → Bot: the routine **webhook** the person creates in Grok Bot (URL plus key,
///   `Authorization: Bearer <key>`). A POST starts a run; 200 means "started", not "done".
///   Limits: 200 runs an hour per routine, 300 in total.
/// * Bot → ShadowCode: Grok Bot's own **execution on this computer** (Settings › Computer ›
///   Your computer, "Ask every time") writes the result into a drop folder,
///   `~/ShadowCode Drop/Grok Bot/<task id>/`, which ShadowCode watches.
///
/// Never: cookies or session reuse, Accessibility driving of Grok Bot, reading `~/.grokbot`,
/// or sending deep links on its own. The key is pasted by the person, kept in the Keychain,
/// and never shown or logged. Results are untrusted input: only `result.md`, a `result.json`
/// that echoes the task ID and one-time nonce, and attachments of a few types and sizes are
/// accepted; everything else is ignored and logged.
public struct GrokBotAdapter: AgentAdapter {
    public let kind = AgentKind.grokBot
    public let role = ConnectionRole.agent
    public let capabilities: AdapterCapabilities = [.cancellation, .usesAccount]
    public let profile = AdapterProfile(transport: .rest, cancellation: .none, auth: .agentManaged, locality: .remote)
    /// How long a task waits for its result.
    public var resultTimeout: Duration
    /// How long the connection test waits (the person may have to approve the run in Grok Bot).
    public var checkTimeout: Duration
    let limiter: GrokBotRateLimiter
    let transport: GrokBotWebhook.Transport
    /// Where Grok Bot is installed (only its presence is checked).
    public var app: URL

    public init(resultTimeout: Duration = .seconds(30 * 60), checkTimeout: Duration = .seconds(10 * 60),
                limiter: GrokBotRateLimiter = .shared, transport: @escaping GrokBotWebhook.Transport = GrokBotWebhook.urlSession,
                app: URL = URL(fileURLWithPath: GrokBotAdapter.appPath)) {
        self.resultTimeout = resultTimeout; self.checkTimeout = checkTimeout; self.limiter = limiter; self.transport = transport
        self.app = app
    }

    public static let appPath = "/Applications/Grok Bot.app"
    public static func keyAccount(_ agentID: String) -> String { "grokbot-key.\(agentID)" }
    public static func webhookSetting(_ agentID: String) -> String { "grokbot.webhook.\(agentID)" }
    /// What the person asks Grok Bot for (setup step 1).
    public static let routineRequest = "Create a routine called ShadowCode tasks with a webhook trigger. When it runs, do the task in the request, then save the results into the ShadowCode folder on my Mac as described in the request."
    /// The drop folder's root inside the person's home.
    public static func dropRoot(home: URL) -> URL {
        home.appendingPathComponent("ShadowCode Drop", isDirectory: true).appendingPathComponent("Grok Bot", isDirectory: true)
    }

    public func detect(home: URL) async -> Detection {
        // Only the app's presence is checked; its data (~/.grokbot) is never read.
        let installed = FileManager.default.fileExists(atPath: app.path)
        return Detection(state: installed ? .ready : .notInstalled, executable: installed ? app : nil,
                         installSteps: installed ? [] : ["Install Grok Bot from xAI and sign in to it, then choose Check Again."],
                         notes: ["ShadowCode starts Grok Bot's routine through its official webhook, and Grok Bot saves results into \(Self.dropRoot(home: home).path) on this Mac."])
    }

    public func explanation() -> AdapterExplanation {
        AdapterExplanation(
            whatItIs: "Grok Bot is your Grok app. ShadowCode sends it tasks through a routine you create in Grok Bot.",
            whatShadowCodeDoes: [
                "Starts your routine through its official webhook, with the address and key you paste (the key stays in your Keychain).",
                "Watches a folder on this Mac for the result Grok Bot saves, and shows it in the room.",
            ],
            whatItCanDo: [
                "Whatever your routine allows, using your Grok subscription.",
                "Save results into ShadowCode's drop folder, when you allow it to use this computer in Grok Bot's settings.",
            ],
            whatItCannotDo: [
                "Be controlled by ShadowCode beyond starting a run: there is no official way to stop a run or see its progress.",
                "Use ShadowCode’s file approval cards. Check the routine’s own access to your files in Grok Bot.",
            ],
            costNote: "Runs count against your Grok plan and the routine's limits (200 runs an hour per routine).")
    }

    /// The connection test: a tiny task whose result must come back with the right task ID
    /// and nonce, and contain the check phrase. Connected only when that file arrives.
    public func check(_ config: ConnectionConfig) async -> HealthCheck {
        let started = ContinuousClock.now
        var steps: [HealthCheck.Step] = []
        let session: GrokBotSession
        do {
            session = try makeSession(config, timeout: checkTimeout)
            steps.append(.init(name: "Read the routine's address and key", passed: true, detail: "Using the selected routine for this test."))
        } catch {
            return HealthCheck(outcome: .failed, summary: error.localizedDescription,
                               steps: [.init(name: "Read the routine's address and key", passed: false, detail: error.localizedDescription)],
                               reply: nil, duration: ContinuousClock.now - started)
        }
        var reply = ""
        var failure: String?
        var sent = false
        do {
            try Task.checkCancellation()
            let objective = "This is ShadowCode's connection test. Write exactly this sentence into result.md: \(ConnectionCheck.phrase)"
            for try await event in await session.send(objective: objective) {
                switch event {
                case .toolCall: sent = true
                case .text(let text, _): reply += text
                default: break
                }
            }
        } catch {
            failure = error.localizedDescription
        }
        await session.close()
        if Task.isCancelled { failure = "Connection check cancelled." }
        steps.append(.init(name: "Start the routine", passed: sent, detail: sent ? "Grok Bot accepted the run." : (failure ?? "Not sent.")))
        if sent {
            steps.append(.init(name: "Receive the result file", passed: failure == nil,
                               detail: failure ?? "The result came back with the right task ID and nonce."))
        }
        let matched = reply.localizedCaseInsensitiveContains(ConnectionCheck.phrase)
        if failure == nil { steps.append(.init(name: "Check the result", passed: matched, detail: matched ? "It contains the check phrase." : "It didn't contain the check phrase.")) }
        let passed = failure == nil && matched
        return HealthCheck(outcome: passed ? .passed : .failed,
                           summary: passed ? "Grok Bot ran your routine and its result came back to this Mac." : (failure ?? "The result didn't contain the check phrase."),
                           steps: steps, reply: reply.isEmpty ? nil : String(reply.prefix(500)), duration: ContinuousClock.now - started)
    }

    public func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        try makeSession(config, timeout: resultTimeout)
    }

    func makeSession(_ config: ConnectionConfig, timeout: Duration) throws -> GrokBotSession {
        guard let endpoint = config.endpoint else {
            throw ShadowError.unavailable(reason: "Grok Bot's webhook address isn't saved.", nextStep: "Open the agent and paste the routine's webhook URL from Grok Bot again.")
        }
        let webhook = try GrokBotWebhook.validate(endpoint.absoluteString)
        guard let key = config.credential, !key.isEmpty else {
            throw ShadowError.unavailable(reason: "Grok Bot's webhook key isn't saved.", nextStep: "Enter the current key in setup. For an existing connection, open its profile and choose Replace Routine Key.")
        }
        return GrokBotSession(webhook: webhook, key: key, dropRoot: Self.dropRoot(home: config.home),
                              resultsRoot: config.profileDirectory.appendingPathComponent("results", isDirectory: true),
                              timeout: timeout, limiter: limiter, transport: transport)
    }
}

/// The routine webhook: validation and the POST.
public enum GrokBotWebhook {
    public typealias Transport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

    public static let urlSession: Transport = { request in
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 30
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ShadowError.processFailed("Grok Bot's webhook didn't answer over HTTP.") }
        return (data, http)
    }

    /// HTTPS only; plain HTTP only to this Mac (contract tests use a local fake server).
    public static func validate(_ text: String) throws -> URL {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased(), !host.isEmpty,
              url.user == nil, url.password == nil else {
            throw ShadowError.invalidInput("That isn't a web address. Copy the routine's webhook URL from Grok Bot.")
        }
        let loopback = host == "127.0.0.1" || host == "localhost" || host == "::1"
        guard scheme == "https" || (scheme == "http" && loopback) else {
            throw ShadowError.invalidInput("The webhook address must start with https://.")
        }
        return url
    }

    /// Sends one run. Throws a plain explanation for every refusal.
    static func start(_ url: URL, key: String, body: JSONValue, transport: Transport) async throws {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("ShadowCode/3.0", forHTTPHeaderField: "User-Agent")
        request.httpBody = try body.encoded()
        let response: HTTPURLResponse
        try Task.checkCancellation()
        do { (_, response) = try await transport(request) } catch {
            try Task.checkCancellation()
            throw ShadowError.unavailable(reason: "Grok Bot's webhook couldn't be reached: \(Redactor.redact(error.localizedDescription, knownSecrets: [key]))",
                                          nextStep: "Check your internet connection and the webhook address.")
        }
        switch response.statusCode {
        case 200..<300: return
        case 401, 403: throw ShadowError.denied("Grok Bot refused the webhook key. Enter the current key in setup. For an existing connection, open its profile and choose Replace Routine Key.")
        case 404: throw ShadowError.notFound("Grok Bot doesn't know this webhook. The routine or its trigger may have been deleted.")
        case 429:
            let retry = response.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init)
            throw ShadowError.unavailable(reason: "Grok Bot's routine limit was reached\(retry.map { "; try again in \($0) seconds" } ?? "").",
                                          nextStep: "Routines run at most 200 times an hour.")
        default: throw ShadowError.processFailed("Grok Bot's webhook answered with HTTP \(response.statusCode).")
        }
    }
}

/// Grok's documented limits, enforced before sending: 200 runs an hour per routine, 300 in total.
public actor GrokBotRateLimiter {
    public static let shared = GrokBotRateLimiter()
    let perRoutine: Int
    let total: Int
    private var runs: [(routine: String, at: Date)] = []

    public init(perRoutine: Int = 200, total: Int = 300) { self.perRoutine = perRoutine; self.total = total }

    public func admit(_ routine: URL, now: Date = .now) throws {
        try Task.checkCancellation()
        runs.removeAll { now.timeIntervalSince($0.at) >= 3_600 }
        let key = routine.absoluteString
        guard runs.count < total, runs.filter({ $0.routine == key }).count < perRoutine else {
            throw ShadowError.unavailable(reason: "Grok Bot's routines have run as often as Grok allows this hour.",
                                          nextStep: "Try again later: at most \(perRoutine) runs an hour per routine and \(total) in total.")
        }
        runs.append((key, now))
    }
}
