import Foundation
import Network
import Testing
@testable import ShadowCodeKit

@Suite(.serialized) struct ProcessTests {
    @Test func closingInputRejectsBothWritePathsWhileHelperIsAlive() async throws {
        let child = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sleep"),
                                                       arguments: ["10"], grace: 1))
        child.closeInput()
        child.closeInput()
        #expect(child.isRunning)
        #expect(throws: ShadowError.self) { try child.write(Data([1])) }
        #expect(throws: ShadowError.self) { try child.enqueueWrite(Data([2])) }
        await child.stop()
    }

    @Test func concurrentCloseDoesNotBlockBehindAFullPipe() async throws {
        let child = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sleep"),
                                                       arguments: ["10"], grace: 1))
        try child.enqueueWrite(Data(repeating: 65, count: 1 << 20))
        try await Task.sleep(for: .milliseconds(100))
        let started = ContinuousClock.now
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<16 {
                group.addTask { child.closeInput() }
                group.addTask { try? child.enqueueWrite(Data([66])) }
            }
        }
        #expect(throws: ShadowError.self) { try child.write(Data([67])) }
        await child.stop()
        #expect(ContinuousClock.now - started < .seconds(5))
        #expect(!child.isRunning)
    }

    @Test func queuedWritesRacingInputCloseDoNotCrash() async throws {
        for _ in 0..<24 {
            let child = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/cat"), grace: 1))
            try child.write(Data("start\n".utf8))
            for _ in 0..<32 { try child.enqueueWrite(Data("line\n".utf8)) }
            child.closeInput()
            guard try await eventually(.seconds(3), { !child.isRunning }) else {
                await child.stop()
                Issue.record("Closing the pipe did not deliver EOF")
                return
            }
            var lines = child.lines.makeAsyncIterator()
            #expect(await lines.next() == Data("start".utf8))
            #expect(await child.waitForExit() == 0)
        }
    }

    @Test func watchdogIsFoundForTests() {
        #expect(HelperLocator.url("shadowcode-watchdog") != nil)
    }

    /// KNOWN_ISSUES 50: a program that ended before the watchdog watched it (kqueue refuses a
    /// finished process with ESRCH) was never reported, and the watchdog waited forever. Under
    /// TSan an install's `ditto` hit this and hung for hours. The delay makes it certain.
    @Test(arguments: [("/usr/bin/true", [String](), Int32(0)), ("/bin/sh", ["-c", "exit 3"], Int32(3))])
    func aProgramThatEndsBeforeItIsWatchedIsStillReported(program: String, arguments: [String], status: Int32) async throws {
        let watchdog = try #require(HelperLocator.url("shadowcode-watchdog"))
        let process = Process()
        process.executableURL = watchdog
        process.arguments = ["--parent", String(getpid()), "--grace", "1", "--test-delay-ms", "300", "--", program] + arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        let deadline = ContinuousClock.now + .seconds(10)
        while process.isRunning, ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(20)) }
        let hung = process.isRunning
        if hung { kill(process.processIdentifier, SIGKILL) }
        #expect(!hung, "the watchdog missed the program's exit")
        if !hung { #expect(process.terminationStatus == status) }
    }

    @Test func stopEndsTheWholeProcessTreeEvenWhenTERMIsIgnored() async throws {
        let child = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sh"),
                                                        arguments: ["-c", "trap '' TERM; sleep 300 & sleep 301; wait"],
                                                        environment: LaunchSpec.baseEnvironment(home: NSHomeDirectory()), grace: 1))
        try await Task.sleep(for: .milliseconds(300))
        let watchdog = child.pid
        let program = childPIDs(of: watchdog)
        #expect(program.count == 1)
        let grandchildren = program.flatMap(childPIDs(of:))
        #expect(grandchildren.count == 2)
        await child.stop()
        #expect(!child.isRunning)
        try await Task.sleep(for: .milliseconds(300))
        for pid in program + grandchildren { #expect(!processExists(pid), "pid \(pid) outlived stop()") }
    }

    /// Round 12: closing a session cost at least 300 ms even when the program had already
    /// ended (a fixed 200 ms sleep for leftovers plus 100 ms exit polling in the watchdog). Two
    /// connection checks spent over half a second of the "connect an agent" job asleep.
    @Test func stoppingAProgramThatEndsOnEOFReturnsPromptly() async throws {
        var timings: [Duration] = []
        for _ in 0..<5 {
            let child = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/cat"), grace: 1))
            try await Task.sleep(for: .milliseconds(50))
            let started = ContinuousClock.now
            await child.stop()
            timings.append(ContinuousClock.now - started)
            #expect(!child.isRunning)
        }
        let median = timings.sorted()[2]
        print("R12 stop_after_eof median=\(median) all=\(timings)")
        #expect(median < .milliseconds(150), "stop took \(timings)")
    }

    /// The prompt return must not skip leftovers: a program that ends on its own still has
    /// anything it left running in its group stopped.
    @Test func leftoversOfAProgramThatEndedAreStillStopped() async throws {
        let child = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sh"),
                                                        arguments: ["-c", "trap '' TERM; sleep 300 & echo $!; exit 0"],
                                                        environment: LaunchSpec.baseEnvironment(home: NSHomeDirectory()), grace: 1))
        var leftover: Int32 = 0
        for await line in child.lines { leftover = Int32(String(decoding: line, as: UTF8.self)) ?? 0; break }
        #expect(leftover > 0)
        _ = await child.waitForExit()
        #expect(try await eventually(.seconds(3)) { !processExists(leftover) }, "pid \(leftover) outlived its program")
    }

    @Test func linesArriveInOrderAndExitStatusIsReported() async throws {
        let child = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sh"),
                                                        arguments: ["-c", "echo one; echo two; printf three; exit 4"],
                                                        environment: LaunchSpec.baseEnvironment(home: NSHomeDirectory())))
        var lines: [String] = []
        for await line in child.lines { lines.append(String(decoding: line, as: UTF8.self)) }
        #expect(lines == ["one", "two", "three"])
        #expect(await child.waitForExit() == 4)
    }

    @Test func environmentIsOnlyWhatWasGiven() async throws {
        setenv("SHADOWCODE_TEST_LEAK", "leaked", 1)
        let output = await ExecutableSearch.output(URL(fileURLWithPath: "/usr/bin/env"), [], environment: ["PATH": "/usr/bin", "ONLY": "this"])
        #expect(output?.contains("ONLY=this") == true)
        #expect(output?.contains("SHADOWCODE_TEST_LEAK") == false)
    }

    @Test func missingProgramGivesANextStep() {
        #expect(throws: ShadowError.self) {
            _ = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/nonexistent/hermes")))
        }
    }
}

