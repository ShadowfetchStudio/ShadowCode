import Foundation
import Testing
@testable import ShadowCodeKit

/// End-to-end with the real Hermes Agent, the real llama-server (Metal) and the real model.
/// Runs only when SHADOWCODE_LIVE_HERMES, SHADOWCODE_LIVE_LLAMA and SHADOWCODE_LIVE_MODEL
/// point at them; everything else (data, HOME, Hermes profile) is a fresh temporary folder.
/// No cloud service is involved.
@Suite(.serialized, .enabled(if: LiveEnvironment.available)) struct LiveHermesTests {
    @Test(.timeLimit(.minutes(15))) func hermesAnswersInARoomAndAnApprovedEditLands() async throws {
        let environment = ProcessInfo.processInfo.environment
        let root = URL(fileURLWithPath: environment["SHADOWCODE_LIVE_DATA"] ?? temporaryDirectory().path)
            .appendingPathComponent("live-\(UUID().uuidString.prefix(6))")
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try Data("# Demo project\n".utf8).write(to: project.appendingPathComponent("README.md"))
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_LLAMA"]!))
        try await coordinator.bootstrap()
        let clock = ContinuousClock()

        let importStart = clock.now
        try await coordinator.importModel(ModelCatalog.qwen3_4b, from: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_MODEL"]!))
        print("LIVE import_model_s=\((clock.now - importStart))")

        let hermes = URL(fileURLWithPath: environment["SHADOWCODE_LIVE_HERMES"]!)
        let agentID = newID()
        let checkStart = clock.now
        let check = await coordinator.checkConnection(kind: .hermes, executable: hermes, modelID: ModelCatalog.qwen3_4b.id, agentID: agentID)
        print("LIVE check outcome=\(check.outcome) duration=\(clock.now - checkStart) reply=\(check.reply ?? "-") steps=\(check.steps.map { "\($0.name):\($0.passed)" })")
        try #require(check.outcome == .passed, "\(check.summary)")
        let agent = try await coordinator.connect(kind: .hermes, name: "Hermes", executable: hermes, modelID: ModelCatalog.qwen3_4b.id,
                                                  agentID: agentID, check: check)
        let workspace = try await coordinator.addWorkspace(name: "Demo", folder: project)
        let room = try await coordinator.createRoom(workspaceID: workspace.id, title: "Live check", agentIDs: [agent.id])

        let replyStart = clock.now
        let task = try #require(try await coordinator.send("In one short sentence, what is 2 + 3? Don't use tools.", roomID: room.id).first)
        #expect(try await eventually(.seconds(600)) {
            try await coordinator.tasks(roomID: room.id).first { $0.id == task.id }?.state.isTerminal == true
        })
        let finished = try #require(try await coordinator.tasks(roomID: room.id).first { $0.id == task.id })
        let reply = try await coordinator.messages(roomID: room.id).last { $0.sender == .agent(agent.id) }?.body ?? ""
        print("LIVE reply state=\(finished.state) duration=\(clock.now - replyStart) tokens=\(finished.tokensUsed) text=\(reply.prefix(200))")
        #expect(finished.state == .succeeded)
        #expect(reply.contains("5") || reply.lowercased().contains("five"))

        let editStart = clock.now
        let edit = try #require(try await coordinator.send("Create a file named hello.txt in the project folder containing exactly the text: approved by ShadowCode", roomID: room.id).first)
        #expect(try await eventually(.seconds(600)) {
            let pending = try await coordinator.approvals(pendingOnly: true)
            let state = try await coordinator.tasks(roomID: room.id).first { $0.id == edit.id }?.state
            return !pending.isEmpty || state?.isTerminal == true
        })
        let card = try #require(try await coordinator.approvals(pendingOnly: true).first, "Hermes didn't ask before writing")
        print("LIVE approval title=\(card.title) kind=\(card.kind) diffs=\(card.diffs.map { "\($0.path) inside=\($0.insideWorkspace)" }) options=\(card.options.map(\.kind))")
        #expect(!FileManager.default.fileExists(atPath: project.appendingPathComponent("hello.txt").path), "written before approval")
        let allow = try #require(card.options.first { $0.kind == "allow_once" })
        try await coordinator.decide(approvalID: card.id, optionID: allow.id)
        #expect(try await eventually(.seconds(600)) {
            try await coordinator.tasks(roomID: room.id).first { $0.id == edit.id }?.state.isTerminal == true
        })
        let written = try? String(contentsOf: project.appendingPathComponent("hello.txt"), encoding: .utf8)
        print("LIVE edit duration=\(clock.now - editStart) file=\(written ?? "<missing>")")
        #expect(written?.contains("approved by ShadowCode") == true)
        print("LIVE model_footprint_bytes=\(await coordinator.modelFootprint() ?? -1) gateway=\(await coordinator.gatewayStats())")
        await coordinator.shutdown()
    }
}

enum LiveEnvironment {
    static var available: Bool {
        let environment = ProcessInfo.processInfo.environment
        return ["SHADOWCODE_LIVE_HERMES", "SHADOWCODE_LIVE_LLAMA", "SHADOWCODE_LIVE_MODEL"].allSatisfy { environment[$0] != nil }
    }
}
