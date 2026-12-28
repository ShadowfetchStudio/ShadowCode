import Foundation
import Synchronization
import Testing
@testable import ShadowCodeKit

/// Regression tests for the defects found in the Crucible cycle of 2026-12-16
/// (`.ai-learning/CRUCIBLE_2026-12-16.md`, defect ids in each test's comment).

/// C1: JSON nested a few hundred levels deep overflowed the stack of the thread decoding it
/// (SIGBUS, the whole app gone). Every message from an agent, a tool client or the model
/// runtime is decoded with `JSONValue.decode`, so one hostile or broken line was enough.
@Suite struct DeepJSONTests {
    static func nested(_ depth: Int, object: Bool) -> Data {
        object ? Data((String(repeating: #"{"a":"#, count: depth) + "1" + String(repeating: "}", count: depth)).utf8)
            : Data((String(repeating: "[", count: depth) + String(repeating: "]", count: depth)).utf8)
    }

    /// Decodes on a cooperative thread (512 KB stack), where agent lines are decoded.
    static func decodeDetached(_ data: Data) async -> Result<JSONValue, Error> {
        await Task.detached { Result { try JSONValue.decode(data) } }.value
    }

    @Test(arguments: [300, 400, 511, 600, 100_000])
    func deepNestingIsRefusedNotACrash(depth: Int) async {
        for object in [false, true] {
            let result = await Self.decodeDetached(Self.nested(depth, object: object))
            guard case .failure(let error) = result else {
                Issue.record("depth \(depth) (object \(object)) was decoded")
                continue
            }
            #expect(error as? ShadowError == .invalidInput("Message is nested more than \(JSONValue.maxDepth) levels deep"))
        }
    }

    @Test func ordinaryNestingStillDecodes() async throws {
        for object in [false, true] {
            let value = try await Self.decodeDetached(Self.nested(JSONValue.maxDepth, object: object)).get()
            #expect(value != .null)
        }
        // Brackets inside strings (and escaped quotes) aren't nesting.
        let text = #"{"s":"[[[[\"{{{{","n":[1,{"b":[2]}]}"# + String(repeating: " ", count: 10)
        let value = try JSONValue.decode(Data((String(repeating: "[", count: 60) + text + String(repeating: "]", count: 60)).utf8))
        #expect(value[0][0].array != nil)
        #expect(JSONValue.nestingDepth(Data(#""[[[[""#.utf8)) == 0)
        #expect(JSONValue.nestingDepth(Data(#"[{"a":"\\"},[["x"]]]"#.utf8)) == 3)
    }
}

/// C2: ShadowCode didn't ignore SIGPIPE, so a write to a helper's input after the helper (and
/// its watchdog) had gone, but before ShadowCode had noticed, killed the whole app. ACP
/// sessions write on Stop, on Approve/Deny and when a turn ends with a card still open, so an
/// agent that crashed with a card on screen could take ShadowCode down with it.
@Suite(.serialized) struct BrokenPipeTests {
    @Test func writingToAHelperThatHasGoneThrowsInsteadOfKillingTheApp() async throws {
        // A program that never reads its input. The test stops it (and its watchdog) while a
        // write is blocked on the full pipe, and then nothing holds the read end.
        let process = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sleep"), arguments: ["30"], grace: 1))
        #expect(process.isRunning)
        // More than the pipe holds, so the write is still blocked when the reader goes away
        // and the kernel answers EPIPE (and, unless it is suppressed, SIGPIPE).
        let chunk = Data(repeating: 0x41, count: 512 * 1024)
        let (started, signal) = AsyncStream.makeStream(of: Void.self)
        let writer = Task.detached { () -> Result<Void, Error> in
            signal.yield()
            return Result { try process.write(chunk) }
        }
        for await _ in started { break }
        try await Task.sleep(for: .milliseconds(300))
        await process.stop()
        guard case .failure(let error) = await writer.value else {
            Issue.record("the write to a program that had gone succeeded")
            return
        }
        #expect((error as? ShadowError)?.errorDescription?.contains("stopped accepting input") == true)
        #expect(throws: ShadowError.self) { try process.write(Data("x".utf8)) }
    }
}

/// C2, the path users meet: an agent crashes while its card is on screen. Ending the turn
/// answers the open request, and the person's Approve or Stop comes right after; each of
/// those writes to an agent that has gone.
@Suite(.serialized) struct AgentCrashWithCardTests {
    @Test(arguments: 1...2)
    func anAgentThatDiesWithACardOpenDoesNotTakeShadowCodeWithIt(run: Int) async throws {
        let folder = temporaryDirectory()
        let session = try await FakeACPAdapter().openSession(
            ConnectionConfig(agentID: "a", executable: Fixtures.fakeAgent, modelID: nil, profileDirectory: folder,
                             gatewayBaseURL: nil, gatewayToken: nil, contextLength: 8_192, allowCommands: false, home: folder),
            workingDirectory: folder)
        var askID: String?
        var ended: Error?
        do {
            for try await event in await session.prompt("ASKDIE") {
                if case .permission(let ask) = event { askID = ask.requestID }
            }
        } catch {
            ended = error
        }
        #expect(askID != nil)
        #expect(ended != nil, "the turn should end with the agent's exit")
        // What the person does next reaches an agent that has gone: nothing may crash.
        if let askID { await session.answer(permission: askID, optionID: "allow") }
        await session.cancel()
        await session.close()
        #expect(await !session.isAlive)
    }
}

/// C3: a line longer than the limit was dropped only up to the moment it went over; the rest of
/// it, up to its newline, then arrived as a line of its own. The message was lost either way,
/// but its tail was handed to the protocol as if it were the next message.
@Suite(.serialized) struct RunawayLineTests {
    @Test func aRunawayLineIsDroppedWholeAndTheNextLineStillArrives() async throws {
        let script = #"head -c 3000000 /dev/zero | tr '\0' 'a'; printf 'TAIL\n{"ok":1}\n'; head -c 10 /dev/zero | tr '\0' 'b'"#
        let process = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", script], grace: 1),
                                         maxLineBytes: 1 << 20)
        var lines: [String] = []
        for await line in process.lines { lines.append(String(decoding: line.prefix(64), as: UTF8.self)) }
        #expect(lines == [#"{"ok":1}"#, "bbbbbbbbbb"])
        #expect(await process.waitForExit() == 0)
    }

    @Test func newlineDoesNotExemptARecordFromTheByteLimit() async throws {
        let script = #"printf '1234\n12345\nok\nabcd'; sleep 0.1; printf 'e\nnext\n🍎\n🍎1\nend\n12345'"#
        let child = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sh"),
                                                       arguments: ["-c", script], grace: 1), maxLineBytes: 4)
        var lines: [String] = []
        for await line in child.lines { lines.append(String(decoding: line, as: UTF8.self)) }
        #expect(await child.waitForExit() == 0)
        #expect(lines == ["1234", "ok", "next", "🍎", "end"])
    }