@Suite(.serialized) struct GatewayTests {
    struct Harness {
        let gateway: InferenceGateway
        let provider: LlamaServerProvider
        let store: Store
        let base: URL
        let token: String
        let marker: URL
    }

    func makeHarness(maxWaiting: Int = 4, configure: (inout InferenceGateway.Configuration) -> Void = { _ in }) async throws -> Harness {
        let folder = temporaryDirectory()
        let store = try Store(url: folder.appendingPathComponent("db.sqlite"))
        try await store.save(InstalledModel(id: "fake-model", name: "Fake", fileName: "fake.gguf", sizeBytes: 1, sha256: "x",
                                            license: "test", sourceURL: "test", contextLength: 4096))
        try Data("x".utf8).write(to: folder.appendingPathComponent("fake.gguf"))
        let marker = folder.appendingPathComponent("fake.gguf.marker")
        let provider = LlamaServerProvider(binary: Fixtures.fakeLlama, logDirectory: folder, backoffUnit: .milliseconds(50))
        var configuration = InferenceGateway.Configuration()
        configuration.maxWaiting = maxWaiting
        configuration.maxTokensCap = 512
        configure(&configuration)
        let gateway = InferenceGateway(provider: provider, store: store, secrets: MemorySecretStore(), modelsDirectory: folder,
                                       configuration: configuration)
        let base = try await gateway.start()
        let token = try await gateway.token(for: "agent-1")
        return Harness(gateway: gateway, provider: provider, store: store, base: base, token: token, marker: marker)
    }

    func request(_ harness: Harness, path: String, body: JSONValue? = nil, token: String? = nil) -> URLRequest {
        var request = URLRequest(url: harness.base.appendingPathComponent(path))
        request.timeoutInterval = 30
        if let body {
            request.httpMethod = "POST"
            request.httpBody = try? body.encoded()
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        request.setValue("Bearer \(token ?? harness.token)", forHTTPHeaderField: "Authorization")
        return request
    }

    @Test func listensOnLoopbackOnlyAndRequiresAToken() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        #expect(harness.base.host() == "127.0.0.1")
        let (_, bad) = try await URLSession.shared.data(for: request(harness, path: "models", token: "sc-local-wrong"))
        #expect((bad as? HTTPURLResponse)?.statusCode == 401)
        let (data, good) = try await URLSession.shared.data(for: request(harness, path: "models"))
        #expect((good as? HTTPURLResponse)?.statusCode == 200)
        #expect(try JSONValue.decode(data)["data"][0]["id"].string == "fake-model")
        #expect(await harness.gateway.stats.rejectedAuth == 1)
        try await harness.gateway.revoke(agentID: "agent-1")
        let (_, revoked) = try await URLSession.shared.data(for: request(harness, path: "models"))
        #expect((revoked as? HTTPURLResponse)?.statusCode == 401)
    }

