import Foundation

/// What can go wrong talking to an MCP server, in words a person can act on.
public enum MCPError: Error, Sendable, Equatable, LocalizedError {
    /// 401: the sign-in expired or was revoked in T3 Code.
    case unauthorized
    case forbidden(String)
    case http(Int)
    case rpc(code: Int, message: String)
    /// The tool ran and reported an error.
    case tool(String)
    /// ShadowBridge refused to call a tool its access level doesn't allow.
    case refused(String)
    case malformed(String)
    case network(String)

    public var errorDescription: String? {
        switch self {
        case .unauthorized: "T3 Code no longer accepts this sign-in. It expired or was revoked."
        case .forbidden(let text): "T3 Code refused the request: \(text)"
        case .http(let status): "T3 Code answered with HTTP \(status)."
        case .rpc(_, let message): "T3 Code reported an error: \(message)"
        case .tool(let message): message
        case .refused(let tool): "ShadowBridge is read-only and does not call \(tool)."
        case .malformed(let detail): "T3 Code sent a reply ShadowCode couldn't read (\(detail))."
        case .network(let detail): "T3 Code can't be reached: \(detail)"
        }
    }

    /// Worth retrying later on its own (the server or network may come back).
    public var isTransient: Bool {
        switch self {
        case .network: true
        case .http(let status): status >= 500 || status == 429
        default: false
        }
    }
}

public struct MCPServerInfo: Sendable, Equatable, Codable {
    public var name: String
    public var version: String
    public var protocolVersion: String
    public var supportsEvents: Bool
}

public struct MCPTool: Sendable, Equatable {
    public var name: String
    public var readOnlyHint: Bool
}

public struct MCPEventPage: Sendable, Equatable {
    public var events: [T3Milestone]
    public var cursor: String?
    public var truncated: Bool
    public var hasMore: Bool
    public var nextPollMs: Int?
}

public enum MCPStreamItem: Sendable, Equatable {
    /// The subscription is live from `cursor`; `truncated` means events were missed.
    case active(cursor: String?, truncated: Bool, heartbeatMs: Int?)
    case event(T3Milestone, cursor: String?)
    case heartbeat
}

/// The tools ShadowBridge may call at each access level. Stage 1 is read-only: anything
/// else is refused here, before a request is made, whatever the server would allow.
public enum T3ToolPolicy {
    public static let readOnly: Set<String> = [
        "t3_project_list", "t3_project_read", "t3_thread_list", "t3_thread_read", "t3_thread_search",
        "t3_worktree_list", "orchestrator_capabilities", "t3_environment_read",
    ]
    /// The tools a genuine connection test needs to find in `tools/list`.
    public static let required: Set<String> = ["t3_project_list", "t3_thread_list", "t3_thread_read"]
    /// The milestone types Mission Control follows.
    public static let events = ["thread.run_settled", "thread.needs_input", "thread.input_resolved"]
}

/// A small MCP client for T3 Code's Streamable HTTP endpoint (`<environment>/mcp`).
///
/// It speaks MCP 2026-07-28 (stateless requests: every request carries the protocol
/// version, client info and capabilities in `_meta` and the `Mcp-Method` header), which
/// T3 Code 0.1.16 needs for the Events extension, and falls back to 2025-06-18
/// `initialize` for servers that only offer that (no events: ShadowBridge then polls).
/// The bearer token is passed in per call and never logged.
public final class MCPClient: Sendable {
    public static let protocolVersion = "2026-07-28"
    public static let legacyProtocolVersion = "2025-06-18"

    public let url: URL
    private let token: String
    private let allowedTools: Set<String>
    private let session: URLSession
    private let streamSession: URLSession
    private let clientVersion: String
    private let state = LockedState()

    private final class LockedState: @unchecked Sendable {
        let lock = NSLock()
        var nextID = 1
        var legacySessionID: String?
        var legacy = false
    }

    public init(url: URL, token: String, allowedTools: Set<String> = T3ToolPolicy.readOnly, clientVersion: String = "3.0.2") {
        self.url = url
        self.token = token
        self.allowedTools = allowedTools
        self.clientVersion = clientVersion
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.httpShouldSetCookies = false
        session = URLSession(configuration: config)
        // A live stream sends a heartbeat every 30 s; three missed means the line is dead.
        let streaming = URLSessionConfiguration.ephemeral
        streaming.timeoutIntervalForRequest = 95
        streaming.timeoutIntervalForResource = 24 * 3600
        streaming.httpCookieStorage = nil
        streaming.urlCache = nil
        streaming.httpShouldSetCookies = false
        streamSession = URLSession(configuration: streaming)
    }

    deinit {
        session.invalidateAndCancel()
        streamSession.invalidateAndCancel()
    }

    // MARK: Requests

    private func nextID() -> Int { state.lock.withLock { defer { state.nextID += 1 }; return state.nextID } }

