#if SHADOWCODE_ROOM_PROBE
import AppKit
@preconcurrency import ScreenCaptureKit
import ShadowCodeKit
import ShadowCodeApp

/// Only compiled into the explicitly instrumented .test bundle. All traffic is
/// to the project's local scripted ACP fixture, with a private disposable profile.
@MainActor
enum RoomProbe {
    static let environment = ProcessInfo.processInfo.environment
    static var started = false
    static let root = URL(fileURLWithPath: environment["SHADOWCODE_PROBE_ROOT"] ?? "/")
    static let fixture = Bundle.main.url(forResource: "fake_acp_agent", withExtension: "py")!

    static func model() -> AppModel {
        precondition(Bundle.main.bundleIdentifier == "com.shadowfetch.shadowcode.test"
                     && root.lastPathComponent.hasPrefix("room-")
                     && environment["HOME"] == root.appendingPathComponent("home").path
                     && environment["CFFIXED_USER_HOME"] == environment["HOME"]
                     && environment["SHADOWCODE_HOME"] == root.appendingPathComponent("data").path)
        let home = root.appendingPathComponent("home")
        let coordinator = try! Coordinator(paths: AppPaths.standard(), secrets: MemorySecretStore(),
                                           home: home, llamaServer: nil, adapters: [.hermes: FixtureAgent(file: fixture, home: home)])
        return AppModel(coordinator: coordinator)
    }

    static func report(_ line: String) {
        FileHandle.standardError.write(Data("ROOM-PROBE \(line)\n".utf8))
    }

    static func run(_ model: AppModel) async {
        guard !started else { return }
        started = true
        do {
            guard model.ready, model.startupFailure == nil else { throw CocoaError(.fileReadUnknown) }
            let c = model.coordinator
            let project = root.appendingPathComponent("project")
            let mode = environment["SHADOWCODE_PROBE_MODE"]
            guard let count = environment["SHADOWCODE_PROBE_COUNT"].flatMap(Int.init),
                  (1...500).contains(count) else { throw ShadowError.invalidInput("Invalid queue size.") }
            if mode == "verify" {
                let tasks = try await c.tasks()
                let paused = tasks.filter { $0.state == .paused && $0.dispatchedAt == nil }
                guard paused.count == count, tasks.count == count + 1,
                      tasks.filter({ $0.state == .failed && $0.dispatchedAt != nil }).count == 1,
                      model.pendingApprovals.isEmpty,
                      !FileManager.default.fileExists(atPath: project.appendingPathComponent("note.txt").path) else {
                    throw ShadowError.conflict("Queue did not recover. States \(tasks.map(\.state))")
                }
                report("verified paused=\(count) interrupted=1 approvals=0 writes=0")
                model.quit()
                return
            }
            guard model.rooms.isEmpty, ["quit", "kill"].contains(mode ?? "") else { throw CocoaError(.fileWriteFileExists) }
            let w = try await c.addWorkspace(name: "Studio", folder: project)
            let id = UUID().uuidString
            let check = await c.checkConnection(kind: .hermes, executable: fixture, modelID: nil, agentID: id)
            let agent = try await c.connect(kind: .hermes, name: "Fixture", executable: fixture, modelID: nil, agentID: id, check: check)
            let room = try await c.createRoom(workspaceID: w.id, title: "Review", agentIDs: [agent.id])
            model.selection = .room(room.id)
            _ = try await c.send("EDIT note.txt", roomID: room.id)
            let deadline = ContinuousClock.now + .seconds(15)
            while try await c.tasks(roomID: room.id).first?.state != .awaitingApproval {
                guard ContinuousClock.now < deadline else { throw ShadowError.timeout("Approval missing") }
                try await Task.sleep(for: .milliseconds(50))
            }
            let start = ContinuousClock.now
            for i in 1...count { _ = try await c.send("Waiting \(i)", roomID: room.id) }
            if environment["SHADOWCODE_PROBE_PASSIVE"] == "1" {
                // Exercise the event listener without a manual reload masking a lost update.
                let limit = ContinuousClock.now + .seconds(8)
                while model.roomTasks.count != count + 1 || model.allTasks.count != count + 1 ||
                      !model.messages.contains(where: { $0.body == "Waiting \(count)" }) || model.pendingApprovals.count != 1 {
                    guard ContinuousClock.now < limit else { throw ShadowError.timeout("Stale room after queue fill") }
                    try await Task.sleep(for: .milliseconds(20))
                }
            } else {
                await model.reloadAll()
            }
            guard model.pendingApprovals.count == 1, model.allTasks.count == count + 1,
                  model.allTasks.filter({ $0.state == .queued && $0.dispatchedAt == nil }).count == count else {
                throw ShadowError.conflict("Premature dispatch")
            }
            report("ready queued=\(count) approvals=1 enqueue_ms=\(Int(start.duration(to: .now) / .milliseconds(1)))")
            if mode == "kill" { kill(getpid(), SIGKILL); return }
            if environment["SHADOWCODE_PROBE_SHOT"] == "1" {
                try await snapshots(model)
            }
            // Exercise both real buttons in this process's own quit alert.
            answerQuit("Cancel") {
                report("cancelled, requesting quit again")
                answerQuit("Quit") {}
                model.quit()
            }
            model.quit()
        } catch {
            report("FAILED \(error.localizedDescription)")
            await model.shutdown()
            exit(1)
        }
    }

