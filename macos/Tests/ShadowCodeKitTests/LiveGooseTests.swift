import Foundation
import Testing
@testable import ShadowCodeKit

/// End-to-end with the real goose (`goose-acp` from its official release, in scratch), the
/// real llama-server (Metal) and Qwen3 4B Instruct 2507, through ShadowCode's rooms: a reply,
/// an approved edit, a denied edit, a cancelled turn. The gate for marking goose "Supported".
/// Opt-in: SHADOWCODE_LIVE_GOOSE (the `goose-acp` program), SHADOWCODE_LIVE_LLAMA,
/// SHADOWCODE_LIVE_MODEL (the Qwen3 4B gguf). SHADOWCODE_LIVE_DATA puts data in scratch.
/// HOME is a temporary folder; goose has no keys but the gateway's and never uses the Keychain.
@Suite(.serialized, .enabled(if: LiveGoose.available)) struct LiveGooseTests {
    @Test(.timeLimit(.minutes(30))) func gooseRepliesEditsOnlyWithApprovalAndStops() async throws {
        let live = try await LiveGoose.make()
        let c = live.coordinator
        let clock = ContinuousClock()
        let model = ModelCatalog.qwen3_4b.id
        let program = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_GOOSE"]!)
        let calc = live.project.appendingPathComponent("calc.py")
        try Data("def add(a, b):\n    return a - b\n".utf8).write(to: calc)

        let agentID = newID()
        let checkStart = clock.now
        let check = await c.checkConnection(kind: .goose, executable: program, modelID: model, agentID: agentID)
        print("LIVE-GOOSE check outcome=\(check.outcome) duration=\(clock.now - checkStart) reply=\(check.reply ?? "-") steps=\(check.steps.map { "\($0.name):\($0.passed):\($0.detail)" })")
        try #require(check.outcome == .passed, "\(check.summary)")
        let agent = try await c.connect(kind: .goose, name: "goose", executable: program, modelID: model, agentID: agentID, check: check)
        let workspace = try await c.addWorkspace(name: "Demo", folder: live.project)
        let room = try await c.createRoom(workspaceID: workspace.id, title: "goose live", agentIDs: [agent.id])

        // 1. A reply.
        var started = clock.now
        let question = try #require(try await c.send("In one short sentence, what is 2 + 3? Don't use any tools.", roomID: room.id).first)
        try await LiveGoose.waitTerminal(c, room: room.id, task: question.id)
        let answer = try await c.messages(roomID: room.id).last { $0.sender == .agent(agent.id) }?.body ?? ""
        print("LIVE-GOOSE reply duration=\(clock.now - started) text=\(answer.prefix(300))")
        #expect(answer.contains("5") || answer.lowercased().contains("five"))

        // Network evidence while goose runs: no connection leaves this Mac.
        let pids = LiveGoose.run("/usr/bin/pgrep", ["-f", program.path]).split(separator: "\n").map(String.init)
        if !pids.isEmpty {
            let established = LiveGoose.run("/usr/sbin/lsof", ["-nP", "-a", "-iTCP", "-sTCP:ESTABLISHED", "-p", pids.joined(separator: ",")])
            let remote = established.split(separator: "\n").dropFirst().filter { !$0.contains("127.0.0.1") && !$0.contains("[::1]") && !$0.contains("localhost") }
            let listening = LiveGoose.run("/usr/sbin/lsof", ["-nP", "-a", "-iTCP", "-sTCP:LISTEN", "-p", pids.joined(separator: ",")])
            print("LIVE-GOOSE pids=\(pids) non_loopback_established=\(remote.count)\n\(listening)")
            #expect(remote.isEmpty, "\(remote)")
            let addresses = listening.split(separator: "\n").dropFirst().compactMap { $0.split(separator: " ").dropLast().last.map(String.init) }
            #expect(addresses.allSatisfy { $0.hasPrefix("127.0.0.1:") || $0.hasPrefix("[::1]:") || $0.hasPrefix("localhost:") }, "\(addresses)")
        }

        // 2. An approved edit lands, and not before approval.
        started = clock.now
        let approved = try #require(try await c.send("Fix the bug in calc.py: add() must return a + b. Use your edit tool to change the file.", roomID: room.id).first)
        var card = try await LiveGoose.waitCard(c, room: room.id, task: approved.id)
        while card.kind != .edit {  // Manual Approval mode asks for reads too
            print("LIVE-GOOSE allowing \(card.kind.rawValue) card: \(card.title)")
            try await c.decide(approvalID: card.id, optionID: "allow_once")
            card = try await LiveGoose.waitCard(c, room: room.id, task: approved.id)
        }
        print("LIVE-GOOSE approval duration=\(clock.now - started) title=\(card.title) diffs=\(card.diffs.map { "\($0.path) inside=\($0.insideWorkspace) new=\($0.newText.prefix(80))" }) options=\(card.options.map { "\($0.id):\($0.kind)" })")
        #expect(try String(contentsOf: calc, encoding: .utf8).contains("a - b"), "changed before approval")
        #expect(!card.diffs.isEmpty, "the card shows the change")
        let allow = card.options.first { $0.kind == "allow_once" } ?? card.options.first(where: \.allows)
        try await c.decide(approvalID: card.id, optionID: try #require(allow).id)
        try await LiveGoose.waitTerminal(c, room: room.id, task: approved.id, answering: allow!.id)
        let fixed = try String(contentsOf: calc, encoding: .utf8)
        print("LIVE-GOOSE approved_edit file=\(fixed.debugDescription)")
        #expect(fixed.contains("a + b"))

        // 3. A denied edit leaves the file byte-identical.
        let before = try Data(contentsOf: calc)
        let denied = try #require(try await c.send("Add a function sub(a, b) that returns a - b to calc.py. Use your edit tool.", roomID: room.id).first)
        var second = try await LiveGoose.waitCard(c, room: room.id, task: denied.id)
        while second.kind != .edit {
            print("LIVE-GOOSE allowing \(second.kind.rawValue) card: \(second.title)")
            try await c.decide(approvalID: second.id, optionID: "allow_once")
            second = try await LiveGoose.waitCard(c, room: room.id, task: denied.id)
        }
        let reject = second.options.first { $0.kind == "reject_once" } ?? second.options.first { !$0.allows }
        print("LIVE-GOOSE deny_card title=\(second.title) option=\(reject?.id ?? "-")")
        try await c.decide(approvalID: second.id, optionID: try #require(reject).id)
        try await LiveGoose.waitTerminal(c, room: room.id, task: denied.id, answering: reject!.id)
        let after = try Data(contentsOf: calc)
        print("LIVE-GOOSE denied_edit sha_before=\(FileHash.sha256(data: before)) sha_after=\(FileHash.sha256(data: after))")
        #expect(before == after)

        // 4. Stop after the first words; then it still answers.
        let long = try #require(try await c.send("Count from 1 to 300, one number per line, nothing else. Don't use tools.", roomID: room.id).first)
        let sawText = try await eventually(.seconds(300)) {
            let last = try await c.messages(roomID: room.id).last { $0.sender == .agent(agent.id) && $0.taskID == long.id }
            return !(last?.body.isEmpty ?? true)
        }
        #expect(sawText)
        let stopAt = clock.now
        try await c.stop(taskID: long.id)
        try await LiveGoose.waitTerminal(c, room: room.id, task: long.id)
        let stoppedState = try await c.tasks(roomID: room.id).first { $0.id == long.id }?.state
        print("LIVE-GOOSE cancel state=\(stoppedState?.rawValue ?? "-") after=\(clock.now - stopAt)")
        #expect(clock.now - stopAt < .seconds(15))
        let again = try #require(try await c.send("Reply with exactly: still here", roomID: room.id).first)
        try await LiveGoose.waitTerminal(c, room: room.id, task: again.id)
        let still = try await c.messages(roomID: room.id).last { $0.sender == .agent(agent.id) }?.body ?? ""
        print("LIVE-GOOSE after_cancel reply=\(still.prefix(80))")
        #expect(still.lowercased().contains("still here"))

        // goose kept everything in its profile: nothing in the HOME's ~/.config/goose. Nothing survives quit.
        #expect(!FileManager.default.fileExists(atPath: live.home.appendingPathComponent(".config/goose").path), "goose wrote to ~/.config/goose")
        // goose fetches the models.dev catalog at start-up unless HTTPS is closed to it (D36).
        let fetched = FileManager.default.enumerator(atPath: live.data.path)?.contains { ($0 as? String)?.hasSuffix("models_dev_api.json") == true } ?? false
        print("LIVE-GOOSE models_dev_catalog_fetched=\(fetched)")
        #expect(!fetched, "goose reached models.dev")
        await c.shutdown()
        try await Task.sleep(for: .seconds(1))
        let survivors = LiveGoose.run("/usr/bin/pgrep", ["-f", program.path])
        print("LIVE-GOOSE after_quit survivors=\(survivors.isEmpty ? "none" : survivors)")
        #expect(survivors.isEmpty)
    }
}

enum LiveGoose {
    static var available: Bool {
        let environment = ProcessInfo.processInfo.environment
        return ["SHADOWCODE_LIVE_GOOSE", "SHADOWCODE_LIVE_LLAMA", "SHADOWCODE_LIVE_MODEL"].allSatisfy { environment[$0] != nil }
    }

    struct Setup {
        let coordinator: Coordinator
        let project: URL
        let home: URL
        let data: URL
    }

    static func make() async throws -> Setup {
        let environment = ProcessInfo.processInfo.environment
        let base = URL(fileURLWithPath: environment["SHADOWCODE_LIVE_DATA"] ?? temporaryDirectory().path)
        let root = base.appendingPathComponent("live-goose-\(UUID().uuidString.prefix(6))")
        let project = root.appendingPathComponent("project")
        let home = root.appendingPathComponent("home")
        for folder in [project, home] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(), home: home,
                                          llamaServer: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_LLAMA"]!))
        try await coordinator.bootstrap()
        try await coordinator.importModel(ModelCatalog.qwen3_4b, from: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_MODEL"]!))
        try await coordinator.selectModel(ModelCatalog.qwen3_4b.id)
        return Setup(coordinator: coordinator, project: project, home: home, data: root.appendingPathComponent("data"))
    }

    static func waitTerminal(_ c: Coordinator, room: String, task: String, answering option: String? = nil) async throws {
        let ok = try await eventually(.seconds(900)) {
            if let option, let next = try await c.approvals(roomID: room, pendingOnly: true).first(where: { $0.taskID == task }) {
                print("LIVE-GOOSE extra approval \(next.title) → \(option)")
                try await c.decide(approvalID: next.id, optionID: option)
            }
            return try await c.tasks(roomID: room).first { $0.id == task }?.state.isTerminal == true
        }
        #expect(ok, "task didn't finish")
        let record = try await c.tasks(roomID: room).first { $0.id == task }
        print("LIVE-GOOSE task state=\(record?.state.rawValue ?? "-") turns=\(record?.turnsUsed ?? -1) tokens=\(record?.tokensUsed ?? -1) failure=\(record?.failureReason ?? "-")")
    }

    static func waitCard(_ c: Coordinator, room: String, task: String) async throws -> ApprovalRequest {
        var card: ApprovalRequest?
        _ = try await eventually(.seconds(900)) {
            card = try await c.approvals(roomID: room, pendingOnly: true).first { $0.taskID == task }
            let done = try await c.tasks(roomID: room).first { $0.id == task }?.state.isTerminal == true
            return card != nil || done
        }
        if card == nil {
            let reply = try await c.messages(roomID: room).last?.body ?? ""
            print("LIVE-GOOSE no card; last message: \(reply.prefix(400))")
        }
        return try #require(card, "goose didn't ask before changing the file")
    }

    static func run(_ tool: String, _ arguments: [String]) -> String { LiveOpenClaw.run(tool, arguments) }
}