    private func makeRequest(method: String, params: [String: JSONValue], id: Int?) throws -> URLRequest {
        let legacy = state.lock.withLock { state.legacy }
        var params = params
        if !legacy {
            params["_meta"] = .object([
                "io.modelcontextprotocol/protocolVersion": .string(Self.protocolVersion),
                "io.modelcontextprotocol/clientCapabilities": .object(["extensions": .object(["io.modelcontextprotocol/events": .object([:])])]),
                "io.modelcontextprotocol/clientInfo": .object(["name": "ShadowCode", "version": .string(clientVersion)]),
            ])
        }
        var message: [String: JSONValue] = ["jsonrpc": "2.0", "method": .string(method), "params": .object(params)]
        if let id { message["id"] = .number(Double(id)) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = try JSONValue.object(message).encoded()
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue(legacy ? Self.legacyProtocolVersion : Self.protocolVersion, forHTTPHeaderField: "MCP-Protocol-Version")
        if !legacy {
            request.setValue(method, forHTTPHeaderField: "Mcp-Method")
            if let name = params["name"]?.string { request.setValue(name, forHTTPHeaderField: "Mcp-Name") }
        } else if let session = state.lock.withLock({ state.legacySessionID }) {
            request.setValue(session, forHTTPHeaderField: "Mcp-Session-Id")
        }
        return request
    }

    static func check(_ response: URLResponse) throws -> HTTPURLResponse {
        guard let http = response as? HTTPURLResponse else { throw MCPError.malformed("not HTTP") }
        switch http.statusCode {
        case 200..<300: return http
        case 401: throw MCPError.unauthorized
        case 403: throw MCPError.forbidden("access denied")
        default: throw MCPError.http(http.statusCode)
        }
    }

    static func network(_ error: Error) -> Error {
        if error is MCPError || error is CancellationError { return error }
        if let url = error as? URLError {
            if url.code == .cancelled { return CancellationError() }
            return MCPError.network(url.localizedDescription)
        }
        return MCPError.network(error.localizedDescription)
    }

    /// One JSON-RPC request; the reply may come as JSON or as a short SSE stream.
    func call(_ method: String, _ params: [String: JSONValue] = [:]) async throws -> JSONValue {
        let id = nextID()
        let request = try makeRequest(method: method, params: params, id: id)
        let data: Data, response: URLResponse
        do { (data, response) = try await session.data(for: request) } catch { throw Self.network(error) }
        let http = try Self.check(response)
        let type = http.value(forHTTPHeaderField: "Content-Type") ?? ""
        let messages: [JSONValue]
        if type.contains("text/event-stream") {
            messages = Self.sseMessages(data)
        } else {
            do { messages = [try JSONValue.decode(data)] } catch { throw MCPError.malformed("invalid JSON") }
        }
        guard let message = messages.first(where: { $0["id"] == .number(Double(id)) }) else {
            throw MCPError.malformed("no matching reply ID")
        }
        if message["error"] != .null {
            let code = message["error"]["code"].int ?? 0
            let text = message["error"]["message"].string ?? "unknown error"
            if code == -32001 || text.localizedCaseInsensitiveContains("access revoked") { throw MCPError.unauthorized }
            throw MCPError.rpc(code: code, message: text)
        }
        guard let result = message.object?["result"] else { throw MCPError.malformed("missing result") }
        if let sid = http.value(forHTTPHeaderField: "Mcp-Session-Id") { state.lock.withLock { state.legacySessionID = sid } }
        return result
    }

    static func sseMessages(_ data: Data) -> [JSONValue] {
        String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline).compactMap { line in
            guard line.hasPrefix("data:") else { return nil }
            return try? JSONValue.decode(Data(line.dropFirst(5).trimmingCharacters(in: .whitespaces).utf8))
        }
    }

    // MARK: Discovery and tools

    /// `server/discover` (2026-07-28), or `initialize` for an older server.
    public func discover() async throws -> MCPServerInfo {
        do {
            let result = try await call("server/discover")
            let info = result["_meta"]["io.modelcontextprotocol/serverInfo"]
            let versions = result["supportedVersions"].array?.compactMap(\.string) ?? []
            guard versions.contains(Self.protocolVersion) else { return try await initializeLegacy() }
            let events = result["capabilities"]["extensions"]["io.modelcontextprotocol/events"] != .null
            return MCPServerInfo(name: info["name"].string ?? "MCP server", version: info["version"].string ?? "",
                                 protocolVersion: Self.protocolVersion, supportsEvents: events)
        } catch MCPError.rpc(let code, _) where code == -32601 {
            return try await initializeLegacy()
        }
    }

    private func initializeLegacy() async throws -> MCPServerInfo {
        state.lock.withLock { state.legacy = true }
        let result = try await call("initialize", [
            "protocolVersion": .string(Self.legacyProtocolVersion), "capabilities": .object([:]),
            "clientInfo": .object(["name": "ShadowCode", "version": .string(clientVersion)]),
        ])
        return MCPServerInfo(name: result["serverInfo"]["name"].string ?? "MCP server",
                             version: result["serverInfo"]["version"].string ?? "",
                             protocolVersion: result["protocolVersion"].string ?? Self.legacyProtocolVersion, supportsEvents: false)
    }