    @Test func linesSplitAcrossManyReadsAreJoined() async throws {
        let script = #"for i in 1 2 3 4 5; do printf '{"part":'; sleep 0.02; printf "$i}\n"; done"#
        let process = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", script], grace: 1))
        var lines: [String] = []
        for await line in process.lines { lines.append(String(decoding: line, as: UTF8.self)) }
        #expect(lines == (1...5).map { #"{"part":\#($0)}"# })
    }
}

/// C4: turning a fetched page into text used regular expressions that backtracked on
/// unclosed comments, tags and scripts. A hostile 32 KB page took 13 s, a 2 MB one (the fetch
/// limit) hours of one core, after the person approved "Read <site>". The scanner that
/// replaced them must stay linear and give the same text for ordinary pages.
@Suite struct HTMLTextHardeningTests {
    /// The regular-expression version this cycle replaced, kept as the reference for
    /// ordinary pages (small inputs only: it is quadratic on hostile ones).
    static func reference(_ html: String) -> (title: String?, text: String) {
        var title: String?
        if let match = html.firstMatch(of: /(?is)<title[^>]*>(.*?)<\/title>/) {
            let value = HTMLText.decode(String(match.1)).trimmingCharacters(in: .whitespacesAndNewlines)
            title = value.isEmpty ? nil : value
        }
        var text = html
        text.replace(/(?is)<!--.*?-->/, with: " ")
        text.replace(/(?is)<(script|style|noscript|template|svg|head)\b[^>]*>.*?<\/\1\s*>/, with: " ")
        text.replace(/(?i)<(br|hr)\b[^>]*>/, with: "\n")
        text.replace(/(?i)<\/?(p|div|section|article|header|footer|main|nav|aside|h[1-6]|li|ul|ol|tr|table|blockquote|pre|dd|dt|figure|figcaption)\b[^>]*>/, with: "\n")
        text.replace(/(?i)<\/?(td|th)\b[^>]*>/, with: "\t")
        text.replace(/(?s)<[^>]*>/, with: "")
        text = HTMLText.decode(text)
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

    @Test func hostilePagesAtTheFetchLimitFinishQuickly() {
        let size = 2 << 20
        let hostile = [String(repeating: "<!--", count: size / 4), String(repeating: "<", count: size),
                       String(repeating: "<script>", count: size / 8), String(repeating: "<title>", count: size / 7),
                       String(repeating: "<style x", count: size / 8), String(repeating: "</script <script>", count: size / 17),
                       String(repeating: "<a ", count: size / 3) + ">"]
        for page in hostile {
            let start = ContinuousClock.now
            _ = HTMLText.extract(page)
            let elapsed = ContinuousClock.now - start
            #expect(elapsed < .seconds(15), "\(page.prefix(12))… took \(elapsed)")
        }
    }

    /// Pages made of whole tags and text. (Bare "<" or ">" in text, and a raw-text element
    /// closed in another letter case, are read differently on purpose: the old passes ran one
    /// after another, so a bare "<" could swallow text up to a tag the previous pass had
    /// already turned into a line break, and `<SCRIPT>…</script>` leaked the script's text.
    /// `bareAngleBracketsAndCaseAreReadOnce` covers those.)
    @Test func ordinaryPagesGiveTheSameTextAsBefore() {
        let tokens = ["<p>", "</p>", "<div class=\"a\">", "</div>", "<br>", "<br/>", "<HR>", "</br>", "<script>", "</script>",
                      "<script type=x>", "</script >", "<style>", "</style>", "<head>", "</head>", "<svg viewBox=\"0 0 1 1\">", "</svg>",
                      "<scripts>", "<p-x>", "<td>", "</th>", "<tr>", "<h2>", "</h1>", "<title>", "</title>", "<titled>", "<a href=\"x\">",
                      "</a>", "&amp;", "&#65;", "&#x42;", "&nbsp;", "&bogus;", "&", " ", "  ", "\n", "\t",
                      "text", "é", "日本", "<li>", "<ul>", "<noscript>", "</noscript>", "<template>", "</template>", "<b>", "</b>"]
        var rng = SplitMix64(seed: 20_261_216)
        var compared = 0
        for _ in 0..<4_000 {
            let count = Int(rng.next() % 24)
            let html = (0..<count).map { _ in tokens[Int(rng.next() % UInt64(tokens.count))] }.joined()
            let new = HTMLText.extract(html)
            let old = Self.reference(html)
            #expect(new.title == old.title && new.text == old.text, "\(html.debugDescription): \(new) vs \(old)")
            compared += 1
        }
        #expect(compared == 4_000)
    }

    @Test func commentsAndScriptsFollowTheBrowsersReading() {
        // Inside a script, "<!--" doesn't start a comment; the script ends at </script>.
        #expect(HTMLText.extract("<script><!--</script>-->x").text == "-->x")
        // A comment-like string inside an attribute isn't a comment either.
        #expect(HTMLText.extract(#"<p title="<!--">x<!-- c -->y"#).text == "x y")
        #expect(HTMLText.extract("a<!-- never closed").text == "a<!-- never closed")
        #expect(HTMLText.extract("<!--a-->b<!--c-->d").text == "b d")
        #expect(HTMLText.extract("<TITLE>T &amp; U</Title><p>body").title == "T & U")
    }

    @Test func bareAngleBracketsAndCaseAreReadOnce() {
        // The script's text stays out whatever the letter case of its tags.
        #expect(HTMLText.extract("a<SCRIPT type=x>secret()</script>b").text == "a b")
        #expect(HTMLText.extract("<Style>p{}</STYLE >x").text == "x")
        // A bare "<" runs to the next ">" only, in one pass.
        #expect(HTMLText.extract("a < b<p>c").text == "a c")
        #expect(HTMLText.extract("1 < 2").text == "1 < 2")
    }
}

/// A small deterministic generator for property and fuzz tests (same cases on every run).
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// C5: the Markdown heading pattern backtracked over runs of spaces; a 200,000-character line
/// (the document limit) from an agent took minutes before the PDF was made.
@Suite struct MarkdownHardeningTests {
    @Test func hostileLinesAtTheDocumentLimitFinishQuickly() {
        let size = DocumentMaker.maxMarkdown - 10
        let hostile = ["# a" + String(repeating: " ", count: size) + "b", "# " + String(repeating: "# ", count: size / 2) + "x",
                       String(repeating: "- ", count: size / 2) + "x", "1. " + String(repeating: " ", count: size) + "x",
                       String(repeating: "*", count: size), String(repeating: "[", count: size / 2) + String(repeating: "](", count: size / 4),
                       String(repeating: "`", count: size)]
        for markdown in hostile {
            let start = ContinuousClock.now
            _ = DocumentMaker.blocks(markdown)
            let elapsed = ContinuousClock.now - start
            #expect(elapsed < .seconds(5), "\(markdown.prefix(12))… took \(elapsed)")
        }
    }

