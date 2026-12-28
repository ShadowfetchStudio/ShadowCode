import Foundation

/// One Grok Bot connection. Each prompt is one routine run: POST to the webhook, then wait for
/// the result in the task's drop folder. Grok Bot reports no progress and has no official
/// cancel, so Stop means "stop waiting", said plainly.
public actor GrokBotSession: AgentSession {
    public static let maxAttachmentBytes = 25 << 20
    public static let maxResultBytes = 1 << 20
    /// The service's own limit isn't documented.
    static let maxObjective = 20_000
    public static let maxAttachments = 20
    public static let allowedExtensions: Set<String> = ["pdf", "md", "txt", "png", "jpg", "jpeg", "csv"]
    public static let waitingTitle = "Sent to Grok Bot · waiting for its result"

    let webhook: URL
    let key: String
    let dropRoot: URL
    let resultsRoot: URL
    let timeout: Duration
    let limiter: GrokBotRateLimiter
    let transport: GrokBotWebhook.Transport
    private var closed = false
    private var current: Task<Void, Never>?
    private var cancelled = false
    private var watcher: DropWatcher?
    private let log = Log("grokbot")

    init(webhook: URL, key: String, dropRoot: URL, resultsRoot: URL, timeout: Duration, limiter: GrokBotRateLimiter,
         transport: @escaping GrokBotWebhook.Transport) {
        self.webhook = webhook; self.key = key; self.dropRoot = dropRoot; self.resultsRoot = resultsRoot;
        self.timeout = timeout; self.limiter = limiter; self.transport = transport
    }

    public var isAlive: Bool { !closed }

    /// The coordinator sends remote agents only the person's message (no project path,
    /// memory or history), which becomes the run's objective.
    public func prompt(_ text: String) -> AsyncThrowingStream<AgentEvent, Error> {
        send(objective: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func send(objective: String) -> AsyncThrowingStream<AgentEvent, Error> {
        let (stream, continuation) = AsyncThrowingStream<AgentEvent, Error>.makeStream()
        guard !Task.isCancelled, !closed else {
            continuation.finish(throwing: CancellationError())
            return stream
        }
        guard current == nil else {
            continuation.finish(throwing: ShadowError.conflict("A Grok Bot task is already running in this session."))
            return stream
        }
        cancelled = false
        let worker = Task {
            do {
                try await run(objective: objective, continuation: continuation)
                current = nil
                continuation.finish()
            } catch {
                current = nil
                continuation.finish(throwing: error)
            }
        }
        current = worker
        // A late termination belongs to this stream, never its successor.
        continuation.onTermination = { reason in
            if case .cancelled = reason { worker.cancel() }
        }
        return stream
    }

    private func run(objective: String, continuation: AsyncThrowingStream<AgentEvent, Error>.Continuation) async throws {
        guard !closed, !cancelled, !Task.isCancelled else { throw CancellationError() }
        guard !objective.isEmpty else { throw ShadowError.invalidInput("There's no task to send to Grok Bot.") }
        guard objective.count <= Self.maxObjective else {
            throw ShadowError.invalidInput("This message is too long for Grok Bot, so nothing was sent. Shorten it to 20,000 characters or fewer, or send it in parts.")
        }
        let taskID = newID()
        let nonce = Tokens.random()
        let folder = dropRoot.appendingPathComponent(taskID, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try await limiter.admit(webhook)
        guard !closed, !cancelled, !Task.isCancelled else { throw CancellationError() }
        let body: JSONValue = [
            "shadowcode_task": 1,
            "task_id": .string(taskID),
            "nonce": .string(nonce),
            "objective": .string(objective),
            "deliver_to": .string(folder.path),
            "how_to_deliver": .string(Self.deliveryInstructions(folder: folder)),
        ]
        try await GrokBotWebhook.start(webhook, key: key, body: body, transport: transport)
        log.info("grokbot_run_started", taskID)
        continuation.yield(.toolCall(id: taskID, title: Self.waitingTitle, kind: "other", status: "in_progress"))
        let deadline = ContinuousClock.now + timeout
        let watcher = DropWatcher(folder: folder)
        self.watcher = watcher
        defer { watcher.stop(); self.watcher = nil }
        var rejected = Set<String>()
        while true {
            if cancelled || Task.isCancelled {
                continuation.yield(.toolUpdate(id: taskID, status: "failed", text: "Stopped waiting."))
                continuation.yield(.text("Stopped waiting for Grok Bot. It may still finish this run in its own app; its files would arrive in \(folder.path), and ShadowCode won't add them to the room."))
                continuation.yield(.finished(stopReason: "cancelled", inputTokens: 0, outputTokens: 0))
                return
            }
            switch Self.collect(folder: folder, taskID: taskID, nonce: nonce, into: resultsRoot.appendingPathComponent(taskID, isDirectory: true)) {
            case .waiting:
                break
            case .rejected(let reason):
                if rejected.insert(reason).inserted { log.info("grokbot_result_ignored", "\(taskID): \(reason)") }
            case .accepted(let result):
                continuation.yield(.toolUpdate(id: taskID, status: "completed", text: "Result received."))
                continuation.yield(.text(result.markdown))
                continuation.yield(.finished(stopReason: "end_turn", inputTokens: 0, outputTokens: 0))
                log.info("grokbot_result_accepted", "\(taskID): \(result.files.count) file(s), \(result.ignored.count) ignored")
                return
            }
            guard ContinuousClock.now < deadline else {
                continuation.yield(.toolUpdate(id: taskID, status: "failed", text: "No result came back."))
                throw ShadowError.timeout("No result came back from Grok Bot within \(Self.describe(timeout)). It may still finish in its own app; check that it may use this computer (Settings › Computer › Your computer).")
            }
            await withTaskCancellationHandler {
                await watcher.next(within: min(.seconds(5), deadline - ContinuousClock.now))
            } onCancel: {
                watcher.wake()
            }
        }
    }

    static func describe(_ duration: Duration) -> String {
        let seconds = Int(duration.components.seconds)
        return seconds >= 120 ? "\(seconds / 60) minutes" : "\(seconds) seconds"
    }

    static func deliveryInstructions(folder: URL) -> String {
        """
        Save your result on this Mac in the folder \(folder.path) (it already exists). Write the answer as Markdown \
        in result.md. You may add files of these types: pdf, md, txt, png, jpg, csv (each under 25 MB, at most 20). \
        Write result.json last, containing exactly {"task_id": "<task_id from this request>", "nonce": "<nonce from this request>"}. \
        Don't write anywhere else.
        """
    }

    // MARK: Accepting a result

    public struct Result: Sendable, Equatable {
        public var markdown: String
        public var files: [URL]
        public var ignored: [String]
    }

    enum Collected: Equatable {
        case waiting
        case rejected(String)
        case accepted(Result)
    }

    /// Reads a regular file without following symlinks or blocking on FIFOs, bounded to `maxBytes`.
    private static func readRegularFileNoFollow(at url: URL, maxBytes: Int) -> Data? {
        let fd = Darwin.open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { return nil }
        defer { Darwin.close(fd) }
        var st = stat()
        guard fstat(fd, &st) == 0, (st.st_mode & S_IFMT) == S_IFREG, st.st_size >= 0, st.st_size <= Int64(maxBytes) else {
            return nil
        }
        var data = Data(capacity: Int(st.st_size))
        var chunk = [UInt8](repeating: 0, count: 65_536)
        while true {
            let n = read(fd, &chunk, chunk.count)
            if n < 0 {
                if errno == EINTR { continue }
                return nil
            }
            if n == 0 { break }
            if data.count + n > maxBytes { return nil }
            data.append(contentsOf: chunk[0..<n])
        }
        return data
    }

    /// Checks the drop folder. Accepts only when result.json is a small regular file echoing
    /// the task ID and nonce. Accepted files are copied into ShadowCode's own folder, so later
    /// changes to the drop folder don't change what the room shows.
    static func collect(folder: URL, taskID: String, nonce: String, into destination: URL) -> Collected {
        let manager = FileManager.default
        let marker = folder.appendingPathComponent("result.json")
        guard let attributes = try? manager.attributesOfItem(atPath: marker.path) else { return .waiting }
        guard attributes[.type] as? FileAttributeType == .typeRegular else { return .rejected("result.json isn't a regular file") }
        guard let data = readRegularFileNoFollow(at: marker, maxBytes: 64 << 10),
              let json = try? JSONValue.decode(data, limit: 64 << 10) else {
            return .rejected("result.json couldn't be read")
        }
        guard let echoedTask = json["task_id"].string, let echoedNonce = json["nonce"].string,
              Tokens.constantTimeEqual(echoedTask, taskID), Tokens.constantTimeEqual(echoedNonce, nonce) else {
            return .rejected("result.json has the wrong task ID or nonce")
        }
        var markdown = ""
        var files: [URL] = []
        var ignored: [String] = []
        var usedNames: Set<String> = []
        do {
            try manager.createDirectory(at: destination, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        } catch {
            return .rejected("Destination folder couldn't be created")
        }
        let entries = ((try? manager.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
        for name in entries where name != "result.json" {
            let url = folder.appendingPathComponent(name)
            guard let info = try? manager.attributesOfItem(atPath: url.path), info[.type] as? FileAttributeType == .typeRegular else {
                ignored.append("\(name) (not a regular file)"); continue
            }
            let bytes = (info[.size] as? NSNumber)?.intValue ?? .max
            let ext = (name as NSString).pathExtension.lowercased()
            if name == "result.md" {
                guard bytes <= maxResultBytes, let data = readRegularFileNoFollow(at: url, maxBytes: maxResultBytes),
                      let text = String(data: data, encoding: .utf8) else {
                    ignored.append("result.md (too large or not text)"); continue
                }
                markdown = text
                continue
            }
            guard allowedExtensions.contains(ext), !name.hasPrefix(".") else { ignored.append("\(name) (type not accepted)"); continue }
            guard bytes <= maxAttachmentBytes else { ignored.append("\(name) (over 25 MB)"); continue }
            guard files.count < maxAttachments else { ignored.append("\(name) (more than \(maxAttachments) files)"); continue }
            guard let data = readRegularFileNoFollow(at: url, maxBytes: maxAttachmentBytes), contentMatches(ext, data) else {
                ignored.append("\(name) (content doesn't match its type)"); continue
            }
            let safe = uniqueName(for: sanitize(name), used: &usedNames)
            let target = destination.appendingPathComponent(safe)
            guard (try? data.write(to: target, options: .atomic)) != nil else { ignored.append("\(name) (couldn't be saved)"); continue }
            files.append(target)
        }
        var text = markdown.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || !files.isEmpty else { return .rejected("result.json arrived without usable text or files") }
        if !files.isEmpty {
            text += (text.isEmpty ? "" : "\n\n") + "Files from Grok Bot:\n" + files.map { "- [\($0.lastPathComponent)](\($0.absoluteString))" }.joined(separator: "\n")
        }
        if !ignored.isEmpty { text += "\n\nIgnored: " + ignored.joined(separator: ", ") + "." }
        return .accepted(Result(markdown: text, files: files, ignored: ignored))
    }

    static func contentMatches(_ ext: String, _ data: Data) -> Bool {
        switch ext {
        case "pdf": data.starts(with: Data("%PDF-".utf8))
        case "png": data.starts(with: Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]))
        case "jpg", "jpeg": data.starts(with: Data([0xFF, 0xD8, 0xFF]))
        default: String(data: data, encoding: .utf8) != nil
        }
    }

    static func sanitize(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._- "))
        let cleaned = String(name.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }).trimmingCharacters(in: .whitespaces)
        let prefixed = cleaned.isEmpty || cleaned.hasPrefix(".") ? "file-" + cleaned : cleaned
        guard prefixed.count > 120 else { return prefixed }
        let ext = (prefixed as NSString).pathExtension
        if !ext.isEmpty && ext.count <= 12 {
            let stemLimit = max(1, 120 - ext.count - 1)
            let stem = (prefixed as NSString).deletingPathExtension
            return String(stem.prefix(stemLimit)) + "." + ext
        }
        return String(prefixed.prefix(120))
    }

    private static func uniqueName(for base: String, used: inout Set<String>) -> String {
        if used.insert(base.lowercased()).inserted { return base }
        let ext = (base as NSString).pathExtension
        let stem = ext.isEmpty ? base : (base as NSString).deletingPathExtension
        var suffix = 2
        while true {
            let candidate = ext.isEmpty ? "\(stem)-\(suffix)" : "\(stem)-\(suffix).\(ext)"
            if used.insert(candidate.lowercased()).inserted { return candidate }
            suffix += 1
        }
    }

    // MARK: AgentSession

    public func answer(permission requestID: String, optionID: String?, gate: AnswerGate) async -> Bool { false }

    public func cancel() async {
        cancelled = true
        watcher?.wake()
    }

    public func close() async {
        closed = true
        cancelled = true
        watcher?.wake()
        if let current {
            current.cancel()
            await current.value
        }
    }
}

/// Wakes when the drop folder changes (a kqueue vnode watch), or after a timeout; the folder
/// is also checked on every wake, so a missed event costs at most the timeout.
final class DropWatcher: @unchecked Sendable {
    private let source: DispatchSourceFileSystemObject?
    private let lock = NSLock()
    private var changed = false
    private var waiter: CheckedContinuation<Void, Never>?

    init(folder: URL) {
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { source = nil; return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: [.write, .rename, .delete, .extend],
                                                               queue: DispatchQueue.global(qos: .utility))
        self.source = source
        source.setEventHandler { [weak self] in self?.signal() }
        source.setCancelHandler { close(descriptor) }
        source.resume()
    }

    private func signal() {
        lock.lock()
        let waiter = self.waiter
        self.waiter = nil
        if waiter == nil { changed = true }
        lock.unlock()
        waiter?.resume()
    }

    /// Returns when the folder changes or `within` passes.
    func next(within: Duration) async {
        let timer = Task { [weak self] in
            try? await Task.sleep(for: within)
            if !Task.isCancelled { self?.signal() }
        }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            lock.lock()
            if changed {
                changed = false
                lock.unlock()
                continuation.resume()
            } else {
                waiter = continuation
                lock.unlock()
            }
        }
        timer.cancel()
    }

    /// Wakes a waiting `next` now (Stop).
    func wake() { signal() }

    func stop() {
        source?.cancel()
        signal()
    }
}
