import Foundation
import Testing
@testable import ShadowCodeKit

/// End-to-end with the real OpenClaw (set up from the owner's offline archive), the real
/// llama-server (Metal) and the owner's Muse Glimmer model, referenced where it is.
/// Opt-in: SHADOWCODE_LIVE_OPENCLAW_ARCHIVE, SHADOWCODE_LIVE_LLAMA, SHADOWCODE_LIVE_GLIMMER
/// (and SHADOWCODE_LIVE_HERMES for the shared-room test). SHADOWCODE_LIVE_DATA puts the data
/// in a scratch folder (the OpenClaw runtime is set up once there and reused). HOME is a
/// temporary folder; no cloud service is involved.
@Suite(.serialized, .enabled(if: LiveOpenClaw.available)) struct LiveOpenClawTests {
    @Test(.timeLimit(.minutes(30))) func openClawRepliesAndEditsOnlyWithApproval() async throws {
        let live = try await LiveOpenClaw.make("openclaw")
        let c = live.coordinator
        let clock = ContinuousClock()
        let project = live.project
        try Data("def add(a, b):\n    return a - b\n".utf8).write(to: project.appendingPathComponent("calc.py"))

        let detection = await c.detect(.openclaw)
        print("LIVE detect state=\(detection.state) launcher=\(detection.executable?.path ?? "-") version=\(detection.version ?? "-") notes=\(detection.notes)")
        let launcher = try #require(detection.executable)
        let agentID = newID()
        let checkStart = clock.now
        let check = await c.checkConnection(kind: .openclaw, executable: launcher, modelID: LiveOpenClaw.model.id, agentID: agentID)
        print("LIVE check outcome=\(check.outcome) duration=\(clock.now - checkStart) reply=\(check.reply ?? "-") steps=\(check.steps.map { "\($0.name):\($0.passed):\($0.detail)" })")
        try #require(check.outcome == .passed, "\(check.summary)")
        let agent = try await c.connect(kind: .openclaw, name: "OpenClaw", executable: launcher, modelID: LiveOpenClaw.model.id,
                                        agentID: agentID, check: check)
        let workspace = try await c.addWorkspace(name: "Demo", folder: project)
        let room = try await c.createRoom(workspaceID: workspace.id, title: "OpenClaw live", agentIDs: [agent.id])

        // 1. A reply.
        let replyStart = clock.now
        let question = try #require(try await c.send("In one short sentence, what is 2 + 3? Don't use any tools.", roomID: room.id).first)
        try await LiveOpenClaw.waitTerminal(c, room: room.id, task: question.id)
        let answer = try await c.messages(roomID: room.id).last { $0.sender == .agent(agent.id) }?.body ?? ""
        print("LIVE reply duration=\(clock.now - replyStart) text=\(answer.prefix(300))")
        #expect(answer.contains("5") || answer.lowercased().contains("five"))

        // Security evidence while OpenClaw runs: every listening socket of its process tree is loopback.
        let pids = await OpenClawRuntime.shared.processIDs(c.paths.agentProfile(agent.id))
        let listening = LiveOpenClaw.run("/usr/sbin/lsof", ["-nP", "-a", "-iTCP", "-sTCP:LISTEN", "-p", pids.map(String.init).joined(separator: ",")])
        print("LIVE lsof_listen\n\(listening)")
        let addresses = listening.split(separator: "\n").dropFirst().compactMap { $0.split(separator: " ").dropLast().last.map(String.init) }
        #expect(!addresses.isEmpty)
        #expect(addresses.allSatisfy { $0.hasPrefix("127.0.0.1:") || $0.hasPrefix("[::1]:") }, "non-loopback listener: \(addresses)")
        let established = LiveOpenClaw.run("/usr/sbin/lsof", ["-nP", "-a", "-iTCP", "-sTCP:ESTABLISHED", "-p", pids.map(String.init).joined(separator: ",")])
        let remote = established.split(separator: "\n").dropFirst().filter { !$0.contains("127.0.0.1") && !$0.contains("[::1]") }
        print("LIVE lsof_established non_loopback=\(remote.count)")
        #expect(remote.isEmpty)

        // 2. An approved edit lands, and not before approval.
        let calc = project.appendingPathComponent("calc.py")
        let approved = try #require(try await c.send("Fix the bug in calc.py: add() must return a + b. Use your edit tool to change the file.", roomID: room.id).first)
        let card = try await LiveOpenClaw.waitCard(c, room: room.id, task: approved.id)
        print("LIVE approval title=\(card.title) diffs=\(card.diffs.map { "\($0.path) inside=\($0.insideWorkspace) new=\($0.newText.prefix(80))" }) options=\(card.options.map(\.id))")
        #expect(try String(contentsOf: calc, encoding: .utf8).contains("a - b"), "changed before approval")
        try await c.decide(approvalID: card.id, optionID: "allow_once")
        try await LiveOpenClaw.waitTerminal(c, room: room.id, task: approved.id, answering: "allow_once")
        let fixed = try String(contentsOf: calc, encoding: .utf8)
        print("LIVE approved_edit file=\(fixed.debugDescription)")
        #expect(fixed.contains("a + b"))

        // 3. A denied edit leaves the file byte-identical.
        let before = try Data(contentsOf: calc)
        let denied = try #require(try await c.send("Add a function sub(a, b) that returns a - b to calc.py. Use your edit tool.", roomID: room.id).first)
        let second = try await LiveOpenClaw.waitCard(c, room: room.id, task: denied.id)
        print("LIVE deny_card title=\(second.title)")
        try await c.decide(approvalID: second.id, optionID: "reject_once")
        try await LiveOpenClaw.waitTerminal(c, room: room.id, task: denied.id, answering: "reject_once")
        let after = try Data(contentsOf: calc)
        print("LIVE denied_edit sha_before=\(FileHash.sha256(data: before)) sha_after=\(FileHash.sha256(data: after))")
        #expect(before == after)

        // Quit: the Gateway, the bridge and everything they started are gone.
        let tree = await OpenClawRuntime.shared.processIDs(c.paths.agentProfile(agent.id))
        await c.shutdown()
        try await Task.sleep(for: .seconds(1))
        let survivors = tree.filter { kill($0, 0) == 0 }
        print("LIVE after_quit openclaw_tree=\(tree) survivors=\(survivors)")
        #expect(survivors.isEmpty)
    }

    /// Hermes and OpenClaw in one room on the same model: overlapping requests are queued on
    /// one llama-server, never loaded twice.
    @Test(.timeLimit(.minutes(40)), .enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_HERMES"] != nil))
    func hermesAndOpenClawShareOneLoadedModel() async throws {
        let live = try await LiveOpenClaw.make("shared")
        let c = live.coordinator
        let clock = ContinuousClock()
        let model = LiveOpenClaw.model.id
        let hermesPath = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_HERMES"]!)
        let launcher = try #require(await c.detect(.openclaw).executable)
        var agents: [AgentRecord] = []
        for (kind, name, executable) in [(AgentKind.hermes, "Hermes", hermesPath), (.openclaw, "OpenClaw", launcher)] {
            let id = newID()
            let check = await c.checkConnection(kind: kind, executable: executable, modelID: model, agentID: id)
            print("LIVE check \(name) outcome=\(check.outcome) reply=\(check.reply ?? "-")")
            try #require(check.outcome == .passed, "\(name): \(check.summary)")
            agents.append(try await c.connect(kind: kind, name: name, executable: executable, modelID: model, agentID: id, check: check))
        }
        let workspace = try await c.addWorkspace(name: "Shared", folder: live.project)
        let room = try await c.createRoom(workspaceID: workspace.id, title: "Both agents", agentIDs: agents.map(\.id))

        // Record the slot: most waiting at once, who held it, how many llama-servers ran.
        let updates = await c.gateway.queueUpdates()
        let recorder = Task { () -> (maxWaiting: Int, holders: [String], waitedBehind: Bool) in
            var maxWaiting = 0, holders: [String] = [], waitedBehind = false
            for await snapshot in updates {
                maxWaiting = max(maxWaiting, snapshot.waiting.count)
                if let holder = snapshot.active?.agentID, holders.last != holder { holders.append(holder) }
                if snapshot.active != nil && snapshot.waiting.contains(where: { $0.agentID != snapshot.active?.agentID }) { waitedBehind = true }
                if Task.isCancelled { break }
            }
            return (maxWaiting, holders, waitedBehind)
        }
        let streams = await c.events()
        let firstText = Task { () -> [String: ContinuousClock.Instant] in
            var seen: [String: ContinuousClock.Instant] = [:]
            for await event in streams {
                if case .streaming(_, let messageID, let body) = event, !body.isEmpty, seen[messageID] == nil { seen[messageID] = clock.now }
                if Task.isCancelled { break }
            }
            return seen
        }
        let swapBefore = LiveOpenClaw.run("/usr/sbin/sysctl", ["-n", "vm.swapusage"])
        let sent = clock.now
        // One message to both agents: their requests overlap.
        let tasks = try await c.send("Both of you: in one short sentence, name one prime number greater than 10. Don't use tools.", roomID: room.id)
        #expect(tasks.count == 2)
        var serverPIDs: Set<Int32> = []
        var peak: ResourceSnapshot?
        let deadline = clock.now + .seconds(1_500)
        while clock.now < deadline {
            if case .ready(_, let pid) = await c.modelStatus() { serverPIDs.insert(pid) }
            let snapshot = await c.resourceSnapshot()
            if (snapshot.modelBytes ?? 0) + snapshot.agentBytes > (peak.map { ($0.modelBytes ?? 0) + $0.agentBytes } ?? 0) { peak = snapshot }
            let states = try await c.tasks(roomID: room.id).filter { task in tasks.contains { $0.id == task.id } }.map(\.state)
            if states.allSatisfy(\.isTerminal) { break }
            try await Task.sleep(for: .seconds(1))
        }
        let total = clock.now - sent
        let llamaCount = LiveOpenClaw.run("/usr/bin/pgrep", ["-x", "llama-server"]).split(separator: "\n").count
        recorder.cancel(); firstText.cancel()
        let queue = await recorder.value
        let firsts = await firstText.value
        let messages = try await c.messages(roomID: room.id)
        for agent in agents {
            let reply = messages.last { $0.sender == .agent(agent.id) }
            let ttft = reply.flatMap { firsts[$0.id] }.map { $0 - sent }
            print("LIVE shared reply agent=\(agent.name) ttft=\(ttft.map { "\($0)" } ?? "-") text=\((reply?.body ?? "").prefix(160).debugDescription)")
        }
        let final = await c.resourceSnapshot()
        let swapAfter = LiveOpenClaw.run("/usr/sbin/sysctl", ["-n", "vm.swapusage"])
        print("LIVE shared total=\(total) queue_max_waiting=\(queue.maxWaiting) holders=\(queue.holders) waited_behind=\(queue.waitedBehind) llama_server_pids=\(serverPIDs) llama_processes_now=\(llamaCount)")
        print("LIVE shared memory peak model=\(peak?.modelBytes ?? -1) agents=\(peak?.agentBytes ?? -1) agent_processes=\(peak?.agentProcesses ?? -1) app=\(peak?.appBytes ?? -1) available=\(peak?.availableBytes ?? -1) total=\(peak?.totalBytes ?? -1)")
        print("LIVE shared generation=\(final.generation.map { "\($0.tokensPerSecond) tok/s current=\($0.isCurrent) average=\($0.isAverageSinceLoad)" } ?? "-")")
        print("LIVE shared swap_before=\(swapBefore) swap_after=\(swapAfter) gateway=\(await c.gatewayStats())")
        #expect(serverPIDs.count == 1, "the model was loaded more than once")
        #expect(llamaCount <= 1)
        #expect(queue.waitedBehind, "the two agents' requests never overlapped in the queue")
        let states = try await c.tasks(roomID: room.id).filter { task in tasks.contains { $0.id == task.id } }.map(\.state)
        #expect(states.allSatisfy { $0 == .succeeded }, "\(states)")
        await c.shutdown()
    }
}

enum LiveOpenClaw {
    static var available: Bool {
        let environment = ProcessInfo.processInfo.environment
        return ["SHADOWCODE_LIVE_OPENCLAW_ARCHIVE", "SHADOWCODE_LIVE_LLAMA", "SHADOWCODE_LIVE_GLIMMER"].allSatisfy { environment[$0] != nil }
    }

    /// Muse Glimmer by default; Qwen3 4B when SHADOWCODE_LIVE_GLIMMER names that file instead
    /// (a quicker plumbing run).
    static var model: CatalogModel {
        let file = (ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_GLIMMER"] ?? "") as NSString
        return ModelCatalog.all.first { $0.fileName == file.lastPathComponent } ?? ModelCatalog.museGlimmer30B
    }

    struct Setup {
        let coordinator: Coordinator
        let project: URL
    }

    /// A fresh data folder whose Runtimes link to one OpenClaw set up from the archive (set up
    /// on the first run, with the checksums verified), with Muse Glimmer imported by reference.
    static func make(_ name: String) async throws -> Setup {
        let environment = ProcessInfo.processInfo.environment
        let base = URL(fileURLWithPath: environment["SHADOWCODE_LIVE_DATA"] ?? temporaryDirectory().path)
        let root = base.appendingPathComponent("live-\(name)-\(UUID().uuidString.prefix(6))")
        let project = root.appendingPathComponent("project")
        let home = root.appendingPathComponent("home")
        for folder in [project, home] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let shared = base.appendingPathComponent("openclaw-runtimes")
        let paths = AppPaths(root: root.appendingPathComponent("data"))
        try paths.prepare()
        if await OpenClawInstall.managedInstallation(OpenClawInstall.managedRoot(shared)) == nil {
            let clock = ContinuousClock(), started = clock.now
            let installed = try await OpenClawInstall.setUp(from: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_OPENCLAW_ARCHIVE"]!),
                                                            runtimes: shared) { step in
                if case .verifying(_, let fraction) = step, fraction < 1 { return }
                print("LIVE setup \(step)")
            }
            print("LIVE setup done version=\(installed.version ?? "-") node=\(installed.nodeVersion) duration=\(clock.now - started)")
        }
        try FileManager.default.createSymbolicLink(at: paths.runtimes, withDestinationURL: shared)
        let coordinator = try Coordinator(paths: paths, secrets: MemorySecretStore(), home: home,
                                          llamaServer: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_LLAMA"]!))
        try await coordinator.bootstrap()
        try await coordinator.importModel(model, from: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_GLIMMER"]!))
        try await coordinator.selectModel(LiveOpenClaw.model.id)
        return Setup(coordinator: coordinator, project: project)
    }

    static func waitTerminal(_ c: Coordinator, room: String, task: String, answering option: String? = nil) async throws {
        let ok = try await eventually(.seconds(900)) {
            // Later approvals in the same task (a model may retry): answer them the same way.
            if let option, let next = try await c.approvals(roomID: room, pendingOnly: true).first(where: { $0.taskID == task }) {
                print("LIVE extra approval \(next.title) → \(option)")
                try await c.decide(approvalID: next.id, optionID: option)
            }
            return try await c.tasks(roomID: room).first { $0.id == task }?.state.isTerminal == true
        }
        #expect(ok, "task didn't finish")
        let record = try await c.tasks(roomID: room).first { $0.id == task }
        print("LIVE task state=\(record?.state.rawValue ?? "-") turns=\(record?.turnsUsed ?? -1) tokens=\(record?.tokensUsed ?? -1) failure=\(record?.failureReason ?? "-")")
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
            print("LIVE no card; last message: \(reply.prefix(400))")
        }
        return try #require(card, "OpenClaw didn't ask before changing the file")
    }

    static func run(_ tool: String, _ arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
