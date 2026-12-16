import Foundation
import Testing
@testable import ShadowCodeKit

/// The gateway's one model slot with the real llama-server and Qwen3 4B: an agent stopped
/// while the model loads (KNOWN_ISSUES 47), and several agents sharing the slot.
/// Opt-in: SHADOWCODE_LIVE_LLAMA (llama-server) and SHADOWCODE_LIVE_MODEL (the Qwen3 4B gguf,
/// used where it is through a link, never copied). Loads the model: run under model.lock.
@Suite(.serialized, .enabled(if: LiveScheduler.available)) struct LiveSchedulerTests {
    @Test(.timeLimit(.minutes(10))) func stoppingTheAgentThatStartedALoadKeepsItForTheNextAgent() async throws {
        let live = try await LiveScheduler.make(agents: ["hermes", "openclaw"])
        defer { Task { await live.gateway.stop(); await live.provider.stop() } }
        let statuses = await live.provider.statusUpdates()
        let recorder = Task {
            var loads = 0, failures: [String] = []
            for await status in statuses {
                if case .loading = status { loads += 1 }
                if case .failed(let reason) = status { failures.append(reason) }
                if case .ready = status { break }
            }
            return (loads, failures)
        }
        let hermes = Task { try await URLSession.shared.data(for: live.request(agent: "hermes", "Say hello.")) }
        #expect(try await eventually(.seconds(30)) { await live.gateway.queueSnapshot().loadingModelID == ModelCatalog.qwen3_4b.id })
        let openclaw = Task { try await URLSession.shared.data(for: live.request(agent: "openclaw", "Reply with the single word: ready")) }
        #expect(try await eventually(.seconds(30)) { await live.gateway.queueSnapshot().position(of: "openclaw") == 1 })
        let stoppedAt = Date()
        await live.gateway.cancel(agentID: "hermes")
        _ = try? await hermes.value
        let (data, response) = try await openclaw.value
        let (loads, failures) = await recorder.value
        let reply = try JSONValue.decode(data)["choices"][0]["message"]["content"].string ?? ""
        print("LIVE-SCHED stop during load: openclaw \((response as? HTTPURLResponse)?.statusCode ?? -1) after \(String(format: "%.1f", Date().timeIntervalSince(stoppedAt))) s, loads \(loads), failures \(failures), reply \(reply.prefix(80).debugDescription)")
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        #expect(!reply.isEmpty)
        #expect(loads == 1, "the model was loaded \(loads) times")
        #expect(failures.isEmpty)
    }

    @Test(.timeLimit(.minutes(10))) func threeAgentsShareTheSlotAndEachGetsItsOwnAnswer() async throws {
        let live = try await LiveScheduler.make(agents: ["a", "b", "c"])
        defer { Task { await live.gateway.stop(); await live.provider.stop() } }
        let started = Date()
        let replies = try await withThrowingTaskGroup(of: (String, Int, String).self) { group in
            for (agent, word) in [("a", "apple"), ("b", "banana"), ("c", "cherry")] {
                group.addTask {
                    let (data, response) = try await URLSession.shared.data(for: live.request(agent: agent, "Reply with exactly one word: \(word)"))
                    return (word, (response as? HTTPURLResponse)?.statusCode ?? -1, try JSONValue.decode(data)["choices"][0]["message"]["content"].string ?? "")
                }
            }
            return try await group.reduce(into: []) { $0.append($1) }
        }
        print("LIVE-SCHED three agents in \(String(format: "%.1f", Date().timeIntervalSince(started))) s: \(replies.map { "\($0.0)→\($0.1) \($0.2.prefix(40).debugDescription)" })")
        for (word, status, text) in replies {
            #expect(status == 200)
            #expect(text.lowercased().contains(word), "\(word): \(text)")
        }
        let stats = await live.gateway.stats
        #expect(stats.active == 0 && stats.waiting == 0)
    }
}

enum LiveScheduler {
    static var available: Bool {
        let environment = ProcessInfo.processInfo.environment
        return environment["SHADOWCODE_LIVE_LLAMA"] != nil && environment["SHADOWCODE_LIVE_MODEL"] != nil
    }

    struct Setup: Sendable {
        let gateway: InferenceGateway
        let provider: LlamaServerProvider
        let base: URL
        let tokens: [String: String]

        func request(agent: String, _ text: String) -> URLRequest {
            var request = URLRequest(url: base.appendingPathComponent("chat/completions"))
            request.timeoutInterval = 300
            request.httpMethod = "POST"
            let body: JSONValue = ["messages": [["role": "user", "content": .string(text)]], "max_tokens": 32, "temperature": 0]
            request.httpBody = try? body.encoded()
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("Bearer \(tokens[agent] ?? "")", forHTTPHeaderField: "Authorization")
            return request
        }
    }

    static func make(agents: [String]) async throws -> Setup {
        let environment = ProcessInfo.processInfo.environment
        let base = URL(fileURLWithPath: environment["SHADOWCODE_LIVE_DATA"] ?? temporaryDirectory().path)
        let folder = base.appendingPathComponent("live-scheduler-\(UUID().uuidString.prefix(6))")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let model = ModelCatalog.qwen3_4b
        // A link to the model where it is, as importing does.
        try FileManager.default.createSymbolicLink(at: folder.appendingPathComponent(model.fileName),
                                                   withDestinationURL: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_MODEL"]!))
        let store = try Store(url: folder.appendingPathComponent("db.sqlite"))
        try await store.save(InstalledModel(id: model.id, name: model.name, fileName: model.fileName, sizeBytes: model.sizeBytes, sha256: model.sha256,
                                            license: model.license, sourceURL: model.downloadURL.absoluteString, contextLength: 8_192))
        try await store.setSetting("local_model_id", model.id)
        let provider = LlamaServerProvider(binary: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_LLAMA"]!), logDirectory: folder)
        let gateway = InferenceGateway(provider: provider, store: store, secrets: MemorySecretStore(), modelsDirectory: folder)
        let url = try await gateway.start()
        var tokens: [String: String] = [:]
        for agent in agents { tokens[agent] = try await gateway.token(for: agent) }
        return Setup(gateway: gateway, provider: provider, base: url, tokens: tokens)
    }
}
