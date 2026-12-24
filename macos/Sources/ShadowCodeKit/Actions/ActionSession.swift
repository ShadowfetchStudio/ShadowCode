import Foundation

/// Where an agent reaches ShadowCode's tools: an MCP server (Streamable HTTP, JSON replies)
/// on the loopback gateway, one bearer token per room session (D31).
public enum ActionServer {
    public static let path = "/shadowcode/v1/mcp"
    public static let protocolVersions = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
    public static let instructions = "ShadowCode's tools. Each call asks the person first; if they decline, don't try again in another way."
}

/// The address and token one session's agent uses for ShadowCode's tools.
public struct ActionServerEndpoint: Sendable, Equatable {
    public var url: URL
    public var token: String
    public init(url: URL, token: String) { self.url = url; self.token = token }

    /// The ACP `mcpServers` entry (`type: http`).
    public var acpServer: JSONValue {
        ["type": "http", "name": "shadowcode", "url": .string(url.absoluteString),
         "headers": [["name": "Authorization", "value": .string("Bearer \(token)")]]]
    }
}

/// An agent session with ShadowCode's tools attached. A tool call becomes a `.permission`
/// event in the running turn (so the room shows a card like any other ask), then runs only
/// if the person allows it. Everything else goes to the agent's own session.
public actor ActionSession: AgentSession {
    public static let declined = "The person declined this in ShadowCode (or didn't answer in time), so it didn't happen. Don't try it again in another way: tell them what you wanted to do and wait for their answer."

    let inner: ACPSession
    private nonisolated let process: ManagedProcess
    let token: String
    let toolbox: ActionToolbox
    let context: ActionToolbox.Context
    let broker: ActionBroker
    /// A value, so a waiting call can hold its turn without sharing mutable state.
    /// Only the actor's own copy records cancellation.
    private struct Turn: Sendable {
        let id = UUID()
        let events: AsyncThrowingStream<AgentEvent, Error>.Continuation
        var cancelled = false
    }
    private var turn: Turn?
    private enum Answer { case allowed(AnswerGate), denied, withdrawn }
    private var asks: [String: CheckedContinuation<Answer, Never>] = [:]
    private var closed = false
    /// Told when a card's call ends without an answer (the agent stopped waiting, the turn
    /// ended), so the card can be taken down instead of being approved for nothing.
    private var onWithdraw: (@Sendable (String) async -> Void)?

    public func setWithdrawHandler(_ handler: @escaping @Sendable (String) async -> Void) { onWithdraw = handler }

    public init(inner: ACPSession, token: String, toolbox: ActionToolbox, context: ActionToolbox.Context, broker: ActionBroker) {
        self.inner = inner; self.token = token; self.toolbox = toolbox; self.context = context; self.broker = broker
        process = inner.managedProcess
    }

    public var isAlive: Bool { !closed && process.isRunning }
    public var rootProcessID: Int32? { process.isRunning ? process.pid : nil }

    public func prompt(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        let (stream, continuation) = AsyncThrowingStream<AgentEvent, Error>.makeStream()
        guard turn == nil else {
            continuation.finish(throwing: ShadowError.conflict("The agent is already working on something."))
            return stream
        }
        turn = Turn(events: continuation)
        let inner = inner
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
        denyAll()
    }

    /// True while this turn is current and can still start work.
    private func isActive(_ id: UUID) -> Bool {
        guard !closed, let turn else { return false }
        return turn.id == id && !turn.cancelled
    }

    private func denyAll() {
        for ask in asks.values { ask.resume(returning: .withdrawn) }
        asks.removeAll()
    }

    /// One tool call from the agent: checked, shown as a card, run if allowed.
    func call(tool: String, arguments: JSONValue) async -> ActionToolbox.Outcome {
        let plan: ActionToolbox.Plan
        switch ActionToolbox.plan(tool: tool, arguments: arguments) {
        case .success(let value): plan = value
        case .failure(let refusal): return .init(text: refusal.message, isError: true, summary: refusal.message)
        }
        // Bind the request before the first suspension. The same session can serve
        // another prompt while this call waits for a limit, approval or tool output.
        guard !closed, let owner = turn, !owner.cancelled else {
            return .init(text: "No task is running in ShadowCode, so nothing was done.", isError: true, summary: "No task running")
        }
        let id = "action-\(UUID().uuidString)"
        var ask = ActionToolbox.card(plan, requestID: id)
        // A little under the agent's own limit, so the card never outlives the call.
        if let limit = await inner.actionCallLimit { ask.expiresIn = max(limit - .seconds(3), .seconds(1)) }
        // The waiter is stored before the card is shown, so even an instant answer finds it.
        let answer = await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Answer, Never>) in
                guard !Task.isCancelled, isActive(owner.id) else {
                    continuation.resume(returning: .withdrawn)
                    return
                }
                asks[id] = continuation
                if case .terminated = owner.events.yield(.permission(ask)) {
                    asks.removeValue(forKey: id)?.resume(returning: .withdrawn)
                }
            }
        } onCancel: {
            Task { await self.withdraw(id) }
        }
        switch answer {
        // ShadowCode does this work itself, so Stop still counts until it starts.
        case .allowed(let gate) where gate.isOpen && !Task.isCancelled && isActive(owner.id): break
        case .denied: return .init(text: Self.declined, isError: true, summary: "Declined: \(ask.title)")
        case .withdrawn, .allowed:
            await onWithdraw?(id)
            return .init(text: "The request was withdrawn before the person answered, so nothing was done.", isError: true, summary: "Withdrawn")
        }
        let kind = ask.kind == .document ? "edit" : "fetch"
        owner.events.yield(.toolCall(id: id, title: ask.title, kind: kind, status: "in_progress"))
        let outcome = await toolbox.perform(plan, context: context)
        owner.events.yield(.toolUpdate(id: id, status: outcome.isError ? "failed" : "completed", text: outcome.summary))
        return outcome
    }

    private func withdraw(_ id: String) {
        asks.removeValue(forKey: id)?.resume(returning: .withdrawn)
    }

    /// Questions waiting for the person (tests and diagnostics).
    var pendingAskIDs: [String] { Array(asks.keys) }

    public func answer(permission requestID: String, optionID: String?, gate: AnswerGate) async -> Bool {
        if let ask = asks.removeValue(forKey: requestID) {
            return gate.pass(optionID) {
                ask.resume(returning: $0?.hasPrefix("allow") == true ? .allowed(gate) : .denied)
                return true
            }
        }
        return await inner.answer(permission: requestID, optionID: optionID, gate: gate)
    }

    public func cancel() async {
        turn?.cancelled = true
        denyAll()
        await inner.cancel()
    }

    public func close() async {
        guard !closed else { return }
        closed = true
        denyAll()
        await broker.unregister(token: token)
        await inner.close()
    }
}

