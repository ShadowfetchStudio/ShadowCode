import Foundation
import Testing
@testable import ShadowCodeKit

/// The fake routine webhook plus simulated Grok Bot (Tests/Fixtures/fake_grokbot.py).
final class FakeGrokBot: @unchecked Sendable {
    /// Deliberately not token-shaped (check-secrets runs in CI).
    static let testKey = "fake-grokbot-test-key"
    let process = Process()
    let base: URL
    var webhook: URL { base.appendingPathComponent("routines/shadowcode/trigger") }

    init() throws {
        let folder = temporaryDirectory("fakegrokbot")
        let portFile = folder.appendingPathComponent("port")
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-I", Fixtures.directory.appendingPathComponent("fake_grokbot.py").path,
                             "--port-file", portFile.path, "--key", Self.testKey]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        let deadline = Date.now.addingTimeInterval(10)
        var port: String?
        while Date.now < deadline {
            if let text = try? String(contentsOf: portFile, encoding: .utf8), !text.isEmpty { port = text; break }
            Thread.sleep(forTimeInterval: 0.02)
        }
        guard let port else { process.terminate(); throw ShadowError.timeout("fake Grok Bot didn't start") }
        base = URL(string: "http://127.0.0.1:\(port)")!
    }

    // waitpid, not waitUntilExit: a deinit on a cooperative thread has no run loop to see the exit.
    deinit {
        if process.isRunning { process.terminate() }
        var status: Int32 = 0
        _ = waitpid(process.processIdentifier, &status, 0)
    }

    func configure(_ body: JSONValue) async throws {
        var request = URLRequest(url: base.appendingPathComponent("_test/config"))
        request.httpMethod = "POST"
        request.httpBody = try body.encoded()
        _ = try await URLSession.shared.data(for: request)
    }

    func stats() async throws -> JSONValue {
        let (data, _) = try await URLSession.shared.data(from: base.appendingPathComponent("_test/stats"))
        return try JSONValue.decode(data)
    }
}

private func config(_ bot: FakeGrokBot, home: URL, key: String? = FakeGrokBot.testKey) -> ConnectionConfig {
    ConnectionConfig(agentID: "gb1", executable: URL(fileURLWithPath: GrokBotAdapter.appPath), modelID: nil,
                     profileDirectory: home.appendingPathComponent("profile"), gatewayBaseURL: nil, gatewayToken: nil,
                     contextLength: 0, allowCommands: false, home: home, credential: key, endpoint: bot.webhook)
}

private func collect(_ stream: AsyncThrowingStream<AgentEvent, Error>) async -> (events: [AgentEvent], error: Error?) {
    var events: [AgentEvent] = []
    do { for try await event in stream { events.append(event) } } catch { return (events, error) }
    return (events, nil)
}

private func text(_ events: [AgentEvent]) -> String {
    events.compactMap { if case .text(let text, _) = $0 { text } else { nil } }.joined()
}

private func stopReason(_ events: [AgentEvent]) -> String? {
    events.compactMap { if case .finished(let reason, _, _) = $0 { reason } else { nil } }.last
}

