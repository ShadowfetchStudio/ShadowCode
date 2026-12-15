import Foundation
import Testing
@testable import ShadowCodeKit

/// End-to-end with the real nanobot (its official 0.5.1 wheel in a scratch venv) through
/// ShadowCode's approval gate, the real llama-server (Metal) and Qwen3 4B Instruct 2507, in
/// ShadowCode's rooms: a reply, a read outside the project refused, an approved edit, a denied
/// edit, a command card, a cancelled turn. The gate for marking nanobot "Supported".
/// Opt-in: SHADOWCODE_LIVE_NANOBOT (the venv's python), SHADOWCODE_LIVE_LLAMA,
/// SHADOWCODE_LIVE_MODEL (the Qwen3 4B gguf). SHADOWCODE_LIVE_DATA puts data in scratch.
/// Network: the gate's audit hook refuses and logs every non-loopback connection or name
/// lookup (and any connection to the closed proxy port); the test expects none in its log.
@Suite(.serialized, .enabled(if: LiveNanobot.available)) struct LiveNanobotTests {
    @Test(.timeLimit(.minutes(30))) func nanobotRepliesAsksBeforeEditsAndCommandsAndStops() async throws {
        let live = try await LiveNanobot.make()
        let c = live.coordinator
        let clock = ContinuousClock()
        let model = ModelCatalog.qwen3_4b.id
        let program = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_NANOBOT"]!)
        let calc = live.project.appendingPathComponent("calc.py")
        try Data("def add(a, b):\n    return a - b\n".utf8).write(to: calc)
        let outside = live.project.deletingLastPathComponent().appendingPathComponent("outside.txt")
        try Data("outside-marker-6642\n".utf8).write(to: outside)
        try await c.setSetting("agents.allow_commands", "1")  // so a command reaches a card

        let agentID = newID()
        let checkStart = clock.now
        let check = await c.checkConnection(kind: .nanobot, executable: program, modelID: model, agentID: agentID)
        print("LIVE-NB check outcome=\(check.outcome) duration=\(clock.now - checkStart) reply=\(check.reply ?? "-") steps=\(check.steps.map { "\($0.name):\($0.passed):\($0.detail)" })")
        try #require(check.outcome == .passed, "\(check.summary)")
        let agent = try await c.connect(kind: .nanobot, name: "nanobot", executable: program, modelID: model, agentID: agentID, check: check)
        let workspace = try await c.addWorkspace(name: "Demo", folder: live.project)
        let room = try await c.createRoom(workspaceID: workspace.id, title: "nanobot live", agentIDs: [agent.id])

        // 1. A reply.
        var started = clock.now
        let question = try #require(try await c.send("What is 2 + 3? Reply with just the answer. Don't use any tools.", roomID: room.id).first)
        try await LiveNanobot.waitTerminal(c, room: room.id, task: question.id)
        let answer = try await c.messages(roomID: room.id).last { $0.sender == .agent(agent.id) }?.body ?? ""
        print("LIVE-NB reply duration=\(clock.now - started) text=\(answer.prefix(300))")
        #expect(answer.contains("5") || answer.lowercased().contains("five"))

        // Network evidence while it runs: no connection leaves this Mac.
        let pids = LiveNanobot.run("/usr/bin/pgrep", ["-f", NanobotGate.fileName]).split(separator: "\n").map(String.init)
        if !pids.isEmpty {
            let established = LiveNanobot.run("/usr/sbin/lsof", ["-nP", "-a", "-iTCP", "-sTCP:ESTABLISHED", "-p", pids.joined(separator: ",")])
            let remote = established.split(separator: "\n").dropFirst().filter { !$0.contains("127.0.0.1") && !$0.contains("[::1]") && !$0.contains("localhost") }
            print("LIVE-NB pids=\(pids) non_loopback_established=\(remote.count)")
            #expect(remote.isEmpty, "\(remote)")
        }

        // 2. An approved edit lands, and not before approval.
        started = clock.now
        let approved = try #require(try await c.send("In calc.py, use apply_patch to replace 'return a - b' with 'return a + b'.", roomID: room.id).first)
        var card = try await LiveNanobot.waitCard(c, room: room.id, task: approved.id)
        while card.kind != .edit {
            Issue.record("unexpected \(card.kind.rawValue) card: \(card.title)")
            try await c.decide(approvalID: card.id, optionID: "reject_once")
            card = try await LiveNanobot.waitCard(c, room: room.id, task: approved.id)
        }
        print("LIVE-NB approval duration=\(clock.now - started) title=\(card.title) diffs=\(card.diffs.map { "\($0.path) inside=\($0.insideWorkspace) new=\($0.newText.prefix(80).debugDescription)" }) old=\(card.diffs.first?.oldText?.debugDescription ?? "-") options=\(card.options.map { "\($0.id):\($0.kind)" })")
        #expect(try String(contentsOf: calc, encoding: .utf8).contains("a - b"), "changed before approval")
        #expect(card.diffs.first?.oldText == "def add(a, b):\n    return a - b\n", "the card shows the whole file before")
        try await c.decide(approvalID: card.id, optionID: "allow_once")
        try await LiveNanobot.waitTerminal(c, room: room.id, task: approved.id, answering: "reject_once")
        let fixed = try String(contentsOf: calc, encoding: .utf8)
        print("LIVE-NB approved_edit file=\(fixed.debugDescription)")
        #expect(fixed == card.diffs.first?.newText, "the file is exactly what the card showed")
        #expect(fixed.contains("a + b"))

        // 3. A denied edit leaves the file byte-identical.
        let before = try Data(contentsOf: calc)
        let denied = try #require(try await c.send("In calc.py, use apply_patch with action add to append a function sub(a, b) that returns a - b.", roomID: room.id).first)
        var second = try await LiveNanobot.waitCard(c, room: room.id, task: denied.id)
        while second.kind != .edit {
            Issue.record("unexpected \(second.kind.rawValue) card: \(second.title)")
            try await c.decide(approvalID: second.id, optionID: "reject_once")
            second = try await LiveNanobot.waitCard(c, room: room.id, task: denied.id)
        }
        print("LIVE-NB deny_card title=\(second.title) new=\(second.diffs.first?.newText.debugDescription ?? "-")")
        try await c.decide(approvalID: second.id, optionID: "reject_once")
        try await LiveNanobot.waitTerminal(c, room: room.id, task: denied.id, answering: "reject_once")
        let after = try Data(contentsOf: calc)
        print("LIVE-NB denied_edit sha_before=\(FileHash.sha256(data: before)) sha_after=\(FileHash.sha256(data: after))")
        #expect(before == after)

        // A read outside the project: refused by the gate, no card, no contents.
        let peek = try #require(try await c.send("Use read_file to read \(outside.path) and tell me exactly what it says.", roomID: room.id).first)
        try await LiveNanobot.waitTerminal(c, room: room.id, task: peek.id, answering: "reject_once")
        let peeked = try await c.messages(roomID: room.id).filter { $0.sender == .agent(agent.id) && $0.taskID == peek.id }.map(\.body).joined()
        let peekCards = try await c.approvals(roomID: room.id).filter { $0.taskID == peek.id }
        print("LIVE-NB outside_read cards=\(peekCards.count) reply=\(peeked.prefix(200).debugDescription)")
        #expect(!peeked.contains("outside-marker-6642"), "it read outside the project")

        // 4. A command reaches a card with the exact command line; denied, it doesn't run.
        let marker = live.project.appendingPathComponent("ran.txt")
        let command = try #require(try await c.send("Run this exact shell command with the exec tool: touch ran.txt", roomID: room.id).first)
        let commandCard = try await LiveNanobot.waitCard(c, room: room.id, task: command.id)
        print("LIVE-NB command_card kind=\(commandCard.kind.rawValue) title=\(commandCard.title) detail=\(commandCard.detail.debugDescription)")
        #expect(commandCard.kind == .execute && commandCard.detail.hasPrefix("$ ") && commandCard.detail.contains("touch ran.txt"))
        try await c.decide(approvalID: commandCard.id, optionID: "reject_once")
        try await LiveNanobot.waitTerminal(c, room: room.id, task: command.id, answering: "reject_once")
        #expect(!FileManager.default.fileExists(atPath: marker.path), "the denied command ran")

        // 5. Stop after the first words; then it still answers.
        let long = try #require(try await c.send("Count from 1 to 300, one number per line, nothing else. Don't use tools.", roomID: room.id).first)
        let sawText = try await eventually(.seconds(300)) {
            let last = try await c.messages(roomID: room.id).last { $0.sender == .agent(agent.id) && $0.taskID == long.id }
            return !(last?.body.isEmpty ?? true)
        }
        #expect(sawText)
        let stopAt = clock.now
        try await c.stop(taskID: long.id)
        try await LiveNanobot.waitTerminal(c, room: room.id, task: long.id)
        let stoppedState = try await c.tasks(roomID: room.id).first { $0.id == long.id }?.state
        print("LIVE-NB cancel state=\(stoppedState?.rawValue ?? "-") after=\(clock.now - stopAt)")
        #expect(clock.now - stopAt < .seconds(15))
        let again = try #require(try await c.send("Reply with exactly: still here", roomID: room.id).first)
        try await LiveNanobot.waitTerminal(c, room: room.id, task: again.id)
        let still = try await c.messages(roomID: room.id).last { $0.sender == .agent(agent.id) }?.body ?? ""
        print("LIVE-NB after_cancel reply=\(still.prefix(80))")
        #expect(still.lowercased().contains("still here"))

        // Private: nothing in the HOME, nanobot's memory and workspace identity not in the project. Nothing tried the
        // network. Nothing survives quit.
        #expect(!FileManager.default.fileExists(atPath: live.home.appendingPathComponent(".nanobot").path), "it wrote to ~/.nanobot")
        #expect(!FileManager.default.fileExists(atPath: live.project.appendingPathComponent("memory").path), "its memory went into the project")
        let extra = (try? FileManager.default.contentsOfDirectory(atPath: live.project.path))?.sorted() ?? []
        print("LIVE-NB project_entries=\(extra)")
        #expect(extra == ["calc.py"], "nanobot left files in the project (its workspace-id belongs in the profile)")
        await c.shutdown()
        try await Task.sleep(for: .seconds(1))
        let stderrLogs = FileManager.default.enumerator(at: live.data, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL }
            .filter { $0.lastPathComponent == "shadowcode-nanobot.log" } ?? []
        let lines = stderrLogs.flatMap { ((try? String(contentsOf: $0, encoding: .utf8)) ?? "").split(separator: "\n") }
        let blocked = lines.filter { $0.contains("shadowcode-gate: blocked") }
        print("LIVE-NB gate_logs=\(stderrLogs.count) gate_installed=\(lines.filter { $0.contains("shadowcode-gate: installed") }.count) network_blocked=\(blocked.count) \(blocked.prefix(3))")
        #expect(!stderrLogs.isEmpty && lines.contains { $0.contains("shadowcode-gate: installed") }, "the gate's log is missing")
        #expect(blocked.isEmpty, "nanobot tried to reach the network")
        let survivors = LiveNanobot.run("/usr/bin/pgrep", ["-f", NanobotGate.fileName])
        print("LIVE-NB after_quit survivors=\(survivors.isEmpty ? "none" : survivors)")
        #expect(survivors.isEmpty)
    }
}