/// Maps each session's token to its session and answers MCP requests for it. A token is
/// reserved before the agent starts, because agents (Hermes) connect while `session/new` is
/// still being answered; until its session is attached it can list tools but not call them.
public actor ActionBroker {
    private enum Entry { case reserved, attached(ActionSession) }
    private var entries: [String: Entry] = [:]

    public init() {}

    public func reserve(token: String) { if entries[token] == nil { entries[token] = .reserved } }
    public func register(_ session: ActionSession, token: String) { entries[token] = .attached(session) }
    public func unregister(token: String) { entries[token] = nil }
    public var registeredCount: Int { entries.count }

    private func entry(forAuthorization header: String?) -> Entry? {
        guard let header, header.lowercased().hasPrefix("bearer ") else { return nil }
        let presented = String(header.dropFirst(7)).trimmingCharacters(in: .whitespaces)
        var match: Entry?
        for (token, entry) in entries where Tokens.constantTimeEqual(token, presented) { match = entry }
        return match
    }

    /// One MCP POST. Returns the HTTP status and the JSON-RPC reply (nil for 202 Accepted).
    public func handle(authorization: String?, body: Data) async -> (status: Int, reply: JSONValue?) {
        guard let entry = entry(forAuthorization: authorization) else {
            return (401, Self.error(id: .null, code: -32001, "Unknown or expired ShadowCode tool token."))
        }
        guard let message = try? JSONValue.decode(body, limit: Limits.gatewayBodyBytes), let object = message.object else {
            return (400, Self.error(id: .null, code: -32700, "The body must be one JSON-RPC message."))
        }
        let id = object["id"] ?? .null
        guard let method = object["method"]?.string else {
            // A response or something else from the client: nothing to answer.
            return (202, nil)
        }
        if object["id"] == nil { return (202, nil) }  // a notification
        let params = object["params"] ?? .null
        switch method {
        case "initialize":
            let requested = params["protocolVersion"].string ?? ""
            let version = ActionServer.protocolVersions.contains(requested) ? requested : ActionServer.protocolVersions[1]
            return (200, Self.result(id: id, [
                "protocolVersion": .string(version),
                "capabilities": ["tools": ["listChanged": false]],
                "serverInfo": ["name": "shadowcode", "version": "3.0.2"],
                "instructions": .string(ActionServer.instructions),
            ]))
        case "ping":
            return (200, Self.result(id: id, [:]))
        case "tools/list":
            return (200, Self.result(id: id, ["tools": .array(ActionToolbox.tools)]))
        case "tools/call":
            guard let name = params["name"].string else {
                return (200, Self.error(id: id, code: -32602, "tools/call needs a tool name."))
            }
            guard case .attached(let session) = entry else {
                return (200, Self.result(id: id, ["content": [["type": "text", "text": "ShadowCode is still starting this session; try again in a moment."]],
                                                  "isError": true]))
            }
            let outcome = await session.call(tool: name, arguments: params["arguments"])
            return (200, Self.result(id: id, ["content": [["type": "text", "text": .string(outcome.text)]], "isError": .bool(outcome.isError)]))
        default:
            return (200, Self.error(id: id, code: -32601, "ShadowCode's tool server doesn't offer \(method)."))
        }
    }

    static func result(id: JSONValue, _ value: JSONValue) -> JSONValue { ["jsonrpc": "2.0", "id": id, "result": value] }
    static func error(id: JSONValue, code: Int, _ message: String) -> JSONValue {
        ["jsonrpc": "2.0", "id": id, "error": ["code": .number(Double(code)), "message": .string(message)]]
    }
}
