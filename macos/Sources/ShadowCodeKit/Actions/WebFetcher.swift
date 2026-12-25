import Foundation

/// An IP address as bytes, with the one question the fetcher asks of it: is it a public
/// address on the internet, or this Mac, the local network or a reserved range?
public enum IPAddress: Sendable, Equatable, CustomStringConvertible {
    case v4([UInt8])
    case v6([UInt8])

    public init?(_ text: String) {
        var host = text
        if host.hasPrefix("[") && host.hasSuffix("]") { host = String(host.dropFirst().dropLast()) }
        if let percent = host.firstIndex(of: "%") { host = String(host[..<percent]) }  // fe80::1%en0
        var v4 = in_addr()
        if inet_pton(AF_INET, host, &v4) == 1 {
            self = .v4(withUnsafeBytes(of: v4.s_addr) { Array($0) })
            return
        }
        var v6 = in6_addr()
        if inet_pton(AF_INET6, host, &v6) == 1 {
            self = .v6(withUnsafeBytes(of: v6) { Array($0) })
            return
        }
        return nil
    }

    public var description: String {
        switch self {
        case .v4(let b): return b.map(String.init).joined(separator: ".")
        case .v6(let b):
            var address = in6_addr()
            withUnsafeMutableBytes(of: &address) { $0.copyBytes(from: b) }
            var buffer = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
            return inet_ntop(AF_INET6, &address, &buffer, socklen_t(buffer.count)).map { String(cString: $0) } ?? "?"
        }
    }

    /// Public unicast only. Refused: this Mac, private and shared networks, link-local,
    /// multicast, documentation, benchmarking and other reserved ranges.
    public var isPublic: Bool {
        switch self {
        case .v4(let b):
            guard b.count == 4 else { return false }
            switch (b[0], b[1], b[2]) {
            case (0, _, _), (10, _, _), (127, _, _), (169, 254, _), (192, 168, _): return false
            case (100, 64...127, _), (172, 16...31, _), (198, 18...19, _): return false
            case (192, 0, 0), (192, 0, 2), (198, 51, 100), (203, 0, 113): return false
            case (224...255, _, _): return false
            default: return true
            }
        case .v6(let b):
            guard b.count == 16 else { return false }
            if b[0..<10].allSatisfy({ $0 == 0 }) && b[10] == 0xFF && b[11] == 0xFF {
                return IPAddress.v4(Array(b[12..<16])).isPublic  // IPv4-mapped
            }
            if b[0..<8].allSatisfy({ $0 == 0 }) && b[8] == 0xFF && b[9] == 0xFF && b[10] == 0 && b[11] == 0 {
                return false  // ::ffff:0:0/96 IPv4-translated (RFC 2765)
            }
            if b[0..<12].allSatisfy({ $0 == 0 }) { return false }  // ::, ::1, IPv4-compatible
            if b[0] == 0x00, b[1] == 0x64, b[2] == 0xFF, b[3] == 0x9B {
                if b[4] == 0x00, b[5] == 0x01 { return false }  // 64:ff9b:1::/48 local-use NAT64 (RFC 8215)
                if b[4..<12].allSatisfy({ $0 == 0 }) { return IPAddress.v4(Array(b[12..<16])).isPublic }  // 64:ff9b::/96 NAT64
                return false
            }
            if b[0] == 0x20, b[1] == 0x02 { return IPAddress.v4(Array(b[2..<6])).isPublic }  // 2002::/16 6to4
            if b[0] == 0x20, b[1] == 0x01, b[2] == 0x00, b[3] == 0x00 { return false }  // 2001::/32 Teredo
            if b[0] & 0xFE == 0xFC { return false }  // fc00::/7 unique local
            if b[0] == 0xFE, b[1] & 0xC0 == 0x80 { return false }  // fe80::/10 link-local
            if b[0] == 0xFE, b[1] & 0xC0 == 0xC0 { return false }  // fec0::/10 site-local (deprecated)
            if b[0] == 0xFF { return false }  // multicast
            if b[0] == 0x20, b[1] == 0x01, b[2] == 0x0D, b[3] == 0xB8 { return false }  // documentation
            if b[0] == 0x01, b[1] == 0x00, b[2..<8].allSatisfy({ $0 == 0 }) { return false }  // discard-only
            return true
        }
    }

