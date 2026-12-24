import Foundation

/// An Agent Client Protocol (JSON-RPC 2.0 over stdio) session with one agent process.
///
/// ShadowCode is the client. It offers no file-system or terminal capabilities to the
/// agent, so the agent uses its own tools, and asks (`session/request_permission`) before
/// consequential actions; ShadowCode turns each ask into an approval card. Every inbound
/// message is size-limited and decoded defensively; unknown methods get a JSON-RPC error.
public actor ACPSession: AgentSession {
    private let process: ManagedProcess
    private var nextID = 0
    private var pending: [Int: CheckedContinuation<JSONValue, Error>] = [:]
    private var permissionRequests: [String: JSONValue] = [:]
    private var activeToolCalls: Set<String> = []
    private var turn: AsyncThrowingStream<AgentEvent, Error>.Continuation?
    private var sessionID: String?
    private var reader: Task<Void, Never>?
    private let workspace: PathGuard
    private let log = Log("acp")
    private let knownSecrets: [String]
    private let changeNames: ChangeNames?
    public private(set) var agentName = ""
    public private(set) var agentVersion = ""
    /// Diagnostic capture of the raw JSON-RPC stream, only when `SHADOWCODE_ACP_TRACE` names a
    /// folder (development and live checks). Lines are redacted before they are written.
    private let trace: FileHandle?

    private var readerEnded = false
    public var isAlive: Bool { !readerEnded && process.isRunning }
    /// The agent process (for adapters that wrap a session).
    public nonisolated var managedProcess: ManagedProcess { process }
    /// The id from `session/new`.
    public var acpSessionID: String? { sessionID }
    public var rootProcessID: Int32? { process.isRunning ? process.pid : nil }

    /// Starts the process and performs `initialize` and `session/new`.
    /// `actionServer`: ShadowCode's tools, offered in `session/new` only if the agent says it
    /// accepts HTTP MCP servers (`agentCapabilities.mcpCapabilities.http`), or if
    /// `acceptsHTTPMCP` says its adapter knows it does without saying so (Hermes 1.0.1).
    /// `actionCallLimit`: how long the agent waits for one of those tool calls, if known.
    /// `changeNames`: what its file tools call the text of a change; nil when that isn't known.
    public static func start(spec: LaunchSpec, workingDirectory: URL, stderrLog: URL?, knownSecrets: [String],
                             timeout: Duration = .seconds(90), actionServer: ActionServerEndpoint? = nil,
                             acceptsHTTPMCP: Bool = false, actionCallLimit: Duration? = nil,
                             changeNames: ChangeNames? = nil) async throws -> ACPSession {
        let process = try ManagedProcess(spec: spec, stderrLog: stderrLog)
        let session = ACPSession(process: process, workingDirectory: workingDirectory, knownSecrets: knownSecrets.filter { !$0.isEmpty }, changeNames: changeNames)
        await session.setActionCallLimit(actionCallLimit)
        await session.startReading()
        do {
            try await session.handshake(timeout: timeout, actionServer: actionServer, acceptsHTTPMCP: acceptsHTTPMCP)
        } catch {
            await session.close()
            throw error
        }
        return session
    }

    private init(process: ManagedProcess, workingDirectory: URL, knownSecrets: [String], changeNames: ChangeNames?) {
        self.process = process
        self.workspace = PathGuard(root: workingDirectory)
        self.knownSecrets = knownSecrets
        self.changeNames = changeNames
        self.trace = ACPSession.openTrace()
    }

    private static func openTrace() -> FileHandle? {
        guard let folder = ProcessInfo.processInfo.environment["SHADOWCODE_ACP_TRACE"], folder.hasPrefix("/") else { return nil }
        let url = URL(fileURLWithPath: folder, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let file = url.appendingPathComponent("acp-\(Int(Date().timeIntervalSince1970 * 1000)).jsonl")
        guard FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600]) else { return nil }
        return try? FileHandle(forWritingTo: file)
    }

    private func record(_ direction: String, _ line: Data) {
        guard let trace else { return }
        let text = Redactor.redact(String(decoding: line, as: UTF8.self), knownSecrets: knownSecrets)
        let stamp = String(format: "%.3f", Date().timeIntervalSince1970)
        try? trace.write(contentsOf: Data("\(stamp) \(direction) \(text.trimmingCharacters(in: .newlines))\n".utf8))
    }

    private func startReading() {
        let lines = process.lines
        reader = Task { [weak self] in
            for await line in lines {
                guard let self else { return }
                await self.handle(line)
            }
            await self?.processEnded()
        }
    }

    /// Whether ShadowCode's tools were offered to the agent in `session/new`.
    public private(set) var actionToolsOffered = false
    /// How long the agent waits for one of ShadowCode's tool calls before giving up, if known.
    public private(set) var actionCallLimit: Duration?
    private func setActionCallLimit(_ limit: Duration?) { actionCallLimit = limit }

    private func handshake(timeout: Duration, actionServer: ActionServerEndpoint?, acceptsHTTPMCP: Bool) async throws {
        let initialized = try await request("initialize", [
            "protocolVersion": 1,
            "clientCapabilities": ["fs": ["readTextFile": false, "writeTextFile": false], "terminal": false],
            "clientInfo": ["name": "ShadowCode", "version": "3.0.2"],
        ], timeout: timeout)
        agentName = initialized["agentInfo"]["name"].string ?? ""
        agentVersion = initialized["agentInfo"]["version"].string ?? ""
        var servers: [JSONValue] = []
        if let actionServer, acceptsHTTPMCP || initialized["agentCapabilities"]["mcpCapabilities"]["http"].bool == true {
            servers.append(actionServer.acpServer)
            actionToolsOffered = true
        }
        let created = try await request("session/new", ["cwd": .string(workspace.root.path), "mcpServers": .array(servers)], timeout: timeout)
        guard let id = created["sessionId"].string, !id.isEmpty, id.count < 512 else {
            throw ShadowError.processFailed("The agent didn't start a session.")
        }
        sessionID = id
    }

    // MARK: JSON-RPC

    private func send(_ message: JSONValue) throws {
        var data = try message.encoded()
        record(">", data)
        data.append(0x0A)
        try process.enqueueWrite(data)
    }

    private func request(_ method: String, _ params: JSONValue, timeout: Duration? = nil,
                         afterSend: (() -> Void)? = nil) async throws -> JSONValue {
        nextID += 1
        let id = nextID
        try send(["jsonrpc": "2.0", "id": .number(Double(id)), "method": .string(method), "params": params])
        afterSend?()
        let timer = timeout.map { limit in
            Task { [weak self] in
                do { try await Task.sleep(for: limit) } catch { return }
                await self?.fail(id, ShadowError.timeout("The agent didn't answer \(method) within \(limit)."))
            }
        }
        defer { timer?.cancel() }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(throwing: CancellationError())
                } else {
                    pending[id] = continuation
                }
            }
        } onCancel: {
            Task { await self.fail(id, CancellationError()) }
        }
    }

    private func fail(_ id: Int, _ error: Error) {
        pending.removeValue(forKey: id)?.resume(throwing: error)
    }

    private func handle(_ line: Data) {
        record("<", line)
        guard let message = try? JSONValue.decode(line, limit: Limits.agentLineBytes), message.object != nil else {
            log.info("acp_non_json_line", String(decoding: line.prefix(200), as: UTF8.self))
            return
        }
        let method = message["method"].string
        let id = message["id"]
        if let method, !id.isNull {
            handleRequest(method: method, id: id, params: message["params"])
        } else if let method {
            if method == "session/update" {
                let params = message["params"]
                if let target = params["sessionId"].string, let current = sessionID, target != current { return }
                handleUpdate(params["update"])
            }
        } else if let number = id.int, let continuation = pending.removeValue(forKey: number) {
            if !message["error"].isNull {
                let text = message["error"]["message"].string ?? "The agent reported an error."
                if message["error"]["code"].int == ACPErrorCode.authRequired {
                    // ACP auth_required: the agent has no sign-in. ShadowCode never signs in for
                    // the user (that would open the agent's own login flow); it says how to.
                    continuation.resume(throwing: ShadowError.unavailable(
                        reason: "The agent isn't signed in (it answered “\(Redactor.redact(text, knownSecrets: knownSecrets))”).",
                        nextStep: "Sign in with the agent's own command in Terminal, then check the connection again."))
                    return
                }
                continuation.resume(throwing: ShadowError.processFailed(Redactor.redact(text, knownSecrets: knownSecrets)))
            } else {
                continuation.resume(returning: message["result"])
            }
        }
    }

    /// The refusal ShadowCode adds to a permission request that offers none.
    static let refusal = "shadowcode-deny"

    private func handleRequest(method: String, id: JSONValue, params: JSONValue) {
        guard method == "session/request_permission", let turn else {
            try? send(["jsonrpc": "2.0", "id": id, "error": ["code": -32601, "message": .string("ShadowCode doesn't offer \(method).")]])
            return
        }
        if let target = params["sessionId"].string, let current = sessionID, target != current {
            try? send(["jsonrpc": "2.0", "id": id, "error": ["code": -32602, "message": "Unknown sessionId."]])
            return
        }
        let key = id.compactString
        guard permissionRequests[key] == nil else {
            try? send(["jsonrpc": "2.0", "id": id, "error": ["code": -32600, "message": "Duplicate permission request id."]])
            return
        }
        // Bound the buffered previews before reading any files. Each can retain 8 MB.
        guard permissionRequests.count < 4 else {
            try? send(["jsonrpc": "2.0", "id": id, "result": ["outcome": ["outcome": "cancelled"]]])
            return
        }
        permissionRequests[key] = id
        let toolCall = params["toolCall"]
        var options: [ApprovalOption] = (params["options"].array ?? []).prefix(8).compactMap { option in
            guard let optionID = option["optionId"].string, let kind = option["kind"].string else { return nil }
            return ApprovalOption(id: optionID, kind: kind, name: option["name"].string ?? optionID)
        }
        // The person can always say no. A request that offers no refusal (or no valid options
        // at all) gets one, answered with ACP's "cancelled" outcome; without it Deny did
        // nothing and a read-only agent's request was shown instead of refused.
        if !options.contains(where: { !$0.allows }) {
            options.append(ApprovalOption(id: Self.refusal, kind: "reject_once", name: "Deny"))
        }
        var diffs: [FileDiff] = []
        var details: [String] = [], notes: [String] = []
        var unreadable = false, holdsOther = false
        let files = CardFiles(workspace)
        var alsoNames: [String] = []
        for content in toolCall["content"].array ?? [] {
            if content["type"].string == "diff" {
                guard let path = content["path"].string, !path.isEmpty, let text = content["newText"].string else { unreadable = true; continue }
                diffs.append(FileDiff(path: path, oldText: content["oldText"].string, newText: text,
                                      insideWorkspace: ChangePreview.inside(path, workspace)))
            } else if let text = content["content"]["text"].string {
                details.append(text)
            } else {
                holdsOther = true
            }
        }
        let attached = !diffs.isEmpty
        // The names in the input that the card shows in a form of its own.
        var shown: Set<String> = []
        let command = Self.command(toolCall["rawInput"])
        if let command { details.insert("$ " + command.line, at: 0); shown.formUnion(command.names) }
        // Agents that send kind "other" for everything (goose) still get a diff when the
        // input is a file edit or write.
        let unspecified = (toolCall["kind"].string ?? "other") == "other"
        if diffs.isEmpty, ["edit", "delete", "move"].contains(toolCall["kind"].string ?? "") || unspecified {
            let preview = RawInputPreview.diffs(toolCall["rawInput"], names: changeNames, workspace: workspace)
            diffs = preview.diffs
            notes = preview.notes
            unreadable = unreadable || preview.unreadable
        }
        if let url = toolCall["rawInput"]["url"].string, toolCall["kind"].string == "fetch" { details.insert(url, at: 0); shown.insert("url") }
        if let query = toolCall["rawInput"]["query"].string { details.insert("Search: \(query)", at: 0); shown.insert("query") }
        var kind: ApprovalKind = switch toolCall["kind"].string {
        case "edit", "delete", "move": .edit
        case "execute": .execute
        case "read", "search": .read
        case "fetch": .fetch
        default: .other
        }
        if kind == .other, unspecified {
            if !diffs.isEmpty { kind = .edit } else if command != nil { kind = .execute }
        }
        var missing: String?
        if kind == .execute, command != nil {
            let locations = (toolCall["locations"].array ?? []).compactMap { $0["path"].string }
            let place = CommandFolder.read(toolCall["rawInput"], locations: locations, workspace)
            missing = place.missing
            shown.formUnion(CommandFolder.names)
            // Not twice, when the agent wrote the same line itself.
            details.removeAll { $0 == place.text }
            details.insert(place.text, at: min(1, details.count))
            if place.outside { details.insert("Outside the project folder.", at: 0) }
        }
        let unsaid = kind == .execute && details.isEmpty && notes.isEmpty
        let others = kind == .edit && attached && command == nil ? []
            : Self.others(toolCall, except: { shown.contains($0) || kind == .edit && ChangePreview.reads($0, isMove: toolCall["kind"].string == "move", showsText: !attached && !diffs.isEmpty) },
                          locations: kind != .edit)
        if kind == .execute, command == nil, !unsaid {
            details.append("ShadowCode can't read a command in this request." + (others.isEmpty ? "" : " All its input:"))
        }
        details += others
        if holdsOther { details.append("The agent also sent something ShadowCode can't show here.") }
        if details.isEmpty, diffs.isEmpty, kind != .edit, !unsaid { details = ["The agent sent no details about this request."] }
        let title = String((toolCall["title"].string ?? "Use a tool").prefix(200))
        if kind == .edit || unreadable {
            // The diffs an agent attaches may not cover every file it names.
            guard !unreadable, let preview = ChangePreview.complete(
                diffs, kind: toolCall["kind"].string ?? "edit", input: toolCall["rawInput"],
                locations: (toolCall["locations"].array ?? []).compactMap { $0["path"].string }, files: files) else {
                deniedThisTurn = true
                settle(key, optionID: options.first { !$0.allows }?.id)
                turn.yield(.declined(id: "\(toolCall["toolCallId"].string ?? key)-declined", .unclearChange(title: title)))
                return
            }
            diffs = preview.diffs
            notes = preview.notes + notes
            alsoNames = preview.alsoNames
        } else if let path = toolCall["rawInput"]["path"].string, unspecified, !ChangePreview.inside(path, workspace) {
            details.insert("Outside the project folder: \(path)", at: 0)
        }
        let ask = PermissionAsk.card(
            requestID: key, kind: kind, title: title, notes: notes.joined(separator: "\n"), text: details.joined(separator: "\n"),
            diffs: ChangePreview.withExisting(diffs, files), options: options,
            knownSecrets: knownSecrets, mustShow: diffs.isEmpty || command != nil || !others.isEmpty,
            missing: unsaid ? "The agent didn't say what it would run, so this can only be denied." : missing, alsoNames: alsoNames)
        turn.yield(.permission(ask))
    }

    /// Everything in a request that its card doesn't show in another form, one field a line. goose, for example,
    /// cuts a long web address in its title.
    private static func others(_ toolCall: JSONValue, except isShown: (String) -> Bool, locations: Bool) -> [String] {
        // On one line each, so a value can't pass for another field.
        func line(_ text: String) -> String { text.contains(where: \.isNewline) ? JSONValue.string(text).compactString : text }
        let input = toolCall["rawInput"]
        let fields = input.object ?? [:]
        var lines = input.isNull || input.object != nil ? [] : [input.compactString]
        lines += fields.sorted { $0.key < $1.key }.filter { !$0.value.isNull && !isShown($0.key) }
            .map { "\(line($0.key)): \($0.value.string.map(line) ?? $0.value.compactString)" }
        if locations {
            let said = Set(fields.values.compactMap(\.string))
            lines += (toolCall["locations"].array ?? []).compactMap { $0["path"].string }.filter { !said.contains($0) }.map { "Location: " + line($0) }
        }
        return lines
    }

    /// The whole command line: agents send it as text, as a list, or as a program with `args`.
    private static func command(_ input: JSONValue) -> (line: String, names: [String])? {
        func words(_ value: JSONValue) -> [String] {
            (value.array ?? []).map { word in
                guard let text = word.string else { return word.compactString }
                let plain = !text.isEmpty && text.allSatisfy { $0.isLetter || $0.isNumber || "-_./=:,@%+".contains($0) }
                return plain ? text : "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
            }
        }
        for key in ["command", "cmd"] where !input[key].isNull {
            let line = ([input[key].string].compactMap { $0 } + words(input[key]) + words(input["args"])).joined(separator: " ")
            if !line.isEmpty { return (line, input["args"].array == nil ? [key] : [key, "args"]) }
        }
        return nil
    }

    private func handleUpdate(_ update: JSONValue) {
        guard let turn else { return }
        switch update["sessionUpdate"].string {
        case "agent_message_chunk":
            if let text = update["content"]["text"].string {
                turn.yield(.text(text, messageID: update["messageId"].string.map { String($0.prefix(200)) }))
            }
        case "agent_thought_chunk":
            if let text = update["content"]["text"].string { turn.yield(.thought(text)) }
        case "tool_call":
            let callID = update["toolCallId"].string ?? ""
            if !callID.isEmpty, activeToolCalls.count < 1_000 { activeToolCalls.insert(callID) }
            turn.yield(.toolCall(id: callID, title: String((update["title"].string ?? "Tool").prefix(200)),
                                 kind: update["kind"].string ?? "other", status: update["status"].string ?? "pending"))
        case "tool_call_update":
            guard let callID = update["toolCallId"].string, !callID.isEmpty, activeToolCalls.contains(callID) else { return }
            let text = (update["content"].array ?? []).compactMap { $0["content"]["text"].string }.joined(separator: "\n")
            turn.yield(.toolUpdate(id: callID, status: update["status"].string ?? "",
                                   text: text.isEmpty ? nil : Redactor.redact(String(text.prefix(4_000)), knownSecrets: knownSecrets)))
        case "plan":
            let steps = (update["entries"].array ?? []).prefix(50).enumerated().map { index, entry in
                PlanStep(id: index, text: String((entry["content"].string ?? "").prefix(300)), status: entry["status"].string ?? "pending")
            }
            turn.yield(.plan(steps))
        case "usage_update":
            turn.yield(.usage(used: update["used"].int ?? 0, size: update["size"].int ?? 0))
        default:
            break
        }
    }

    private func processEnded() {
        // EOF can precede Foundation's process termination notification.
        // Mark this session unusable before resuming any waiting caller.
        readerEnded = true
        let error = ShadowError.processFailed("The agent stopped unexpectedly. \(process.recentErrors.split(separator: "\n").suffix(2).joined(separator: " "))")
        for continuation in pending.values { continuation.resume(throwing: error) }
        pending.removeAll()
        turn?.finish(throwing: error)
        turn = nil
    }

    // MARK: AgentSession

    private var promptSent = false
    private var cancelWhenSent = false
    /// A request was denied during this turn, by the person, by its time running out or by ShadowCode. An
    /// agent that then ends the turn as "cancelled" (Grok Build does), without Stop, stopped because of that.
    private var deniedThisTurn = false
    private var userCancelled = false

    public func prompt(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        let (stream, continuation) = AsyncStream<AgentEvent>.makeThrowingStream()
        guard !readerEnded else {
            continuation.finish(throwing: ShadowError.processFailed("The agent connection has closed."))
            return stream
        }
        guard turn == nil, let sessionID else {
            continuation.finish(throwing: ShadowError.conflict("The agent is already working on something."))
            return stream
        }
        turn = continuation
        promptSent = false
        cancelWhenSent = false
        deniedThisTurn = false
        userCancelled = false
        Task {
            do {
                let result = try await request("session/prompt", ["sessionId": .string(sessionID),
                                                                  "prompt": [["type": "text", "text": .string(text)]]],
                                               afterSend: { [self] in
                    promptSent = true
                    // A cancel that came before the prompt was written would have reached the
                    // agent first and been ignored; send it now, right after the prompt.
                    if cancelWhenSent { sendCancel(sessionID) }
                })
                var stopReason = result["stopReason"].string ?? "end_turn"
                if stopReason == "cancelled" && deniedThisTurn && !userCancelled { stopReason = "denied" }
                // ACP puts usage in `usage`; Grok Build reports it in `_meta`.
                continuation.yield(.finished(stopReason: stopReason,
                                             inputTokens: result["usage"]["inputTokens"].int ?? result["_meta"]["inputTokens"].int ?? 0,
                                             outputTokens: result["usage"]["outputTokens"].int ?? result["_meta"]["outputTokens"].int ?? 0))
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
        activeToolCalls.removeAll()
        for id in permissionRequests.values {
            try? send(["jsonrpc": "2.0", "id": id, "result": ["outcome": ["outcome": "cancelled"]]])
        }
        permissionRequests.removeAll()
    }

    public func answer(permission requestID: String, optionID: String?, gate: AnswerGate) async -> Bool {
        guard permissionRequests[requestID] != nil else { return false }
        return gate.pass(optionID) { optionID in
            if optionID == nil || optionID.map({ $0.contains("reject") || $0.contains("deny") }) == true { deniedThisTurn = true }
            return settle(requestID, optionID: optionID)
        }
    }

    @discardableResult
    private func settle(_ requestID: String, optionID: String?) -> Bool {
        guard let id = permissionRequests.removeValue(forKey: requestID) else { return false }
        let outcome: JSONValue = optionID.flatMap { $0 == Self.refusal ? nil : ["outcome": "selected", "optionId": .string($0)] }
            ?? ["outcome": "cancelled"]
        return (try? send(["jsonrpc": "2.0", "id": id, "result": ["outcome": outcome]])) != nil
    }

    public func cancel() async {
        guard let sessionID else { return }
        userCancelled = true
        for id in permissionRequests.values {
            try? send(["jsonrpc": "2.0", "id": id, "result": ["outcome": ["outcome": "cancelled"]]])
        }
        permissionRequests.removeAll()
        if turn != nil && !promptSent { cancelWhenSent = true; return }
        sendCancel(sessionID)
    }

    private func sendCancel(_ sessionID: String) {
        try? send(["jsonrpc": "2.0", "method": "session/cancel", "params": ["sessionId": .string(sessionID)]])
    }

    public func close() async {
        reader?.cancel()
        process.closeInput()
        await process.stop()
        processEnded()
        try? trace?.close()
    }
}

extension AsyncStream {
    static func makeThrowingStream() -> (AsyncThrowingStream<Element, Error>, AsyncThrowingStream<Element, Error>.Continuation) {
        AsyncThrowingStream<Element, Error>.makeStream()
    }
}

/// JSON-RPC error codes the Agent Client Protocol defines beyond the standard ones.
public enum ACPErrorCode {
    /// `auth_required`: the agent needs the user to sign in before it opens a session.
    public static let authRequired = -32000
}
