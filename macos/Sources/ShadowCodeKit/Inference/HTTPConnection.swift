import Foundation
import Network

struct HTTPRequest: Sendable {
    var method: String
    var path: String
    var headers: [String: String]
    var body: Data
    /// The raw query string, without the "?" (the OAuth loopback callback reads it).
    var query: String = ""
}

/// One HTTP/1.1 request and response per connection (`Connection: close`). Deliberately
/// small: Content-Length bodies only, header block capped at 32 KB, body capped by caller.
final class HTTPConnection: @unchecked Sendable {
    private let connection: NWConnection
    private let lock = NSLock()
    private var disconnectHandler: (@Sendable () -> Void)?
    private var closed = false

    var onDisconnect: (@Sendable () -> Void)? {
        get { lock.withLock { disconnectHandler } }
        set { lock.withLock { disconnectHandler = newValue } }
    }

    init(connection: NWConnection, queue: DispatchQueue) {
        self.connection = connection
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled: self?.peerGone()
            default: break
            }
        }
        connection.start(queue: queue)
    }

    private func peerGone() {
        let handler = lock.withLock { () -> (@Sendable () -> Void)? in
            guard !closed else { return nil }
            closed = true
            let h = disconnectHandler
            disconnectHandler = nil
            return h
        }
        handler?()
    }

    var isClosed: Bool { lock.withLock { closed } }

    func close() {
        lock.withLock {
            closed = true
            disconnectHandler = nil
        }
        connection.stateUpdateHandler = nil
        connection.cancel()
    }

    /// Ends the response gracefully: sends FIN, waits (briefly) for the client to read the
    /// reply and close its side, then releases the connection. Cancelling straight after the
    /// last send could reset the socket before the client read the reply (seen as
    /// ECONNRESET / NSURLErrorNetworkConnectionLost in the gateway tests).
    func finish(timeout: Duration = .seconds(2)) async {
        if isClosed {
            close()
            return
        }
        let connection = self.connection
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            connection.send(content: nil, contentContext: .finalMessage, isComplete: true,
                            completion: .contentProcessed { _ in continuation.resume() })
        }
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                // Drain until the peer closes (complete) or errors.
                while !Task.isCancelled {
                    let done = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
                        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { data, _, complete, error in
                            continuation.resume(returning: complete || error != nil || (data?.isEmpty ?? true))
                        }
                    }
                    if done { return }
                }
            }
            group.addTask {
                // A client that never closes: cancel, which also ends the pending receive.
                try? await Task.sleep(for: timeout)
                if !Task.isCancelled { connection.cancel() }
            }
            await group.next()
            group.cancelAll()
        }
        close()
    }

    /// Returns when the client closes its side or the connection fails. For a request that
    /// is answered much later (an approval), so a client that gave up is noticed while waiting.
    func waitForPeerClose() async {
        let connection = connection
        while !Task.isCancelled {
            let done = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
                connection.receive(minimumIncompleteLength: 1, maximumLength: 4_096) { data, _, complete, error in
                    continuation.resume(returning: complete || error != nil || (data?.isEmpty ?? true))
                }
            }
            if done { return }
        }
    }

    private func receive(max: Int) async throws -> Data {
        try Task.checkCancellation()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                connection.receive(minimumIncompleteLength: 1, maximumLength: max) { data, _, complete, error in
                    if let error { continuation.resume(throwing: error) }
                    else if let data, !data.isEmpty { continuation.resume(returning: data) }
                    else if complete { continuation.resume(throwing: GatewayError.badRequest("The connection closed early.")) }
                    else { continuation.resume(returning: Data()) }
                }
            }
        } onCancel: {
            self.connection.cancel()
        }
    }

    private static func isValidHeaderName(_ name: Substring) -> Bool {
        guard !name.isEmpty else { return false }
        return name.utf8.allSatisfy { byte in
            (byte >= 0x30 && byte <= 0x39) || (byte >= 0x41 && byte <= 0x5A) || (byte >= 0x61 && byte <= 0x7A) ||
            byte == 0x21 || byte == 0x23 || byte == 0x24 || byte == 0x25 || byte == 0x26 || byte == 0x27 ||
            byte == 0x2A || byte == 0x2B || byte == 0x2D || byte == 0x2E || byte == 0x5E || byte == 0x5F ||
            byte == 0x60 || byte == 0x7C || byte == 0x7E
        }
    }

    func readRequest(bodyLimit: Int) async throws -> HTTPRequest {
        var buffer = Data()
        let separator = Data("\r\n\r\n".utf8)
        let headerLimit = 32_768
        var headerEnd: Range<Data.Index>?
        while headerEnd == nil {
            buffer.append(try await receive(max: 65_536))
            headerEnd = buffer.range(of: separator)
            if let headerEnd {
                if headerEnd.lowerBound > headerLimit { throw GatewayError.tooLarge }
            } else if buffer.count > headerLimit {
                throw GatewayError.tooLarge
            }
        }
        guard let headerEnd, let head = String(data: buffer[..<headerEnd.lowerBound], encoding: .utf8) else {
            throw GatewayError.badRequest("Malformed request.")
        }
        var lines = head.components(separatedBy: "\r\n")
        let requestLine = lines.removeFirst().split(separator: " ")
        guard requestLine.count == 3, requestLine[2].hasPrefix("HTTP/1.") else { throw GatewayError.badRequest("Malformed request line.") }
        var headers: [String: String] = [:]
        var contentLengthValue: String?
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else { throw GatewayError.badRequest("Malformed header.") }
            let rawName = line[..<colon]
            guard Self.isValidHeaderName(rawName) else { throw GatewayError.badRequest("Malformed header.") }
            let name = rawName.lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            if name == "content-length" {
                if let existing = contentLengthValue, existing != value {
                    throw GatewayError.badRequest("Conflicting Content-Length headers.")
                }
                contentLengthValue = value
            }
            headers[name] = value
        }
        if headers["transfer-encoding"] != nil { throw GatewayError.badRequest("Chunked request bodies aren't supported; send Content-Length.") }
        let length: Int
        if let rawLength = contentLengthValue {
            guard !rawLength.isEmpty, rawLength.allSatisfy({ $0.isASCII && $0.isNumber }), let parsed = Int(rawLength) else {
                throw GatewayError.badRequest("Invalid Content-Length.")
            }
            length = parsed
        } else {
            length = 0
        }
        guard length <= bodyLimit else { throw GatewayError.tooLarge }
        var body = Data(buffer[headerEnd.upperBound...])
        while body.count < length { body.append(try await receive(max: min(1 << 20, length - body.count))) }
        let target = String(requestLine[1]).split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        let path = target.first.map(String.init) ?? "/"
        let query = target.count > 1 ? String(target[1]) : ""
        return HTTPRequest(method: String(requestLine[0]), path: path, headers: headers, body: Data(body.prefix(length)), query: query)
    }

    private func write(_ data: Data) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            })
        }
    }

    private static func reason(_ status: Int) -> String {
        HTTPURLResponse.localizedString(forStatusCode: status).capitalized
    }

    func send(status: Int, contentType: String, body: Data, extraHeaders: [String: String] = [:]) async {
        var head = "HTTP/1.1 \(status) \(Self.reason(status))\r\nContent-Type: \(contentType)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n"
        for (name, value) in extraHeaders where Self.isValidHeaderName(name[...]) {
            let safeValue = value.filter { $0 != "\r" && $0 != "\n" }
            head += "\(name): \(safeValue)\r\n"
        }
        head += "\r\n"
        try? await write(Data(head.utf8) + body)
    }

    func sendJSON(status: Int, _ value: JSONValue, extraHeaders: [String: String] = [:]) async {
        await send(status: status, contentType: "application/json", body: (try? value.encoded()) ?? Data(), extraHeaders: extraHeaders)
    }

    func startChunked(status: Int, contentType: String) async throws {
        let head = "HTTP/1.1 \(status) \(Self.reason(status))\r\nContent-Type: \(contentType)\r\nCache-Control: no-cache\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n"
        try await write(Data(head.utf8))
    }

    func sendChunk(_ data: Data) async throws {
        guard !data.isEmpty else { return }
        try Task.checkCancellation()
        try await write(Data(String(data.count, radix: 16).utf8) + Data("\r\n".utf8) + data + Data("\r\n".utf8))
    }

    func endChunked() async throws {
        try await write(Data("0\r\n\r\n".utf8))
    }
}
