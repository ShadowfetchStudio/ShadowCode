import Foundation
import PDFKit
import Testing
@testable import ShadowCodeKit

/// A loopback web server for the web tools (Tests/Fixtures/fake_web.py).
final class FakeWeb: @unchecked Sendable {
    let process = Process()
    let port: Int
    var base: URL { URL(string: "http://127.0.0.1:\(port)")! }

    init() throws {
        let portFile = temporaryDirectory("fakeweb").appendingPathComponent("port")
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-I", Fixtures.directory.appendingPathComponent("fake_web.py").path, "--port-file", portFile.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        let deadline = Date.now.addingTimeInterval(10)
        var port: Int?
        while Date.now < deadline {
            if let text = try? String(contentsOf: portFile, encoding: .utf8), let value = Int(text) { port = value; break }
            Thread.sleep(forTimeInterval: 0.02)
        }
        guard let port else { process.terminate(); throw ShadowError.timeout("the web fixture didn't start") }
        self.port = port
    }

    /// A fetcher that may contact this server only (the real one allows public addresses only).
    func fetcher(maxBytes: Int = 2 << 20, timeout: Duration = .seconds(10)) -> WebFetcher {
        let port = port
        return WebFetcher(policy: { address, contacted in address == IPAddress("127.0.0.1") && contacted == port },
                          maxBytes: maxBytes, timeout: timeout)
    }

    deinit {
        if process.isRunning { process.terminate() }
        var status: Int32 = 0
        _ = waitpid(process.processIdentifier, &status, 0)
    }
}

@Suite struct WebFetcherTests {
    @Test func onlyPublicAddressesArePublic() {
        let local = ["0.0.0.0", "10.1.2.3", "127.0.0.1", "169.254.169.254", "172.16.0.1", "172.31.255.255", "192.168.1.1",
                     "100.64.0.1", "198.18.0.1", "192.0.2.1", "203.0.113.5", "224.0.0.1", "255.255.255.255",
                     "::", "::1", "fe80::1", "fc00::1", "fd12::1", "ff02::1", "2001:db8::1", "::ffff:127.0.0.1", "::ffff:10.0.0.1",
                     "64:ff9b::7f00:1"]
        for text in local {
            let address = IPAddress(text)
            #expect(address != nil, "\(text) didn't parse")
            #expect(address?.isPublic == false, "\(text) counted as public")
        }
        for text in ["1.1.1.1", "8.8.8.8", "172.32.0.1", "100.128.0.1", "2606:4700:4700::1111", "::ffff:8.8.8.8"] {
            #expect(IPAddress(text)?.isPublic == true, "\(text) counted as local")
        }
        #expect(IPAddress("not an address") == nil)
        #expect(IPAddress("999.1.1.1") == nil)
    }

    @Test func addressesThatAreNeverFetched() {
        let refused = ["file:///etc/passwd", "ftp://example.com/x", "http://localhost:8080/", "http://printer.local/",
                       "http://db.internal/", "https://user:pw@example.com/", "http:///nohost", "javascript:alert(1)"]
        for text in refused {
            let url = URL(string: text)
            #expect(url == nil || WebFetcher.refusal(for: url!) != nil, "\(text) wasn't refused")
        }
        #expect(WebFetcher.refusal(for: URL(string: "https://en.wikipedia.org/wiki/Swift")!) == nil)
    }

    @Test func theDefaultFetcherRefusesThisMac() async throws {
        let web = try FakeWeb()
        await #expect(throws: ShadowError.self) { try await WebFetcher().fetch(web.base.appendingPathComponent("page")) }
    }

    @Test func readsAPageAsTextWithoutScriptsOrComments() async throws {
        let web = try FakeWeb()
        let page = try await web.fetcher().fetch(web.base.appendingPathComponent("page"))
        #expect(page.status == 200)
        #expect(page.title == "Test & page")
        #expect(page.text.contains("Hello"))
        #expect(page.text.contains("second line"))
        #expect(page.text.contains("two — —"))
        #expect(!page.text.contains("do not show"))
        #expect(!page.text.contains("hidden comment"))
        #expect(!page.text.contains("color:red"))
        #expect(!page.truncated)
        let plain = try await web.fetcher().fetch(web.base.appendingPathComponent("plain"))
        #expect(plain.text == "plain text é")
    }

