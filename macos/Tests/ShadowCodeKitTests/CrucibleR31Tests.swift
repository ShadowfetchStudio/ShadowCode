import Foundation
import Network
import Testing
@testable import ShadowCodeKit

/// Project Crucible R31 fail-first regression tests (SC31-01 through SC31-03).
@Suite(.serialized) struct CrucibleR31Tests {
    // MARK: SC31-01: InferenceGateway non-streaming upstream response must enforce Limits.gatewayBodyBytes

    private actor FixedUpstreamProvider: InferenceProvider {
        let endpoint: UpstreamEndpoint
        init(endpoint: UpstreamEndpoint) { self.endpoint = endpoint }
        var status: ProviderStatus { .ready(modelID: "test-model", pid: 0) }
        var loadedModelID: String? { "test-model" }
        func ensureRunning(model: InstalledModel, file: URL) async throws -> UpstreamEndpoint { endpoint }
        func promptTokens(_ request: JSONValue) async -> Int? { nil }
        func noteActivity() {}
        func statusUpdates() -> AsyncStream<ProviderStatus> { AsyncStream { $0.finish() } }
        func stop() async {}
    }

    @Test func gatewayRejectsOversizedNonStreamingUpstreamResponse() async throws {
        let queue = DispatchQueue(label: "shadowcode.r31.oversized-upstream")
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        parameters.acceptLocalOnly = true
        let listener = try NWListener(using: parameters)
        let payload = Data(repeating: UInt8(ascii: "x"), count: Limits.gatewayBodyBytes + 64)
        let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
            let once = OnceFlag()
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if once.take() { continuation.resume(returning: listener.port?.rawValue ?? 0) }
                case .failed(let error):
                    if once.take() { continuation.resume(throwing: error) }
                default: break
                }
            }
            listener.newConnectionHandler = { connection in
                let http = HTTPConnection(connection: connection, queue: queue)
                Task {
                    _ = try? await http.readRequest(bodyLimit: Limits.gatewayBodyBytes)
                    await http.send(status: 200, contentType: "application/json", body: payload)
                    await http.finish()
                }
            }
            listener.start(queue: queue)
        }
        defer { listener.cancel() }

        let dir = temporaryDirectory("r31-gateway")
        let store = try Store(url: dir.appendingPathComponent("library.sqlite"))
        let model = InstalledModel(
            id: "test-model", name: "Test Model", fileName: "test.gguf",
            sizeBytes: 1024, sha256: "0", license: "test", sourceURL: "test",
            contextLength: 4096, installedAt: .now
        )
        try await store.save(model)
        try await store.setSetting("local_model_id", model.id)

        let endpoint = UpstreamEndpoint(
            baseURL: URL(string: "http://127.0.0.1:\(port)")!,
            apiKey: "upstream-secret",
            modelAlias: "test-model"
        )
        let gateway = InferenceGateway(
            provider: FixedUpstreamProvider(endpoint: endpoint),
            store: store,
            secrets: MemorySecretStore(),
            modelsDirectory: dir
        )
        let baseURL = try await gateway.start()
        defer { Task { await gateway.stop() } }

        let token = try await gateway.token(for: "agent-1")
        var request = URLRequest(url: baseURL.appendingPathComponent("chat/completions"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONValue.object([
            "model": .string(model.id),
            "stream": false,
            "messages": [["role": "user", "content": "hi"]],
        ]).encoded()

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = try #require((response as? HTTPURLResponse)?.statusCode)
        #expect(status == 502, "Expected 502 for oversized upstream response, got \(status) with \(data.count) bytes")
        let json = try JSONValue.decode(data)
        #expect(json["error"]["message"].string?.contains("oversized") == true)
    }

    // MARK: SC31-02: MCPClient.listTools() must terminate on repeated or empty nextCursor

    private final class RequestCounter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        func increment() -> Int { lock.withLock { count += 1; return count } }
        var value: Int { lock.withLock { count } }
    }

    @Test func mcpListToolsStopsOnRepeatedCursor() async throws {
        let queue = DispatchQueue(label: "shadowcode.r31.mcp-cursor")
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        parameters.acceptLocalOnly = true
        let listener = try NWListener(using: parameters)
        let counter = RequestCounter()
        let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
            let once = OnceFlag()
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if once.take() { continuation.resume(returning: listener.port?.rawValue ?? 0) }
                case .failed(let error):
                    if once.take() { continuation.resume(throwing: error) }
                default: break
                }
            }
            listener.newConnectionHandler = { connection in
                let http = HTTPConnection(connection: connection, queue: queue)
                Task {
                    defer { Task { await http.finish() } }
                    guard let req = try? await http.readRequest(bodyLimit: 65_536),
                          let body = try? JSONValue.decode(req.body) else { return }
                    let seen = counter.increment()
                    let id = body["id"]
                    if seen > 5 {
                        // Break out of an infinite pagination loop so the test fails promptly instead of hanging.
                        let err: JSONValue = ["jsonrpc": "2.0", "id": id, "error": ["code": -32000, "message": "infinite pagination loop detected"]]
                        await http.sendJSON(status: 200, err)
                        return
                    }
                    let reply: JSONValue = [
                        "jsonrpc": "2.0",
                        "id": id,
                        "result": [
                            "tools": [],
                            "nextCursor": "stuck-cursor",
                        ],
                    ]
                    await http.sendJSON(status: 200, reply)
                }
            }
            listener.start(queue: queue)
        }
        defer { listener.cancel() }

        let client = MCPClient(url: URL(string: "http://127.0.0.1:\(port)/mcp")!, token: "test-token")
        let tools = try await client.listTools()
        #expect(tools.isEmpty)
        #expect(counter.value == 2, "Expected listTools() to stop once stuck-cursor repeats, saw \(counter.value) requests")
    }

    // MARK: SC31-03: JSONObjectEdit.setting must coalesce duplicate keys without corrupting or crashing

    @Test func jsonObjectEditCoalescesDuplicateKeys() throws {
        // Absent key passed twice must be appended once with the last value.
        let added = try #require(JSONObjectEdit.setting(
            [("max_tokens", .number(10)), ("max_tokens", .number(20))],
            in: Data(#"{"model":"m"}"#.utf8)
        ))
        let addedText = String(decoding: added, as: UTF8.self)
        #expect(addedText == #"{"model":"m","max_tokens":20}"#)

        // Existing key passed twice (equal/longer replacement) must not corrupt JSON.
        let replaced = try #require(JSONObjectEdit.setting(
            [("model", .string("ab")), ("model", .string("cd"))],
            in: Data(#"{"model":"x"}"#.utf8)
        ))
        let replacedText = String(decoding: replaced, as: UTF8.self)
        #expect(replacedText == #"{"model":"cd"}"#)

        // Existing key passed twice (shrinking replacement) must not crash with out-of-bounds.
        let shrunk = try #require(JSONObjectEdit.setting(
            [("model", .string("a")), ("model", .string("b"))],
            in: Data(#"{"model":"very-long-model-name"}"#.utf8)
        ))
        let shrunkText = String(decoding: shrunk, as: UTF8.self)
        #expect(shrunkText == #"{"model":"b"}"#)
    }
}
