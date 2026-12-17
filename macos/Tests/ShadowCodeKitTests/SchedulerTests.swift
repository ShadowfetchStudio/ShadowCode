import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct FairQueueTests {
    @Test func theSlotGoesToTheAgentsInTurn() throws {
        var queue = FairQueue(perAgentLimit: 3, totalLimit: 12)
        #expect(try queue.arrive(ModelSlotEntry(agentID: "hermes", modelID: nil)))
        let a = (1...3).map { ModelSlotEntry(agentID: "hermes", modelID: "\($0)") }
        let b = ModelSlotEntry(agentID: "openclaw", modelID: "b1")
        for entry in a { #expect(try !queue.arrive(entry)) }
        #expect(try !queue.arrive(b))
        // Hermes queued three before OpenClaw queued one, yet OpenClaw is served second.
        #expect(queue.waitingInOrder.map(\.modelID) == ["1", "b1", "2", "3"])
        var served: [String?] = []
        while let next = queue.release() { served.append(next.modelID) }
        #expect(served == ["1", "b1", "2", "3"])
        #expect(queue.isIdle)
    }

    @Test func linesAreBoundedPerAgentAndInTotal() throws {
        var queue = FairQueue(perAgentLimit: 2, totalLimit: 3)
        _ = try queue.arrive(ModelSlotEntry(agentID: "a", modelID: nil))
        _ = try queue.arrive(ModelSlotEntry(agentID: "a", modelID: nil))
        _ = try queue.arrive(ModelSlotEntry(agentID: "a", modelID: nil))
        #expect(refusal(&queue, "a") == .agentLineFull(limit: 2))
        _ = try queue.arrive(ModelSlotEntry(agentID: "b", modelID: nil))
        #expect(refusal(&queue, "c") == .queueFull(limit: 3))
    }

    private func refusal(_ queue: inout FairQueue, _ agent: String) -> FairQueue.Refusal? {
        do { _ = try queue.arrive(ModelSlotEntry(agentID: agent, modelID: nil)); return nil } catch { return error }
    }

    @Test func aCancelledWaiterLeavesTheLine() throws {
        var queue = FairQueue()
        _ = try queue.arrive(ModelSlotEntry(agentID: "a", modelID: nil))
        let waiting = ModelSlotEntry(agentID: "b", modelID: nil)
        _ = try queue.arrive(waiting)
        #expect(queue.waitingCount == 1)
        let removed = queue.remove(waiting.id)
        #expect(removed)
        #expect(queue.waitingCount == 0)
        let next = queue.release()
        #expect(next == nil)
    }

    @Test func contextBudgetKeepsRoomForTheReply() {
        #expect(ContextBudget.effective(agentBudget: nil, modelContext: 32_768) == 32_768)
        #expect(ContextBudget.effective(agentBudget: 8_192, modelContext: 32_768) == 8_192)
        #expect(ContextBudget.effective(agentBudget: 65_536, modelContext: 32_768) == 32_768)
        let fits = ContextBudget(budgetTokens: 8_192, promptTokens: 7_000)
        #expect(fits.replyReserve == 1_024 && fits.fits && fits.maxReplyTokens == 1_192)
        #expect(!ContextBudget(budgetTokens: 8_192, promptTokens: 7_500).fits)
    }
}

/// The gateway's scheduler with the fake llama-server: one slot, fair line, budgets, pressure.
@Suite(.serialized) struct SchedulerGatewayTests {
    struct Harness {
        let gateway: InferenceGateway
        let provider: LlamaServerProvider
        let store: Store
        let base: URL
        let folder: URL
        var tokens: [String: String]
    }

    func makeHarness(agents: [String] = ["hermes", "openclaw"]) async throws -> Harness {
        let folder = temporaryDirectory()
        let store = try Store(url: folder.appendingPathComponent("db.sqlite"))
        for name in ["fake-model", "fake-model-2"] {
            try await store.save(InstalledModel(id: name, name: name, fileName: "\(name).gguf", sizeBytes: 1, sha256: "x",
                                                license: "test", sourceURL: "test", contextLength: 4096))
            try Data("x".utf8).write(to: folder.appendingPathComponent("\(name).gguf"))
        }
        try await store.setSetting("local_model_id", "fake-model")
        let provider = LlamaServerProvider(binary: Fixtures.fakeLlama, logDirectory: folder, backoffUnit: .milliseconds(50))
        var configuration = InferenceGateway.Configuration()
        configuration.maxTokensCap = 512
        let gateway = InferenceGateway(provider: provider, store: store, secrets: MemorySecretStore(), modelsDirectory: folder,
                                       configuration: configuration)
        let base = try await gateway.start()
        var tokens: [String: String] = [:]
        for agent in agents { tokens[agent] = try await gateway.token(for: agent) }
        return Harness(gateway: gateway, provider: provider, store: store, base: base, folder: folder, tokens: tokens)
    }

    func request(_ harness: Harness, agent: String, body: JSONValue) -> URLRequest {
        var request = URLRequest(url: harness.base.appendingPathComponent("chat/completions"))
        request.timeoutInterval = 30
        request.httpMethod = "POST"
        request.httpBody = try? body.encoded()
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(harness.tokens[agent] ?? "")", forHTTPHeaderField: "Authorization")
        return request
    }

    func starts(_ harness: Harness, _ model: String) -> Int {
        ((try? String(contentsOf: harness.folder.appendingPathComponent("\(model).gguf.marker"), encoding: .utf8)) ?? "")
            .components(separatedBy: "started").count - 1
    }

    // Read the streaming body until cancellation. Discarding AsyncBytes after
    // headers can close the client and release the slot before its peer queues.
    private func activeStream(_ harness: Harness) -> Task<Void, Error> {
        Task {
            let (bytes, _) = try await URLSession.shared.bytes(for: request(harness, agent: "hermes", body: Self.slow))
            for try await _ in bytes { try Task.checkCancellation() }
        }
    }

    static let slow: JSONValue = ["stream": true, "messages": [["role": "user", "content": "SLOW"]]]
    static let quick: JSONValue = ["messages": [["role": "user", "content": "hi"]]]

    @Test func overlappingAgentsAreQueuedOnOneLoadedModel() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let updates = await harness.gateway.queueUpdates()
        let recorder = Task {
            var maxActive = 0, sawWaitingOpenClaw = false
            for await snapshot in updates {
                maxActive = max(maxActive, snapshot.active == nil ? 0 : 1)
                if snapshot.position(of: "openclaw") == 1 && snapshot.isServing("hermes") { sawWaitingOpenClaw = true }
                if sawWaitingOpenClaw && snapshot.active == nil && snapshot.waiting.isEmpty { break }
            }
            return sawWaitingOpenClaw
        }
        let hermes = activeStream(harness)
        #expect(try await eventually { await harness.gateway.queueSnapshot().isServing("hermes") })
        let openclaw = Task { try await URLSession.shared.data(for: request(harness, agent: "openclaw", body: Self.quick)) }
        #expect(try await eventually { await harness.gateway.queueSnapshot().position(of: "openclaw") == 1 })
        // Stop Hermes once the model is up: a Stop during the load abandons the load
        // (KNOWN_ISSUES 47), and this test is about the line on a loaded model.
        #expect(try await eventually { if case .ready = await harness.provider.status { true } else { false } })
        // Stopping Hermes frees the slot for OpenClaw.
        await harness.gateway.cancel(agentID: "hermes")
        let (data, response) = try await openclaw.value
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        #expect(try JSONValue.decode(data)["choices"][0]["message"]["content"].string?.hasPrefix("fake reply") == true)
        hermes.cancel()
        #expect(try await eventually { await harness.gateway.queueSnapshot() == ModelQueueSnapshot() })
        #expect(await recorder.value)
        #expect(starts(harness, "fake-model") == 1, "the model was loaded more than once")
    }

    @Test func aCancelledWaiterFreesItsPlaceAndTheLineMovesOn() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let hermes = activeStream(harness)
        #expect(try await eventually { await harness.gateway.queueSnapshot().isServing("hermes") })
        let waiting = Task { try await URLSession.shared.data(for: request(harness, agent: "openclaw", body: Self.quick)) }
        #expect(try await eventually { await harness.gateway.queueSnapshot().waiting.count == 1 })
        await harness.gateway.cancel(agentID: "openclaw")
        #expect(try await eventually { await harness.gateway.queueSnapshot().waiting.isEmpty })
        _ = try? await waiting.value
        #expect(await harness.gateway.queueSnapshot().isServing("hermes"))
        hermes.cancel()
        await harness.gateway.cancelAll()
    }

    @Test func aModelSwitchedWhileARequestWaitsIsLoadedOnceTheOldOneIsDone() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let hermes = activeStream(harness)
        #expect(try await eventually { await harness.gateway.queueSnapshot().isServing("hermes") })
        // Hermes holds the slot from before the model has loaded; wait until it is generating
        // (otherwise stopping it below cancels the load itself, which is also correct).
        #expect(try await eventually { await harness.gateway.queueSnapshot().loadingModelID == nil && starts(harness, "fake-model") == 1 })
        // OpenClaw waits for "the selected model"; the user switches models meanwhile.
        let waiting = Task { try await URLSession.shared.data(for: request(harness, agent: "openclaw", body: Self.quick)) }
        #expect(try await eventually { await harness.gateway.queueSnapshot().waiting.count == 1 })
        try await harness.store.setSetting("local_model_id", "fake-model-2")
        #expect(starts(harness, "fake-model-2") == 0, "switching must not load while another request holds the model")
        await harness.gateway.cancel(agentID: "hermes")
        let (_, response) = try await waiting.value
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        if case .ready(let loaded, _) = await harness.provider.status { #expect(loaded == "fake-model-2") } else { Issue.record("not ready") }
        #expect(starts(harness, "fake-model") == 1 && starts(harness, "fake-model-2") == 1,
                "loads: fake-model \(starts(harness, "fake-model")), fake-model-2 \(starts(harness, "fake-model-2"))")
        hermes.cancel()
    }

    @Test func aPromptOverTheAgentsBudgetIsRefusedWithANotice() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let notices = await harness.gateway.notices()
        await harness.gateway.setContextBudget(100, for: "openclaw")
        // The fake counts one token per word: 150 words with 64 tokens kept for the reply.
        let long: JSONValue = ["messages": [["role": "user", "content": .string(Array(repeating: "word", count: 150).joined(separator: " "))]]]
        let (data, response) = try await URLSession.shared.data(for: request(harness, agent: "openclaw", body: long))
        #expect((response as? HTTPURLResponse)?.statusCode == 400)
        #expect(try JSONValue.decode(data)["error"]["code"].string == "context_length_exceeded")
        var iterator = notices.makeAsyncIterator()
        let notice = await iterator.next()
        #expect(notice?.agentID == "openclaw")
        #expect(notice?.kind == .contextTooLarge(promptTokens: 150, budgetTokens: 100))
        #expect(notice?.message.contains("context budget of 100 tokens") == true)
        // Hermes has no budget of its own: the model's context applies, and max_tokens is kept.
        let (ok, okResponse) = try await URLSession.shared.data(for: request(harness, agent: "hermes", body: long))
        #expect((okResponse as? HTTPURLResponse)?.statusCode == 200)
        #expect(try JSONValue.decode(ok)["choices"][0]["message"]["content"].string == "fake reply max_tokens=512")
        // Within a budget, the reply is limited to what is left of it.
        await harness.gateway.setContextBudget(300, for: "openclaw")
        let (clamped, _) = try await URLSession.shared.data(for: request(harness, agent: "openclaw", body: long))
        #expect(try JSONValue.decode(clamped)["choices"][0]["message"]["content"].string == "fake reply max_tokens=150")
        #expect(await harness.gateway.stats.rejectedContext == 1)
    }

    @Test func memoryPressureRefusesNewLoadsButTheLoadedModelKeepsServing() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let notices = await harness.gateway.notices()
        await harness.gateway.setPressure(.warning)
        let (data, response) = try await URLSession.shared.data(for: request(harness, agent: "hermes", body: Self.quick))
        #expect((response as? HTTPURLResponse)?.statusCode == 503)
        #expect(try JSONValue.decode(data)["error"]["code"].string == "memory_pressure")
        var iterator = notices.makeAsyncIterator()
        #expect(await iterator.next()?.kind == .loadRefused(pressure: .warning, modelID: "fake-model"))
        #expect(starts(harness, "fake-model") == 0)
        await harness.gateway.setPressure(.normal)
        let (_, loaded) = try await URLSession.shared.data(for: request(harness, agent: "hermes", body: Self.quick))
        #expect((loaded as? HTTPURLResponse)?.statusCode == 200)
        await harness.gateway.setPressure(.critical)
        let (_, still) = try await URLSession.shared.data(for: request(harness, agent: "openclaw", body: Self.quick))
        #expect((still as? HTTPURLResponse)?.statusCode == 200, "a model already loaded keeps serving under pressure")
        #expect(await harness.gateway.queueSnapshot().pressure == .critical)
        #expect(await harness.gateway.stats.refusedLoads == 1)
    }

    @Test func toolApprovalWaitsForTheDecisionAndIsWithdrawnWhenThePluginGivesUp() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        let asked = AsyncStream<String>.makeStream()
        let gate = AsyncStream<ToolApprovalDecision>.makeStream()
        let withdrawn = AsyncStream<Void>.makeStream()
        await harness.gateway.setToolApprovalHandler { agent, body in
            asked.continuation.yield("\(agent):\(body["tool"].string ?? "")")
            return await withTaskCancellationHandler {
                var iterator = gate.stream.makeAsyncIterator()
                return await iterator.next() ?? .deny("closed")
            } onCancel: { withdrawn.continuation.yield() }
        }
        func approval(_ agent: String) -> URLRequest {
            let root = harness.base.absoluteString.replacingOccurrences(of: "/v1", with: "")
            var request = URLRequest(url: URL(string: root + ToolApprovalRequest.path)!)
            request.httpMethod = "POST"
            request.timeoutInterval = 30
            let body: JSONValue = ["tool": "edit", "params": ["path": "a.txt"]]
            request.httpBody = try? body.encoded()
            request.setValue("Bearer \(harness.tokens[agent] ?? "")", forHTTPHeaderField: "Authorization")
            return request
        }
        let pending = Task { try await URLSession.shared.data(for: approval("openclaw")) }
        var questions = asked.stream.makeAsyncIterator()
        #expect(await questions.next() == "openclaw:edit")
        gate.continuation.yield(.allow)
        let (data, response) = try await pending.value
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        #expect(try JSONValue.decode(data)["decision"].string == "allow")
        // The plugin gives up (its turn was cancelled): the question is withdrawn.
        let abandoned = Task { try await URLSession.shared.data(for: approval("hermes")) }
        #expect(await questions.next() == "hermes:edit")
        abandoned.cancel()
        var withdrawals = withdrawn.stream.makeAsyncIterator()
        let sawWithdrawal: Void? = await withdrawals.next()
        #expect(sawWithdrawal != nil)
    }

    /// KNOWN_ISSUES 47 (Crucible C6): Stop during a model load used to abandon the load even
    /// when another agent waited for the same model, which then loaded it again from the start;
    /// and the provider then reported the load as failed ("didn't start: CancellationError").
    @Test func stopDuringALoadKeepsTheLoadForTheAgentWaitingForTheSameModel() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        try Data().write(to: harness.folder.appendingPathComponent("slow-start"))  // 3 s to come up
        let hermes = Task { try await URLSession.shared.data(for: request(harness, agent: "hermes", body: Self.quick)) }
        #expect(try await eventually { await harness.gateway.queueSnapshot().loadingModelID == "fake-model" })
        let openclaw = Task { try await URLSession.shared.data(for: request(harness, agent: "openclaw", body: Self.quick)) }
        #expect(try await eventually { await harness.gateway.queueSnapshot().position(of: "openclaw") == 1 })
        // Stop Hermes in the middle of the load (the runtime has started and is loading).
        #expect(try await eventually { starts(harness, "fake-model") == 1 })
        await harness.gateway.cancel(agentID: "hermes")
        _ = try? await hermes.value
        #expect(try await eventually { await harness.gateway.queueSnapshot().isServing("openclaw") })
        if case .failed(let reason) = await harness.provider.status { Issue.record("the load was reported as failed: \(reason)") }
        let (data, response) = try await openclaw.value
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
        #expect(try JSONValue.decode(data)["choices"][0]["message"]["content"].string?.hasPrefix("fake reply") == true)
        #expect(starts(harness, "fake-model") == 1, "the model was loaded again for the agent that waited")
    }

    @Test func stopDuringALoadNobodyElseNeedsAbandonsIt() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        try Data().write(to: harness.folder.appendingPathComponent("slow-start"))
        let hermes = Task { try await URLSession.shared.data(for: request(harness, agent: "hermes", body: Self.quick)) }
        #expect(try await eventually { await harness.gateway.queueSnapshot().loadingModelID == "fake-model" })
        #expect(try await eventually { starts(harness, "fake-model") == 1 })
        await harness.gateway.cancel(agentID: "hermes")
        _ = try? await hermes.value
        // Nobody waits for it, so the half-loaded runtime is stopped (its memory goes back),
        // and that is a stop, not a failure.
        #expect(try await eventually { await harness.provider.status == .stopped })
        #expect(try await eventually { await harness.gateway.queueSnapshot() == ModelQueueSnapshot() })
        #expect(try await eventually(.seconds(5)) { await harness.provider.residentBytes() == nil })
    }

    /// A switch to another model during a load: the request for the new model must get the
    /// new model, not the end of the abandoned load (whose waiters get an error instead).
    @Test func switchingModelsDuringALoadServesTheNewModel() async throws {
        let harness = try await makeHarness()
        defer { Task { await harness.gateway.stop() } }
        try Data().write(to: harness.folder.appendingPathComponent("slow-start"))
        func model(_ id: String) -> InstalledModel {
            InstalledModel(id: id, name: id, fileName: "\(id).gguf", sizeBytes: 1, sha256: "x", license: "test", sourceURL: "test", contextLength: 4096)
        }
        let first = Task { try await harness.provider.ensureRunning(model: model("fake-model"), file: harness.folder.appendingPathComponent("fake-model.gguf")) }
        #expect(try await eventually { starts(harness, "fake-model") == 1 })
        let second = try await harness.provider.ensureRunning(model: model("fake-model-2"), file: harness.folder.appendingPathComponent("fake-model-2.gguf"))
        #expect(second.modelAlias == "fake-model-2")
        await #expect(throws: (any Error).self) { try await first.value }
        if case .ready(let loaded, _) = await harness.provider.status { #expect(loaded == "fake-model-2") } else { Issue.record("not ready") }
        #expect(starts(harness, "fake-model-2") == 1)
    }
}

