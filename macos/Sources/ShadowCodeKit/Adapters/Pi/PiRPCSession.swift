import Foundation

/// A session with Pi in RPC mode (`pi --mode rpc`): JSON records, one per LF-terminated line,
/// on stdin and stdout (docs/rpc.md, rpc-commands.md, json.md, rpc-extension-ui.md, Pi 1.10.0).
///
/// Pi itself never asks before acting. ShadowCode loads its own extension (`PiGate`) that
/// stops every edit, write and command, and every read outside the project, at Pi's
/// `tool_call` hook and asks through `ctx.ui.select` with the title
/// `shadowcode-approval:<toolCallId>`. That request arrives here as an
/// `extension_ui_request`; the matching `tool_execution_start` (sent before the hook runs)
/// carries the tool's arguments, from which the approval card and its diff are built. Any
/// other dialog an extension might open is answered `cancelled`.
public actor PiRPCSession: AgentSession {
    public static let approvalPrefix = "shadowcode-approval:"
    public static let allowValue = "Allow once"
    public static let rejectValue = "Reject"

    private let process: ManagedProcess
    private let workspace: PathGuard
    private let knownSecrets: [String]
    private let log = Log("pi")
    private var reader: Task<Void, Never>?
    private var nextID = 0
    private var pending: [String: CheckedContinuation<JSONValue, Error>] = [:]
    private var turn: AsyncThrowingStream<AgentEvent, Error>.Continuation?
    /// Arguments of tool calls seen in this turn, by toolCallId.
    private var toolArgs: [String: (name: String, args: JSONValue)] = [:]
    /// Open approval dialogs: extension UI request id.
    private var openDialogs: Set<String> = []
    private var messageIndex = 0
    private var inputTokens = 0
    private var outputTokens = 0
    private var lastError: String?
    private var userCancelled = false
    private var readerEnded = false

    public var isAlive: Bool { !readerEnded && process.isRunning }
    public var rootProcessID: Int32? { process.isRunning ? process.pid : nil }

    /// Starts Pi and waits until it answers `get_state`.
    public static func start(spec: LaunchSpec, workingDirectory: URL, stderrLog: URL?, knownSecrets: [String],
                             timeout: Duration = .seconds(90)) async throws -> PiRPCSession {
        let process = try ManagedProcess(spec: spec, stderrLog: stderrLog)
        let session = PiRPCSession(process: process, workingDirectory: workingDirectory, knownSecrets: knownSecrets)
        await session.startReading()
        do {
            _ = try await session.command(["type": "get_state"], timeout: timeout)
        } catch {
            await session.close()
            throw error
        }
        return session
    }

    private init(process: ManagedProcess, workingDirectory: URL, knownSecrets: [String]) {
        self.process = process
        self.workspace = PathGuard(root: workingDirectory, agentRewritesSpaces: true)
        self.knownSecrets = knownSecrets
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

    // MARK: Records

    private func send(_ record: JSONValue) throws {
        var data = try record.encoded()
        data.append(0x0A)
        try process.enqueueWrite(data)
    }

    /// Sends a command and waits for its `response`.
    private func command(_ record: JSONValue, timeout: Duration? = nil) async throws -> JSONValue {
        nextID += 1
        let id = "sc-\(nextID)"
        var record = record
        if case .object(var fields) = record { fields["id"] = .string(id); record = .object(fields) }
        try send(record)
        let timer = timeout.map { limit in
            Task { [weak self] in
                do { try await Task.sleep(for: limit) } catch { return }
                await self?.fail(id, ShadowError.timeout("Pi didn't answer within \(limit)."))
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

    private func fail(_ id: String, _ error: Error) {
        pending.removeValue(forKey: id)?.resume(throwing: error)
    }

    private func handle(_ line: Data) {
        guard let record = try? JSONValue.decode(line, limit: Limits.agentLineBytes), record.object != nil else {
            log.info("pi_non_json_line", String(decoding: line.prefix(200), as: UTF8.self))
            return
        }
        switch record["type"].string {
        case "response":
            guard let id = record["id"].string, let continuation = pending.removeValue(forKey: id) else { return }
            if record["success"].bool == true {
                continuation.resume(returning: record["data"])
            } else {
                let text = Redactor.redact(record["error"].string ?? "Pi refused the command.", knownSecrets: knownSecrets)
                continuation.resume(throwing: ShadowError.processFailed(String(text.prefix(500))))
            }
        case "extension_ui_request":
            handleDialog(record)
        default:
            handleEvent(record)
        }
    }

    private func handleEvent(_ event: JSONValue) {
        guard let turn else { return }
        switch event["type"].string {
        case "message_start":
            if event["message"]["role"].string == "assistant" { messageIndex += 1 }
        case "message_update":
            let update = event["assistantMessageEvent"]
            switch update["type"].string {
            case "text_delta":
                if let delta = update["delta"].string, !delta.isEmpty {
                    turn.yield(.text(delta, messageID: "pi-\(messageIndex)"))
                }
            case "thinking_delta":
                if let delta = update["delta"].string { turn.yield(.thought(delta)) }
            default: break
            }
        case "message_end":
            let message = event["message"]
            guard message["role"].string == "assistant" else { return }
            let usage = message["usage"]
            inputTokens += (usage["input"].int ?? 0) + (usage["cacheRead"].int ?? 0)
            outputTokens += usage["output"].int ?? 0
            // Only the last request counts: Pi may repeat a failed one.
            lastError = message["stopReason"].string == "error"
                ? Redactor.redact(message["errorMessage"].string ?? "The model request failed.", knownSecrets: knownSecrets) : nil
        case "tool_execution_start":
            guard let id = event["toolCallId"].string, let name = event["toolName"].string else { return }
            if toolArgs.count < 500 { toolArgs[id] = (name, event["args"]) }
            turn.yield(.toolCall(id: id, title: Self.title(name, event["args"]), kind: Self.kind(name).rawValue, status: "in_progress"))
        case "tool_execution_end":
            guard let id = event["toolCallId"].string else { return }
            let text = (event["result"]["content"].array ?? []).compactMap { $0["text"].string }.joined(separator: "\n")
            turn.yield(.toolUpdate(id: id, status: event["isError"].bool == true ? "failed" : "completed",
                                   text: text.isEmpty ? nil : Redactor.redact(String(text.prefix(4_000)), knownSecrets: knownSecrets)))
        case "agent_settled":
            let aborted = event["aborted"].bool == true
            if !aborted, !userCancelled, let lastError {
                turn.finish(throwing: ShadowError.processFailed("Pi stopped: \(lastError.prefix(400))"))
            } else {
                turn.yield(.finished(stopReason: aborted || userCancelled ? "cancelled" : "end_turn",
                                     inputTokens: inputTokens, outputTokens: outputTokens))
                turn.finish()
            }
            endTurn()
        default:
            break
        }
    }

    private func handleDialog(_ request: JSONValue) {
        guard let id = request["id"].string else { return }
        guard ["select", "confirm", "input", "editor"].contains(request["method"].string ?? "") else { return }  // notifications
        let title = request["title"].string ?? ""
        guard let turn, request["method"].string == "select", title.hasPrefix(Self.approvalPrefix) else {
            try? send(["type": "extension_ui_response", "id": .string(id), "cancelled": true])
            return
        }
        let toolCallID = String(title.dropFirst(Self.approvalPrefix.count))
        guard let call = toolArgs[toolCallID] else {
            turn.yield(.declined(id: "pi-\(id)-declined", .unidentifiedTool))
            // A request ShadowCode can't show truthfully is refused, never guessed.
            try? send(["type": "extension_ui_response", "id": .string(id), "value": .string(Self.rejectValue)])
            return
        }
        guard !openDialogs.contains(id), openDialogs.count < 4 else {
            try? send(["type": "extension_ui_response", "id": .string(id), "value": .string(Self.rejectValue)])
            return
        }
        guard let ask = ask(id: id, tool: call.name, args: call.args) else {
            try? send(["type": "extension_ui_response", "id": .string(id), "value": .string(Self.rejectValue)])
            turn.yield(.declined(id: "\(toolCallID)-declined", .unclearChange(title: Self.title(call.name, call.args))))
            return
        }
        openDialogs.insert(id)
        turn.yield(.permission(ask))
    }

    /// The card for one tool call, or nil for a file change that can't be shown in full.
    func ask(id: String, tool: String, args: JSONValue) -> PermissionAsk? {
        var diffs: [FileDiff] = []
        var details: [String] = []
        var alsoNames: [String] = []
        var missing: String?
        switch tool {
        case "edit", "write":
            missing = ChangePreview.rewritten(in: args, workspace)
            let files = CardFiles(workspace)
            let preview = RawInputPreview.diffs(args, names: tool == "write" ? .piWrite : .piEdit, workspace: workspace)
            guard !preview.unreadable,
                  let whole = ChangePreview.complete(preview.diffs, kind: "edit", input: args, locations: [], files: files) else { return nil }
            diffs = ChangePreview.withExisting(whole.diffs, files)
            details = whole.notes + preview.notes
            alsoNames = whole.alsoNames
        case "bash":
            if let command = args["command"].string { details += ["$ " + command, CommandFolder.read([:], workspace).text] }
        default:
            if let path = args["path"].string { details.append(path) }
            if let pattern = args["pattern"].string { details.append("Pattern: \(pattern)") }
        }
        if diffs.isEmpty, let path = args["path"].string, !ChangePreview.inside(path, workspace) {
            details.insert(workspace.contains(path) ? "This path may lead outside the project folder." : "Outside the project folder.", at: 0)
        }
        return PermissionAsk.card(requestID: id, kind: Self.kind(tool), title: Self.title(tool, args), text: details.joined(separator: "\n"),
                                  diffs: diffs, options: [ApprovalOption(id: "allow_once", kind: "allow_once", name: "Allow once"),
                                                          ApprovalOption(id: "reject_once", kind: "reject_once", name: "Reject")],
                                  knownSecrets: knownSecrets, mustShow: diffs.isEmpty ? nil : true,
                                  missing: tool == "bash" && details.isEmpty ? "Pi didn't say what it would run, so this can only be denied." : missing,
                                  alsoNames: alsoNames)
    }

    static func kind(_ tool: String) -> ApprovalKind {
        switch tool {
        case "edit", "write": .edit
        case "bash": .execute
        case "read", "grep", "find", "ls": .read
        default: .other
        }
    }

    static func title(_ tool: String, _ args: JSONValue) -> String {
        let path = args["path"].string.map { ($0 as NSString).lastPathComponent }
        let text: String = switch tool {
        case "edit": "Edit \(path ?? "a file")"
        case "write": "Write \(path ?? "a file")"
        case "bash": "Run \(args["command"].string.map { String($0.prefix(80)) } ?? "a command")"
        case "read": "Read \(path ?? "a file")"
        default: path.map { "\(tool) \($0)" } ?? tool
        }
        return String(text.prefix(200))
    }

    private func processEnded() {
        readerEnded = true
        let error = ShadowError.processFailed("Pi stopped unexpectedly. \(process.recentErrors.split(separator: "\n").suffix(2).joined(separator: " "))")
        for continuation in pending.values { continuation.resume(throwing: error) }
        pending.removeAll()
        turn?.finish(throwing: error)
        turn = nil
    }

    private func endTurn() {
        turn = nil
        for id in openDialogs { try? send(["type": "extension_ui_response", "id": .string(id), "cancelled": true]) }
        openDialogs.removeAll()
        toolArgs.removeAll()
    }

    // MARK: AgentSession

    public func prompt(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        let (stream, continuation) = AsyncStream<AgentEvent>.makeThrowingStream()
        guard !readerEnded else {
            continuation.finish(throwing: ShadowError.processFailed("The agent connection has closed."))
            return stream
        }
        guard turn == nil else {
            continuation.finish(throwing: ShadowError.conflict("The agent is already working on something."))
            return stream
        }
        turn = continuation
        inputTokens = 0; outputTokens = 0; lastError = nil; userCancelled = false
        Task {
            do {
                let accepted = try await self.command(["type": "prompt", "message": .string(text)], timeout: .seconds(60))
                // "handled": no run started (Pi answered it itself), so nothing will settle.
                if accepted["disposition"].string == "handled" { self.finishHandled() }
            } catch {
                self.failTurn(error)
            }
        }
        return stream
    }

    private func finishHandled() {
        turn?.yield(.finished(stopReason: "end_turn", inputTokens: 0, outputTokens: 0))
        turn?.finish()
        endTurn()
    }

    private func failTurn(_ error: Error) {
        turn?.finish(throwing: error)
        endTurn()
    }

    public func answer(permission requestID: String, optionID: String?, gate: AnswerGate) async -> Bool {
        guard openDialogs.remove(requestID) != nil else { return false }
        return gate.pass(optionID) { optionID in
            let value = optionID == "allow_once" ? Self.allowValue : Self.rejectValue
            return (try? send(["type": "extension_ui_response", "id": .string(requestID), "value": .string(value)])) != nil
        }
    }

    public func cancel() async {
        guard turn != nil else { return }
        userCancelled = true
        for id in openDialogs { try? send(["type": "extension_ui_response", "id": .string(id), "cancelled": true]) }
        openDialogs.removeAll()
        nextID += 1
        try? send(["type": "abort", "id": .string("sc-abort-\(nextID)")])
    }

    public func close() async {
        reader?.cancel()
        process.closeInput()
        await process.stop()
        processEnded()
    }
}