    /// Every address `host` resolves to (A and AAAA). Empty if it doesn't resolve.
    static func resolve(_ host: String) -> [IPAddress] {
        if let literal = IPAddress(host) { return [literal] }
        var hints = addrinfo()
        hints.ai_socktype = SOCK_STREAM
        var list: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, &hints, &list) == 0, let first = list else { return [] }
        defer { freeaddrinfo(list) }
        var found: [IPAddress] = []
        var cursor: UnsafeMutablePointer<addrinfo>? = first
        while let info = cursor {
            if let address = info.pointee.ai_addr {
                switch Int32(address.pointee.sa_family) {
                case AF_INET:
                    address.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { pointer in
                        found.append(.v4(withUnsafeBytes(of: pointer.pointee.sin_addr.s_addr) { Array($0) }))
                    }
                case AF_INET6:
                    address.withMemoryRebound(to: sockaddr_in6.self, capacity: 1) { pointer in
                        found.append(.v6(withUnsafeBytes(of: pointer.pointee.sin6_addr) { Array($0) }))
                    }
                default: break
                }
            }
            cursor = info.pointee.ai_next
        }
        return found
    }
}

/// Reads a public web page for an agent's `web_fetch` (D31). Only http and https; the host
/// must resolve only to public addresses, checked before the request, on every redirect and
/// against the address the connection actually used (so a name that changes its answer
/// between the check and the connection still can't hand back a local page). No cookies,
/// cache, credentials or proxies; at most 2 MB and 20 s; at most 5 redirects.
public struct WebFetcher: Sendable {
    public struct Page: Sendable, Equatable {
        public var url: URL
        public var status: Int
        public var contentType: String
        public var title: String?
        public var text: String
        public var truncated: Bool
    }

    /// Which (address, port) pairs may be contacted. Public addresses only, except in tests.
    public typealias AddressPolicy = @Sendable (IPAddress, Int) -> Bool
    public static let publicOnly: AddressPolicy = { address, _ in address.isPublic }

    public var policy: AddressPolicy
    public var maxBytes: Int
    public var timeout: Duration
    public var maxRedirects: Int

    public init(policy: @escaping AddressPolicy = WebFetcher.publicOnly, maxBytes: Int = 2 << 20,
                timeout: Duration = .seconds(20), maxRedirects: Int = 5) {
        self.policy = policy; self.maxBytes = maxBytes; self.timeout = timeout; self.maxRedirects = maxRedirects
    }