    @Test func bigPagesAreCutAndOtherTypesRefused() async throws {
        let web = try FakeWeb()
        let big = try await web.fetcher(maxBytes: 64 * 1024).fetch(web.base.appendingPathComponent("big"))
        #expect(big.truncated)
        #expect(big.text.utf8.count == 64 * 1024)
        await #expect(throws: ShadowError.self) { try await web.fetcher().fetch(web.base.appendingPathComponent("image")) }
        let missing = try await web.fetcher().fetch(web.base.appendingPathComponent("missing"))
        #expect(missing.status == 404)
    }

    @Test func aRedirectToAnotherAddressIsRefused() async throws {
        let web = try FakeWeb()
        let other = try FakeWeb()
        // Same server: allowed.
        var same = URLComponents(url: web.base.appendingPathComponent("redirect"), resolvingAgainstBaseURL: false)!
        same.queryItems = [URLQueryItem(name: "to", value: web.base.appendingPathComponent("plain").absoluteString)]
        let followed = try await web.fetcher().fetch(same.url!)
        #expect(followed.text == "plain text é")
        // Another port on this Mac (stands in for a private address): refused, never read.
        var away = same
        away.queryItems = [URLQueryItem(name: "to", value: other.base.appendingPathComponent("plain").absoluteString)]
        do {
            _ = try await web.fetcher().fetch(away.url!)
            Issue.record("the redirect was followed")
        } catch let error as ShadowError {
            #expect(error.errorDescription?.contains("isn't a public internet address") == true)
        }
        // And to a name ShadowCode never fetches.
        away.queryItems = [URLQueryItem(name: "to", value: "http://localhost:\(other.port)/plain")]
        await #expect(throws: ShadowError.self) { try await web.fetcher().fetch(away.url!) }
    }

    @Test func aRedirectFromHTTPSToHTTPIsRefused() throws {
        let fetcher = WebFetcher(policy: { _, _ in true })
        func refusal(_ from: String, _ to: String) -> String? { fetcher.redirectRefusal(from: URL(string: from), to: URL(string: to)) }
        for from in ["https://127.0.0.1/a", "HTTPS://127.0.0.1/a"] {
            #expect(refusal(from, "http://127.0.0.1/b") == "The page is on a secure connection and redirects to one that isn't.")
        }
        #expect(refusal("https://127.0.0.1/a", "https://127.0.0.1/b") == nil)
        #expect(refusal("http://127.0.0.1/a", "https://127.0.0.1/b") == nil)
        #expect(refusal("http://127.0.0.1/a", "http://127.0.0.1/b") == nil)
        #expect(refusal("https://127.0.0.1/a", "file:///etc/hosts") != nil)
    }

    @Test func sendsNoCookiesAndKeepsNone() async throws {
        let web = try FakeWeb()
        let fetcher = web.fetcher()
        _ = try await fetcher.fetch(web.base.appendingPathComponent("set-cookie"))
        let echoed = try await fetcher.fetch(web.base.appendingPathComponent("echo-headers"))
        let headers = try JSONValue.decode(Data(echoed.text.utf8))
        #expect(headers["cookie"] == .null)
        #expect(headers["authorization"] == .null)
        #expect(headers["user-agent"].string == "ShadowCode/3.0 (web_fetch)")
    }

    @Test func htmlTextHandlesEntitiesAndBlocks() {
        let (title, text) = HTMLText.extract("<title>A&lt;B</title><p>x&#65;&#x42;&quot;</p><div>y</div><style>p{}</style>")
        #expect(title == "A<B")
        #expect(text.contains("xAB\""))
        #expect(text.contains("y"))
        #expect(!text.contains("p{}"))
    }
}