@Suite("Grok Bot adapter", .serialized)
struct GrokBotTests {
    @Test func cleanupRequiresConfirmedAbsenceOfTheAgent() async throws {
        let home = temporaryDirectory()
        let secrets = MemorySecretStore()
        let c = try Coordinator(paths: AppPaths(root: home.appendingPathComponent("data")), secrets: secrets,
                                home: home, llamaServer: nil, adapters: [:])
        try await c.bootstrap()
        let record = AgentRecord(kind: .grokBot, name: "Existing", executablePath: "/fixture", modelID: nil,
                                 state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        let account = GrokBotAdapter.keyAccount(record.id)
        let url = "https://example.invalid/routines/trigger"
        try await c.saveGrokBotRoutine(agentID: record.id, webhook: url, key: FakeGrokBot.testKey)
        try await c.store.save(record)
        try await c.store.hideAgentUntilRollback(record.id)
        await c.discardGrokBotRoutine(agentID: record.id)
        try await c.store.restoreHiddenAgent()
        #expect(try secrets.read(account) == FakeGrokBot.testKey)
        #expect(try await c.setting(GrokBotAdapter.webhookSetting(record.id)) == url)
        try await c.store.hideAgentTable()
        await c.discardGrokBotRoutine(agentID: record.id)
        try await c.store.showAgentTable()
        #expect(try secrets.read(account) == FakeGrokBot.testKey)
        #expect(try await c.setting(GrokBotAdapter.webhookSetting(record.id)) == url)
        await c.shutdown()
    }

    private func isolatedConfig(home: URL) throws -> ConnectionConfig {
        let endpoint = try #require(URL(string: "https://example.invalid/test"))
        return ConnectionConfig(agentID: "isolated", executable: home.appendingPathComponent("fixture"), modelID: nil,
                                profileDirectory: home.appendingPathComponent("profile"), gatewayBaseURL: nil, gatewayToken: nil,
                                contextLength: 0, allowCommands: false, home: home, credential: FakeGrokBot.testKey, endpoint: endpoint)
    }

    @Test func cancelledChecksAndPromptsNeverReachTheTransport() async throws {
        let home = temporaryDirectory("cancelBeforeSend")
        let configuration = try isolatedConfig(home: home)
        let adapter = GrokBotAdapter(limiter: GrokBotRateLimiter(), transport: { _ in
            Issue.record("A cancelled request reached the synthetic transport")
            throw CancellationError()
        })
        let check = await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await adapter.check(configuration)
        }.value
        #expect(check.outcome == .failed)
        #expect(!FileManager.default.fileExists(atPath: GrokBotAdapter.dropRoot(home: home).path))

        let session = try adapter.makeSession(configuration, timeout: .seconds(1))
        let stream = await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return await session.prompt("Cancelled")
        }.value
        let (events, error) = await collect(stream)
        #expect(events.isEmpty)
        #expect(error is CancellationError)
        await session.close()
        #expect(!FileManager.default.fileExists(atPath: GrokBotAdapter.dropRoot(home: home).path))
    }

    @Test func cancellationDoesNotConsumeAdmissionOrStartARequest() async throws {
        let endpoint = try #require(URL(string: "https://example.invalid/test"))
        let limiter = GrokBotRateLimiter(perRoutine: 1, total: 1)
        let refused = await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            do {
                try await limiter.admit(endpoint)
                return false
            } catch { return error is CancellationError }
        }.value
        #expect(refused)
        try await limiter.admit(endpoint)
        let stopped = await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            do {
                try await GrokBotWebhook.start(endpoint, key: FakeGrokBot.testKey, body: .object([:])) { _ in
                    Issue.record("A cancelled POST reached the synthetic transport")
                    throw CancellationError()
                }
                return false
            } catch { return error is CancellationError }
        }.value
        #expect(stopped)
    }

    private actor TransportGate {
        private var barrier: CheckedContinuation<Void, Never>?
        private(set) var returnedEarly = false
        private(set) var complete = false
        var waiting: Bool { barrier != nil }
        func pause() async {
            await withCheckedContinuation { barrier = $0 }
            complete = true
        }
        func resume() {
            barrier?.resume()
            barrier = nil
        }
        func didClose() { returnedEarly = !complete }
    }

    @Test func closingWaitsForAnAlreadyStartedTransport() async throws {
        let gate = TransportGate()
        let adapter = GrokBotAdapter(limiter: GrokBotRateLimiter(), transport: { _ in
            await gate.pause()
            throw CancellationError()
        })
        let session = try adapter.makeSession(isolatedConfig(home: temporaryDirectory()), timeout: .seconds(1))
        let stream = await session.prompt("Already started")
        try #require(try await eventually { await gate.waiting })
        let closing = Task {
            await session.close()
            await gate.didClose()
        }
        let closed = try await eventually { await !session.isAlive }
        // While the transport still owns the request, close must not return.
        let escaped = try await eventually(.milliseconds(250)) { await gate.returnedEarly }
        await gate.resume()
        await closing.value
        _ = await collect(stream)
        #expect(closed)
        #expect(!escaped)
        #expect(await !gate.returnedEarly)
        #expect(await gate.complete)
    }

    @Test func webhookAddressesAreValidated() throws {
        #expect(try GrokBotWebhook.validate(" https://example.invalid/hooks/abc ").absoluteString == "https://example.invalid/hooks/abc")
        #expect(throws: ShadowError.self) { try GrokBotWebhook.validate("http://example.invalid/hook") }
        #expect(throws: ShadowError.self) { try GrokBotWebhook.validate("https://user:pw@example.invalid/hook") }
        #expect(throws: ShadowError.self) { try GrokBotWebhook.validate("not a url") }
        #expect(throws: ShadowError.self) { try GrokBotWebhook.validate("file:///etc/hosts") }
        #expect(try GrokBotWebhook.validate("http://127.0.0.1:9/hook").host == "127.0.0.1")
    }

    @Test func connectionCheckPassesOnlyWhenTheResultComesBack() async throws {
        let bot = try FakeGrokBot()
        let home = temporaryDirectory("grokbot-home")
        let adapter = GrokBotAdapter(checkTimeout: .seconds(10), limiter: GrokBotRateLimiter())
        let check = await adapter.check(config(bot, home: home))
        #expect(check.outcome == .passed, "\(check.summary)")
        #expect(check.reply?.contains(ConnectionCheck.phrase) == true)

        // What the webhook received: the documented shape, the key as a Bearer header, no cookies.
        let stats = try await bot.stats()
        #expect(stats["auth_ok"].int == 1)
        let request = stats["requests"][0]
        #expect(request["content_type"].string == "application/json")
        #expect(request["cookie"].string == nil)
        let body = request["body"]
        #expect(body["shadowcode_task"].int == 1)
        let taskID = try #require(body["task_id"].string)
        #expect(body["nonce"].string?.count ?? 0 >= 32)
        #expect(body["objective"].string?.contains(ConnectionCheck.phrase) == true)
        #expect(body["deliver_to"].string == GrokBotAdapter.dropRoot(home: home).appendingPathComponent(taskID).path)
        #expect(body["how_to_deliver"].string?.contains("result.json") == true)

        // A wrong key is refused by the webhook and explained.
        let refused = await adapter.check(config(bot, home: home, key: "wrong-test-key"))
        #expect(refused.outcome == .failed)
        #expect(refused.summary.contains("refused the webhook key"))
        #expect(!refused.summary.contains("wrong-test-key"))

        // No key saved: a plain next step, nothing sent.
        let missing = await adapter.check(config(bot, home: home, key: nil))
        #expect(missing.summary.contains("key isn't saved"))
        #expect(try await bot.stats()["auth_bad"].int == 1)
    }

    @Test func aTaskSendsOnlyThePersonsMessageAndShowsTheResult() async throws {
        let bot = try FakeGrokBot()
        let home = temporaryDirectory("grokbot-home")
        let adapter = GrokBotAdapter(resultTimeout: .seconds(10), limiter: GrokBotRateLimiter())
        var configuration = config(bot, home: home)
        configuration.roomTitle = "Launch plan"
        let session = try await adapter.openSession(configuration, workingDirectory: home)
        let (events, error) = await collect(await session.prompt("  Summarize: the plan\n"))
        #expect(error == nil)
        #expect(events.contains { if case .toolCall(_, let title, _, _) = $0 { title == GrokBotSession.waitingTitle } else { false } })
        #expect(text(events).contains("the plan"))
        #expect(stopReason(events) == "end_turn")
        let body = try await bot.stats()["requests"][0]["body"]
        #expect(body["objective"].string == "Summarize: the plan")
        // Help lists what is sent, and the room's title isn't on that list.
        #expect(Set(body.object?.keys.map { $0 } ?? []) == ["shadowcode_task", "task_id", "nonce", "objective", "deliver_to", "how_to_deliver"])
        await session.close()
    }

    @Test func aMessageIsSentWholeOrNotAtAll() async throws {
        let bot = try FakeGrokBot()
        let home = temporaryDirectory("grokbot-home")
        let adapter = GrokBotAdapter(resultTimeout: .seconds(10), limiter: GrokBotRateLimiter())
        let session = try await adapter.openSession(config(bot, home: home), workingDirectory: home)
        let (_, refused) = await collect(await session.prompt(String(repeating: "é", count: 25_000)))
        #expect(refused?.localizedDescription.contains("20,000 characters") == true)
        #expect(try await bot.stats()["requests"].array?.isEmpty != false)
        #expect(!FileManager.default.fileExists(atPath: GrokBotAdapter.dropRoot(home: home).path), "Nothing is left behind")
        let longest = String(repeating: "é", count: 20_000)
        let (_, error) = await collect(await session.prompt(longest))
        #expect(error == nil)
        #expect(try await bot.stats()["requests"][0]["body"]["objective"].string == longest)
        await session.close()
    }

    @Test func untrustedResultsAreFiltered() async throws {
        let bot = try FakeGrokBot()
        let home = temporaryDirectory("grokbot-home")
        let adapter = GrokBotAdapter(resultTimeout: .seconds(10), limiter: GrokBotRateLimiter())

        try await bot.configure(["mode": "attachments"])
        var session = try await adapter.openSession(config(bot, home: home), workingDirectory: home)
        var (events, error) = await collect(await session.prompt("Make a report"))
        #expect(error == nil)
        let reply = text(events)
        #expect(reply.contains("report.pdf"))
        #expect(reply.contains("chart.png"))
        #expect(reply.contains("run.sh (type not accepted)"))
        #expect(reply.contains("fake.pdf (content doesn't match its type)"))
        // Accepted files are copies in ShadowCode's own folder.
        let saved = home.appendingPathComponent("profile/results")
        let copies = try FileManager.default.subpathsOfDirectory(atPath: saved.path)
        #expect(copies.contains { $0.hasSuffix("report.pdf") })
        #expect(!copies.contains { $0.hasSuffix("run.sh") })
        await session.close()

        // A result that doesn't echo the nonce is ignored, so the task times out.
        try await bot.configure(["mode": "wrong_nonce"])
        let short = GrokBotAdapter(resultTimeout: .seconds(2), limiter: GrokBotRateLimiter())
        session = try await short.openSession(config(bot, home: home), workingDirectory: home)
        (events, error) = await collect(await session.prompt("Anything"))
        #expect((error as? ShadowError)?.localizedDescription.contains("No result came back") == true)
        await session.close()

        // result.md as a link is never followed.
        try await bot.configure(["mode": "symlink"])
        session = try await short.openSession(config(bot, home: home), workingDirectory: home)
        (events, error) = await collect(await session.prompt("Anything"))
        #expect(!text(events).contains("localhost"))
        #expect(error != nil)
        await session.close()
    }

    @Test func stopSaysGrokBotMayStillFinish() async throws {
        let bot = try FakeGrokBot()
        let home = temporaryDirectory("grokbot-home")
        try await bot.configure(["mode": "none"])
        let adapter = GrokBotAdapter(resultTimeout: .seconds(60), limiter: GrokBotRateLimiter())
        let session = try await adapter.openSession(config(bot, home: home), workingDirectory: home)
        let stream = await session.prompt("Long task")
        let started = ContinuousClock.now
        let collector = Task { await collect(stream) }
        try await Task.sleep(for: .milliseconds(500))
        await session.cancel()
        let (events, error) = await collector.value
        #expect(error == nil)
        #expect(stopReason(events) == "cancelled")
        #expect(text(events).contains("may still finish this run in its own app"))
        #expect(ContinuousClock.now - started < .seconds(5))
        await session.close()
    }

    @Test func refusalsAndLimitsAreExplained() async throws {
        let bot = try FakeGrokBot()
        let home = temporaryDirectory("grokbot-home")
        let adapter = GrokBotAdapter(resultTimeout: .seconds(5), limiter: GrokBotRateLimiter())
        try await bot.configure(["status": 429, "retry_after": 120])
        var session = try await adapter.openSession(config(bot, home: home), workingDirectory: home)
        var (_, error) = await collect(await session.prompt("x"))
        #expect(error?.localizedDescription.contains("routine limit was reached; try again in 120 seconds") == true)
        await session.close()

        try await bot.configure(["status": 404])
        session = try await adapter.openSession(config(bot, home: home), workingDirectory: home)
        (_, error) = await collect(await session.prompt("x"))
        #expect(error?.localizedDescription.contains("doesn't know this webhook") == true)
        await session.close()

        // ShadowCode's own limiter: Grok's documented 200 an hour per routine, 300 in total.
        let limiter = GrokBotRateLimiter(perRoutine: 2, total: 3)
        let a = URL(string: "https://example.invalid/a")!, b = URL(string: "https://example.invalid/b")!
        let now = Date.now
        try await limiter.admit(a, now: now)
        try await limiter.admit(a, now: now)
        await #expect(throws: ShadowError.self) { try await limiter.admit(a, now: now) }
        try await limiter.admit(b, now: now)
        await #expect(throws: ShadowError.self) { try await limiter.admit(b, now: now) }
        try await limiter.admit(a, now: now.addingTimeInterval(3_601))
    }

    @Test func replacementTestsBeforeSavingAndKeepsTheSameParticipant() async throws {
        let bot = try FakeGrokBot()
        let root = temporaryDirectory("routine-key")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appendingPathComponent("private-project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let app = root.appendingPathComponent("Grok Bot.app")
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        let secrets = MemorySecretStore()
        let c = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: secrets,
                                home: root, llamaServer: nil,
                                adapters: [.grokBot: GrokBotAdapter(resultTimeout: .seconds(10), checkTimeout: .seconds(10),
                                                                    limiter: GrokBotRateLimiter(), app: app)])
        try await c.bootstrap()
        let agent = AgentRecord(kind: .grokBot, name: "Existing", executablePath: app.path, modelID: nil,
                                state: .needsAttention, lastCheckAt: nil, lastCheckSummary: "")
        let account = GrokBotAdapter.keyAccount(agent.id)
        try await c.saveGrokBotRoutine(agentID: agent.id, webhook: bot.webhook.absoluteString, key: "old fixture")
        try await c.store.save(agent)
        let workspace = try await c.addWorkspace(name: "Project", folder: project)
        let room = try await c.createRoom(workspaceID: workspace.id, title: "Keep me", agentIDs: [agent.id])
        await #expect(throws: ShadowError.self) { try await c.replaceRoutineKey(for: agent.id, with: "refused fixture") }
        #expect(try secrets.read(account) == "old fixture")
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try await c.replaceRoutineKey(for: agent.id, with: FakeGrokBot.testKey)
        }
        await #expect(throws: ShadowError.self) { try await cancelled.value }
        #expect(try secrets.read(account) == "old fixture")
        try await bot.configure(["mode": "none"])
        let running = Task { try await c.replaceRoutineKey(for: agent.id, with: FakeGrokBot.testKey) }
        try #require(try await eventually(.seconds(5)) { try await bot.stats()["auth_ok"].int == 1 })
        running.cancel()
        await #expect(throws: ShadowError.self) { try await running.value }
        #expect(try secrets.read(account) == "old fixture")
        try await bot.configure(["mode": "deliver"])
        let db = try SQLiteConnection(path: c.store.url.path)
        try db.execute("""
            CREATE TRIGGER deny_status BEFORE UPDATE ON agents
            BEGIN SELECT RAISE(ABORT, 'status write failed'); END
            """)
        do {
            try await c.replaceRoutineKey(for: agent.id, with: FakeGrokBot.testKey)
            Issue.record("A failed status update should be reported.")
        } catch {
            #expect(error.localizedDescription.contains("new key was saved"))
        }
        #expect(try secrets.read(account) == FakeGrokBot.testKey)
        try db.execute("DROP TRIGGER deny_status")
        try await c.replaceRoutineKey(for: agent.id, with: FakeGrokBot.testKey)
        #expect(try secrets.read(account) == FakeGrokBot.testKey)
        #expect(try await c.room(room.id)?.agentIDs == [agent.id])
        #expect(try await c.store.agent(agent.id)?.state == .connected)
        await c.shutdown()
    }

    /// Setup through the coordinator, a real round trip, then a room message: only the
    /// person's words leave the Mac, the key stays in the secret store, and removal forgets it.
    @Test func coordinatorConnectsAndSendsOnlyThePersonsMessage() async throws {
        let bot = try FakeGrokBot()
        let root = temporaryDirectory("grokbot-coordinator")
        let project = root.appendingPathComponent("private-project")
        let app = root.appendingPathComponent("Grok Bot.app")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        let secrets = MemorySecretStore()
        let c = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: secrets, home: root,
                                llamaServer: Fixtures.fakeLlama,
                                adapters: [.grokBot: GrokBotAdapter(resultTimeout: .seconds(10), checkTimeout: .seconds(10),
                                                                    limiter: GrokBotRateLimiter(), app: app)])
        try await c.bootstrap()
        let agentID = newID()
        await #expect(throws: ShadowError.self) {
            try await c.saveGrokBotRoutine(agentID: agentID, webhook: "http://example.invalid/hook", key: FakeGrokBot.testKey)
        }
        try await c.saveGrokBotRoutine(agentID: agentID, webhook: bot.webhook.absoluteString, key: " \(FakeGrokBot.testKey) ")
        #expect(try secrets.read(GrokBotAdapter.keyAccount(agentID)) == FakeGrokBot.testKey)
        let detection = await c.detect(.grokBot)
        let executable = try #require(detection.executable)
        let check = await c.checkConnection(kind: .grokBot, executable: executable, modelID: nil, agentID: agentID)
        #expect(check.outcome == .passed, "\(check.summary)")
        let agent = try await c.connect(kind: .grokBot, name: "Grok Bot", executable: executable, modelID: nil, agentID: agentID, check: check)

        let workspace = try await c.addWorkspace(name: "Project", folder: project)
        let room = try await c.createRoom(workspaceID: workspace.id, title: "Research", agentIDs: [agent.id])
        try await c.send("Make a summary", roomID: room.id)
        #expect(try await eventually(.seconds(15)) { try await c.tasks(roomID: room.id).allSatisfy(\.state.isTerminal) })
        let reply = try #require(try await c.messages(roomID: room.id).last)
        #expect(reply.body.contains("Done by the fake bot."))
        let body = try await bot.stats()["requests"][1]["body"]
        #expect(body["objective"].string == "Make a summary")
        let sent = String(decoding: try body.encoded(), as: UTF8.self)
        #expect(!sent.contains("Research"))
        #expect(!sent.contains("private-project"))
        // The key never reaches the database.
        let database = try Data(contentsOf: c.paths.database)
        #expect(database.range(of: Data(FakeGrokBot.testKey.utf8)) == nil)

        try await c.removeAgent(agent.id)
        #expect(try secrets.read(GrokBotAdapter.keyAccount(agentID)) == nil)
        await c.shutdown()
    }

    @Test func linksInAgentTextOpenOnlyWebMailAndOwnViewableFiles() throws {
        let root = temporaryDirectory("links")
        let saved = root.appendingPathComponent("agents/a/results/t/report.pdf")
        try FileManager.default.createDirectory(at: saved.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("%PDF-1.4".utf8).write(to: saved)
        let script = root.appendingPathComponent("agents/a/results/t/run.sh")
        try Data("echo".utf8).write(to: script)
        #expect(LinkPolicy.decide(URL(string: "https://example.invalid/a")!, dataRoot: root) == .open)
        #expect(LinkPolicy.decide(URL(string: "mailto:someone@example.invalid")!, dataRoot: root) == .open)
        #expect(LinkPolicy.decide(saved, dataRoot: root) == .open)
        #expect(LinkPolicy.decide(script, dataRoot: root) != .open)
        #expect(LinkPolicy.decide(URL(fileURLWithPath: "/System/Applications/Calculator.app"), dataRoot: root) != .open)
        #expect(LinkPolicy.decide(URL(fileURLWithPath: root.path + "/../escape.pdf"), dataRoot: root) != .open)
        #expect(LinkPolicy.decide(URL(string: "grokbot://app/v1/prompt?text=x")!, dataRoot: root) != .open)
        #expect(LinkPolicy.decide(URL(string: "x-apple.systempreferences:")!, dataRoot: root) != .open)
        #expect(LinkPolicy.decide(saved, dataRoot: nil) != .open)
    }

    @Test func detectionLooksOnlyForTheApp() async throws {
        let home = temporaryDirectory("grokbot-home")
        let app = home.appendingPathComponent("Grok Bot.app")
        let missing = await GrokBotAdapter(app: app).detect(home: home)
        #expect(missing.state == .notInstalled)
        #expect(missing.executable == nil)
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        let found = await GrokBotAdapter(app: app).detect(home: home)
        #expect(found.state == .ready)
        #expect(found.executable == app)
        #expect(found.notes.joined().contains("ShadowCode Drop/Grok Bot"))
    }
}

private extension Store {
    func hideAgentUntilRollback(_ id: String) throws {
        try db.execute("BEGIN IMMEDIATE")
        try db.run("DELETE FROM agents WHERE id = ?", [id])
    }
    func restoreHiddenAgent() throws { try db.execute("ROLLBACK") }
    // Simulate a failed lookup without touching the real schema.
    func hideAgentTable() throws { try db.execute("CREATE TEMP TABLE agents (unavailable TEXT)") }
    func showAgentTable() throws { try db.execute("DROP TABLE temp.agents") }
}