    @Test func headingsReadAsBefore() {
        let cases: [(String, DocumentMaker.Block?)] = [
            ("# Title", .heading(1, "Title")), ("###### Six", .heading(6, "Six")), ("####### Seven", nil), ("#NoSpace", nil),
            ("## Closed ##", .heading(2, "Closed")), ("# a # b ##", .heading(1, "a # b")), ("# ###", .heading(1, "")),
            ("#\tTab", .heading(1, "Tab")), ("#   spaced   out  ", .heading(1, "spaced   out")),
            ("# Learn C#", .heading(1, "Learn C#")),
        ]
        for (line, expected) in cases {
            let blocks = DocumentMaker.blocks(line)
            if let expected { #expect(blocks == [expected], "\(line)") } else { #expect(blocks.first.map { if case .heading = $0 { true } else { false } } != true, "\(line)") }
        }
    }

    @Test func hostileDocumentsAtTheLimitRenderInBoundedTime() throws {
        let size = DocumentMaker.maxMarkdown - 10
        for markdown in [String(repeating: "*", count: size), String(repeating: "[", count: size / 2) + String(repeating: "](", count: size / 4),
                         String(repeating: "_a", count: size / 2), "# a" + String(repeating: " ", count: size) + "b"] {
            let start = ContinuousClock.now
            _ = try DocumentMaker(paper: .letter).render(title: "t", markdown: markdown)
            let elapsed = ContinuousClock.now - start
            #expect(elapsed < .seconds(30), "\(markdown.prefix(12))… took \(elapsed)")
        }
    }

    @Test func aHostileDocumentRendersToAPDF() throws {
        let markdown = "# " + String(repeating: "x", count: 50_000) + "\n\n" + String(repeating: "*a* **b** `c` [d](https://e.example) ", count: 1_000)
            + "\n```\n" + String(repeating: "never closed code\n", count: 500)
        let (pdf, pages) = try DocumentMaker(paper: .a4).render(title: String(repeating: "T", count: 200), markdown: markdown)
        #expect(pages > 1)
        #expect(pdf.starts(with: Data("%PDF".utf8)))
    }
}

/// C7: the gateway held every connection until the client sent a whole request, with no
/// limit on how many: 300 connections that sent half a header were all still open after
/// 11 s. Each holds one of ShadowCode's open files, and an app gets 256 by default, so a
/// local program (or a broken agent) could stop ShadowCode opening its database or helpers.
@Suite(.serialized) struct GatewayConnectionLimitTests {
    /// A connected loopback socket (-1 if the connection failed).
    static func connectLoopback(port: UInt16) -> Int32 {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        var noSignal: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &noSignal, socklen_t(MemoryLayout<Int32>.size))
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        guard connected == 0 else { close(fd); return -1 }
        return fd
    }