    static func snapshots(_ model: AppModel) async throws {
        guard let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" && $0.isVisible }) else {
            throw CocoaError(.fileReadUnknown)
        }
        for (name, appearance, size) in [("queue", NSAppearance.Name.aqua, NSSize(width: 1180, height: 760)),
                                        ("compact", .darkAqua, NSSize(width: 820, height: 560))] {
            NSApp.appearance = NSAppearance(named: appearance)
            window.setContentSize(size)
            try await Task.sleep(for: .milliseconds(400))
            let own = try await SCShareableContent.currentProcess
            guard let target = own.windows.first(where: { Int($0.windowID) == window.windowNumber }) else {
                throw CocoaError(.fileReadUnknown)
            }
            let config = SCStreamConfiguration()
            config.width = Int(target.frame.width.rounded())
            config.height = Int(target.frame.height.rounded())
            config.ignoreShadowsSingleWindow = true
            config.showsCursor = false
            let frame = try await SCScreenshotManager.captureImage(
                contentFilter: SCContentFilter(desktopIndependentWindow: target), configuration: config)
            guard let png = NSBitmapImageRep(cgImage: frame).representation(using: .png, properties: [:]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            try png.write(to: root.appendingPathComponent(name + ".png"))
            guard model.transcriptAtEnd else {
                throw ShadowError.conflict("Approval controls are below the visible transcript in \(name)")
            }
        }
        if model.messages.count >= 20 {
            model.scrollTarget = model.messages.first?.id
            try await Task.sleep(for: .milliseconds(400))
            guard !model.transcriptAtEnd else { throw ShadowError.conflict("Could not navigate to first message") }
            window.setContentSize(NSSize(width: 1040, height: 720))
            try await Task.sleep(for: .milliseconds(400))
            guard !model.transcriptAtEnd else { throw ShadowError.conflict("Resize lost reading position") }
            report("Approval visible at both sizes. Earlier messages stayed in view after resize.")
        }
    }

    static func answerQuit(_ title: String, then: @escaping @MainActor @Sendable () -> Void) {
        let timer = Timer(timeInterval: 0.08, repeats: true) { timer in
            let clicked = MainActor.assumeIsolated {
                @MainActor func find(_ view: NSView) -> NSButton? {
                    if let button = view as? NSButton, button.title == title { return button }
                    for child in view.subviews { if let hit = find(child) { return hit } }
                    return nil
                }
                guard let window = NSApp.modalWindow, let view = window.contentView,
                      let button = find(view) else { return false }
                report("clicked \(title)")
                button.performClick(nil)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: then)
                return true
            }
            if clicked { timer.invalidate() }
        }
        RunLoop.main.add(timer, forMode: .modalPanel)
    }
}

private struct FixtureAgent: AgentAdapter {
    let file: URL
    let home: URL
    let kind = AgentKind.hermes
    let role = ConnectionRole.agent
    let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .plans, .usage]
    let profile = AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none, locality: .local)
    func detect(home: URL) async -> Detection { Detection(state: .ready, executable: file) }
    func explanation() -> AdapterExplanation { HermesAdapter().explanation() }
    func check(_ config: ConnectionConfig) async -> HealthCheck { await ConnectionCheck.run(adapter: self, config: config) }
    func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        let spec = LaunchSpec(executable: file, environment: LaunchSpec.baseEnvironment(home: home.path),
                              workingDirectory: workingDirectory, grace: 1)
        return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory, stderrLog: nil, knownSecrets: [])
    }
}
#endif