@Suite struct DocumentMakerTests {
    @Test func markdownBlocks() {
        let blocks = DocumentMaker.blocks("""
        # Title
        Some *text*
        continues here.

        - one
          - nested
        1. first
        > quoted
        ---
        ```
        let x = 1
        ```
        """)
        #expect(blocks == [.heading(1, "Title"), .paragraph("Some *text* continues here."), .bullet("one", level: 0),
                           .bullet("nested", level: 1), .numbered("first", number: 1, level: 0), .quote("quoted"), .rule,
                           .code("let x = 1")])
    }

    @Test func fileNamesAreSafe() {
        #expect(DocumentMaker.fileName("Trip plan: Rome/Paris") == "Trip plan Rome Paris")
        #expect(DocumentMaker.fileName("../../etc") == "etc")
        #expect(DocumentMaker.fileName("///") == "Document")
        #expect(DocumentMaker.PaperSize.forRegion("US") == .letter)
        #expect(DocumentMaker.PaperSize.forRegion("DE") == .a4)
    }

    @Test func rendersAReadablePDFWithPagesAndATitle() throws {
        let maker = DocumentMaker(paper: .a4, date: Date(timeIntervalSince1970: 1_800_000_000))
        let long = (1...120).map { "Paragraph \($0) with **bold** words and a [link](https://example.com)." }.joined(separator: "\n\n")
        let (data, pages) = try maker.render(title: "Report", markdown: "# Findings\n\n- apples\n- pears\n\n" + long)
        #expect(pages > 1)
        let document = try #require(PDFDocument(data: data))
        #expect(document.pageCount == pages)
        let text = document.string ?? ""
        #expect(text.contains("Findings"))
        #expect(text.contains("apples"))
        #expect(text.contains("Paragraph 120"))
        #expect(text.contains("Page 1 of \(pages)"))
        #expect(document.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String == "Report")
        let box = try #require(document.page(at: 0)).bounds(for: .mediaBox)
        #expect(abs(box.width - 595.28) < 1)
    }

    @Test func savingNeverReplacesAFile() throws {
        let folder = temporaryDirectory().appendingPathComponent("Documents/room")
        let maker = DocumentMaker(paper: .letter)
        let first = try maker.save(title: "Notes", markdown: "Hello", in: folder)
        let second = try maker.save(title: "Notes", markdown: "Again", in: folder)
        #expect(first.pdf.lastPathComponent == "Notes.pdf")
        #expect(second.pdf.lastPathComponent == "Notes 2.pdf")
        #expect(try String(contentsOf: first.markdown, encoding: .utf8) == "Hello")
        #expect(try String(contentsOf: second.markdown, encoding: .utf8) == "Again")
        let mode = try FileManager.default.attributesOfItem(atPath: folder.path)[.posixPermissions] as? Int
        #expect(mode == 0o700)
        #expect(throws: ShadowError.self) { try maker.save(title: " ", markdown: "x", in: folder) }
    }
}

@Suite struct ActionToolboxTests {
    @Test func callsAreCheckedBeforeAnyCard() throws {
        #expect(ActionToolbox.tools.compactMap { $0["name"].string } == ["web_search", "web_fetch", "create_document"])
        #expect(try ActionToolbox.plan(tool: "web_search", arguments: ["query": "Swift", "limit": 50]).get() == .search(query: "Swift", language: "en", limit: 10))
        #expect(throws: ActionRefusal.self) { try ActionToolbox.plan(tool: "web_search", arguments: ["query": " "]).get() }
        #expect(throws: ActionRefusal.self) { try ActionToolbox.plan(tool: "web_search", arguments: ["query": "x", "language": "en.evil.com/"]).get() }
        #expect(throws: ActionRefusal.self) { try ActionToolbox.plan(tool: "web_fetch", arguments: ["url": "file:///etc/hosts"]).get() }
        #expect(throws: ActionRefusal.self) { try ActionToolbox.plan(tool: "web_fetch", arguments: ["url": "http://localhost/"]).get() }
        #expect(throws: ActionRefusal.self) { try ActionToolbox.plan(tool: "create_document", arguments: ["title": "x"]).get() }
        #expect(throws: ActionRefusal.self) { try ActionToolbox.plan(tool: "run_shell", arguments: [:]).get() }
    }