    /// A loopback socket that sent the start of a request and nothing more.
    static func halfRequest(port: UInt16) -> Int32 {
        let fd = connectLoopback(port: port)
        if fd >= 0 { _ = "POST /v1/chat/completions HTTP/1.1\r\nHost: 127.0.0.1\r\n".withCString { send(fd, $0, strlen($0), 0) } }
        return fd
    }

    /// True once the server has closed the socket (a read returns 0 or fails).
    static func closedByServer(_ fd: Int32) -> Bool {
        var byte: UInt8 = 0
        var descriptor = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        guard poll(&descriptor, 1, 0) > 0 else { return false }
        return recv(fd, &byte, 1, MSG_DONTWAIT) <= 0
    }

    @Test func aClientThatNeverFinishesItsRequestIsDisconnected() async throws {
        let harness = try await GatewayTests().makeHarness { $0.requestReadTimeout = .milliseconds(500) }
        defer { Task { await harness.gateway.stop() } }
        let fd = Self.halfRequest(port: UInt16(harness.base.port!))
        defer { close(fd) }
        #expect(fd >= 0)
        #expect(try await eventually { await harness.gateway.openConnections == 1 })
        #expect(try await eventually(.seconds(5)) { await harness.gateway.openConnections == 0 })
        #expect(try await eventually { Self.closedByServer(fd) })
        // A real request still goes through.
        let (_, response) = try await URLSession.shared.data(for: GatewayTests().request(harness, path: "models"))
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
    }