    @Test func completesThroughTheSupervisedBackendAndCapsMaxTokens() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let body: JSONValue = ["model": "fake-model", "max_tokens": 100_000, "messages": [["role": "user", "content": "hi"]]]
        let (data, response) = try await URLSession.shared.data(for: request(harness, path: "chat/completions", body: body))
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        #expect(try JSONValue.decode(data)["choices"][0]["message"]["content"].string == "fake reply max_tokens=512")
        if case .ready = await harness.provider.status {} else { Issue.record("provider not ready") }
    }

    /// The body reaches the model as the agent sent it, with only `model` and the token cap
    /// changed: re-encoding sorted the keys of tool schemas and broke Qwen3's tool calls (D38).
    @Test func forwardsTheAgentsBytesWithOnlyModelAndCapChanged() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let sent = #"{"messages":[{"role":"user","content":"ECHO_BODY"}],"tools":[{"type":"function","function":{"name":"apply_patch","parameters":{"type":"object","properties":{"path":{"type":"string"},"action":{"type":"string"},"old_text":{"type":"string"},"new_text":{"type":"string"}}}}}],"model" : "fake-model","max_tokens":100000,"temperature":0.2}"#
        var request = request(harness, path: "chat/completions")
        request.httpMethod = "POST"
        request.httpBody = Data(sent.utf8)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let (data, response) = try await URLSession.shared.data(for: request)
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        let forwarded = try #require(try JSONValue.decode(data)["choices"][0]["message"]["content"].string)
        #expect(forwarded == sent.replacingOccurrences(of: #""max_tokens":100000"#, with: #""max_tokens":512"#))
    }

    /// A client that hangs up the moment its reply is complete is not a cancellation, and
    /// nothing is cancelled for it (the 1.6 live run reported 10 "cancelled" for 5 served).
    /// "LINGER" makes the fake server keep its stream open 0.6 s after `[DONE]`, so each
    /// client can disconnect as soon as the final event arrives. The gateway must
    /// count each reply once and release its slot without waiting for upstream EOF.
    @Test func aClientClosingAfterItsReplyIsNotACancellation() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let plain: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "hi"]]]
        let streaming: JSONValue = ["model": "fake-model", "stream": true, "messages": [["role": "user", "content": "LINGER"]]]
        for _ in 0..<3 {
            let session = URLSession(configuration: .ephemeral)
            let (_, response) = try await session.data(for: request(harness, path: "chat/completions", body: plain))
            #expect((response as? HTTPURLResponse)?.statusCode == 200)
            session.invalidateAndCancel()
        }
        for _ in 0..<3 {
            let session = URLSession(configuration: .ephemeral)
            let (bytes, _) = try await session.bytes(for: request(harness, path: "chat/completions", body: streaming))
            var done = false
            for try await line in bytes.lines where line == "data: [DONE]" { done = true; break }
            #expect(done)
            session.invalidateAndCancel()   // hang up at once, before the upstream stream ends
        }
        #expect(try await eventually { await harness.gateway.openConnections == 0 })
        let stats = await harness.gateway.stats
        #expect(stats.served == 6)
        #expect(stats.cancelled == 0)
    }

    @Test(arguments: [false, true])
    func completedStreamReleasesTheModelBeforeUpstreamEOF(markerLike: Bool) async throws {
        let harness = try await makeHarness()
        let release = URL(fileURLWithPath: harness.marker.path + ".release")
        defer {
            try? Data().write(to: release)
            Task { await harness.gateway.stop() }
        }
        let prompt = markerLike ? "MARKER_LIKE HOLD_AFTER_DONE" : "HOLD_AFTER_DONE"
        let streaming: JSONValue = ["model": "fake-model", "stream": true,
                                    "messages": [["role": "user", "content": .string(prompt)]]]
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(for: request(harness, path: "chat/completions", body: streaming))
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        var received = Data()
        let end = Data((markerLike ? "data:[DONE]\r\n\r\n" : "data: [DONE]\n\n").utf8)
        for try await byte in bytes {
            received.append(byte)
            if received.suffix(end.count) == end { break }
        }
        let text = String(decoding: received, as: UTF8.self)
        #expect(received.suffix(end.count) == end)
        #expect(text.contains("tok4"))
        if markerLike {
            #expect(text.hasPrefix("data: [DONE] later\n\ndata: [DONE]\ndata: continuation\n\n"))
        }
        let free = try await eventually(.seconds(1)) { await harness.gateway.stats.active == 0 }
        try #require(free, "The model was still reserved after the reply ended")
        let next: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "next"]]]
        let (_, second) = try await session.data(for: request(harness, path: "chat/completions", body: next))
        #expect((second as? HTTPURLResponse)?.statusCode == 200)
        let stats = await harness.gateway.stats
        #expect(stats.served == 2)
        #expect(stats.cancelled == 0)
    }

    @Test(arguments: ["LF_CR", "CRLF_CR", "CR_CRLF", "CR_CR"])
    func streamMayChangeLineEndingsBetweenEvents(_ format: String) async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let body: JSONValue = ["model": "fake-model", "stream": true,
                               "messages": [["role": "user", "content": .string("MIXED_END " + format)]]]
        let (bytes, response) = try await URLSession.shared.data(for: request(harness, path: "chat/completions", body: body))
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        let text = String(decoding: bytes, as: UTF8.self)
            .replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        #expect(text.hasSuffix("data: final-token\n\ndata: [DONE]\n\n"))
        #expect(!text.contains("error"))
        #expect(await harness.gateway.stats.served == 1)
    }

    @Test(.enabled(if: StressGatewayTests.stormEnabled), .timeLimit(.minutes(5)))
    func eventLimitAppliesToOneEventAndReleasesQueueAfterOverflow() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        for overflow in [true, false] {
            let prompt = overflow ? "EVENT_LIMIT PLUS_ONE" : "EVENT_LIMIT"
            let body: JSONValue = ["model": "fake-model", "stream": true,
                                   "messages": [["role": "user", "content": .string(prompt)]]]
            let (data, response) = try await URLSession.shared.data(for: request(harness, path: "chat/completions", body: body))
            #expect((response as? HTTPURLResponse)?.statusCode == 200)
            let end = Data("data: [DONE]\n\n".utf8)
            if overflow {
                try #require(data.count < 4096)
                #expect(String(decoding: data, as: UTF8.self).contains("oversized event"))
                #expect(!data.contains(end))
            } else {
                try #require(data.count > Limits.gatewayBodyBytes)
                #expect(data.suffix(end.count) == end)
                #expect(data[Limits.gatewayBodyBytes - 2 ..< Limits.gatewayBodyBytes] == Data([10, 10]))
            }
            #expect(try await eventually { await harness.gateway.openConnections == 0 })
            #expect(await harness.gateway.stats.served == (overflow ? 0 : 1))
        }
    }

    @Test func incompleteEventStreamCannotBeCountedAsServed() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let body: JSONValue = ["model": "fake-model", "stream": true,
                               "messages": [["role": "user", "content": "CUT_SHORT"]]]
        let (data, response) = try await URLSession.shared.data(for: request(harness, path: "chat/completions", body: body))
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("tok4"))
        #expect(!text.contains("[DONE]"))
        #expect(!text.contains("incomplete-token"))
        let last = try #require(text.split(separator: "\n").last)
        let event = try JSONValue.decode(Data(last.dropFirst("data: ".count).utf8))
        #expect(event["error"]["message"].string?.contains("partial text") == true)
        #expect(await harness.gateway.stats.served == 0)
        #expect(try await eventually { await harness.gateway.openConnections == 0 })
        let next: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "retry"]]]
        let (_, second) = try await URLSession.shared.data(for: request(harness, path: "chat/completions", body: next))
        #expect((second as? HTTPURLResponse)?.statusCode == 200)
        #expect(await harness.gateway.stats.served == 1)
    }

    @Test func streamsServerSentEvents() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let body: JSONValue = ["model": "fake-model", "stream": true, "messages": [["role": "user", "content": "hi"]]]
        let (bytes, response) = try await URLSession.shared.bytes(for: request(harness, path: "chat/completions", body: body))
        #expect((response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Type") == "text/event-stream")
        var tokens: [String] = []
        var done = false
        for try await line in bytes.lines where line.hasPrefix("data:") {
            if line == "data: [DONE]" { done = true; break }
            tokens.append(try JSONValue.decode(Data(line.dropFirst(5).utf8))["choices"][0]["delta"]["content"].string ?? "")
        }
        #expect(tokens == ["tok0 ", "tok1 ", "tok2 ", "tok3 ", "tok4 "])
        #expect(done)
    }

    @Test func rejectsUnknownModelsPathsAndBadBodies() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let unknown: JSONValue = ["model": "gpt-4o", "messages": [["role": "user", "content": "hi"]]]
        let (data, response) = try await URLSession.shared.data(for: request(harness, path: "chat/completions", body: unknown))
        #expect((response as? HTTPURLResponse)?.statusCode == 404)
        #expect(try JSONValue.decode(data)["error"]["code"].string == "model_not_found")
        let (_, path) = try await URLSession.shared.data(for: request(harness, path: "embeddings", body: ["input": "x"]))
        #expect((path as? HTTPURLResponse)?.statusCode == 404)
        let (_, empty) = try await URLSession.shared.data(for: request(harness, path: "chat/completions", body: ["model": "fake-model", "messages": []]))
        #expect((empty as? HTTPURLResponse)?.statusCode == 400)
        var huge = request(harness, path: "chat/completions", body: ["x": "y"])
        huge.httpBody = Data(repeating: 0x20, count: Limits.gatewayBodyBytes + 10)
        let (_, tooLarge) = try await URLSession.shared.data(for: huge)
        #expect((tooLarge as? HTTPURLResponse)?.statusCode == 413)
    }

    @Test func boundedQueueReturns429WhenFull() async throws {
        let harness = try await makeHarness(maxWaiting: 1)
        defer { Task { await harness.gateway.stop() } }
        let slow: JSONValue = ["model": "fake-model", "stream": true, "messages": [["role": "user", "content": "SLOW"]]]
        let first = Task { try await URLSession.shared.bytes(for: request(harness, path: "chat/completions", body: slow)).1 }
        #expect(try await eventually { await harness.gateway.stats.active == 1 })
        let second = Task { try await URLSession.shared.data(for: request(harness, path: "chat/completions", body: slow)) }
        #expect(try await eventually { await harness.gateway.stats.waiting == 1 })
        let (data, third) = try await URLSession.shared.data(for: request(harness, path: "chat/completions", body: slow))
        #expect((third as? HTTPURLResponse)?.statusCode == 429)
        #expect((third as? HTTPURLResponse)?.value(forHTTPHeaderField: "Retry-After") == "2")
        #expect(try JSONValue.decode(data)["error"]["code"].string == "busy")
        first.cancel(); second.cancel()
        await harness.gateway.cancelAll()
    }

    @Test func clientDisconnectStopsGeneration() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let slow: JSONValue = ["model": "fake-model", "stream": true, "messages": [["role": "user", "content": "SLOW"]]]
        let reader = Task {
            let (bytes, _) = try await URLSession.shared.bytes(for: request(harness, path: "chat/completions", body: slow))
            var count = 0
            for try await _ in bytes.lines { count += 1; if count > 4 { break } }
        }
        _ = try? await reader.value
        #expect(try await eventually(.seconds(8)) {
            ((try? String(contentsOf: harness.marker, encoding: .utf8)) ?? "").contains("client-disconnected")
        })
        #expect(await harness.gateway.stats.cancelled >= 1)
    }

    @Test func crashedBackendIsRestartedWithBackoff() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let ok: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "hi"]]]
        _ = try await URLSession.shared.data(for: request(harness, path: "chat/completions", body: ok))
        guard case .ready(_, let firstPID) = await harness.provider.status else { Issue.record("not ready"); return }
        let crash: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "CRASH"]]]
        _ = try? await URLSession.shared.data(for: request(harness, path: "chat/completions", body: crash))
        #expect(try await eventually(.seconds(10)) {
            if case .ready(_, let pid) = await harness.provider.status { return pid != firstPID }
            return false
        })
        let (_, response) = try await URLSession.shared.data(for: request(harness, path: "chat/completions", body: ok))
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        let starts = ((try? String(contentsOf: harness.marker, encoding: .utf8)) ?? "").components(separatedBy: "started").count - 1
        #expect(starts == 2)
    }

    @Test func refusesModelsLargerThanTheMemoryBudget() async throws {
        let folder = temporaryDirectory()
        let provider = LlamaServerProvider(binary: Fixtures.fakeLlama, logDirectory: folder, memoryBudget: 1 << 30)
        let model = InstalledModel(id: ModelCatalog.qwen3_4b.id, name: "Qwen", fileName: "q.gguf", sizeBytes: 1, sha256: "", license: "", sourceURL: "", contextLength: 65_536)
        await #expect(throws: ShadowError.self) { try await provider.ensureRunning(model: model, file: folder.appendingPathComponent("q.gguf")) }
    }
}

