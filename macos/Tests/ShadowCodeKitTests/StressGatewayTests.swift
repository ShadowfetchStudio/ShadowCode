import Foundation
import Testing
@testable import ShadowCodeKit

/// Gateway stress tests. The storm (many agents hammering one gateway with plain, streamed,
/// abandoned, lingering and cancelled requests; checks for hangs, leaked connections, stuck
/// queue counters and wrong replies) runs only with SHADOWCODE_STRESS=1, since it takes about
/// 50 s. The model-crash test always runs: it is the regression test for requests that
/// arrived during a restart getting a raw 502 (KNOWN_ISSUES 43).
@Suite(.serialized) struct StressGatewayTests {
    static let stormEnabled = ProcessInfo.processInfo.environment["SHADOWCODE_STRESS"] == "1"

    enum Kind: CaseIterable { case plain, stream, abandon, linger, cancelAgent }

    struct Outcome: Sendable { var ok = 0; var busy = 0; var other: [String] = []; var wrong: [String] = [] }

    @Test(.enabled(if: stormEnabled), .timeLimit(.minutes(5))) func manyAgentsMixedTrafficLeavesNothingBehind() async throws {
        let base = GatewayTests()
        let harness = try await base.makeHarness(maxWaiting: 12)
        defer { Task { await harness.gateway.stop() } }
        let agents = 8, perAgent = 30
        let clients = try await Self.clients(agents, gateway: harness.gateway)
        let started = Date()
        let outcome = await Self.storm(base: base, harness: harness, clients: clients, perAgent: perAgent)
        let elapsed = Date().timeIntervalSince(started)
        // Drain: every connection and queue slot must clear.
        var open = await harness.gateway.openConnections
        let deadline = Date().addingTimeInterval(20)
        while open > 0 && Date() < deadline { try await Task.sleep(for: .milliseconds(100)); open = await harness.gateway.openConnections }
        let stats = await harness.gateway.stats
        print("STRESS elapsed=\(String(format: "%.1f", elapsed))s ok=\(outcome.ok) busy429=\(outcome.busy) other=\(outcome.other.count) wrong=\(outcome.wrong.count) stats=\(stats) open=\(open)")
        for line in Set(outcome.other).prefix(15) { print("STRESS other: \(line)") }
        for line in outcome.wrong.prefix(15) { print("STRESS wrong: \(line)") }
        #expect(outcome.wrong.isEmpty)
        #expect(outcome.other.isEmpty)
        #expect(open == 0)
        #expect(stats.active == 0)
        #expect(stats.waiting == 0)
        #expect(outcome.ok > 0)
        // After the storm, a fresh request must still be served promptly.
        let body: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "after"]]]
        let (_, response) = try await URLSession.shared.data(for: base.request(harness, path: "chat/completions", body: body))
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
    }

    struct Client: Sendable {
        let id: String
        let token: String
    }

    static func clients(_ count: Int, gateway: InferenceGateway) async throws -> [Client] {
        var result = [Client]()
        for index in 0..<count {
            let id = "stress-\(index)"
            result.append(Client(id: id, token: try await gateway.token(for: id)))
        }
        return result
    }

    /// Mixed traffic from every agent: plain, streamed, abandoned mid-stream,
    /// lingering and cancelled requests in random order.
    static func storm(base: GatewayTests, harness: GatewayTests.Harness, clients: [Client],
                      perAgent: Int, repeatable: Bool = false) async -> Outcome {
        await withTaskGroup(of: Outcome.self) { group -> Outcome in
            for (agent, client) in clients.enumerated() {
                let token = client.token
                group.addTask {
                    var result = Outcome()
                    var rng = SystemRandomNumberGenerator()
                    for step in 0..<perAgent {
                        let kind = repeatable ? Kind.allCases[(step + agent) % Kind.allCases.count]
                                              : Kind.allCases.randomElement(using: &rng)!
                        let session = URLSession(configuration: .ephemeral)
                        defer { session.invalidateAndCancel() }
                        do {
                            switch kind {
                            case .plain:
                                let body: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": .string("hi \(agent)-\(step)")]]]
                                let (data, response) = try await session.data(for: base.request(harness, path: "chat/completions", body: body, token: token))
                                let status = (response as? HTTPURLResponse)?.statusCode ?? -1
                                if status == 200 {
                                    let text = try JSONValue.decode(data)["choices"][0]["message"]["content"].string ?? ""
                                    if text.hasPrefix("fake reply") { result.ok += 1 } else { result.wrong.append("plain: \(text)") }
                                } else if status == 429 { result.busy += 1 } else { result.other.append("plain \(status)") }
                            case .stream, .linger, .abandon:
                                let content = kind == .linger ? "LINGER" : (kind == .abandon ? "SLOW" : "hi")
                                let body: JSONValue = ["model": "fake-model", "stream": true, "messages": [["role": "user", "content": .string(content)]]]
                                let (bytes, response) = try await session.bytes(for: base.request(harness, path: "chat/completions", body: body, token: token))
                                let status = (response as? HTTPURLResponse)?.statusCode ?? -1
                                if status == 429 { result.busy += 1; continue }
                                if status != 200 { result.other.append("stream \(status)"); continue }
                                var lines = 0, done = false
                                for try await line in bytes.lines {
                                    if line.hasPrefix("data:") { lines += 1 }
                                    if line == "data: [DONE]" { done = true; break }
                                    if kind == .abandon && lines >= 3 { break } // walk away mid-stream
                                }
                                if kind != .abandon { if done { result.ok += 1 } else { result.wrong.append("\(kind) ended without [DONE] after \(lines) lines") } }
                            case .cancelAgent:
                                await harness.gateway.cancel(agentID: client.id)
                            }
                        } catch {
                            // A cancelled agent's own in-flight request may fail; anything else is noted.
                            result.other.append("\(kind): \(error.localizedDescription)")
                        }
                    }
                    return result
                }
            }
            var total = Outcome()
            for await part in group { total.ok += part.ok; total.busy += part.busy; total.other += part.other; total.wrong += part.wrong }
            return total
        }
    }

    /// While the model restarts after a crash, requests wait in line and then succeed; one
    /// gets 503 with Retry-After only if the restart gives up. Never a raw 502.
    @Test(.timeLimit(.minutes(3))) func modelCrashMidTrafficRecovers() async throws {
        let base = GatewayTests()
        let harness = try await base.makeHarness(maxWaiting: 12)
        defer { Task { await harness.gateway.stop() } }
        let ok: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "warm up"]]]
        _ = try await URLSession.shared.data(for: base.request(harness, path: "chat/completions", body: ok))
        // The burst comes from other agents, so the per-agent line limit (429) doesn't apply.
        var tokens: [String] = []
        for index in 0..<4 { tokens.append(try await harness.gateway.token(for: "burst-\(index)")) }
        let burstTokens = tokens
        @Sendable func send(_ content: String, token: String? = nil) async -> (status: Int, retryAfter: String?) {
            let body: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": .string(content)]]]
            let response = (try? await URLSession.shared.data(for: base.request(harness, path: "chat/completions", body: body, token: token)))?.1 as? HTTPURLResponse
            return (response?.statusCode ?? -1, response?.value(forHTTPHeaderField: "Retry-After"))
        }
        // The request the model dies on, then traffic straight after the crash: a burst that
        // arrives together and a steady trickle.
        let crashedAt = Date()
        let crash = await send("CRASH")
        async let burst = withTaskGroup(of: (status: Int, retryAfter: String?).self) { group in
            for index in 0..<4 { group.addTask { await send("burst \(index)", token: burstTokens[index]) } }
            return await group.reduce(into: []) { $0.append($1) }
        }
        var trickle: [(status: Int, retryAfter: String?)] = []
        var firstOK: Double?
        while Date().timeIntervalSince(crashedAt) < 15 {
            let result = await send("after crash")
            trickle.append(result)
            if result.status == 200 { firstOK = Date().timeIntervalSince(crashedAt); break }
            try await Task.sleep(for: .milliseconds(100))
        }
        let during = await burst + trickle
        print("STRESS crash: request that crashed \(crash.status) Retry-After \(crash.retryAfter ?? "-"); during restart \(during.map(\.status)); first success at \(firstOK.map { String(format: "%.2f", $0) } ?? "never") s")
        #expect(crash.status == 503 && crash.retryAfter != nil, "the request the model died on gets 503 with Retry-After, not 502")
        #expect(during.allSatisfy { $0.status == 200 }, "requests that arrive during a restart wait for it")
        #expect(firstOK != nil)
        #expect(await harness.gateway.openConnections == 0)
        let starts = ((try? String(contentsOf: harness.marker, encoding: .utf8)) ?? "").components(separatedBy: "started").count - 1
        #expect(starts == 2, "one restart, not one per waiting request")
    }

    /// An agent that leaves while its request waits for a restart frees the model slot at once,
    /// not when the restart ends.
    @Test(.timeLimit(.minutes(3))) func aRequestCancelledDuringARestartLeavesAtOnce() async throws {
        let base = GatewayTests()
        let harness = try await base.makeHarness(maxWaiting: 12)
        defer { Task { await harness.gateway.stop() } }
        let ok: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "warm up"]]]
        _ = try await URLSession.shared.data(for: base.request(harness, path: "chat/completions", body: ok))
        try Data().write(to: harness.marker.deletingLastPathComponent().appendingPathComponent("slow-start"))
        // The request the model dies on waits for the restart (3 s here) holding the slot.
        let crash: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "CRASH"]]]
        let waiting = Task { try await URLSession.shared.data(for: base.request(harness, path: "chat/completions", body: crash)) }
        #expect(try await eventually(.seconds(2)) {
            switch await harness.provider.status { case .restarting, .loading: true; default: false }
        }, "the model should be restarting")
        #expect(await harness.gateway.stats.active == 1, "the request should hold the slot")
        waiting.cancel()
        let left = Date()
        #expect(try await eventually(.seconds(2)) {
            let stats = await harness.gateway.stats
            return stats.active == 0 && stats.waiting == 0
        }, "the slot should be free before the restart ends")
        let freedAfter = Date().timeIntervalSince(left)
        let status = await harness.provider.status
        print("STRESS cancel-during-restart: slot freed after \(String(format: "%.2f", freedAfter)) s; provider \(status.label)")
        if case .ready = status { Issue.record("the restart had already ended, so this proved nothing") }
        // The restart still completes and serves the next request.
        let (_, response) = try await URLSession.shared.data(for: base.request(harness, path: "chat/completions", body: ok))
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
    }

    /// When the restart gives up (the model keeps crashing), waiting requests get a bounded
    /// 503 with Retry-After.
    @Test(.timeLimit(.minutes(3))) func aRestartThatGivesUpAnswers503WithRetryAfter() async throws {
        let base = GatewayTests()
        let harness = try await base.makeHarness(maxWaiting: 12)
        defer { Task { await harness.gateway.stop() } }
        let ok: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "warm up"]]]
        _ = try await URLSession.shared.data(for: base.request(harness, path: "chat/completions", body: ok))
        // Every restart crashes again at once (FAKE_LLAMA_CRASH_ON_START in the marker folder).
        try Data().write(to: harness.marker.deletingLastPathComponent().appendingPathComponent("crash-on-start"))
        let crash: JSONValue = ["model": "fake-model", "messages": [["role": "user", "content": "CRASH"]]]
        _ = try? await URLSession.shared.data(for: base.request(harness, path: "chat/completions", body: crash))
        let started = Date()
        let (_, response) = try await URLSession.shared.data(for: base.request(harness, path: "chat/completions", body: ok))
        let http = try #require(response as? HTTPURLResponse)
        print("STRESS gave-up: \(http.statusCode) Retry-After \(http.value(forHTTPHeaderField: "Retry-After") ?? "-") after \(String(format: "%.2f", Date().timeIntervalSince(started))) s")
        #expect(http.statusCode == 503 && http.value(forHTTPHeaderField: "Retry-After") != nil)
        #expect(Date().timeIntervalSince(started) < 20)
        if case .failed = await harness.provider.status {} else { Issue.record("the provider should have given up") }
    }
}