    @Test func cardsSayExactlyWhatWillHappen() throws {
        let fetch = ActionToolbox.card(.fetch(URL(string: "https://example.com/a?b=c")!), requestID: "r1")
        #expect(fetch.kind == .fetch)
        #expect(fetch.title == "Read example.com")
        #expect(fetch.detail.contains("https://example.com/a?b=c"))
        #expect(fetch.options.map(\.kind) == ["allow_once", "reject_once"])
        let markdown = "# Plan\n" + String(repeating: "word ", count: 600)
        let document = ActionToolbox.card(.document(title: "Plan", markdown: markdown), requestID: "r2")
        #expect(document.kind == .document)
        #expect(document.detail.contains("Plan.pdf"))
        #expect(document.detail.contains("# Plan"))
        #expect(document.detail.hasSuffix("…"))
    }

    @Test func searchesWikipediaAndReadsPages() async throws {
        let web = try FakeWeb()
        let base = web.base
        let toolbox = ActionToolbox(fetcher: web.fetcher(), wikipediaBase: { _ in base })
        let context = ActionToolbox.Context(roomID: "r", documents: temporaryDirectory())
        let found = await toolbox.perform(.search(query: "swift", language: "en", limit: 1), context: context)
        #expect(!found.isError)
        #expect(found.text.hasPrefix("1. Swift (programming language) — \(base.absoluteString)/wiki/Swift_(programming_language)"))
        #expect(found.text.contains("Swift is a language & more"))
        #expect(!found.text.contains("Taylor"))
        let none = await toolbox.perform(.search(query: "nothing", language: "en", limit: 5), context: context)
        #expect(none.text == "No Wikipedia pages matched “nothing”.")
        let page = await toolbox.perform(.fetch(base.appendingPathComponent("page")), context: context)
        #expect(page.text.hasPrefix("Title: Test & page\nURL: "))
        let missing = await toolbox.perform(.fetch(base.appendingPathComponent("missing")), context: context)
        #expect(missing.isError)
        let refused = await ActionToolbox().perform(.fetch(base.appendingPathComponent("page")), context: context)
        #expect(refused.isError)
    }

    @Test func makesADocumentInTheRoomsFolder() async throws {
        let folder = temporaryDirectory().appendingPathComponent("Documents/room-1")
        let outcome = await ActionToolbox().perform(.document(title: "Trip", markdown: "# Day 1\n\n- Museum"),
                                                    context: .init(roomID: "room-1", documents: folder))
        #expect(!outcome.isError)
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent("Trip.pdf").path))
        #expect(outcome.text.contains("[Trip.pdf](file://"))
    }
}

@Suite struct ActionBrokerTests {
    @Test func speaksMCPOnlyToKnownTokens() async throws {
        let broker = ActionBroker()
        let request: JSONValue = ["jsonrpc": "2.0", "id": 1, "method": "tools/list"]
        let unknown = await broker.handle(authorization: "Bearer nope", body: try request.encoded())
        #expect(unknown.status == 401)
        #expect(unknown.reply?["error"]["code"].int == -32001)
        let missing = await broker.handle(authorization: nil, body: try request.encoded())
        #expect(missing.status == 401)
    }

    /// Hermes 1.0.1, live 2026-12-15: it connects while session/new is still being answered,
    /// got 401 and parked the server for good. Tokens are now known before the agent starts.
    @Test func aReservedTokenListsToolsButCantCallThemYet() async throws {
        let broker = ActionBroker()
        await broker.reserve(token: "sc-tools-reserved")
        let auth = "Bearer sc-tools-reserved"
        let list: JSONValue = ["jsonrpc": "2.0", "id": 1, "method": "tools/list"]
        #expect(await broker.handle(authorization: auth, body: try list.encoded()).reply?["result"]["tools"].array?.count == 3)
        let call: JSONValue = ["jsonrpc": "2.0", "id": 2, "method": "tools/call",
                               "params": ["name": "web_search", "arguments": ["query": "x"]]]
        let early = await broker.handle(authorization: auth, body: try call.encoded())
        #expect(early.reply?["result"]["isError"].bool == true)
        await broker.unregister(token: "sc-tools-reserved")
        #expect(await broker.handle(authorization: auth, body: try list.encoded()).status == 401)
    }