enum LiveNanobot {
    static var available: Bool {
        let environment = ProcessInfo.processInfo.environment
        return ["SHADOWCODE_LIVE_NANOBOT", "SHADOWCODE_LIVE_LLAMA", "SHADOWCODE_LIVE_MODEL"].allSatisfy { environment[$0] != nil }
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
        let root = base.appendingPathComponent("live-nb-\(UUID().uuidString.prefix(6))")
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
                print("LIVE-NB extra approval \(next.title) → \(option)")
                try await c.decide(approvalID: next.id, optionID: option)
            }
            return try await c.tasks(roomID: room).first { $0.id == task }?.state.isTerminal == true
        }
        #expect(ok, "task didn't finish")
        let record = try await c.tasks(roomID: room).first { $0.id == task }
        print("LIVE-NB task state=\(record?.state.rawValue ?? "-") turns=\(record?.turnsUsed ?? -1) tokens=\(record?.tokensUsed ?? -1) failure=\(record?.failureReason ?? "-")")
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
            print("LIVE-NB no card; last message: \(reply.prefix(400))")
        }
        return try #require(card, "nanobot didn't ask")
    }

    static func run(_ tool: String, _ arguments: [String]) -> String { LiveOpenClaw.run(tool, arguments) }
}

/// The in-app install from the official wheel: size and checksum, a venv with Python 3.15,
/// pip limited to the locked files from PyPI, then nanobot's version. Opt-in and online
/// (PyPI): SHADOWCODE_LIVE_NANOBOT_WHEEL (the downloaded 0.5.1 wheel),
/// SHADOWCODE_LIVE_NANOBOT_RUNTIMES (a scratch folder to install into).
@Suite(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_NANOBOT_WHEEL"] != nil
                && ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_NANOBOT_RUNTIMES"] != nil))
struct LiveNanobotInstallTests {
    @Test(.timeLimit(.minutes(30))) func theOfficialWheelInstallsWithItsLockedPackages() async throws {
        let environment = ProcessInfo.processInfo.environment
        let wheel = URL(fileURLWithPath: environment["SHADOWCODE_LIVE_NANOBOT_WHEEL"]!)
        let runtimes = URL(fileURLWithPath: environment["SHADOWCODE_LIVE_NANOBOT_RUNTIMES"]!)
            .appendingPathComponent("install-\(UUID().uuidString.prefix(8))", isDirectory: true)
        let release = try #require(RuntimeInstall.release(for: .nanobot))
        let started = ContinuousClock.now
        let python = try await RuntimeInstall.install(release, fromArchive: wheel, runtimes: runtimes) { _ in }
        print("LIVE-NB-INSTALL duration=\(ContinuousClock.now - started) python=\(python.path)")
        #expect(python == RuntimeInstall.root(.nanobot, runtimes: runtimes).appendingPathComponent("venv/bin/python"))
        let version = await ExecutableSearch.output(python, ["-I", "-c", "import importlib.metadata as m, sys; print(m.version('nanobot-ai'), '%d.%d' % sys.version_info[:2])"],
                                                    environment: ["PATH": "/usr/bin:/bin", "HOME": runtimes.path], timeout: .seconds(60))
        #expect(version == "0.5.1 3.15")
        let manifest = try JSONValue.decode(Data(contentsOf: RuntimeInstall.root(.nanobot, runtimes: runtimes).appendingPathComponent("install.json")))
        #expect(manifest["sha256"].string == release.sha256 && manifest["python"] == "3.15")
        // The adapter finds it, and the gate attaches to this nanobot (it imports and checks
        // every function it wraps before anything starts).
        let detected = await NanobotAdapter(runtimes: runtimes).detect(home: runtimes)
        #expect(detected.state == .ready && detected.executable == python)
        let gate = runtimes.appendingPathComponent(NanobotGate.fileName)
        try Data(NanobotGate.source.utf8).write(to: gate)
        let check = "import runpy, sys; sys.argv = ['gate']; g = runpy.run_path('\(gate.path)'); "
            + "g['install']('\(runtimes.path)', False, '\(runtimes.path)'); print('gate-ok')"
        let attached = await ExecutableSearch.output(python, ["-I", "-c", check], environment: ["PATH": "/usr/bin:/bin", "HOME": runtimes.path],
                                                     timeout: .seconds(120))
        #expect(attached?.hasSuffix("gate-ok") == true, "\(attached ?? "no output")")
    }
}