@Suite struct GatewayCloseTests {
    /// True when a listener made with these parameters can be reached from this Mac only: the
    /// two settings the gateway's own listener uses (`Gateway.start`), bound to 127.0.0.1 and
    /// accepting local connections only.
    static func isLoopbackOnly(_ parameters: NWParameters) -> Bool {
        guard parameters.acceptLocalOnly, case .hostPort(let host, _)? = parameters.requiredLocalEndpoint else { return false }
        return host == .ipv4(.loopback)
    }

    /// A client that keeps the socket open after the reply must not hold the gateway's
    /// connection task forever: it is released after the close timeout.
    @Test func aClientThatNeverClosesIsReleased() async throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        parameters.acceptLocalOnly = true
        let listener = try NWListener(using: parameters)
        // Checked before the listener starts: a test must not open a port to the network.
        try #require(Self.isLoopbackOnly(listener.parameters), "the test listener must be reachable from this Mac only")
        let queue = DispatchQueue(label: "close-test")
        let served = AsyncStream<Void>.makeStream()
        listener.newConnectionHandler = { connection in
            let http = HTTPConnection(connection: connection, queue: queue)
            Task {
                await http.send(status: 200, contentType: "text/plain", body: Data("ok".utf8))
                await http.finish(timeout: .milliseconds(300))
                served.continuation.yield()
            }
        }
        let ready = AsyncStream<UInt16>.makeStream()
        listener.stateUpdateHandler = { if case .ready = $0 { ready.continuation.yield(listener.port?.rawValue ?? 0) } }
        listener.start(queue: queue)
        var portIterator = ready.stream.makeAsyncIterator()
        let port = try #require(await portIterator.next())
        // Raw socket that reads nothing and never closes.
        let client = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
        client.start(queue: queue)
        let started = ContinuousClock.now
        var iterator = served.stream.makeAsyncIterator()
        _ = await iterator.next()
        #expect(ContinuousClock.now - started < .seconds(3))
        client.cancel()
        listener.cancel()
    }
}