    @Test func connectionsPastTheLimitAreRefusedAndServiceResumes() async throws {
        let harness = try await GatewayTests().makeHarness {
            $0.maxConnections = 8
            $0.requestReadTimeout = .seconds(2)
        }
        defer { Task { await harness.gateway.stop() } }
        let sockets = (0..<40).map { _ in Self.halfRequest(port: UInt16(harness.base.port!)) }
        defer { for fd in sockets where fd >= 0 { close(fd) } }
        #expect(try await eventually { await harness.gateway.stats.refusedConnections >= 32 })
        #expect(await harness.gateway.openConnections <= 8)
        // The idle ones time out and the gateway serves again.
        #expect(try await eventually(.seconds(8)) { await harness.gateway.openConnections == 0 })
        let (_, response) = try await URLSession.shared.data(for: GatewayTests().request(harness, path: "models"))
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
    }

    /// A slow but steady client is not cut off by the deadline before it is due.
    @Test func aRequestSentInPiecesWithinTheDeadlineIsServed() async throws {
        let harness = try await GatewayTests().makeHarness { $0.requestReadTimeout = .seconds(5) }
        defer { Task { await harness.gateway.stop() } }
        let fd = Self.halfRequest(port: UInt16(harness.base.port!))
        defer { close(fd) }
        try await Task.sleep(for: .milliseconds(300))
        _ = "Authorization: Bearer \(harness.token)\r\nConnection: close\r\n\r\n".withCString { send(fd, $0, strlen($0), 0) }
        var reply = [UInt8](repeating: 0, count: 4096)
        var descriptor = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        #expect(poll(&descriptor, 1, 5_000) > 0)
        let count = recv(fd, &reply, reply.count, 0)
        // POST /v1/chat/completions with no body: the gateway answered (400), it didn't hang up.
        #expect(count > 0 && String(decoding: reply.prefix(max(0, count)), as: UTF8.self).hasPrefix("HTTP/1.1 4"))
    }

