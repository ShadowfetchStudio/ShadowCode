import Foundation

/// OpenClaw through its own ACP bridge (`openclaw acp`) to a Gateway ShadowCode runs.
///
/// Why this route: OpenClaw's documented ways for another app to drive it are the Gateway
/// WebSocket protocol (device-signed operator handshake, the full API) and `openclaw acp`, a
/// supported Agent Client Protocol bridge onto the same Gateway. ShadowCode already speaks
/// ACP, so it uses the bridge: prompts, streaming text and thoughts, tool calls, usage and
/// `session/cancel` all work over it. The bridge relays only shell-command (exec) approvals
/// as `session/request_permission`; it doesn't ask before file changes. ShadowCode closes
/// that gap with its own OpenClaw plugin (`OpenClawProfile.guardPlugin`), which asks
/// ShadowCode before write, edit and apply_patch through the local gateway, and keeps the
/// model on ShadowCode's gateway. See DESIGN_DECISIONS "OpenClaw adapter".
public struct OpenClawAdapter: AgentAdapter {
    public let kind = AgentKind.openclaw
    public let role = ConnectionRole.agent
    public let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .usage, .localModel]
    /// From docs/cli/acp.md (2026.12.8): initialize, newSession, prompt, cancel, list/resume/
    /// close and a partial loadSession. ShadowCode uses new, prompt and cancel.
    public let profile = AdapterProfile(transport: .acpStdio, sessionFeatures: [.load, .list, .resume],
                                        cancellation: .acpCancelNotification, auth: .none, locality: .local)
    /// `<data>/Runtimes`, where the guided setup puts OpenClaw and Node.js.
    public let runtimes: URL?
    let sharedFolders: [String]
    let runtime: OpenClawRuntime
    let broker: OpenClawGuardBroker

    public init(runtimes: URL?, sharedFolders: [String] = ExecutableSearch.sharedFolders,
                runtime: OpenClawRuntime = .shared, broker: OpenClawGuardBroker = .shared) {
        self.runtimes = runtimes; self.sharedFolders = sharedFolders; self.runtime = runtime; self.broker = broker
    }

    public func detect(home: URL) async -> Detection {
        switch await OpenClawInstall.find(home: home, runtimes: runtimes, sharedFolders: sharedFolders) {
        case .success(let found):
            return Detection(state: .ready, executable: found.launcher, version: found.version,
                             notes: [found.managed ? "Set up by ShadowCode from your offline archive (Node.js \(found.nodeVersion))."
                                                   : "Found at \(found.launcher.deletingLastPathComponent().path), with Node.js \(found.nodeVersion).",
                                     "ShadowCode runs OpenClaw with its own private settings, so your own OpenClaw (~/.openclaw) is never read or changed."])
        case .failure(.nodeUnsupported(let version)):
            return Detection(state: .unsupported("OpenClaw is installed, but it needs Node.js 24.16 or later in the 24 series, or 26.1 or later\(version.map { " (found \($0))" } ?? "")."),
                             installSteps: ["Install a supported Node.js, or set OpenClaw up from your offline archive below, which includes one."])
        case .failure(.unrecognized(let url)):
            return Detection(state: .unsupported("\(url.path) doesn't look like OpenClaw's npm launcher."),
                             installSteps: ["Set OpenClaw up from your offline archive below."])
        case .failure(.notInstalled):
            return Detection(state: .notInstalled,
                             installSteps: ["If you have the OpenClaw 2026.12.8 offline archive, choose Set Up from Archive… and pick its folder. ShadowCode checks every file against its published checksum and installs nothing from the internet.",
                                            "Or install OpenClaw yourself (it needs Node.js 24), then choose Check Again."])
        }
    }

    public func explanation() -> AdapterExplanation {
        AdapterExplanation(
            whatItIs: "OpenClaw is an open-source personal agent. ShadowCode uses it as a coding agent in your rooms.",
            whatShadowCodeDoes: [
                "Starts OpenClaw's Gateway on this Mac only (loopback, with a one-time key) when a room needs it, and stops it when you quit.",
                "Gives it its own private settings inside ShadowCode, with messaging channels, remote access, updates and telemetry turned off.",
                "Lets it think with the local model on this Mac through ShadowCode's private gateway, and refuses any other model.",
            ],
            whatItCanDo: [
                "Read files in the room's project folder.",
                "Propose file changes. Each change shows you the diff and waits for your approval.",
            ],
            whatItCannotDo: [
                "Run commands, unless you allow commands in Settings › Permissions (then each command asks you first).",
                "Browse the web, send messages, use its channels or plugins, or reach any cloud model.",
            ],
            costNote: "Free. OpenClaw runs on this Mac and uses the local model.")
    }

    public func check(_ config: ConnectionConfig) async -> HealthCheck {
        await ConnectionCheck.run(adapter: self, config: config)
    }

    /// The installation behind `config.executable`: the launcher the search finds, or one the
    /// person chose with Locate.
    func installation(for config: ConnectionConfig) async throws -> OpenClawInstallation {
        if case .success(let found) = await OpenClawInstall.find(home: config.home, runtimes: runtimes, sharedFolders: sharedFolders),
           found.launcher.resolvingSymlinksInPath().standardizedFileURL == config.executable.resolvingSymlinksInPath().standardizedFileURL {
            return found
        }
        if FileManager.default.fileExists(atPath: config.executable.path) {
            switch await OpenClawInstall.located(config.executable, home: config.home, sharedFolders: sharedFolders) {
            case .success(let found): return found
            case .failure(.nodeUnsupported(let version)):
                throw ShadowError.processFailed("OpenClaw needs Node.js 24.16 or later in the 24 series, or 26.1 or later\(version.map { " (found \($0))" } ?? ""). Install one, then choose Check Again.")
            case .failure:
                throw ShadowError.processFailed("\(config.executable.path) isn't OpenClaw. Choose openclaw.mjs in its node_modules/openclaw folder.")
            }
        }
        throw ShadowError.unavailable(reason: "OpenClaw isn't where it was when you connected it (\(config.executable.path)).",
                                      nextStep: "Open the agent's profile and check the connection again.")
    }

    public func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        guard let base = config.gatewayBaseURL, let modelKey = config.gatewayToken,
              let approvalURL = URL(string: ToolApprovalRequest.path, relativeTo: base)?.absoluteURL else {
            throw ShadowError.unavailable(reason: "The local model gateway isn't running.", nextStep: "Quit and reopen ShadowCode.")
        }
        let installation = try await installation(for: config)
        let layout = OpenClawProfile.Layout(root: config.profileDirectory)
        let model = config.modelID
        let context = config.contextLength
        let commands = config.allowCommands
        let node = installation.node
        let signature = "\(installation.launcher.path)|\(model ?? "")|\(context)|\(commands)|\(base.absoluteString)|\(modelKey.hashValue)"
        let endpoint = try await runtime.acquire(
            layout: layout, installation: installation, signature: signature,
            configuration: { port in
                OpenClawProfile.configuration(layout: layout, port: port, modelBaseURL: base, modelID: model,
                                              modelName: model ?? "ShadowCode local model", contextWindow: context, allowCommands: commands)
            },
            environment: { token in
                OpenClawProfile.environment(layout: layout, node: node, gatewayToken: token, modelKey: modelKey, approvalURL: approvalURL)
            })
        do {
            let environment = OpenClawProfile.environment(layout: layout, node: node, gatewayToken: endpoint.token, modelKey: modelKey,
                                                          approvalURL: approvalURL)
            let spec = LaunchSpec(executable: node, arguments: [installation.launcher.path, "acp"], environment: environment,
                                  workingDirectory: workingDirectory, grace: 3)
            let inner = try await ACPSession.start(spec: spec, workingDirectory: workingDirectory, stderrLog: layout.bridgeLog,
                                                   knownSecrets: [modelKey, endpoint.token])
            guard let acpID = await inner.acpSessionID else { throw ShadowError.processFailed("OpenClaw didn't start a session.") }
            let session = OpenClawSession(inner: inner, agentID: config.agentID, sessionKey: OpenClawSession.gatewayKey(acpID),
                                          workspace: PathGuard(root: workingDirectory, agentRewritesSpaces: true), runtime: runtime, root: layout.root,
                                          broker: broker, acquiredEndpoint: endpoint)
            await broker.register(session, key: OpenClawSession.gatewayKey(acpID), agentID: config.agentID)
            return session
        } catch {
            await runtime.release(layout.root, endpoint: endpoint)
            throw error
        }
    }

    public func cleanUp(profileDirectory: URL) async {
        await runtime.stop(profileDirectory)
    }
}