    /// Why `url` can't be fetched, or nil. Checked before an approval card is shown, so the
    /// card never offers something that would be refused anyway. Doesn't resolve names.
    public static func refusal(for url: URL) -> String? {
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            return "Only http and https web pages can be fetched."
        }
        guard let host = url.host(percentEncoded: false), !host.isEmpty else { return "The address has no host." }
        if url.user != nil || url.password != nil { return "Addresses with a user name or password aren't fetched." }
        var lower = host.lowercased()
        while lower.hasSuffix(".") { lower.removeLast() }
        guard !lower.isEmpty else { return "The address has no host." }
        if lower == "localhost" || lower.hasSuffix(".localhost") || lower.hasSuffix(".local") || lower.hasSuffix(".internal") {
            return "Pages on this Mac or the local network aren't fetched."
        }
        return nil
    }

    func check(_ url: URL) -> String? {
        if let reason = Self.refusal(for: url) { return reason }
        let host = url.host(percentEncoded: false) ?? ""
        let port = url.port ?? (url.scheme?.lowercased() == "https" ? 443 : 80)
        let addresses = IPAddress.resolve(host)
        guard !addresses.isEmpty else { return "\(host) couldn't be found." }
        if let bad = addresses.first(where: { !policy($0, port) }) {
            return "\(host) points to \(bad), which isn't a public internet address, so it wasn't fetched."
        }
        return nil
    }

    /// Why a redirect isn't followed, or nil. A secure page never leads to one that isn't.
    func redirectRefusal(from source: URL?, to target: URL?) -> String? {
        guard let target else { return "A redirect had no address." }
        if target.scheme?.lowercased() == "http", source?.scheme?.lowercased() != "http" {
            return "The page is on a secure connection and redirects to one that isn't."
        }
        return check(target).map { "A redirect was refused: \($0)" }
    }

    public func fetch(_ url: URL) async throws -> Page {
        if let reason = check(url) { throw ShadowError.denied(reason) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        configuration.connectionProxyDictionary = [:]
        configuration.timeoutIntervalForRequest = timeout.seconds
        configuration.timeoutIntervalForResource = timeout.seconds
        configuration.httpAdditionalHeaders = ["User-Agent": "ShadowCode/3.0 (web_fetch)", "Accept": "text/html,text/plain,application/json;q=0.9,*/*;q=0.5"]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let guardrail = FetchDelegate(fetcher: self)
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        let work = Task { () throws -> (Data, URLResponse, Bool) in
            let (bytes, response) = try await session.bytes(for: request, delegate: guardrail)
            var data = Data()
            var truncated = false
            for try await byte in bytes {
                if data.count >= maxBytes { truncated = true; break }
                data.append(byte)
            }
            if truncated { bytes.task.cancel() }
            return (data, response, truncated)
        }
        let timer = Task {
            try await Task.sleep(for: timeout + .seconds(1))
            work.cancel()
        }
        defer { timer.cancel() }
        let (data, response, truncated): (Data, URLResponse, Bool)
        do {
            (data, response, truncated) = try await withTaskCancellationHandler { try await work.value } onCancel: { work.cancel() }
        } catch {
            if let reason = guardrail.refusal { throw ShadowError.denied(reason) }
            if Task.isCancelled { throw CancellationError() }
            if work.isCancelled { throw ShadowError.timeout("The page didn't load within \(timeout).") }
            throw ShadowError.unavailable(reason: "The page couldn't be loaded: \(error.localizedDescription)", nextStep: nil)
        }
        try Task.checkCancellation()
        // Every address the connection (and any redirect hop) really used must pass too (fail closed if unknown).
        let usedHops = await guardrail.connectedAddresses(waiting: .seconds(2))
        guard !usedHops.isEmpty else {
            throw ShadowError.denied("ShadowCode couldn't confirm which address answered, so the page wasn't used.")
        }
        for used in usedHops {
            guard let address = IPAddress(used.host), policy(address, used.port) else {
                throw ShadowError.denied("The page was served from \(used.host), which isn't a public internet address, so it wasn't used.")
            }
        }
        let http = response as? HTTPURLResponse
        let type = (http?.value(forHTTPHeaderField: "Content-Type") ?? "").lowercased()
        let mime = type.split(separator: ";").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        let textual = mime.hasPrefix("text/") || mime.hasSuffix("json") || mime.hasSuffix("xml") || mime.isEmpty
        guard textual else {
            throw ShadowError.unavailable(reason: "The page is \(mime), not text, so ShadowCode didn't read it.", nextStep: nil)
        }
        let body = Self.decode(data, contentType: type)
        let final = response.url ?? url
        if mime.contains("html") || (mime.isEmpty && body.range(of: "<html", options: .caseInsensitive) != nil) {
            let (title, text) = HTMLText.extract(body)
            return Page(url: final, status: http?.statusCode ?? 0, contentType: mime, title: title, text: text, truncated: truncated)
        }
        return Page(url: final, status: http?.statusCode ?? 0, contentType: mime, title: nil, text: body, truncated: truncated)
    }

    static func decode(_ data: Data, contentType: String) -> String {
        if let range = contentType.range(of: "charset=") {
            let name = contentType[range.upperBound...].split(separator: ";").first.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " \"'")) } ?? ""
            let encoding = CFStringConvertEncodingToNSStringEncoding(CFStringConvertIANACharSetNameToEncoding(name as CFString))
            if encoding != UInt(kCFStringEncodingInvalidId), let text = String(data: data, encoding: String.Encoding(rawValue: encoding)) {
                return text
            }
        }
        return String(decoding: data, as: UTF8.self)
    }
}