    static func sendRaw(port: UInt16, request: String) -> String {
        let fd = connectLoopback(port: port)
        guard fd >= 0 else { return "" }
        defer { close(fd) }
        let bytes = Array(request.utf8)
        var offset = 0
        while offset < bytes.count {
            let written = bytes.withUnsafeBytes { ptr in
                send(fd, ptr.baseAddress!.advanced(by: offset), bytes.count - offset, 0)
            }
            if written <= 0 { break }
            offset += written
        }
        var reply = [UInt8](repeating: 0, count: 4096)
        var descriptor = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        guard poll(&descriptor, 1, 5_000) > 0 else { return "" }
        let count = recv(fd, &reply, reply.count, 0)
        return count > 0 ? String(decoding: reply.prefix(count), as: UTF8.self) : ""
    }

    @Test func oversizedHeaderBlockInOneChunkIsRejected() async throws {
        let harness = try await GatewayTests().makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let hugeHeader = String(repeating: "a", count: 35_000)
        let req = "GET /v1/models HTTP/1.1\r\nHost: 127.0.0.1\r\nAuthorization: Bearer \(harness.token)\r\nX-Pad: \(hugeHeader)\r\nConnection: close\r\n\r\n"
        let reply = Self.sendRaw(port: UInt16(harness.base.port!), request: req)
        #expect(reply.hasPrefix("HTTP/1.1 413"), "Expected 413 for >32KB header block, got: \(reply.prefix(80))")
    }

