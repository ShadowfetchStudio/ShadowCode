import AppKit
import Foundation
import MachO
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// Renders the main interfaces offscreen, in light and dark, at the default and a compact
/// size, into SHADOWCODE_SHOTS (opt-in). Nothing is shown on screen: each view is hosted in a
/// borderless window placed outside every display and drawn with `cacheDisplay`. Uses an
/// isolated data folder with one project: first with no agents and no model (first-run
/// states), then with scripted agents and work in progress.
/// Run it with `scripts/shots.sh`. In that runner, which has the app's SDK stamp, selected
/// sidebar rows and dark detail areas come out as they do in the app. Limits of this path: the
/// toolbar isn't drawn, and the tab strip in Settings comes out black. Check those, and
/// anything that moves, in the packaged app.
@MainActor @Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_SHOTS"] != nil))
struct SnapshotTests {
    static let sizes: [(name: String, size: CGSize)] = [("default", CGSize(width: 1180, height: 760)), ("compact", CGSize(width: 820, height: 560))]

    static func verifySetupFooter(in hosting: NSView, window: NSWindow, height: CGFloat) throws {
        let controls = ScreenText.elements(in: hosting, role: .button)
        let skip = try #require(controls.first { $0.words == "Skip Setup" })
        // When a selected agent is unavailable, the final action names the
        // roster that will open. A folder chooser adds the ellipsis.
        let actions: Set<String> = [
            "Get Started", "Continue", "Continue Without Agents", "Continue Without a Model",
            "Continue While Downloading", "Open First Room", "Choose Project Folder…",
            "Open Empty Room", "Open Empty Room…",
            "Open With Connected Agents Only", "Open With Connected Agents Only…"
        ]
        let primary = try #require(controls.first { actions.contains($0.words) },
                                   "Missing primary setup action beside Skip Setup")
        let frame = window.convertToScreen(hosting.convert(hosting.bounds, to: nil))
        let sheet = frame.insetBy(dx: max(0, (frame.width - 760) / 2), dy: max(0, (frame.height - height) / 2))
        var buttons = [skip, primary]
        if primary.words != "Get Started" {
            buttons.append(try #require(controls.first { $0.words == "Back" }))
        }
        for button in buttons {
            #expect(!button.frame.isEmpty && sheet.contains(button.frame), "Clipped setup action: \(button.words)")
        }
    }