    /// A real session behind the broker: the fake agent's ACP session, wrapped.
    @Test func answersInitializeListAndNotificationsAndForgetsClosedSessions() async throws {
        let folder = temporaryDirectory()
        var environment = LaunchSpec.baseEnvironment(home: NSHomeDirectory())
        environment["FAKE_ACP_MCP_HTTP"] = "1"
        let spec = LaunchSpec(executable: Fixtures.fakeAgent, environment: environment, workingDirectory: folder, grace: 1)
        let endpoint = ActionServerEndpoint(url: URL(string: "http://127.0.0.1:9/shadowcode/v1/mcp")!, token: "sc-tools-test-only")
        let inner = try await ACPSession.start(spec: spec, workingDirectory: folder, stderrLog: nil, knownSecrets: [endpoint.token],
                                               actionServer: endpoint)
        #expect(await inner.actionToolsOffered)
        let broker = ActionBroker()
        let session = ActionSession(inner: inner, token: endpoint.token, toolbox: ActionToolbox(),
                                    context: .init(roomID: "r", documents: folder), broker: broker)
        await broker.register(session, token: endpoint.token)
        let auth = "Bearer \(endpoint.token)"

        let initialize: JSONValue = ["jsonrpc": "2.0", "id": 1, "method": "initialize", "params": ["protocolVersion": "2025-03-26"]]
        let started = await broker.handle(authorization: auth, body: try initialize.encoded())
        #expect(started.status == 200)
        #expect(started.reply?["result"]["protocolVersion"].string == "2025-03-26")
        #expect(started.reply?["result"]["serverInfo"]["name"].string == "shadowcode")
        let future: JSONValue = ["jsonrpc": "2.0", "id": 2, "method": "initialize", "params": ["protocolVersion": "2099-01-01"]]
        #expect(await broker.handle(authorization: auth, body: try future.encoded()).reply?["result"]["protocolVersion"].string == "2025-06-18")

        let note: JSONValue = ["jsonrpc": "2.0", "method": "notifications/initialized"]
        let noted = await broker.handle(authorization: auth, body: try note.encoded())
        #expect(noted.status == 202 && noted.reply == nil)

        let list: JSONValue = ["jsonrpc": "2.0", "id": 3, "method": "tools/list"]
        #expect(await broker.handle(authorization: auth, body: try list.encoded()).reply?["result"]["tools"].array?.count == 3)

        let bad = await broker.handle(authorization: auth, body: Data("{".utf8))
        #expect(bad.status == 400)
        let unknown: JSONValue = ["jsonrpc": "2.0", "id": 4, "method": "resources/list"]
        #expect(await broker.handle(authorization: auth, body: try unknown.encoded()).reply?["error"]["code"].int == -32601)

        // A refused call never reaches a card.
        let refused: JSONValue = ["jsonrpc": "2.0", "id": 5, "method": "tools/call",
                                  "params": ["name": "web_fetch", "arguments": ["url": "file:///etc/hosts"]]]
        let answer = await broker.handle(authorization: auth, body: try refused.encoded())
        #expect(answer.reply?["result"]["isError"].bool == true)
        #expect(await session.pendingAskIDs.isEmpty)

        await session.close()
        #expect(await broker.registeredCount == 0)
        #expect(await broker.handle(authorization: auth, body: try list.encoded()).status == 401)
    }
}

