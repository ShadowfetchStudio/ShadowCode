import Foundation

/// A session with a Codex-style app-server (`<program> app-server`): JSON-RPC 2.0 messages
/// without the `jsonrpc` field, one per LF-terminated line on stdio. Used for Open
/// Interpreter (verified against rust-v0.0.71: the schema its own binary generates with
/// `app-server generate-json-schema`, and live runs).
///
/// Flow: `initialize` and `initialized`, then `thread/start` (ephemeral, in the room's
/// folder); each prompt is a `turn/start`; Stop is `turn/interrupt`. Reply text streams as
/// `item/agentMessage/delta`; the turn ends with `turn/completed`.
///
/// Approvals. The app-server asks with `item/fileChange/requestApproval` and
/// `item/commandExecution/requestApproval`. The file request names only an item: its path and
/// unified diff arrive just before it in `item/started` (and `item/fileChange/patchUpdated`)
/// for the same item id. A file request with no known change, or a command request with no
/// command, is declined: ShadowCode never shows a card it can't fill truthfully, and never
/// answers yes on anyone's behalf. Commands are declined without asking when commands aren't
/// allowed. Every other server request (more permissions, questions, MCP elicitations, dynamic
/// tools, sign-in refreshes) is refused.
public actor AppServerSession: AgentSession {
    private let process: ManagedProcess
    private let workspace: PathGuard
    private let knownSecrets: [String]
    private let allowCommands: Bool
    private let log = Log("app-server")
    private var reader: Task<Void, Never>?
    private var nextID = 0
    private var pending: [Int: CheckedContinuation<JSONValue, Error>] = [:]
    private var threadID = ""
    private var turnID: String?
    private var turn: AsyncThrowingStream<AgentEvent, Error>.Continuation?
    /// File changes announced in this turn, by item id.
    private var changes: [String: JSONValue] = [:]
    /// Open approval requests: our request id → (server's JSON-RPC id, decision vocabulary).
    private var open: [String: (rpcID: JSONValue, method: String)] = [:]
    private var onWithdraw: (@Sendable (String) async -> Void)?
    private var messageIndex = 0
    private var inputTokens = 0
    private var outputTokens = 0
    private var lastError: String?
    private var userCancelled = false
    private var readerEnded = false

    public var isAlive: Bool { !readerEnded && process.isRunning }
    public var rootProcessID: Int32? { process.isRunning ? process.pid : nil }

    /// Starts the app-server, initializes it and opens a thread in `workingDirectory`.
    public static func start(spec: LaunchSpec, workingDirectory: URL, stderrLog: URL?, knownSecrets: [String],
                             allowCommands: Bool, timeout: Duration = .seconds(90)) async throws -> AppServerSession {
        let process = try ManagedProcess(spec: spec, stderrLog: stderrLog)
        let session = AppServerSession(process: process, workingDirectory: workingDirectory, knownSecrets: knownSecrets,
                                       allowCommands: allowCommands)
        await session.startReading()
        do {
            try await session.handshake(cwd: workingDirectory.path, timeout: timeout)
        } catch {
            await session.close()
            throw error
        }
        return session
    }

    private init(process: ManagedProcess, workingDirectory: URL, knownSecrets: [String], allowCommands: Bool) {
        self.process = process
        self.workspace = PathGuard(root: workingDirectory)
        self.knownSecrets = knownSecrets
        self.allowCommands = allowCommands
    }

    private func handshake(cwd: String, timeout: Duration) async throws {
        _ = try await request("initialize", ["clientInfo": ["name": "shadowcode", "title": "ShadowCode", "version": "3"]], timeout: timeout)
        try send(["method": "initialized"])
        let started = try await request("thread/start", ["cwd": .string(cwd), "approvalPolicy": "on-request", "ephemeral": true],
                                        timeout: timeout)
        guard let id = started["thread"]["id"].string else {
            throw ShadowError.processFailed("The agent didn't open a conversation.")
        }
        threadID = id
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

    // MARK: Messages

    private func send(_ message: JSONValue) throws {
        var data = try message.encoded()
        data.append(0x0A)
        try process.enqueueWrite(data)
    }

    private func request(_ method: String, _ params: JSONValue, timeout: Duration? = nil) async throws -> JSONValue {
        nextID += 1
        let id = nextID
        try send(["id": .number(Double(id)), "method": .string(method), "params": params])
        let timer = timeout.map { limit in
            Task { [weak self] in
                do { try await Task.sleep(for: limit) } catch { return }
                await self?.fail(id, ShadowError.timeout("The agent didn't answer within \(limit)."))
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

    @discardableResult
    private func respond(_ rpcID: JSONValue, _ result: JSONValue) -> Bool {
        (try? send(["id": rpcID, "result": result])) != nil
    }

    private func handle(_ line: Data) {
        guard let message = try? JSONValue.decode(line, limit: Limits.agentLineBytes), message.object != nil else {
            log.info("app_server_non_json_line", String(decoding: line.prefix(200), as: UTF8.self))
            return
        }
        let method = message["method"].string
        let hasID = message["id"] != .null
        switch (method, hasID) {
        case (nil, true):
            guard let id = message["id"].int, let continuation = pending.removeValue(forKey: id) else { return }
            if message["error"] != .null {
                let text = Redactor.redact(message["error"]["message"].string ?? "The agent refused the request.", knownSecrets: knownSecrets)
                continuation.resume(throwing: ShadowError.processFailed(String(text.prefix(500))))
            } else {
                continuation.resume(returning: message["result"])
            }
        case (let method?, true):
            serverRequest(method, id: message["id"], params: message["params"])
        case (let method?, false):
            notification(method, message["params"])
        default:
            break
        }
    }

    private func notification(_ method: String, _ params: JSONValue) {
        switch method {
        case "turn/started":
            if let id = params["turn"]["id"].string { noteTurn(id) }
        case "item/agentMessage/delta":
            guard let turn, let delta = params["delta"].string, !delta.isEmpty else { return }
            turn.yield(.text(delta, messageID: "oi-\(messageIndex)"))
        case "item/reasoning/textDelta", "item/reasoning/summaryTextDelta":
            if let delta = params["delta"].string { turn?.yield(.thought(delta)) }
        case "item/started":
            itemStarted(params["item"])
        case "item/fileChange/patchUpdated":
            if let id = params["itemId"].string, changes.count < 500 { changes[id] = params["changes"] }
        case "item/completed":
            itemCompleted(params["item"])
        case "thread/tokenUsage/updated":
            let last = params["tokenUsage"]["last"]
            inputTokens = last["inputTokens"].int ?? inputTokens
            outputTokens += last["outputTokens"].int ?? 0
            if let used = last["totalTokens"].int, let size = params["tokenUsage"]["modelContextWindow"].int {
                turn?.yield(.usage(used: used, size: size))
            }
        case "error":
            if params["willRetry"].bool != true {
                lastError = Redactor.redact(params["error"]["message"].string ?? "The model request failed.", knownSecrets: knownSecrets)
            }
        case "serverRequest/resolved":
            // Also sent after our own answer; by then the request is no longer open.
            let withdrawn = open.filter { $0.value.rpcID == params["requestId"] }.map(\.key)
            for id in withdrawn { open[id] = nil }
            takeDown(withdrawn)
        case "turn/completed":
            turnCompleted(params["turn"])
        default:
            break
        }
    }

    private func itemStarted(_ item: JSONValue) {
        guard let id = item["id"].string else { return }
        switch item["type"].string {
        case "agentMessage":
            messageIndex += 1
        case "fileChange":
            if changes.count < 500 { changes[id] = item["changes"] }
            turn?.yield(.toolCall(id: id, title: Self.changeTitle(item["changes"]), kind: ApprovalKind.edit.rawValue, status: "in_progress"))
        case "commandExecution":
            let command = Self.display(item["command"].string ?? "a command")
            turn?.yield(.toolCall(id: id, title: "Run \(command.prefix(80))", kind: ApprovalKind.execute.rawValue, status: "in_progress"))
        default:
            break
        }
    }

    private func itemCompleted(_ item: JSONValue) {
        guard let id = item["id"].string else { return }
        switch item["type"].string {
        case "fileChange":
            let status = item["status"].string ?? "completed"
            turn?.yield(.toolUpdate(id: id, status: status == "completed" ? "completed" : "failed", text: status == "declined" ? "Declined." : nil))
        case "commandExecution":
            let output = item["aggregatedOutput"].string.map { Redactor.redact(String($0.prefix(4_000)), knownSecrets: knownSecrets) }
            let failed = item["status"].string != "completed" || (item["exitCode"].int ?? 0) != 0
            turn?.yield(.toolUpdate(id: id, status: failed ? "failed" : "completed", text: output))
        default:
            break
        }
    }

    private func turnCompleted(_ completed: JSONValue) {
        guard let turn else { return }
        let status = completed["status"].string ?? "completed"
        if status == "failed" {
            let message = completed["error"]["message"].string.map { Redactor.redact($0, knownSecrets: knownSecrets) } ?? lastError ?? "The turn failed."
            turn.finish(throwing: ShadowError.processFailed("Open Interpreter stopped: \(message.prefix(400))"))
        } else {
            // `completed` is this protocol's word for a normal finish. One it doesn't use today is
            // passed on as it is, not taken for a finish.
            let reason = status == "interrupted" || userCancelled ? "cancelled" : status == "completed" ? "end_turn" : status
            turn.yield(.finished(stopReason: reason,
                                 inputTokens: inputTokens, outputTokens: outputTokens))
            turn.finish()
        }
        endTurn()
    }

    // MARK: Server requests

    private func serverRequest(_ method: String, id rpcID: JSONValue, params: JSONValue) {
        switch method {
        case "item/fileChange/requestApproval":
            guard let turn, let itemID = params["itemId"].string, let change = changes[itemID], let files = change.array, !files.isEmpty,
                  files.allSatisfy({ $0["path"].string?.isEmpty == false }) else {
                respond(rpcID, ["decision": "decline"])
                turn?.yield(.declined(id: "\(params["itemId"].string ?? rpcID.compactString)-declined", .unclearChange(title: "Change files")))
                return
            }
            // A request that also asks for write access under a folder for the rest of the
            // session is declined without a card: nothing verifies that "accept" would then
            // stay limited to this one change. The decline is logged (tool calls reach Activity).
            if let root = params["grantRoot"].string, !root.trimmingCharacters(in: .whitespaces).isEmpty {
                respond(rpcID, ["decision": "decline"])
                let shown = Redactor.redact(String(root.prefix(300)), knownSecrets: knownSecrets)
                turn.yield(.declined(id: "\(itemID)-grant", .blanketWriteAccess(folder: shown)))
                return
            }
            let requestID = "oi-\(rpcID.compactString)-\(itemID)"
            guard open[requestID] == nil, open.count < 4 else {
                respond(rpcID, ["decision": "decline"])
                return
            }
            open[requestID] = (rpcID, method)
            turn.yield(.permission(fileAsk(requestID: requestID, changes: change, reason: params["reason"].string)))
        case "item/commandExecution/requestApproval":
            let command = params["command"].string ?? ""
            let empty = command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            guard let turn, !empty, allowCommands else {
                turn?.yield(.declined(id: "oi-\(rpcID.compactString)-declined", empty ? .emptyCommand : .commandsDisabled))
                respond(rpcID, ["decision": "decline"])
                return
            }
            let requestID = "oi-\(rpcID.compactString)-\(params["itemId"].string ?? "")"
            guard open[requestID] == nil, open.count < 4 else {
                respond(rpcID, ["decision": "decline"])
                return
            }
            open[requestID] = (rpcID, method)
            turn.yield(.permission(commandAsk(requestID: requestID, command: command, cwd: params["cwd"], reason: params["reason"].string)))
        case "item/permissions/requestApproval":
            respond(rpcID, ["permissions": [:], "scope": "turn"])   // grants nothing
        case "item/tool/requestUserInput":
            respond(rpcID, ["answers": [:]])
        case "mcpServer/elicitation/request":
            respond(rpcID, ["action": "decline"])
        case "applyPatchApproval", "execCommandApproval":
            respond(rpcID, ["decision": "denied"])
        case "item/tool/call":
            respond(rpcID, ["contentItems": [], "success": false])
        default:
            try? send(["id": rpcID, "error": ["code": -32601, "message": "ShadowCode doesn't support this request."]])
        }
    }

    func fileAsk(requestID: String, changes: JSONValue, reason: String?) -> PermissionAsk {
        var diffs: [FileDiff] = []
        var details: [String] = []
        let files = CardFiles(workspace)
        for change in changes.array ?? [] {
            guard let path = change["path"].string else { continue }
            let absolute = path.hasPrefix("/") ? path : workspace.root.appendingPathComponent(path).path
            let movePath = change["kind"]["move_path"].string
            let moveInside = movePath.map { ChangePreview.inside($0, workspace) } ?? true
            let sourceInside = ChangePreview.inside(path, workspace)
            let inside = sourceInside && moveInside
            if !sourceInside { details.append("Outside the project folder: \(absolute)") }
            if let move = movePath, !moveInside { details.append("Outside the project folder: \(move)") }
            let diff = change["diff"].string ?? ""
            let type = change["kind"]["type"].string
            // An added file is read once, below.
            let content = type == "add" ? .missing : files.content(absolute)
            let current: String? = if case .text(let text) = content { text } else { nil }
            switch type {
            case "add":
                diffs.append(FileDiff(path: absolute, oldText: nil, newText: diff, insideWorkspace: inside))
            case "delete":
                details.append("Deletes \(absolute)" + (inside ? content.reason.map { ". Its content can't be shown, because \($0)." } ?? "" : ""))
                diffs.append(FileDiff(path: absolute, oldText: current ?? diff, newText: "", insideWorkspace: inside))
            default:
                if let move = movePath {
                    details.append("Moves it to \(move)")
                    if let replaced = ChangePreview.replaced(byMoving: path, to: move, workspace) { details.append(replaced) }
                }
                if let current, let updated = UnifiedDiff.apply(diff, to: current) {
                    diffs.append(FileDiff(path: absolute, oldText: current, newText: updated, insideWorkspace: inside))
                } else {
                    // Shown as the changed lines when the hunks don't match the file as it is now.
                    let (old, new) = UnifiedDiff.sides(diff)
                    let name = (absolute as NSString).lastPathComponent
                    details.append(inside ? content.reason.map { "This shows only the changed lines of \(name), because \($0)." }
                                   ?? "These lines don't match \(name) as it is now, so the change may not apply."
                                   : "These lines don't match \(name) as it is now, so the change may not apply.")
                    diffs.append(FileDiff(path: absolute, oldText: old, newText: new, insideWorkspace: inside))
                }
            }
        }
        return PermissionAsk.card(requestID: requestID, kind: .edit, title: Self.changeTitle(changes),
                                  notes: details.joined(separator: "\n"), text: reason ?? "",
                                  diffs: ChangePreview.withExisting(diffs, files), options: Self.options, knownSecrets: knownSecrets,
                                  alsoNames: (changes.array ?? []).compactMap { $0["kind"]["move_path"].string })
    }

    func commandAsk(requestID: String, command: String, cwd: JSONValue, reason: String?) -> PermissionAsk {
        var details = ["$ " + Self.display(command)]
        let place = CommandFolder.read(["cwd": cwd], workspace)
        details.append(place.text)
        if place.outside { details.insert("Outside the project folder.", at: 0) }
        if let reason, !reason.isEmpty { details.append(reason) }
        return PermissionAsk.card(requestID: requestID, kind: .execute, title: "Run \(Self.display(command).prefix(80))",
                                  text: details.joined(separator: "\n"), options: Self.options, knownSecrets: knownSecrets, missing: place.missing)
    }

    static let options = [ApprovalOption(id: "allow_once", kind: "allow_once", name: "Allow once"),
                          ApprovalOption(id: "reject_once", kind: "reject_once", name: "Reject")]

    static func changeTitle(_ changes: JSONValue) -> String {
        let paths = (changes.array ?? []).compactMap { $0["path"].string.map { ($0 as NSString).lastPathComponent } }
        switch paths.count {
        case 0: return "Change files"
        case 1: return "Edit \(paths[0])"
        default: return "Edit \(paths[0]) and \(paths.count - 1) more"
        }
    }

    /// `/bin/zsh -lc 'cat calc.py'` reads as `cat calc.py`.
    static func display(_ command: String) -> String {
        for shell in ["/bin/zsh -lc ", "/bin/zsh -c ", "/bin/bash -lc ", "/bin/bash -c ", "/bin/sh -c "] where command.hasPrefix(shell) {
            var rest = String(command.dropFirst(shell.count))
            if rest.count >= 2, rest.hasPrefix("'"), rest.hasSuffix("'") { rest = String(rest.dropFirst().dropLast()) }
            return rest
        }
        return command
    }

    private func processEnded() {
        readerEnded = true
        let error = ShadowError.processFailed("Open Interpreter stopped unexpectedly. \(process.recentErrors.split(separator: "\n").suffix(2).joined(separator: " "))")
        for continuation in pending.values { continuation.resume(throwing: error) }
        pending.removeAll()
        turn?.finish(throwing: error)
        turn = nil
        takeDown(Array(open.keys))
        open.removeAll()
    }

    /// Nobody waits for these answers any more, so their cards must not stay open.
    private func takeDown(_ requestIDs: [String]) {
        guard let onWithdraw, !requestIDs.isEmpty else { return }
        Task { for id in requestIDs { await onWithdraw(id) } }
    }

    private func endTurn() {
        turn = nil
        turnID = nil
        for request in open.values { respond(request.rpcID, ["decision": "decline"]) }
        takeDown(Array(open.keys))
        open.removeAll()
        changes.removeAll()
    }

    // MARK: AgentSession

    public func setWithdrawHandler(_ handler: @escaping @Sendable (String) async -> Void) { onWithdraw = handler }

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
        let threadID = threadID
        Task {
            do {
                let started = try await self.request("turn/start", ["threadId": .string(threadID), "input": [["type": "text", "text": .string(text)]]],
                                                     timeout: .seconds(60))
                self.noteTurn(started["turn"]["id"].string)
            } catch {
                self.failTurn(error)
            }
        }
        return stream
    }

    private func noteTurn(_ id: String?) {
        guard turnID == nil, turn != nil, let id else { return }
        turnID = id
        if userCancelled { sendInterrupt(id) }
    }

    private func sendInterrupt(_ id: String) {
        nextID += 1
        try? send(["id": .number(Double(nextID)), "method": "turn/interrupt", "params": ["threadId": .string(threadID), "turnId": .string(id)]])
    }

    private func failTurn(_ error: Error) {
        turn?.finish(throwing: error)
        endTurn()
    }

    public func answer(permission requestID: String, optionID: String?, gate: AnswerGate) async -> Bool {
        guard let request = open.removeValue(forKey: requestID) else { return false }
        return gate.pass(optionID) { respond(request.rpcID, ["decision": $0 == "allow_once" ? "accept" : "decline"]) }
    }

    public func cancel() async {
        guard turn != nil else { return }
        userCancelled = true
        for request in open.values { respond(request.rpcID, ["decision": "cancel"]) }
        open.removeAll()
        guard let turnID else { return }
        sendInterrupt(turnID)
    }

    public func close() async {
        reader?.cancel()
        process.closeInput()
        await process.stop()
        processEnded()
    }
}

/// Applies the unified-diff hunks Open Interpreter reports for a file change (`@@ … @@` with
/// ` `, `-` and `+` lines) to the file's current text.
enum UnifiedDiff {
    struct Hunk { var start: Int?; var old: [String]; var new: [String] }

    static func hunks(_ diff: String) -> [Hunk] {
        var result: [Hunk] = []
        for line in diff.components(separatedBy: "\n") {
            if line.hasPrefix("@@") {
                // "@@ -12,3 +12,4 @@": the old start line, when given.
                let start = line.split(separator: " ").first { $0.hasPrefix("-") }.flatMap { Int($0.dropFirst().split(separator: ",").first ?? "") }
                result.append(Hunk(start: start, old: [], new: []))
                continue
            }
            if result.isEmpty { if line.hasPrefix("---") || line.hasPrefix("+++") { continue }; result.append(Hunk(start: nil, old: [], new: [])) }
            if line.hasPrefix("\\") { continue }
            if line.hasPrefix("-") { result[result.count - 1].old.append(String(line.dropFirst())) }
            else if line.hasPrefix("+") { result[result.count - 1].new.append(String(line.dropFirst())) }
            else if line.hasPrefix(" ") {
                result[result.count - 1].old.append(String(line.dropFirst()))
                result[result.count - 1].new.append(String(line.dropFirst()))
            }
        }
        return result.filter { !$0.old.isEmpty || !$0.new.isEmpty }
    }

    /// The new text, or nil when a hunk doesn't match the current text.
    static func apply(_ diff: String, to text: String) -> String? {
        let hunks = hunks(diff)
        guard !hunks.isEmpty else { return nil }
        let endsWithNewline = text.hasSuffix("\n")
        var lines = text.components(separatedBy: "\n")
        if endsWithNewline { lines.removeLast() }
        let originalCount = lines.count
        var searchFrom = 0
        for hunk in hunks {
            // Try the line the hunk names first (shifted by earlier hunks' growth), then search on.
            let hint = max(0, (hunk.start ?? 1) - 1 + (lines.count - originalCount))
            let candidates = (hint >= searchFrom ? [hint] : []) + Array(searchFrom..<max(searchFrom, lines.count + 1))
            guard let at = candidates.first(where: { matches(hunk.old, in: lines, at: $0) }) else { return nil }
            lines.replaceSubrange(at..<(at + hunk.old.count), with: hunk.new)
            searchFrom = at + hunk.new.count
        }
        return lines.joined(separator: "\n") + (endsWithNewline ? "\n" : "")
    }

    private static func matches(_ block: [String], in lines: [String], at index: Int) -> Bool {
        guard index >= 0, index + block.count <= lines.count else { return false }
        return Array(lines[index..<(index + block.count)]) == block
    }

    /// The removed and added sides, for showing a change that can't be placed in the file.
    static func sides(_ diff: String) -> (old: String, new: String) {
        let hunks = hunks(diff)
        return (hunks.flatMap(\.old).joined(separator: "\n") + "\n", hunks.flatMap(\.new).joined(separator: "\n") + "\n")
    }
}