    public func listTools() async throws -> [MCPTool] {
        var tools: [MCPTool] = []
        var cursor: String?
        var seenCursors: Set<String> = []
        var pages = 0
        repeat {
            pages += 1
            let result = try await call("tools/list", cursor.map { ["cursor": .string($0)] } ?? [:])
            tools += (result["tools"].array ?? []).compactMap { tool in
                tool["name"].string.map { MCPTool(name: $0, readOnlyHint: tool["annotations"]["readOnlyHint"].bool ?? false) }
            }
            let next = result["nextCursor"].string
            if let next, !next.isEmpty, seenCursors.insert(next).inserted {
                cursor = next
            } else {
                cursor = nil
            }
        } while cursor != nil && tools.count < 2_000 && pages < 200
        return tools
    }

    /// Calls a tool this client's access level allows and returns its structured result.
    public func callTool(_ name: String, _ arguments: [String: JSONValue] = [:]) async throws -> JSONValue {
        guard allowedTools.contains(name) else { throw MCPError.refused(name) }
        let result = try await call("tools/call", ["name": .string(name), "arguments": .object(arguments)])
        let text = result["content"].array?.compactMap { $0["text"].string }.joined(separator: "\n") ?? ""
        if result["isError"].bool == true {
            // T3 reports failures as JSON text ({"code","message"}) or plain text.
            if let parsed = try? JSONValue.decode(Data(text.utf8)), let message = parsed["message"].string {
                if parsed["code"].string == "capability_denied" { throw MCPError.forbidden(message) }
                throw MCPError.tool(message)
            }
            throw MCPError.tool(text.isEmpty ? "\(name) failed." : text)
        }
        if result["structuredContent"] != .null { return result["structuredContent"] }
        if let parsed = try? JSONValue.decode(Data(text.utf8)) { return parsed }
        throw MCPError.malformed("\(name) returned no data")
    }

    // MARK: Events (io.modelcontextprotocol/events)

    public func listEvents() async throws -> [String] {
        let result = try await call("events/list")
        return (result["events"].array ?? []).compactMap { $0["name"].string }
    }

    public func poll(event: String, arguments: [String: JSONValue], cursor: String?, maxEvents: Int = 100) async throws -> MCPEventPage {
        var params: [String: JSONValue] = ["name": .string(event), "arguments": .object(arguments), "maxEvents": .number(Double(maxEvents))]
        if let cursor { params["cursor"] = .string(cursor) }
        let result = try await call("events/poll", params)
        return MCPEventPage(events: (result["events"].array ?? []).compactMap { T3Milestone(event: $0) },
                            cursor: result["cursor"].string, truncated: result["truncated"].bool ?? false,
                            hasMore: result["hasMore"].bool ?? false, nextPollMs: result["nextPollMs"].int)
    }

    /// `events/stream`: a long-lived SSE response. Ends (throws) when the connection drops;
    /// the caller reconnects from the last cursor it saw.
    public func stream(event: String, arguments: [String: JSONValue], cursor: String?) -> AsyncThrowingStream<MCPStreamItem, Error> {
        var params: [String: JSONValue] = ["name": .string(event), "arguments": .object(arguments)]
        if let cursor { params["cursor"] = .string(cursor) }
        let request: URLRequest
        do { request = try makeRequest(method: "events/stream", params: params, id: nextID()) } catch {
            return AsyncThrowingStream { $0.finish(throwing: error) }
        }
        let session = streamSession
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await session.bytes(for: request)
                    _ = try Self.check(response)
                    for try await line in bytes.lines {
                        guard line.hasPrefix("data:"),
                              let message = try? JSONValue.decode(Data(line.dropFirst(5).trimmingCharacters(in: .whitespaces).utf8))
                        else {
                            if line.hasPrefix(":") { continuation.yield(.heartbeat) }
                            continue
                        }
                        switch message["method"].string {
                        case "notifications/events/active":
                            let params = message["params"]
                            continuation.yield(.active(cursor: params["cursor"].string, truncated: params["truncated"].bool ?? false,
                                                       heartbeatMs: params["heartbeatMs"].int))
                        case "notifications/events/event":
                            let params = message["params"]
                            if let milestone = T3Milestone(event: params) {
                                continuation.yield(.event(milestone, cursor: params["cursor"].string))
                            }
                        case "notifications/events/heartbeat":
                            continuation.yield(.heartbeat)
                        case .none where message["error"] != .null:
                            let text = message["error"]["message"].string ?? "stream error"
                            throw text.localizedCaseInsensitiveContains("revoked") ? MCPError.unauthorized : MCPError.rpc(code: message["error"]["code"].int ?? 0, message: text)
                        default:
                            continuation.yield(.heartbeat)
                        }
                    }
                    continuation.finish(throwing: MCPError.network("the event stream ended"))
                } catch {
                    continuation.finish(throwing: Self.network(error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