    @Test func duplicateMismatchedAndSignedContentLengthAreRejected() async throws {
        let harness = try await GatewayTests().makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let port = UInt16(harness.base.port!)
        let mismatched = "POST /v1/chat/completions HTTP/1.1\r\nHost: 127.0.0.1\r\nAuthorization: Bearer \(harness.token)\r\nContent-Length: 2\r\nContent-Length: 4\r\nConnection: close\r\n\r\n{}"
        let r1 = Self.sendRaw(port: port, request: mismatched)
        #expect(r1.hasPrefix("HTTP/1.1 400"), "Expected 400 for duplicate mismatched Content-Length, got: \(r1.prefix(80))")

        let signed = "POST /v1/chat/completions HTTP/1.1\r\nHost: 127.0.0.1\r\nAuthorization: Bearer \(harness.token)\r\nContent-Length: +2\r\nConnection: close\r\n\r\n{}"
        let r2 = Self.sendRaw(port: port, request: signed)
        #expect(r2.hasPrefix("HTTP/1.1 400"), "Expected 400 for signed Content-Length, got: \(r2.prefix(80))")
    }
}

/// Malformed, mistyped, unasked-for and oversized messages from an agent (the fake agent's
/// HOSTILE turn): the turn must end normally, nothing from them may reach the room as text,
/// and the next turn must work.
@Suite(.serialized) struct HostileAgentTests {
    @Test func malformedAndUnaskedForMessagesDontBreakTheSession() async throws {
        let folder = temporaryDirectory()
        let session = try await FakeACPAdapter().openSession(
            ConnectionConfig(agentID: "a", executable: Fixtures.fakeAgent, modelID: nil, profileDirectory: folder,
                             gatewayBaseURL: nil, gatewayToken: nil, contextLength: 8_192, allowCommands: false, home: folder),
            workingDirectory: folder)
        var text = "", asks: [PermissionAsk] = [], updates: [String] = [], calls: [String] = [], finished: String?
        for try await event in await session.prompt("HOSTILE") {
            switch event {
            case .text(let part, _): text += part
            case .permission(let ask): asks.append(ask); await session.answer(permission: ask.requestID, optionID: "deny")
            case .toolUpdate(let id, let status, let detail): updates.append("\(id) \(status) \(detail ?? "")")
            case .toolCall(let id, let title, _, let status): calls.append("\(id) \(title) \(status)")
            case .finished(let reason, _, _): finished = reason
            default: break
            }
        }
        print("HOSTILE text=\(text.prefix(200).debugDescription) asks=\(asks.map { "\($0.requestID) \($0.title) options=\($0.options.count)" }) calls=\(calls) updates=\(updates.map { String($0.prefix(120)) })")
        #expect(finished == "end_turn")
        // The request with no valid options can still be refused.
        #expect(asks.first { $0.requestID == "78" }?.options.contains { !$0.allows } == true)
        #expect(text.hasSuffix("survived"))
        #expect(!text.contains("xxxxxxxx"), "the 9 MB line was over the limit and must be dropped")
        #expect(!text.contains("12345"))
        #expect(await session.isAlive)
        var reply = ""
        for try await event in await session.prompt("hello again") { if case .text(let part, _) = event { reply += part } }
        #expect(reply.contains("Echo:"))
        await session.close()
    }
}

/// A damaged database (a disk error, a copy cut short, another program writing into it) must
/// fail with an error ShadowCode can show, never crash; and two connections writing at once
/// (a second copy of the app, a helper) must both get through.
@Suite(.serialized) struct StoreDamageTests {
    enum Damage: String, CaseIterable { case notADatabase, zeroedHeader, truncated, scribbledPages, garbageWAL }

    static func populated() async throws -> URL {
        let url = temporaryDirectory().appendingPathComponent("db.sqlite")
        do {
            let store = try Store(url: url)
            for index in 0..<400 { try await store.setSetting("key-\(index)", String(repeating: "v", count: index)) }
            try await store.save(InstalledModel(id: "m", name: "M", fileName: "m.gguf", sizeBytes: 1, sha256: "x", license: "test", sourceURL: "test", contextLength: 4096))
        }
        return url
    }

    @Test(arguments: Damage.allCases) func aDamagedDatabaseFailsWithAnErrorNotACrash(damage: Damage) async throws {
        var rng = SplitMix64(seed: 0x5EED_0100 + UInt64(Damage.allCases.firstIndex(of: damage)!))
        var outcomes: [String] = []
        defer { print("DAMAGE \(damage): \(outcomes)") }
        for _ in 0..<5 {
            let url = try await Self.populated()
            var bytes = try [UInt8](Data(contentsOf: url))
            switch damage {
            case .notADatabase: bytes = (0..<65_536).map { _ in UInt8.random(in: 0...255, using: &rng) }
            case .zeroedHeader: for index in 0..<100 { bytes[index] = 0 }
            case .truncated: bytes = Array(bytes.prefix(4096 + Int.random(in: 1..<4096, using: &rng)))
            case .scribbledPages:
                for _ in 0..<64 { bytes[Int.random(in: 4096..<bytes.count, using: &rng)] = UInt8.random(in: 0...255, using: &rng) }
            case .garbageWAL:
                try Data((0..<40_000).map { _ in UInt8.random(in: 0...255, using: &rng) }).write(to: URL(fileURLWithPath: url.path + "-wal"))
            }
            try Data(bytes).write(to: url)
            do {
                let store = try Store(url: url)
                // Opened: every read either works or throws.
                var failed = 0
                if (try? await store.setting("key-7")) == nil { failed += 1 }
                if (try? await store.installedModels()) == nil { failed += 1 }
                if (try? await store.agents()) == nil { failed += 1 }
                if (try? await store.rooms()) == nil { failed += 1 }
                if (try? await store.setSetting("after", "damage")) == nil { failed += 1 }
                outcomes.append("opened, \(failed) of 5 calls failed")
            } catch {
                outcomes.append("refused: \((error as? ShadowError)?.errorDescription ?? "\(error)")")
                #expect(error is ShadowError, "\(damage): \(error)")
            }
        }
    }