    func render(_ view: some View, model: AppModel, size: CGSize, dark: Bool, to url: URL, setupPage: Bool = false) async throws -> Bool {
        // These sheets are hosted directly, without RootView's geometry observer.
        if setupPage { model.windowHeight = size.height }
        AppExitProbe.mark("render-enter \(url.lastPathComponent)")
        defer { AppExitProbe.mark("render-return") }
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
        // Dynamic colors resolve against the app's and the drawing appearance as well.
        NSApplication.shared.appearance = appearance
        let hosting = NSHostingView(rootView: view
            .environment(model)
            .environment(\.colorScheme, dark ? .dark : .light)
            .preferredColorScheme(dark ? .dark : .light)
            .frame(width: size.width, height: size.height)
            .background(Color(nsColor: .windowBackgroundColor)))
        hosting.appearance = appearance
        // Borderless and placed far outside every display: ordered in (lists and text fields
        // only draw in a window that is), never visible, never key, never activating the app.
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -30_000, y: -30_000), size: size),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = appearance
        window.isReleasedWhenClosed = false
        window.backgroundColor = .windowBackgroundColor
        window.contentView = hosting
        hosting.frame = CGRect(origin: .zero, size: size)
        AppExitProbe.mark("render-order")
        window.orderBack(nil)
        defer { window.orderOut(nil) }
        for _ in 0..<8 {
            hosting.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            // Suspend rather than run the loop here, so views can finish their own loading.
            try await Task.sleep(for: .milliseconds(100))
        }
        if setupPage { try Self.verifySetupFooter(in: hosting, window: window, height: model.sheetHeight(680)) }
        AppExitProbe.mark("render-bitmap")
        guard let bitmap = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return false }
        appearance.performAsCurrentDrawingAppearance {
            if let ctx = NSGraphicsContext(bitmapImageRep: bitmap) {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = ctx
                NSColor.windowBackgroundColor.setFill()
                NSBezierPath.fill(hosting.bounds)
                NSGraphicsContext.restoreGraphicsState()
            }
            hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        }
        guard let png = bitmap.representation(using: .png, properties: [:]) else { return false }
        AppExitProbe.mark("render-write")
        try png.write(to: url)
        window.contentView = nil
        return true
    }

    /// The SDK version stamped in the program running these tests. macOS picks the control
    /// style from it.
    static func runnerSDK() -> String? {
        guard let start = _dyld_get_image_header(0) else { return nil }
        let base = UnsafeRawPointer(start)
        var offset = MemoryLayout<mach_header_64>.size
        for _ in 0..<start.pointee.ncmds {
            let command = base.loadUnaligned(fromByteOffset: offset, as: load_command.self)
            if command.cmd == UInt32(LC_BUILD_VERSION) {
                let sdk = base.loadUnaligned(fromByteOffset: offset, as: build_version_command.self).sdk
                return "\(sdk >> 16).\((sdk >> 8) & 0xff)"
            }
            offset += Int(command.cmdsize)
        }
        return nil
    }

    /// The version `scripts/stamp.sh` gives the app.
    static func appSDK() throws -> String {
        let script = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("scripts/stamp.sh"), encoding: .utf8)
        let line = try #require(script.components(separatedBy: "\n").first { $0.hasPrefix("DESIGN_SDK=\"") })
        return String(line.dropFirst("DESIGN_SDK=\"".count).dropLast())
    }

    @Test func mainInterfacesInLightAndDark() async throws {
        _ = try appTestScratch.get() // Register the exit observer even when only this test runs.
        // Another stamp draws other controls than customers see. Stop before writing an image.
        let wanted = try Self.appSDK()
        try #require(Self.runnerSDK() == wanted, "Run scripts/shots.sh, which draws with the app's control style.")
        let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHADOWCODE_SHOTS"]!)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Keep the disposable library beside the requested output, including
        // when Foundation chooses a different system temporary directory.
        let root = folder.appendingPathComponent("sc-shots-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appendingPathComponent("Example Project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: [
                                              .hermes: OnboardingTests.ScriptedAdapter(kind: .hermes),
                                              .opencode: OnboardingTests.ScriptedAdapter(kind: .opencode),
                                          ])
        let model = AppModel(coordinator: coordinator, settings: MemorySettings())
        await model.start()
        do {
            try await renderInterfaces(model: model, project: project, folder: folder)
        } catch {
            await model.shutdown()
            throw error
        }
        await model.shutdown()
    }

    private func renderInterfaces(model: AppModel, project: URL, folder: URL) async throws {
        var written: [String] = []
        func shoot(_ name: String, _ view: some View, app: AppModel? = nil, sizes: [(String, CGSize)] = Self.sizes) async throws {
            for (sizeName, size) in sizes {
                for dark in [false, true] {
                    let file = folder.appendingPathComponent("\(name)-\(sizeName)-\(dark ? "dark" : "light").png")
                    if try await render(view, model: app ?? model, size: size, dark: dark, to: file,
                                        setupPage: name.hasPrefix("setup-")) {
                        written.append(file.lastPathComponent)
                    }
                }
            }
        }
        // Kept in the runner's settings, so an earlier run would decide how the room looks.
        model.showInspector = false
        model.selection = nil
        try await shoot("welcome", RootView())
        model.openProject(project)
        for _ in 0..<100 where model.currentRoom == nil { try await Task.sleep(for: .milliseconds(50)) }
        try await shoot("room", RootView())
        for (name, item) in [("agents", SidebarItem.agents), ("models", .models), ("inbox", .inbox), ("activity", .activity), ("memory", .memory), ("projects", .projects)] {
            model.selection = item
            try await Task.sleep(for: .milliseconds(200))
            try await shoot(name, RootView())
        }
        try await shoot("settings", SettingsView())
        // Use a separate dummy file. The running test library stays open and untouched.
        let paths = AppPaths(root: project.appendingPathComponent("Example Library"))
        try paths.prepare()
        try Data("Unreadable".utf8).write(to: paths.database)
        // Listed by its name. The screen reads a copy only when it is restored.
        try Data().write(to: URL(fileURLWithPath: paths.database.path + ".backup-v8-20261220-080000-000"))
        let failure = StartupFailure(ShadowError.databaseDamaged("Fixture"), paths: paths, libraryClosed: true)
        try #require(failure.damagedDatabase != nil)
        try await shoot("recovery", StartupFailureView(failure),
                  sizes: [Self.sizes[0], ("compact", CGSize(width: 480, height: 360))])
        let empty = 10
        let working = try await renderWork(model: model, project: project) { try await shoot($0, $1, app: $2) }
        print("SHOTS \(written.count) images in \(folder.path)")
        #expect(written.count == (empty + working) * Self.sizes.count * 2)
    }

    /// The product at work: a long conversation with a running task and a waiting edit, two
    /// agents editing the same lines, that decision made, a failure, and each setup page.
    /// The records are written to the disposable library. No agent does any work.
    private func renderWork(model: AppModel, project: URL, shoot: @MainActor (String, AnyView, AppModel) async throws -> Void) async throws -> Int {
        let store = model.coordinator.store
        var shots = 0
        func take(_ name: String, _ view: some View) async throws { try await shoot(name, AnyView(view), model); shots += 1 }
        func settle(_ what: String, _ ready: () -> Bool) async throws {
            for _ in 0..<200 where !ready() { try await Task.sleep(for: .milliseconds(25)) }
            try #require(ready(), "\(what)")
        }

        let room = try #require(model.rooms.first)
        var agents: [AgentRecord] = []
        for (kind, name) in [(AgentKind.hermes, "Hermes"), (.opencode, "OpenCode")] {
            let program = OnboardingTests.fakeAgent
            let check = await model.coordinator.checkConnection(kind: kind, executable: program, modelID: nil, agentID: "shots-\(name)")
            agents.append(try await model.coordinator.connect(kind: kind, name: name, executable: program, modelID: nil,
                                                              agentID: "shots-\(name)", check: check))
        }
        let (first, second) = (agents[0], agents[1])
        model.setRoomAgents(room, agentIDs: agents.map(\.id))
        model.selection = .room(room.id)
        try await settle("Both agents joined the room") { model.currentRoom?.agentIDs.count == 2 }

        let start = Date.now.addingTimeInterval(-3_600)
        func ask(_ text: String, _ agent: AgentRecord, at offset: Double, state: TaskState) async throws -> TaskRecord {
            let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: agent.id, correlationID: newID(),
                                  objective: text, state: state, createdAt: start.addingTimeInterval(offset))
            try await store.createTask(task, message: Message(
                workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .agent(agent.id), correlationID: task.correlationID,
                createdAt: start.addingTimeInterval(offset), body: text, taskID: task.id, mentions: [agent.id]))
            return task
        }
        func reply(_ text: String, _ agent: AgentRecord, to task: TaskRecord, at offset: Double, complete: Bool = true) async throws {
            try await store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .agent(agent.id), recipient: .user,
                                           correlationID: task.correlationID, createdAt: start.addingTimeInterval(offset), body: text,
                                           taskID: task.id, complete: complete))
        }
        let answer = """
        The parser reads each line once. Two places need care:

        1. **Empty lines** are skipped before the header is found.
        2. A line without a colon ends the header.

        ```swift
        let fields = line.split(separator: ":", maxSplits: 1)
        guard fields.count == 2 else { break }
        ```

        I would add a test for a file that ends inside the header.
        """
        for turn in 0..<14 {
            let agent = agents[turn % 2]
            let task = try await ask("How does part \(turn + 1) of the importer handle bad input?", agent, at: Double(turn) * 120, state: .running)
            try await reply(answer, agent, to: task, at: Double(turn) * 120 + 40)
            try await store.transition(task.id, to: .succeeded, reason: "Finished")
        }

        let notes = project.appendingPathComponent("notes.md")
        let base = "# Importer\n\nSkip empty lines.\nStop at the first bad line.\nReport the line number.\n"
        try Data(base.utf8).write(to: notes)
        let options = [ApprovalOption(id: "allow", kind: "allow_once", name: "Allow"), ApprovalOption(id: "deny", kind: "reject_once", name: "Deny")]
        func propose(_ line: String, _ agent: AgentRecord, _ task: TaskRecord, at offset: Double) async throws {
            let diff = FileDiff(path: notes.path, oldText: base, newText: base.replacingOccurrences(of: "Stop at the first bad line.", with: line),
                                insideWorkspace: true)
            try await store.openApproval(ApprovalRequest(id: "shots-\(agent.id)", taskID: task.id, agentID: agent.id, roomID: room.id, kind: .edit,
                                                         title: "Edit notes.md", detail: "", diffs: [diff], options: options, state: .pending,
                                                         createdAt: .now.addingTimeInterval(offset)))
        }
        let editing = try await ask("Update notes.md to match the parser.", first, at: 1_800, state: .running)
        try await reply("I'll describe what happens after a bad line.", first, to: editing, at: 1_820, complete: false)
        try await propose("Skip a bad line and continue.", first, editing, at: 0)
        await model.reloadAll()
        try await settle("The running task and its card are shown") { model.activeTaskInRoom && model.pendingApprovals.count == 1 }
        model.showInspector = true
        try await take("work", RootView())

        let competing = try await ask("Review the notes and correct them.", second, at: 1_900, state: .running)
        try await propose("Stop at the third bad line.", second, competing, at: 1)
        await model.reloadAll()
        try await settle("The two edits conflict") { model.editConflicts.count == 1 }
        let conflict = try #require(model.editConflicts.first)
        try await take("conflict", RootView())
        try await take("conflict-review", ConflictResolutionSheet(conflict: conflict))
        model.resolveConflict(conflict, choice: .keepSecond)
        try await settle("The conflict is resolved") { model.lastConflictResolution != nil }
        try await take("conflict-resolved", RootView())

        let failing = try await ask("Run the importer tests.", second, at: 2_000, state: .running)
        try await store.transition(failing.id, to: .failed, reason: "The agent stopped", failureReason: "OpenCode stopped before it finished.")
        await model.reloadAll()
        try await settle("The failure is shown") { model.roomTasks.contains { $0.state == .failed } }
        try await take("failure", RootView())
        model.selection = .inbox
        try await Task.sleep(for: .milliseconds(200))
        try await take("inbox-failure", RootView())

        // Setup on a new Mac: one agent needs a local model and none is installed.
        let coordinator = try Coordinator(paths: AppPaths(root: project.appendingPathComponent("New Library")), secrets: MemorySecretStore(),
                                          home: model.coordinator.home, llamaServer: nil, adapters: [
                                              .hermes: OnboardingTests.ScriptedAdapter(kind: .hermes, localModel: true),
                                              .opencode: OnboardingTests.ScriptedAdapter(kind: .opencode),
                                          ])
        let newcomer = AppModel(coordinator: coordinator, settings: MemorySettings())
        await newcomer.start()
        do {
            let setup = OnboardingModel(app: newcomer)
            await setup.locate()
            setup.toggle(try #require(AgentDirectory.entry("opencode")))
            for step in OnboardingModel.Step.allCases {
                try #require(setup.step == step)
                if step == .connect {
                    try await settle("Each agent has a result") { setup.chosen.allSatisfy { setup.states[$0.id]?.isFinished == true } }
                }
                try await shoot("setup-\(step)", AnyView(OnboardingView(onboarding: setup)), newcomer)
                shots += 1
                if step != .room { setup.next() }
            }
        } catch {
            await newcomer.shutdown()
            throw error
        }
        await newcomer.shutdown()
        return shots
    }
}