extension GatewayTests {
    /// Measure a second agent immediately after the first receives its final
    /// token. The delayed endpoint holds the connection for another 600 ms.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_BENCH"] == "1"))
    func timeNextAgentAfterMarker() async throws {
        let harness = try await makeHarness(maxWaiting: 12)
        defer { Task { await harness.gateway.stop() } }
        let plain: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "probe"]]]
        let other = try await harness.gateway.token(for: "other")
        let next = request(harness, path: "chat/completions", body: plain, token: other)
        let client = URLSession(configuration: .ephemeral)
        defer { client.invalidateAndCancel() }
        _ = try await client.data(for: next)
        let clock = ContinuousClock()
        for (index, label) in ["hi", "LINGER", "LINGER", "hi", "LINGER", "hi", "hi", "LINGER"].enumerated() {
            let stream: JSONValue = ["model": "fake-model", "stream": true,
                                     "messages": [["role": "user", "content": .string(label)]]]
            let started = clock.now
            let (bytes, _) = try await client.bytes(for: request(harness, path: "chat/completions", body: stream))
            var complete = false
            var tokens = 0
            for try await line in bytes.lines {
                if line == "data: [DONE]" { complete = true; break }
                if line.contains("tok") { tokens += 1 }
            }
            let sent = clock.now
            let (data, response) = try await client.data(for: next)
            let received = clock.now
            try #require(tokens == 5 && complete)
            try #require((response as? HTTPURLResponse)?.statusCode == 200)
            try #require(String(decoding: data, as: UTF8.self).contains("fake reply"))
            print(String(format: "NEXT %@ %d %.3f %.3f", label, index,
                         (sent - started).seconds * 1000, (received - sent).seconds * 1000))
        }
        let idle = try await eventually { await harness.gateway.openConnections == 0 }
        #expect(idle)
        let stats = await harness.gateway.stats
        #expect(stats.cancelled == 0 && stats.served == 17)
    }
}