/// Checks each redirect and records the address the connection used.
private final class FetchDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    let fetcher: WebFetcher
    private let lock = NSLock()
    private var redirects = 0
    private var _refusal: String?
    private var remotes: [(host: String, port: Int)] = []
    private var metricsArrived = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(fetcher: WebFetcher) { self.fetcher = fetcher }

    var refusal: String? { lock.withLock { _refusal } }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? {
        let count = lock.withLock { redirects += 1; return redirects }
        let reason: String? = count > fetcher.maxRedirects ? "The page redirected too many times."
            : fetcher.redirectRefusal(from: response.url, to: request.url)
        if let reason {
            lock.withLock { _refusal = reason }
            task.cancel()
            return nil
        }
        return request
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
        let hops = metrics.transactionMetrics.compactMap { metric -> (host: String, port: Int)? in
            guard let host = metric.remoteAddress else { return nil }
            return (host, metric.remotePort ?? 0)
        }
        let waiting = lock.withLock { () -> [CheckedContinuation<Void, Never>] in
            remotes = hops
            metricsArrived = true
            defer { waiters.removeAll() }
            return waiters
        }
        for waiter in waiting { waiter.resume() }
    }

    func connectedAddresses(waiting limit: Duration) async -> [(host: String, port: Int)] {
        let timer = Task { [weak self] in
            try? await Task.sleep(for: limit)
            self?.wakeAll()
        }
        defer { timer.cancel() }
        await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                let ready = lock.withLock { () -> Bool in
                    if metricsArrived || Task.isCancelled { return true }
                    waiters.append(continuation)
                    return false
                }
                if ready { continuation.resume() }
            }
        } onCancel: {
            self.wakeAll()
        }
        return lock.withLock { remotes }
    }

    private func wakeAll() {
        let waiting = lock.withLock { () -> [CheckedContinuation<Void, Never>] in defer { waiters.removeAll() }; return waiters }
        for waiter in waiting { waiter.resume() }
    }
}

/// Visible text from HTML: scripts, styles and head left out, block elements as line
/// breaks, entities decoded, blank runs collapsed.
///
/// One pass over the bytes. The page is whatever a web server sent, so the work must stay
/// linear: the regular expressions this replaces backtracked on unclosed comments, tags and
/// scripts (`<!--` or `<` repeated, never closed), and a hostile 32 KB page took 13 s; at the
/// 2 MB fetch limit that was hours of one core (Crucible C4). A search for a closing sequence
/// that fails is remembered, because it would fail again from any later point.
public enum HTMLText {
    static let rawText: Set<String> = ["script", "style", "noscript", "template", "svg", "head"]
    static let lineBreaks: Set<String> = ["br", "hr"]
    static let blocks: Set<String> = ["p", "div", "section", "article", "header", "footer", "main", "nav", "aside",
                                      "h1", "h2", "h3", "h4", "h5", "h6", "li", "ul", "ol", "tr", "table", "blockquote",
                                      "pre", "dd", "dt", "figure", "figcaption"]
    static let cells: Set<String> = ["td", "th"]
    static let commentOpen: [UInt8] = Array("<!--".utf8)