/// The coordinator's side: budgets kept per agent, refusals shown in the agent's room.
@Suite(.serialized) struct SchedulerCoordinatorTests {
    @Test func contextBudgetIsKeptPerAgentAndAppliedAfterARestart() async throws {
        let root = temporaryDirectory()
        let paths = AppPaths(root: root.appendingPathComponent("data"))
        let c = try Coordinator(paths: paths, secrets: MemorySecretStore(), home: root, llamaServer: Fixtures.fakeLlama,
                                adapters: [.hermes: FakeACPAdapter()])
        try await c.bootstrap()
        let agent = AgentRecord(kind: .hermes, name: "Fake", executablePath: Fixtures.fakeAgent.path, modelID: nil, state: .connected,
                                lastCheckAt: nil, lastCheckSummary: "")
        try await c.store.save(agent)
        try await c.setContextBudget(16_384, agentID: agent.id)
        #expect(await c.gateway.contextBudget(for: agent.id) == 16_384)
        await c.shutdown()
        let relaunched = try Coordinator(paths: paths, secrets: MemorySecretStore(), home: root, llamaServer: Fixtures.fakeLlama,
                                         adapters: [.hermes: FakeACPAdapter()])
        try await relaunched.bootstrap()
        #expect(try await relaunched.contextBudget(agentID: agent.id) == 16_384)
        #expect(await relaunched.gateway.contextBudget(for: agent.id) == 16_384)
        try await relaunched.setContextBudget(nil, agentID: agent.id)
        #expect(await relaunched.gateway.contextBudget(for: agent.id) == nil)
        await relaunched.shutdown()
    }