/// The fake ACP agent, offered ShadowCode's tools (it says it accepts HTTP MCP servers).
struct FakeToolAdapter: AgentAdapter {
    let kind = AgentKind.hermes
    let role = ConnectionRole.agent
    var capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .actionTools]
    let profile = AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none, locality: .local)
    var record: URL?
    var connectsEarly = false
    var callTimeout: Int?
    var callLimit: Duration?

    func detect(home: URL) async -> Detection { Detection(state: .ready, executable: Fixtures.fakeAgent) }
    func explanation() -> AdapterExplanation {
        AdapterExplanation(whatItIs: "fixture", whatShadowCodeDoes: [], whatItCanDo: [], whatItCannotDo: [], costNote: "")
    }
    func check(_ config: ConnectionConfig) async -> HealthCheck { await ConnectionCheck.run(adapter: self, config: config) }
    func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        var environment = LaunchSpec.baseEnvironment(home: NSHomeDirectory())
        environment["FAKE_ACP_MCP_HTTP"] = "1"
        if let record { environment["FAKE_ACP_RECORD"] = record.path }
        if connectsEarly { environment["FAKE_ACP_MCP_EARLY"] = "1" }
        if let callTimeout { environment["FAKE_ACP_MCP_TIMEOUT"] = String(callTimeout) }
        let spec = LaunchSpec(executable: Fixtures.fakeAgent, environment: environment, workingDirectory: workingDirectory, grace: 1)
        return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory, stderrLog: nil,
                                          knownSecrets: [config.actionServer?.token ?? ""], actionServer: config.actionServer,
                                          actionCallLimit: callLimit)
    }
}

@Suite(.serialized) struct ActionCoordinatorTests {
    struct Setup {
        let coordinator: Coordinator
        let room: Room
        let agent: AgentRecord
        let data: URL
        let record: URL
        let web: FakeWeb
    }