    @Test func twoConnectionsWritingAtOnceBothGetThrough() async throws {
        let url = temporaryDirectory().appendingPathComponent("db.sqlite")
        let first = try Store(url: url), second = try Store(url: url)
        try await withThrowingTaskGroup(of: Void.self) { group in
            for (name, store) in [("a", first), ("b", second)] {
                group.addTask { for index in 0..<300 { try await store.setSetting("\(name)-\(index)", "x") } }
            }
            try await group.waitForAll()
        }
        for name in ["a", "b"] { for index in [0, 150, 299] { #expect(try await first.setting("\(name)-\(index)") == "x") } }
    }
}

/// Orphaned helpers: when ShadowCode is killed outright (SIGKILL, a crash), nothing runs its
/// cleanup; each helper's watchdog sees its parent go and stops the helper's whole group.
/// Here a shell stands in for ShadowCode so the test process itself isn't killed.
@Suite(.serialized) struct OrphanedHelperTests {
    @Test func helpersEndWhenTheirParentIsKilled() async throws {
        let watchdog = try #require(HelperLocator.url("shadowcode-watchdog"))
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        // The helper starts a child of its own, which must end too.
        shell.arguments = ["-c", #""$1" --parent $$ --grace 1 -- /bin/sh -c 'sleep 300 & wait' & echo $!; wait"#,
                           "shadowcode-fixture", watchdog.path]
        let exit = Mutex<Int32?>(nil)
        shell.terminationHandler = { process in exit.withLock { $0 = process.terminationStatus } }
        let pidFile = temporaryDirectory().appendingPathComponent("child.pid")
        try Data().write(to: pidFile)
        let output = try FileHandle(forWritingTo: pidFile)
        defer { try? output.close() }
        shell.standardOutput = output
        try shell.run()
        var killed = false
        defer { if !killed && shell.isRunning { shell.terminate() } }
        func reportedPID() -> Int32? {
            guard let text = try? String(contentsOf: pidFile, encoding: .utf8), text.hasSuffix("\n"),
                  let pid = Int32(text.dropLast()), pid > 0 else { return nil }
            return pid
        }
        try #require(try await eventually(.seconds(6)) { reportedPID() != nil })
        let watchdogPID = try #require(reportedPID())
        var helper: Int32 = 0, grandchild: Int32 = 0
        #expect(try await eventually {
            helper = childPIDs(of: watchdogPID).first ?? 0
            grandchild = helper == 0 ? 0 : childPIDs(of: helper).first ?? 0
            return grandchild != 0
        })
        try #require(kill(shell.processIdentifier, SIGKILL) == 0)
        killed = true
        #expect(try await eventually(.seconds(6)) { !processExists(watchdogPID) && !processExists(helper) && !processExists(grandchild) },
                "left running: watchdog \(processExists(watchdogPID)), helper \(processExists(helper)), its child \(processExists(grandchild))")
        // After suspension Swift may resume on a different thread. A sampled
        // waitUntilExit() remained in that thread's run loop after the PID was gone.
        #expect(try await eventually(.seconds(6)) { exit.withLock { $0 == SIGKILL } })
        #expect(!processExists(shell.processIdentifier))
    }
}