    @Test func aRefusalIsShownInTheRoomTheAgentIsWorkingIn() async throws {
        let root = temporaryDirectory()
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                home: root, llamaServer: Fixtures.fakeLlama, adapters: [.hermes: FakeACPAdapter()])
        try await c.bootstrap()
        defer { Task { await c.shutdown() } }
        let workspace = try await c.addWorkspace(name: "Project", folder: project)
        let agent = AgentRecord(kind: .hermes, name: "Fake", executablePath: Fixtures.fakeAgent.path, modelID: nil, state: .connected,
                                lastCheckAt: nil, lastCheckSummary: "")
        try await c.store.save(agent)
        let room = try await c.createRoom(workspaceID: workspace.id, title: "Room", agentIDs: [agent.id])
        try await c.store.save(InstalledModel(id: "fake-model", name: "Fake Model", fileName: "fake.gguf", sizeBytes: 1, sha256: "x",
                                              license: "test", sourceURL: "test", contextLength: 4096))
        try Data("x".utf8).write(to: c.paths.models.appendingPathComponent("fake.gguf"))
        try await c.selectModel("fake-model")
        try await c.setContextBudget(100, agentID: agent.id)
        // The agent is working (HANG keeps the turn open) and sends a prompt that's too large.
        _ = try await c.send("HANG", roomID: room.id)
        #expect(try await eventually { try await c.tasks(roomID: room.id).first?.state == .running })
        let token = try await c.gateway.token(for: agent.id)
        var request = URLRequest(url: try #require(await c.gateway.baseURL).appendingPathComponent("chat/completions"))
        request.httpMethod = "POST"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let long: JSONValue = ["messages": [["role": "user", "content": .string(Array(repeating: "word", count: 200).joined(separator: " "))]]]
        request.httpBody = try long.encoded()
        let (_, response) = try await URLSession.shared.data(for: request)
        #expect((response as? HTTPURLResponse)?.statusCode == 400)
        #expect(try await eventually {
            try await c.messages(roomID: room.id).contains { $0.contentType == .notice && $0.body.contains("context budget of 100 tokens") }
        })
        #expect(try await c.activityLog().contains { $0.kind == "model" && $0.text.contains("context budget") })
        await c.stopAll()
    }
}