    func make(capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .actionTools],
              connectsEarly: Bool = false, callTimeout: Int? = nil, callLimit: Duration? = nil) async throws -> Setup {
        let root = temporaryDirectory()
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let web = try FakeWeb()
        let base = web.base
        let record = root.appendingPathComponent("session-new.json")
        let adapter = FakeToolAdapter(capabilities: capabilities, record: record, connectsEarly: connectsEarly,
                                      callTimeout: callTimeout, callLimit: callLimit)
        let data = root.appendingPathComponent("data")
        let coordinator = try Coordinator(paths: AppPaths(root: data), secrets: MemorySecretStore(), home: root,
                                          llamaServer: Fixtures.fakeLlama, adapters: [.hermes: adapter],
                                          actionToolbox: ActionToolbox(fetcher: web.fetcher(), wikipediaBase: { _ in base }))
        try await coordinator.bootstrap()
        let workspace = try await coordinator.addWorkspace(name: "Project", folder: project)
        let agentID = newID()
        let check = await adapter.check(ConnectionConfig(agentID: agentID, executable: Fixtures.fakeAgent, modelID: nil,
                                                         profileDirectory: root.appendingPathComponent("p"),
                                                         gatewayBaseURL: nil, gatewayToken: nil, contextLength: 0))
        let agent = try await coordinator.connect(kind: .hermes, name: "Fake", executable: Fixtures.fakeAgent, modelID: nil, agentID: agentID, check: check)
        let room = try await coordinator.createRoom(workspaceID: workspace.id, title: "Room", agentIDs: [agent.id])
        return Setup(coordinator: coordinator, room: room, agent: agent, data: data, record: record, web: web)
    }

    func state(_ setup: Setup, _ id: String) async throws -> TaskState? {
        try await setup.coordinator.tasks(roomID: setup.room.id).first { $0.id == id }?.state
    }

    /// Sends `MCPCALL`, answers the card with `optionID` (nil: expect no card) and returns the reply.
    func call(_ setup: Setup, _ tool: String, _ arguments: String, answer optionID: String?) async throws -> (reply: String, card: ApprovalRequest?) {
        let task = try #require(try await setup.coordinator.send("MCPCALL \(tool) \(arguments)", roomID: setup.room.id).first)
        var card: ApprovalRequest?
        if let optionID {
            #expect(try await eventually { try await state(setup, task.id) == .awaitingApproval })
            let pending = try #require(try await setup.coordinator.approvals(pendingOnly: true).first)
            card = pending
            try await setup.coordinator.decide(approvalID: pending.id, optionID: optionID)
        }
        #expect(try await eventually(.seconds(20)) { try await state(setup, task.id) == .succeeded })
        let reply = try await setup.coordinator.messages(roomID: setup.room.id).last?.body ?? ""
        return (reply, card)
    }

    @Test func anApprovedFetchReturnsThePage() async throws {
        let setup = try await make()
        let url = setup.web.base.appendingPathComponent("page").absoluteString
        let (reply, card) = try await call(setup, "web_fetch", #"{"url":"\#(url)"}"#, answer: "allow_once")
        #expect(card?.kind == .fetch)
        #expect(card?.title == "Read 127.0.0.1")
        #expect(reply.hasPrefix("tool:False:Title: Test & page"))
        #expect(reply.contains("Hello"))
        // The tool server was offered with a bearer token for this session only.
        let params = try JSONValue.decode(Data(contentsOf: setup.record))
        let server = try #require(params["mcpServers"].array?.first)
        #expect(server["type"].string == "http")
        #expect(server["url"].string?.hasSuffix(ActionServer.path) == true)
        #expect(server["headers"].array?.first?["value"].string?.hasPrefix("Bearer sc-tools-") == true)
        await setup.coordinator.shutdown()
    }

    @Test func aDeniedCallDoesNothingAndSaysSo() async throws {
        let setup = try await make()
        let (reply, card) = try await call(setup, "create_document", ##"{"title":"Plan","markdown":"# Hi"}"##, answer: "reject_once")
        #expect(card?.kind == .document)
        #expect(reply == "tool:True:" + ActionSession.declined)
        let folder = setup.data.appendingPathComponent("Documents/\(setup.room.id)")
        #expect(!FileManager.default.fileExists(atPath: folder.appendingPathComponent("Plan.pdf").path))
        await setup.coordinator.shutdown()
    }

    @Test func anApprovedDocumentIsSavedForTheRoom() async throws {
        let setup = try await make()
        let (reply, _) = try await call(setup, "create_document", ##"{"title":"Plan","markdown":"# Hi\n\n- one"}"##, answer: "allow_once")
        #expect(reply.hasPrefix("tool:False:Saved “Plan” as a PDF (1 page)"))
        let pdf = setup.data.appendingPathComponent("Documents/\(setup.room.id)/Plan.pdf")
        #expect(FileManager.default.fileExists(atPath: pdf.path))
        #expect(PDFDocument(url: pdf)?.string?.contains("one") == true)
        await setup.coordinator.shutdown()
    }

    /// Hermes 1.0.1 connects while session/new is answered (live 2026-12-15: 401, then no tools).
    @Test func anAgentThatConnectsDuringSessionNewKeepsItsTools() async throws {
        let setup = try await make(connectsEarly: true)
        let (reply, card) = try await call(setup, "web_search", #"{"query":"swift"}"#, answer: "allow_once")
        #expect(card != nil)
        #expect(reply.hasPrefix("tool:False:1. Swift"))
        await setup.coordinator.shutdown()
    }

    /// Live in the app 2026-12-15: Hermes gave up after 30 s, and the card stayed up; approving
    /// it later recorded "approved" for something that never ran.
    @Test func aCardIsTakenDownWhenTheAgentStopsWaiting() async throws {
        let setup = try await make(callTimeout: 2)
        let task = try #require(try await setup.coordinator.send(##"MCPCALL create_document {"title":"Late","markdown":"# x"}"##, roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .awaitingApproval })
        let card = try #require(try await setup.coordinator.approvals(pendingOnly: true).first)
        #expect(try await eventually(.seconds(15)) { try await state(setup, task.id) == .succeeded })
        #expect(try await setup.coordinator.approvals(pendingOnly: true).isEmpty)
        #expect(try await setup.coordinator.approvals().first { $0.id == card.id }?.state == .expired)
        await #expect(throws: ShadowError.self) { try await setup.coordinator.decide(approvalID: card.id, optionID: "allow_once") }
        let reply = try await setup.coordinator.messages(roomID: setup.room.id).last?.body ?? ""
        #expect(reply.hasPrefix("tool call failed"))
        #expect(!FileManager.default.fileExists(atPath: setup.data.appendingPathComponent("Documents/\(setup.room.id)/Late.pdf").path))
        await setup.coordinator.shutdown()
    }

    /// An agent with a known wait limit gets a card that runs out before the agent gives up.
    @Test func theCardExpiresBeforeTheAgentGivesUp() async throws {
        let setup = try await make(callLimit: .seconds(5))
        let task = try #require(try await setup.coordinator.send(#"MCPCALL web_search {"query":"x"}"#, roomID: setup.room.id).first)
        #expect(try await eventually { try await state(setup, task.id) == .awaitingApproval })
        let card = try #require(try await setup.coordinator.approvals(pendingOnly: true).first)
        let window = try #require(card.expiresAt).timeIntervalSince(card.createdAt)
        #expect(window > 1 && window < 3)
        #expect(try await eventually(.seconds(15)) { try await state(setup, task.id) == .succeeded })
        let reply = try await setup.coordinator.messages(roomID: setup.room.id).last?.body ?? ""
        #expect(reply == "tool:True:" + ActionSession.declined)
        await setup.coordinator.shutdown()
    }

    @Test func aSearchRunsThroughTheCardToo() async throws {
        let setup = try await make()
        let (reply, card) = try await call(setup, "web_search", #"{"query":"swift"}"#, answer: "allow_once")
        #expect(card?.title == "Search Wikipedia for “swift”")
        #expect(reply.hasPrefix("tool:False:1. Swift (programming language)"))
        await setup.coordinator.shutdown()
    }

    @Test func readOnlyAgentsAndAgentsWithoutTheCapabilityGetNoTools() async throws {
        let plain = try await make(capabilities: [.streaming, .approvals, .cancellation])
        #expect(try await call(plain, "web_search", #"{"query":"x"}"#, answer: nil).reply == "no tools")
        await plain.coordinator.shutdown()

        let setup = try await make()
        var agent = setup.agent
        agent.autonomy = .readOnly
        try await setup.coordinator.updateAgent(agent)
        #expect(try await call(setup, "web_search", #"{"query":"x"}"#, answer: nil).reply == "no tools")
        await setup.coordinator.shutdown()
    }

    @Test func theTokenStopsWorkingWhenTheSessionCloses() async throws {
        let setup = try await make()
        let url = setup.web.base.appendingPathComponent("plain").absoluteString
        _ = try await call(setup, "web_fetch", #"{"url":"\#(url)"}"#, answer: "allow_once")
        let params = try JSONValue.decode(Data(contentsOf: setup.record))
        let server = try #require(params["mcpServers"].array?.first)
        let endpoint = try #require(server["url"].string.flatMap(URL.init(string:)))
        let header = try #require(server["headers"].array?.first?["value"].string)

        func post(_ authorization: String?, origin: String? = nil) async throws -> Int {
            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            let body: JSONValue = ["jsonrpc": "2.0", "id": 1, "method": "tools/list"]
            request.httpBody = try body.encoded()
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if let authorization { request.setValue(authorization, forHTTPHeaderField: "Authorization") }
            if let origin { request.setValue(origin, forHTTPHeaderField: "Origin") }
            let session = URLSession(configuration: .ephemeral)
            defer { session.invalidateAndCancel() }
            let (_, response) = try await session.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode ?? 0
        }
        #expect(try await post(header) == 200)
        #expect(try await post("Bearer sc-tools-wrong") == 401)
        #expect(try await post(nil) == 401)
        #expect(try await post(header, origin: "https://example.com") == 403)
        // Saving the profile closes the idle session, which revokes its token.
        try await setup.coordinator.updateAgent(setup.agent)
        #expect(try await eventually { try await post(header) == 401 })
        await setup.coordinator.shutdown()
    }
}
