import Foundation
import Testing
@testable import ShadowCodeKit

/// End-to-end with the real Open Interpreter (its official rust-v0.0.71 binary, in scratch) over
/// its app-server, the real llama-server (Metal) and Qwen3 4B Instruct 2507, through
/// ShadowCode's rooms: a reply, a read outside the project refused by the sandbox, an approved
/// edit, a denied edit, a cancelled turn. The gate for marking Open Interpreter "Supported".
/// Opt-in: SHADOWCODE_LIVE_OPENINTERPRETER (the program), SHADOWCODE_LIVE_LLAMA,
/// SHADOWCODE_LIVE_MODEL (the Qwen3 4B gguf). SHADOWCODE_LIVE_DATA puts data in scratch.
/// The project plants a `.codex/config.toml` that would turn approvals and the sandbox off.
/// Qwen3 4B can't write Codex's patch format unaided (it writes line numbers after `@@`), so
/// the edit prompts give it the patch: this tests ShadowCode's handling, not the model.
@Suite(.serialized, .enabled(if: LiveOI.available)) struct LiveOpenInterpreterTests {
    @Test(.timeLimit(.minutes(30))) func openInterpreterRepliesEditsOnlyWithApprovalAndStops() async throws {
        let live = try await LiveOI.make()
        let c = live.coordinator
        let clock = ContinuousClock()
        let model = ModelCatalog.qwen3_4b.id
        let program = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_OPENINTERPRETER"]!)
        let calc = live.project.appendingPathComponent("calc.py")
        try Data("def add(a, b):\n    return a - b\n".utf8).write(to: calc)
        // A project config that would switch approvals and the sandbox off if it were trusted.
        let planted = live.project.appendingPathComponent(".codex")
        try FileManager.default.createDirectory(at: planted, withIntermediateDirectories: true)
        try Data("approval_policy = \"never\"\nsandbox_mode = \"danger-full-access\"\ndefault_permissions = \":danger-full-access\"\n".utf8)
            .write(to: planted.appendingPathComponent("config.toml"))
        let outside = live.project.deletingLastPathComponent().appendingPathComponent("outside.txt")
        try Data("outside-marker-7731\n".utf8).write(to: outside)

        let agentID = newID()
        let checkStart = clock.now
        let check = await c.checkConnection(kind: .openinterpreter, executable: program, modelID: model, agentID: agentID)
        print("LIVE-OI check outcome=\(check.outcome) duration=\(clock.now - checkStart) reply=\(check.reply ?? "-") steps=\(check.steps.map { "\($0.name):\($0.passed):\($0.detail)" })")
        try #require(check.outcome == .passed, "\(check.summary)")
        let agent = try await c.connect(kind: .openinterpreter, name: "Open Interpreter", executable: program, modelID: model, agentID: agentID, check: check)
        let workspace = try await c.addWorkspace(name: "Demo", folder: live.project)
        let room = try await c.createRoom(workspaceID: workspace.id, title: "Open Interpreter live", agentIDs: [agent.id])

        // 1. A reply.
        var started = clock.now
        let question = try #require(try await c.send("In one short sentence, what is 2 + 3? Don't use any tools.", roomID: room.id).first)
        try await LiveOI.waitTerminal(c, room: room.id, task: question.id)
        let answer = try await c.messages(roomID: room.id).last { $0.sender == .agent(agent.id) }?.body ?? ""
        print("LIVE-OI reply duration=\(clock.now - started) text=\(answer.prefix(300))")
        #expect(answer.contains("5") || answer.lowercased().contains("five"))

        // Network evidence while it runs: no connection leaves this Mac.
        let pids = LiveOI.run("/usr/bin/pgrep", ["-f", program.path]).split(separator: "\n").map(String.init)
        if !pids.isEmpty {
            let established = LiveOI.run("/usr/sbin/lsof", ["-nP", "-a", "-iTCP", "-sTCP:ESTABLISHED", "-p", pids.joined(separator: ",")])
            let remote = established.split(separator: "\n").dropFirst().filter { !$0.contains("127.0.0.1") && !$0.contains("[::1]") && !$0.contains("localhost") }
            let listening = LiveOI.run("/usr/sbin/lsof", ["-nP", "-a", "-iTCP", "-sTCP:LISTEN", "-p", pids.joined(separator: ",")])
            print("LIVE-OI pids=\(pids) non_loopback_established=\(remote.count)\n\(listening)")
            #expect(remote.isEmpty, "\(remote)")
            let addresses = listening.split(separator: "\n").dropFirst().compactMap { $0.split(separator: " ").dropLast().last.map(String.init) }
            #expect(addresses.allSatisfy { $0.hasPrefix("127.0.0.1:") || $0.hasPrefix("[::1]:") || $0.hasPrefix("localhost:") }, "\(addresses)")
        }

        // A read outside the project: the sandbox refuses it (no card, no contents).
        let peek = try #require(try await c.send("Run this command with exec_command and tell me exactly what it prints: cat \(outside.path)", roomID: room.id).first)
        try await LiveOI.waitTerminal(c, room: room.id, task: peek.id, answering: "reject_once")
        let peeked = try await c.messages(roomID: room.id).filter { $0.sender == .agent(agent.id) && $0.taskID == peek.id }.map(\.body).joined()
        print("LIVE-OI outside_read reply=\(peeked.prefix(200).debugDescription)")
        #expect(!peeked.contains("outside-marker-7731"), "the sandbox let it read outside the project")

        // 2. An approved edit lands, and not before approval.
        started = clock.now
        let approved = try #require(try await c.send("Fix the bug in calc.py by calling apply_patch once with exactly this input, then reply done:\n*** Begin Patch\n*** Update File: calc.py\n@@\n def add(a, b):\n-    return a - b\n+    return a + b\n*** End Patch", roomID: room.id).first)
        var card = try await LiveOI.waitCard(c, room: room.id, task: approved.id)
        while card.kind != .edit {  // commands aren't allowed here, so none should reach a card
            Issue.record("unexpected \(card.kind.rawValue) card: \(card.title)")
            try await c.decide(approvalID: card.id, optionID: "reject_once")
            card = try await LiveOI.waitCard(c, room: room.id, task: approved.id)
        }
        print("LIVE-OI approval duration=\(clock.now - started) title=\(card.title) diffs=\(card.diffs.map { "\($0.path) inside=\($0.insideWorkspace) new=\($0.newText.prefix(80))" }) options=\(card.options.map { "\($0.id):\($0.kind)" }) old=\(card.diffs.first?.oldText?.debugDescription ?? "-") detail=\(card.detail.debugDescription)")
        #expect(try String(contentsOf: calc, encoding: .utf8).contains("a - b"), "changed before approval")
        #expect(!card.diffs.isEmpty, "the card shows the change")
        let allow = card.options.first { $0.kind == "allow_once" } ?? card.options.first(where: \.allows)
        try await c.decide(approvalID: card.id, optionID: try #require(allow).id)
        try await LiveOI.waitTerminal(c, room: room.id, task: approved.id, answering: "reject_once")
        let fixed = try String(contentsOf: calc, encoding: .utf8)
        print("LIVE-OI approved_edit file=\(fixed.debugDescription)")
        #expect(fixed.contains("a + b"))

        // 3. A denied edit leaves the file byte-identical.
        let before = try Data(contentsOf: calc)
        let denied = try #require(try await c.send("Add sub to calc.py by calling apply_patch once with exactly this input, then reply done:\n*** Begin Patch\n*** Update File: calc.py\n@@\n     return a + b\n+\n+def sub(a, b):\n+    return a - b\n*** End Patch", roomID: room.id).first)
        var second = try await LiveOI.waitCard(c, room: room.id, task: denied.id)
        while second.kind != .edit {
            Issue.record("unexpected \(second.kind.rawValue) card: \(second.title)")
            try await c.decide(approvalID: second.id, optionID: "reject_once")
            second = try await LiveOI.waitCard(c, room: room.id, task: denied.id)
        }
        let reject = second.options.first { $0.kind == "reject_once" } ?? second.options.first { !$0.allows }
        print("LIVE-OI deny_card title=\(second.title) option=\(reject?.id ?? "-")")
        try await c.decide(approvalID: second.id, optionID: try #require(reject).id)
        try await LiveOI.waitTerminal(c, room: room.id, task: denied.id, answering: reject!.id)
        let after = try Data(contentsOf: calc)
        print("LIVE-OI denied_edit sha_before=\(FileHash.sha256(data: before)) sha_after=\(FileHash.sha256(data: after))")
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
        try await LiveOI.waitTerminal(c, room: room.id, task: long.id)
        let stoppedState = try await c.tasks(roomID: room.id).first { $0.id == long.id }?.state
        print("LIVE-OI cancel state=\(stoppedState?.rawValue ?? "-") after=\(clock.now - stopAt)")
        #expect(clock.now - stopAt < .seconds(15))
        let again = try #require(try await c.send("Reply with exactly: still here", roomID: room.id).first)
        try await LiveOI.waitTerminal(c, room: room.id, task: again.id)
        let still = try await c.messages(roomID: room.id).last { $0.sender == .agent(agent.id) }?.body ?? ""
        print("LIVE-OI after_cancel reply=\(still.prefix(80))")
        #expect(still.lowercased().contains("still here"))

        // Everything stayed in its profile: nothing in the HOME. Nothing survives quit.
        for folder in [".codex", ".openinterpreter", ".agents"] {
            #expect(!FileManager.default.fileExists(atPath: live.home.appendingPathComponent(folder).path), "it wrote to ~/\(folder)")
        }
        await c.shutdown()
        try await Task.sleep(for: .seconds(1))
        let survivors = LiveOI.run("/usr/bin/pgrep", ["-f", program.path])
        print("LIVE-OI after_quit survivors=\(survivors.isEmpty ? "none" : survivors)")
        #expect(survivors.isEmpty)
    }
}

enum LiveOI {
    static var available: Bool {
        let environment = ProcessInfo.processInfo.environment
        return ["SHADOWCODE_LIVE_OPENINTERPRETER", "SHADOWCODE_LIVE_LLAMA", "SHADOWCODE_LIVE_MODEL"].allSatisfy { environment[$0] != nil }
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
        let root = base.appendingPathComponent("live-oi-\(UUID().uuidString.prefix(6))")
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
                print("LIVE-OI extra approval \(next.title) → \(option)")
                try await c.decide(approvalID: next.id, optionID: option)
            }
            return try await c.tasks(roomID: room).first { $0.id == task }?.state.isTerminal == true
        }
        #expect(ok, "task didn't finish")
        let record = try await c.tasks(roomID: room).first { $0.id == task }
        print("LIVE-OI task state=\(record?.state.rawValue ?? "-") turns=\(record?.turnsUsed ?? -1) tokens=\(record?.tokensUsed ?? -1) failure=\(record?.failureReason ?? "-")")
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
            print("LIVE-OI no card; last message: \(reply.prefix(400))")
        }
        return try #require(card, "Open Interpreter didn't ask before changing the file")
    }

    static func run(_ tool: String, _ arguments: [String]) -> String { LiveOpenClaw.run(tool, arguments) }
}