    public static func extract(_ html: String) -> (title: String?, text: String) {
        let b = Array(html.utf8)
        var title: String?
        if let range = titleRange(b) {
            let value = decode(String(decoding: b[range], as: UTF8.self)).trimmingCharacters(in: .whitespacesAndNewlines)
            title = value.isEmpty ? nil : value
        }
        var out: [UInt8] = []
        out.reserveCapacity(b.count)
        var noCommentEnd = false, noTagEnd = false
        var noClosing: Set<String> = []
        var i = 0
        while i < b.count {
            guard b[i] == UInt8(ascii: "<") else { out.append(b[i]); i += 1; continue }
            if !noCommentEnd, starts(b, at: i, with: commentOpen) {
                if let end = find(b, "-->", from: i + 4) { out.append(0x20); i = end + 3; continue }
                noCommentEnd = true
            }
            guard !noTagEnd, let close = b[(i + 1)...].firstIndex(of: UInt8(ascii: ">")) else {
                noTagEnd = true
                out.append(b[i]); i += 1; continue
            }
            let closing = i + 1 < b.count && b[i + 1] == UInt8(ascii: "/")
            var j = closing ? i + 2 : i + 1
            let nameStart = j
            while j < close, isWord(b[j]) { j += 1 }
            let name = String(decoding: b[nameStart..<j], as: UTF8.self).lowercased()
            if !closing, rawText.contains(name), !noClosing.contains(name) {
                if let end = closingTag(name, in: b, from: close + 1) { out.append(0x20); i = end; continue }
                noClosing.insert(name)
            }
            if !closing, lineBreaks.contains(name) { out.append(0x0A) }
            else if blocks.contains(name) { out.append(0x0A) }
            else if cells.contains(name) { out.append(0x09) }
            i = close + 1
        }
        let text = decode(String(decoding: out, as: UTF8.self))
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map {
            $0.replacing(/[ \t\u{00A0}]+/, with: " ").trimmingCharacters(in: .whitespaces)
        }
        var result: [String] = []
        for line in lines {
            if line.isEmpty, result.last?.isEmpty ?? true { continue }
            result.append(line)
        }
        return (title, result.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// The first `<title…>…</title>`'s inner bytes. If the leftmost `<title` has no `>` or no
    /// `</title>` after it, no later one can have either.
    static func titleRange(_ b: [UInt8]) -> Range<Int>? {
        guard let open = find(b, "<title", from: 0),
              let close = b[(open + 6)...].firstIndex(of: UInt8(ascii: ">")),
              let end = find(b, "</title>", from: close + 1) else { return nil }
        return (close + 1)..<end
    }

    /// Index just past `</name\s*>` (ASCII case ignored), searching from `from`.
    static func closingTag(_ name: String, in b: [UInt8], from: Int) -> Int? {
        var at = from
        while let start = find(b, "</" + name, from: at) {
            var j = start + 2 + name.utf8.count
            while j < b.count, b[j] == 0x20 || (b[j] >= 0x09 && b[j] <= 0x0D) { j += 1 }
            if j < b.count, b[j] == UInt8(ascii: ">") { return j + 1 }
            at = start + 1
        }
        return nil
    }

    static func isWord(_ byte: UInt8) -> Bool {
        (byte >= 0x30 && byte <= 0x39) || (byte >= 0x41 && byte <= 0x5A) || (byte >= 0x61 && byte <= 0x7A) || byte == 0x5F
    }

    static func lower(_ byte: UInt8) -> UInt8 { byte >= 0x41 && byte <= 0x5A ? byte + 0x20 : byte }

    /// Whether `b` has `pattern` (lowercase ASCII) at `index`, case ignored.
    static func starts(_ b: [UInt8], at index: Int, with pattern: String) -> Bool {
        starts(b, at: index, with: Array(pattern.utf8))
    }

    static func starts(_ b: [UInt8], at index: Int, with p: [UInt8]) -> Bool {
        guard index >= 0, index + p.count <= b.count else { return false }
        for k in 0..<p.count where lower(b[index + k]) != p[k] { return false }
        return true
    }

    /// First index of `pattern` (lowercase ASCII) in `b` at or after `from`, case ignored.
    static func find(_ b: [UInt8], _ pattern: String, from: Int) -> Int? {
        let p = Array(pattern.utf8)
        guard let first = p.first, from >= 0 else { return nil }
        var i = from
        while i + p.count <= b.count {
            if lower(b[i]) == first, starts(b, at: i, with: p) { return i }
            i += 1
        }
        return nil
    }

    static let named: [String: String] = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{00A0}",
                                          "mdash": "—", "ndash": "–", "hellip": "…", "copy": "©", "reg": "®", "trade": "™",
                                          "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "middot": "·", "bull": "•"]

    public static func decode(_ text: String) -> String {
        guard text.contains("&") else { return text }
        return text.replacing(/&(#[xX][0-9a-fA-F]{1,6}|#[0-9]{1,7}|[a-zA-Z]{2,8});/) { match in
            let body = String(match.1)
            if body.hasPrefix("#x") || body.hasPrefix("#X") {
                return UInt32(body.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String($0) } ?? String(match.0)
            }
            if body.hasPrefix("#") {
                return UInt32(body.dropFirst()).flatMap(Unicode.Scalar.init).map { String($0) } ?? String(match.0)
            }
            return named[body.lowercased()] ?? String(match.0)
        }
    }
}