/// Routes the guard plugin's approval questions to the session they belong to. Anything
/// it can't place (unknown session, another agent's token) is denied.
public actor OpenClawGuardBroker {
    public static let shared = OpenClawGuardBroker()
    private var sessions: [String: (agentID: String, session: OpenClawSession)] = [:]

    public init() {}

    func register(_ session: OpenClawSession, key: String, agentID: String) { sessions[key] = (agentID, session) }
    func unregister(key: String) { sessions[key] = nil }

    public func decide(agentID: String, body: JSONValue) async -> ToolApprovalDecision {
        guard let key = body["sessionKey"].string, let entry = sessions[key] else {
            return .deny("ShadowCode doesn't know this OpenClaw session, so the change wasn't allowed.")
        }
        guard entry.agentID == agentID else { return .deny("This approval question came with another agent's key.") }
        return await entry.session.requestApproval(tool: body["tool"].string ?? "", params: body["params"],
                                                   toolCallID: body["toolCallId"].string)
    }

    public var registeredKeys: [String] { Array(sessions.keys) }
}

/// An OpenClaw ACP session plus the guard's approval questions, which appear in the turn as
/// ordinary `.permission` events (so the room shows them as approval cards with diffs).
public actor OpenClawSession: AgentSession {
    /// Told to the model when the user denies a change. Saying not to retry matters: in the
    /// 1.6 live run a model given only "denied" tried the same edit six more times.
    public static let deniedReason = "The user denied this change, so it wasn't made. Don't try it again in another way: tell the user what you wanted to change and wait for their answer."

    static let stoppedReason = "Stopped by the user. Don't continue this task."

    /// The guard waits 590 seconds (`WAIT_MS`), so its card must end first.
    static let answerLimit = Duration.seconds(580)
    static let outsideReadReason = "ShadowCode only lets you read files in the room's project folder, by their plain path, so this wasn't read. Ask the user if you need something else."

    let inner: ACPSession
    let agentID: String
    let sessionKey: String
    let workspace: PathGuard
    let runtime: OpenClawRuntime
    let root: URL
    private let acquiredEndpoint: OpenClawRuntime.Endpoint?
    let broker: OpenClawGuardBroker
    let answerLimit: Duration
    private var turn: AsyncThrowingStream<AgentEvent, Error>.Continuation?
    private var asks: [String: CheckedContinuation<ToolApprovalDecision, Never>] = [:]
    private var closed = false
    /// The running turn's gate, known once it has answered a question.
    private var gate: AnswerGate?
    private var onWithdraw: (@Sendable (String) async -> Void)?

    public func setWithdrawHandler(_ handler: @escaping @Sendable (String) async -> Void) { onWithdraw = handler }

    /// The Gateway session the bridge creates for an ACP session (`acp-bridge:<id>`, seen in
    /// `session_info_update._meta.sessionKey` and in the plugin's `ctx.sessionKey`).
    static func gatewayKey(_ acpSessionID: String) -> String { "agent:main:acp-bridge:\(acpSessionID)" }

    init(inner: ACPSession, agentID: String, sessionKey: String, workspace: PathGuard, runtime: OpenClawRuntime, root: URL,
         broker: OpenClawGuardBroker, acquiredEndpoint: OpenClawRuntime.Endpoint? = nil,
         answerLimit: Duration = OpenClawSession.answerLimit) {
        self.inner = inner; self.agentID = agentID; self.sessionKey = sessionKey; self.workspace = workspace
        self.runtime = runtime; self.root = root; self.broker = broker; self.answerLimit = answerLimit
        self.acquiredEndpoint = acquiredEndpoint
        process = inner.managedProcess
    }

    private nonisolated let process: ManagedProcess
    public var isAlive: Bool { !closed && process.isRunning }
    public var rootProcessID: Int32? { process.isRunning ? process.pid : nil }

    public func prompt(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        let (stream, continuation) = AsyncThrowingStream<AgentEvent, Error>.makeStream()
        guard turn == nil else {
            continuation.finish(throwing: ShadowError.conflict("The agent is already working on something."))
            return stream
        }
        turn = continuation
        Task {
            let events = await inner.prompt(text)
            do {
                for try await event in events { continuation.yield(event) }
                continuation.finish()
            } catch {
                continuation.finish(throwing: error)
            }
            self.endTurn()
        }
        return stream
    }

    private func endTurn() {
        turn = nil
        takeDown(Array(asks.keys))
        denyAll("The turn ended before you decided.")
    }

    private func denyAll(_ reason: String) {
        for ask in asks.values { ask.resume(returning: .deny(reason)) }
        asks.removeAll()
    }

    /// Called by the broker when the guard asks. Waits for the user's answer; a withdrawn
    /// question (the tool call was cancelled) is dropped.
    func requestApproval(tool: String, params: JSONValue, toolCallID: String?) async -> ToolApprovalDecision {
        guard let turn, !closed else { return .deny("No turn is running, so the change wasn't allowed.") }
        if tool == "read" {
            guard let path = OpenClawToolPreview.path(params), ChangePreview.inside(path, workspace) else { return .deny(Self.outsideReadReason) }
            return .allow
        }
        let id = "guard-\(UUID().uuidString)"
        var ask = OpenClawToolPreview.ask(requestID: id, tool: tool, params: params, workspace: workspace)
        guard !ask.diffs.isEmpty else {
            turn.yield(.declined(id: "\(toolCallID ?? id)-declined", .unclearChange(title: ask.title)))
            return .deny("ShadowCode couldn't show this change to the user, so it wasn't allowed. Use write, edit or apply_patch with a file path.")
        }
        ask.expiresIn = answerLimit
        turn.yield(.permission(ask))
        let decision = await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<ToolApprovalDecision, Never>) in
                asks[id] = continuation
                if Task.isCancelled { withdraw(id) }
            }
        } onCancel: {
            Task { await self.withdraw(id) }
        }
        // The guard hears this over a connection of its own, so Stop still counts here.
        if decision == .allow, gate?.isOpen == false { return .deny(Self.stoppedReason) }
        return decision
    }

    /// Questions waiting for the user (tests and diagnostics).
    var pendingAskIDs: [String] { Array(asks.keys) }

    private func withdraw(_ id: String) {
        guard let ask = asks.removeValue(forKey: id) else { return }
        ask.resume(returning: .deny("Withdrawn."))
        takeDown([id])
    }

    /// Nobody waits for these answers any more, so their cards must not stay open.
    private func takeDown(_ requestIDs: [String]) {
        guard let onWithdraw, !requestIDs.isEmpty else { return }
        Task { for id in requestIDs { await onWithdraw(id) } }
    }

    public func answer(permission requestID: String, optionID: String?, gate: AnswerGate) async -> Bool {
        self.gate = gate
        if let ask = asks.removeValue(forKey: requestID) {
            return gate.pass(optionID) {
                ask.resume(returning: $0?.hasPrefix("allow") == true ? .allow : .deny(OpenClawSession.deniedReason))
                return true
            }
        }
        return await inner.answer(permission: requestID, optionID: optionID, gate: gate)
    }

    public func cancel() async {
        denyAll(Self.stoppedReason)
        await inner.cancel()
    }

    public func close() async {
        guard !closed else { return }
        closed = true
        denyAll("The session closed.")
        await broker.unregister(key: sessionKey)
        await inner.close()
        if let acquiredEndpoint { await runtime.release(root, endpoint: acquiredEndpoint) }
    }
}
