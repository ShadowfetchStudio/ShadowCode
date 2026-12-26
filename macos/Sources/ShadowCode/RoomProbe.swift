#if SHADOWCODE_ROOM_PROBE
import AppKit
import SQLite3
import ShadowCodeKit
import ShadowCodeApp

// Put timestamps on the coordinator side of both actor hops. The panel may
// be waiting to draw again after all database work has already finished.
private extension Coordinator {
    func timedEnqueue(_ text: String, roomID: String, index: Int) async throws -> (ContinuousClock.Instant, ContinuousClock.Instant) {
        let entered = ContinuousClock.now
        if RoomTrace.enabled {
            RoomTrace.mark("coordinator.enter", send: index, at: entered)
            try await RoomTrace.$ordinal.withValue(index) {
                _ = try await send(text, roomID: roomID)
            }
            let done = ContinuousClock.now
            RoomTrace.mark("coordinator.done", send: index, at: done)
            return (entered, done)
        }
        _ = try await send(text, roomID: roomID)
        return (entered, .now)
    }
}

/// Only compiled into the explicitly instrumented .test bundle. All traffic is
/// to the project's local scripted ACP fixture, with a private disposable profile.
@MainActor
enum RoomProbe {
    static let environment = ProcessInfo.processInfo.environment
    static var started = false
    private static var bootstrapStart = ContinuousClock.now
    static let root = URL(fileURLWithPath: environment["SHADOWCODE_PROBE_ROOT"] ?? "/")
    static let fixture = Bundle.main.url(forResource: "fake_acp_agent", withExtension: "py")!

    static func model() -> AppModel {
        bootstrapStart = .now
        precondition(Bundle.main.bundleIdentifier == "com.shadowfetch.shadowcode.test"
                     && root.lastPathComponent.hasPrefix("room-")
                     && environment["HOME"] == root.appendingPathComponent("home").path
                     && environment["CFFIXED_USER_HOME"] == environment["HOME"]
                     && environment["SHADOWCODE_HOME"] == root.appendingPathComponent("data").path)
        let home = root.appendingPathComponent("home")
        let coordinator = try! Coordinator(paths: AppPaths.standard(), secrets: MemorySecretStore(),
                                           home: home, llamaServer: nil, adapters: [.hermes: FixtureAgent(file: fixture, home: home)],
                                           locksLibrary: true)
        return AppModel(coordinator: coordinator)
    }

    /// An earlier message. With a length it reads like a real reply: paragraphs, a list and inline
    /// styles, cut to that many characters. room-quit.py builds the same text to check the library.
    static func earlier(_ index: Int, length: Int) -> String {
        let start = "Earlier \(index)"
        guard length > 0 else { return start }
        let part = "\n\nThe **build** reads `Package.swift` and checks each target before it starts. It then compares the result with the last run and lists what changed.\n\n- The first step took a little longer than before.\n- The second step found nothing new to report."
        var text = start
        while text.count < length { text += part }
        return String(text.prefix(length))
    }

    static func report(_ line: String) {
        FileHandle.standardError.write(Data("ROOM-PROBE \(line)\n".utf8))
    }

    static func run(_ model: AppModel) async {
        guard !started else { return }
        started = true
        do {
            guard model.ready, model.startupFailure == nil else { throw CocoaError(.fileReadUnknown) }
            report("bootstrap_ms=\(Int(bootstrapStart.duration(to: .now) / .milliseconds(1)))")
            let c = model.coordinator
            let project = root.appendingPathComponent("project")
            let mode = environment["SHADOWCODE_PROBE_MODE"]
            guard let count = environment["SHADOWCODE_PROBE_COUNT"].flatMap(Int.init),
                  (1...500).contains(count) else { throw ShadowError.invalidInput("Invalid queue size.") }
            if let mode, ["draft", "draft-reopen", "draft-clear", "draft-older"].contains(mode) {
                try await checkDraft(model, project: project, mode: mode)
                return
            }
            if mode == "verify" || mode == "resume" {
                let all = try await c.tasks()
                let tasks = all.filter { $0.objective != "HANG" }
                guard all.count == tasks.count + (withStream ? 1 : 0),
                      all.filter({ $0.objective == "HANG" }).allSatisfy({ $0.state == .cancelled }) else {
                    throw ShadowError.conflict("Cancelled stream was replayed.")
                }
                let paused = tasks.filter { $0.state == .paused && $0.dispatchedAt == nil }
                guard paused.count == count, tasks.count == count + 1,
                      tasks.filter({ $0.state == .failed && $0.dispatchedAt != nil }).count == 1,
                      model.pendingApprovals.isEmpty,
                      !FileManager.default.fileExists(atPath: project.appendingPathComponent("note.txt").path) else {
                    throw ShadowError.conflict("Queue did not recover. States \(tasks.map(\.state))")
                }
                report("verified paused=\(count) interrupted=1 approvals=0 writes=0")
                if mode == "resume" {
                    guard let recovery = model.recovery, Set(recovery.held) == Set(paused.map(\.id)),
                          recovery.interrupted.count == 1 else { throw ShadowError.conflict("Wrong recovery selection") }
                    // Exercise the actual banner, not a coordinator shortcut.
                    try await Task.sleep(for: .milliseconds(250))
                    guard let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" && $0.isVisible }) else {
                        throw ShadowError.conflict("Recovery window not visible")
                    }
                    try auditWindow(window, at: "recovery", expecting: ["Resume Paused"], press: "Resume Paused")
                    let end = ContinuousClock.now + .seconds(65)
                    let ordered = paused.reversed()
                    guard let last = ordered.last else { throw ShadowError.conflict("No recovered tasks") }
                    while try await c.store.task(last.id)?.state != .succeeded {
                        guard ContinuousClock.now < end, model.error == nil else {
                            throw ShadowError.timeout("Recovery did not finish")
                        }
                        try await Task.sleep(for: .milliseconds(40))
                    }
                    // The full dispatch sequence is checked from transitions after exit.
                    guard model.recoveryDismissed, !FileManager.default.fileExists(atPath: project.appendingPathComponent("note.txt").path),
                          model.pendingApprovals.isEmpty else { throw ShadowError.conflict("Unexpected side effect during resume") }
                    report("resumed \(count) approval-free")
                    if environment["SHADOWCODE_STALE_QUIT"] == "1" {
                        var outdated = last
                        outdated.state = .running
                        model.allTasks = [outdated]
                    }
                    let busy = model.allTasks.filter { [.running, .queued, .awaitingApproval].contains($0.state) }.count
                    report("before quit visible=\(busy)")
                    answerQuit("Quit") {}
                }
                model.quit()
                return
            }
            let delayed = ["slow-send", "failed-send", "saving-quit", "active-quit", "failed-quit", "pair-quit", "recipient-quit"]
            guard model.rooms.isEmpty, let mode, delayed.contains(mode) || mode == "quit" || mode == "kill" else {
                throw CocoaError(.fileWriteFileExists)
            }
            let inspect = mode == "quit" && environment["SHADOWCODE_PROBE_SHOT"] == "1"
            if inspect { try await inspectSetup(model) }
            let w = try await c.addWorkspace(name: "Studio", folder: project)
            let room = try await c.createRoom(workspaceID: w.id, title: "Review", agentIDs: [])
            if inspect { try await inspectEmptyRoom(room, model: model, expected: "Add an Agent…") }
            let id = UUID().uuidString
            let check = await c.checkConnection(kind: .hermes, executable: fixture, modelID: nil, agentID: id)
            let agent = try await c.connect(kind: .hermes, name: "Fixture", executable: fixture, modelID: nil, agentID: id, check: check)
            if inspect { try await inspectEmptyRoom(room, model: model, expected: "Choose Participants") }
            try await c.setParticipant(true, agentID: agent.id, roomID: room.id)
            if delayed.contains(mode) {
                try await delayedSend(model, room: room, mode: mode)
                return
            }
            let history = Int(environment["SHADOWCODE_PROBE_HISTORY"] ?? "0") ?? -1
            guard (0...10_000).contains(history) else { throw ShadowError.invalidInput("Invalid room history size.") }
            let length = Int(environment["SHADOWCODE_PROBE_LENGTH"] ?? "0") ?? -1
            guard (0...5_000).contains(length) else { throw ShadowError.invalidInput("Invalid message length.") }
            for i in 0..<history {
                try await c.store.insert(Message(workspaceID: w.id, roomID: room.id, sender: .user, recipient: .room(room.id),
                                                 correlationID: "prior", createdAt: Date(timeIntervalSince1970: Double(i)),
                                                 body: earlier(i, length: length)))
            }
            let stream = Stream()
            try await stream.start(c, workspace: w, agent: agent)
            let totalTasks = count + 1 + (withStream ? 1 : 0)
            let endTracing = try RoomWindowTrace.start()
            defer { endTracing() }
            RoomTrace.mark("selection")
            model.selection = .room(room.id)
            _ = try await c.send("EDIT note.txt", roomID: room.id)
            let deadline = ContinuousClock.now + .seconds(15)
            while try await c.tasks(roomID: room.id).first?.state != .awaitingApproval {
                guard ContinuousClock.now < deadline else { throw ShadowError.timeout("Approval missing") }
                try await Task.sleep(for: .milliseconds(50))
            }
            // The warm diagnostic is never part of an immediate acceptance run.
            if warm { try await Task.sleep(for: .seconds(2)) }
            stream.noteStart()
            var sends: [Duration] = []
            sends.reserveCapacity(count)
            var slowSends: [(Int, Duration, Duration, Duration)] = []
            let start = ContinuousClock.now
            // Include time waiting to resume on the main actor. A separate
            // sampling task distinguishes delayed UI scheduling from a slow send.
            var lastTick = start
            var longestGap = Duration.zero
            let pulse = Task { @MainActor in
                while !Task.isCancelled {
                    try await Task.sleep(for: .milliseconds(16))
                    let now = ContinuousClock.now
                    longestGap = max(longestGap, lastTick.duration(to: now))
                    lastTick = now
                }
            }
            defer { pulse.cancel() }
            for i in 1...count {
                if RoomTrace.enabled { RoomTrace.mark("main.begin", send: i) }
                let begin = ContinuousClock.now
                let (entered, done) = try await c.timedEnqueue("Waiting \(i)", roomID: room.id, index: i)
                let returned = ContinuousClock.now
                if RoomTrace.enabled { RoomTrace.mark("main.return", send: i, at: returned) }
                let elapsed = begin.duration(to: returned)
                sends.append(elapsed)
                if elapsed > .milliseconds(50) {
                    slowSends.append((i, begin.duration(to: entered), entered.duration(to: done), done.duration(to: returned)))
                }
            }
            let committed = ContinuousClock.now
            stream.noteEnd()
            if environment["SHADOWCODE_PROBE_PASSIVE"] == "1" {
                // Exercise the event listener without a manual reload masking a lost update.
                let limit = ContinuousClock.now + .seconds(8)
                while model.roomTasks.count != count + 1 || model.allTasks.count != totalTasks ||
                      !model.messages.contains(where: { $0.body == "Waiting \(count)" }) || model.pendingApprovals.count != 1 {
                    guard ContinuousClock.now < limit else { throw ShadowError.timeout("Stale room after queue fill") }
                    try await Task.sleep(for: .milliseconds(20))
                }
            } else {
                await model.reloadAll()
            }
            guard model.pendingApprovals.count == 1, model.allTasks.count == totalTasks,
                  model.allTasks.filter({ $0.state == .queued && $0.dispatchedAt == nil }).count == count else {
                throw ShadowError.conflict("Premature dispatch")
            }
            let ready = ContinuousClock.now
            pulse.cancel()
            longestGap = max(longestGap, lastTick.duration(to: ready))
            RoomTrace.mark("model.settled", at: ready, count: model.roomTasks.count)
            try checkVisible(model, roomID: room.id, count: count, history: history, length: length)
            try saveTimings(sends)
            try await stream.stop(c, model: model, start: start, committed: committed)
            report("observer_drops=\(RoomTrace.observerDrops)")
            sends.sort()
            report("ready queued=\(count) approvals=1 enqueue_ms=\(Int(start.duration(to: ready) / .milliseconds(1))) settle_ms=\(Int(committed.duration(to: ready) / .milliseconds(1)))")
            report("history=\(history) p99_ms=\(sends[(count * 99 - 1) / 100] / .milliseconds(1)) max_ms=\(sends[count - 1] / .milliseconds(1)) over50=\(sends.filter { $0 > .milliseconds(50) }.count) tick_gap_ms=\(longestGap / .milliseconds(1))")
            for (i, before, inside, after) in slowSends {
                let ms = Duration.milliseconds(1)
                report("slow_send=\(i) enter_ms=\(before / ms) coordinator_ms=\(inside / ms) return_ms=\(after / ms)")
            }
            if mode == "kill" { kill(getpid(), SIGKILL); return }
            if environment["SHADOWCODE_PROBE_SHOT"] == "1" {
                try await snapshots(model)
            }
            if environment["SHADOWCODE_STALE_QUIT"] == "1" {
                model.allTasks = []
                report("simulated stale idle list")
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

    static func field(_ view: NSView) -> NSTextView? {
        if let text = view as? NSTextView, text.isEditable, text.accessibilityLabel() == "Message" { return text }
        for child in view.subviews {
            if let found = field(child) { return found }
        }
        return nil
    }

    /// Wait for a replacement editor, so the test cannot accidentally
    /// keep typing in the instance that SwiftUI took off screen.
    static func switchEditor(_ model: AppModel, _ window: NSWindow, from previous: NSTextView,
                             to room: Room, expecting body: String) async throws -> NSTextView {
        model.selection = .room(room.id)
        let deadline = ContinuousClock.now + .seconds(2)
        while ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
            if let view = window.contentView, let editor = field(view), editor !== previous,
               editor.string == body { return editor }
        }
        throw ShadowError.timeout("Room switch did not restore the expected draft")
    }

    /// Hold the writer in this disposable profile long enough to operate the
    /// real composer a second time while its first submission is still pending.
    static func delayedSend(_ model: AppModel, room: Room, mode: String) async throws {
        let c = model.coordinator
        let other = try await c.createRoom(workspaceID: room.workspaceID, title: "Other", agentIDs: [])
        if mode == "pair-quit" {
            guard let agent = try await c.agents().first else { throw ShadowError.conflict("Fixture agent missing") }
            try await c.setParticipant(true, agentID: agent.id, roomID: other.id)
            try await c.setPaused(true, roomID: other.id)
        }
        if mode != "active-quit" { try await c.setPaused(true, roomID: room.id) }
        let changed = mode == "recipient-quit"
        let first = changed ? "@Leaving Only for you 🦉" : (mode == "active-quit" ? "EDIT note.txt" : "One delivery 🦉")
        if changed {
            let id = UUID().uuidString
            let check = await c.checkConnection(kind: .hermes, executable: fixture, modelID: nil, agentID: id)
            let agent = try await c.connect(kind: .hermes, name: "Leaving", executable: fixture, modelID: nil, agentID: id, check: check)
            try await c.setParticipant(true, agentID: agent.id, roomID: room.id)
            _ = try await c.saveDraft(Draft(roomID: room.id, body: first, mentions: [agent.id]))
            try await c.setParticipant(false, agentID: agent.id, roomID: room.id)
        }
        await model.reloadAll()
        model.selection = .room(room.id)
        let next = "Keep this draft 🌲"
        let wait = ContinuousClock.now + .seconds(8)
        while ContinuousClock.now < wait {
            guard let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" && $0.isVisible }),
                  let view = window.contentView, let text = field(view) else {
                try await Task.sleep(for: .milliseconds(30))
                continue
            }
            if changed {
                if text.string != first {
                    try await Task.sleep(for: .milliseconds(40))
                    continue
                }
            } else {
                text.insertText(first, replacementRange: NSRange(location: 0, length: 0))
            }
            try await Task.sleep(for: .milliseconds(100))
            var db: OpaquePointer?
            let result = try sqlite3_open_v2(AppPaths.standard().database.path, &db, SQLITE_OPEN_READWRITE, nil)
            defer { sqlite3_close(db) }
            if mode == "pair-quit" {
                let sql = """
                    CREATE TRIGGER refuse_pair BEFORE INSERT ON drafts WHEN NEW.body IN ('One delivery 🦉', 'Two deliveries 🐦')
                    BEGIN SELECT RAISE(ABORT, 'cannot save'); END;
                    """
                guard result == SQLITE_OK, sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
                    throw ShadowError.conflict("Cannot arrange two failures")
                }
            }
            guard result == SQLITE_OK, sqlite3_exec(db, "BEGIN IMMEDIATE", nil, nil, nil) == SQLITE_OK else {
                throw ShadowError.conflict("Cannot hold the fixture writer")
            }
            try auditWindow(window, at: "ready-to-send", expecting: ["Send"], press: "Send")
            try await Task.sleep(for: .milliseconds(550))
            if environment["SHADOWCODE_PROBE_SHOT"] == "1" { try saveWindow(window, as: "saving") }
            try auditWindow(window, at: "busy", expecting: ["Saving message"])
            if mode == "failed-send" {
                let deadline = ContinuousClock.now + .seconds(12)
                while model.error == nil && ContinuousClock.now < deadline {
                    try await Task.sleep(for: .milliseconds(40))
                }
                guard let error = model.error, text.string == first,
                      sqlite3_exec(db, "ROLLBACK", nil, nil, nil) == SQLITE_OK,
                      try await c.tasks(roomID: room.id).isEmpty,
                      try await c.messages(roomID: room.id).isEmpty else {
                    throw ShadowError.conflict("A failed save lost text or created a task")
                }
                report("failed save kept text and left the queue empty")
                try await Task.sleep(for: .milliseconds(450))
                let alert = window.attachedSheet ?? NSApp.modalWindow ?? window
                if environment["SHADOWCODE_PROBE_SHOT"] == "1" { try saveWindow(alert, as: "send-error") }
                guard error.message == "Message not sent", error.nextStep != nil else {
                    throw ShadowError.conflict("Missing guidance after save failure")
                }
                try auditWindow(alert, at: "failed-send", expecting: ["Copy Unsent Text", "OK"], press: "OK")
                try await Task.sleep(for: .milliseconds(450))
                guard model.error == nil, text.string == first,
                      sqlite3_exec(db, "BEGIN IMMEDIATE", nil, nil, nil) == SQLITE_OK else {
                    throw ShadowError.conflict("Cannot retry the original message")
                }
                try auditWindow(window, at: "manual-retry", expecting: ["Send"], press: "Send")
                try await Task.sleep(for: .milliseconds(550))
                try auditWindow(window, at: "retrying", expecting: ["Saving message"])
            }
            var editor = text
            if mode == "slow-send" {
                let second = try await switchEditor(model, window, from: editor, to: other, expecting: "")
                try auditWindow(window, at: "other-room", expecting: ["Send"])
                editor = try await switchEditor(model, window, from: second, to: room, expecting: "")
                try auditWindow(window, at: "pending-return", expecting: ["Saving message"])
            }
            editor.insertText(next, replacementRange: NSRange(location: 0, length: (editor.string as NSString).length))
            if mode == "slow-send" {
                let second = try await switchEditor(model, window, from: editor, to: other, expecting: "")
                editor = try await switchEditor(model, window, from: second, to: room, expecting: next)
                try auditWindow(window, at: "draft-return", expecting: ["Saving message"])
            }
            guard editor.string == next,
                  editor.delegate?.textView?(editor, doCommandBy: #selector(NSResponder.insertNewline(_:))) == true else {
                throw ShadowError.conflict("Cannot type during a slow save")
            }
            if mode == "pair-quit" {
                // Both editors have a submitted revision and a separate new draft.
                let later = "Other draft 🌊"
                let second = try await switchEditor(model, window, from: editor, to: other, expecting: "")
                second.insertText("Two deliveries 🐦", replacementRange: NSRange(location: 0, length: 0))
                try await Task.sleep(for: .milliseconds(150))
                try auditWindow(window, at: "pair-send", expecting: ["Send"], press: "Send")
                try await Task.sleep(for: .milliseconds(400))
                try auditWindow(window, at: "pair-busy", expecting: ["Saving message"])
                second.insertText(later, replacementRange: NSRange(location: 0, length: (second.string as NSString).length))
                report("requesting Quit while both rooms are saving")
                model.quit()
                try await Task.sleep(for: .milliseconds(300))
                guard sqlite3_exec(db, "ROLLBACK", nil, nil, nil) == SQLITE_OK else {
                    throw ShadowError.conflict("Cannot release writer")
                }
                var alerts = Set<UUID>()
                for i in 1...2 {
                    let deadline = ContinuousClock.now + .seconds(6)
                    while model.error.map({ alerts.contains($0.id) }) ?? true, ContinuousClock.now < deadline {
                        try await Task.sleep(for: .milliseconds(50))
                    }
                    try await Task.sleep(for: .milliseconds(600))
                    guard let error = model.error, error.message == "Message not sent", alerts.insert(error.id).inserted,
                          second.string == later else {
                        throw ShadowError.conflict("Missing distinct recovery action \(i) after simultaneous failed sends")
                    }
                    let alert = window.attachedSheet ?? NSApp.modalWindow ?? window
                    try auditWindow(alert, at: "pair-recovery-\(i)", expecting: ["Copy Unsent Text", "OK"], press: "OK")
                }
                try await Task.sleep(for: .milliseconds(500))
                guard model.error == nil, try await c.tasks(roomID: room.id).isEmpty, try await c.tasks(roomID: other.id).isEmpty else {
                    throw ShadowError.conflict("Unexpected tasks after failed sends")
                }
                report("both recoveries dismissed, quitting")
                model.quit()
                return
            }
            if mode.hasSuffix("-quit") {
                report("requesting Quit with a blocked send and a new draft")
                if mode == "active-quit" {
                    answerQuit("Cancel") {
                        answerQuit("Quit") {}
                        model.quit()
                    }
                }
                model.quit()
                if mode == "failed-quit" {
                    let limit = ContinuousClock.now + .seconds(12)
                    while model.error == nil && ContinuousClock.now < limit {
                        try await Task.sleep(for: .milliseconds(40))
                    }
                } else {
                    try await Task.sleep(for: .milliseconds(400))
                }
            }
            guard sqlite3_exec(db, "ROLLBACK", nil, nil, nil) == SQLITE_OK else {
                throw ShadowError.conflict("Could not release fixture writer")
            }
            if mode == "failed-quit" || changed {
                try await Task.sleep(for: .milliseconds(600))
                if changed {
                    guard model.error?.nextStep?.contains("selected agent left") == true else {
                        throw ShadowError.conflict("Recipient rejection did not preserve the reason")
                    }
                    report("stale recipient rejected without fallback")
                }
                guard model.error?.message == "Message not sent", editor.string == next,
                      try await c.tasks(roomID: room.id).isEmpty,
                      try await c.messages(roomID: room.id).isEmpty else {
                    throw ShadowError.conflict("Quit hid the failed save or lost one of the drafts")
                }
                let alert = window.attachedSheet ?? NSApp.modalWindow ?? window
                if environment["SHADOWCODE_PROBE_SHOT"] == "1" { try saveWindow(alert, as: "quit-error") }
                try auditWindow(alert, at: mode, expecting: ["Copy Unsent Text", "OK"], press: "OK")
                try await Task.sleep(for: .milliseconds(500))
                guard model.error == nil, editor.string == next else {
                    throw ShadowError.conflict("Cannot dismiss the failed send")
                }
                report("quit cancelled, recovery control and next draft available, requesting Quit again")
                model.quit()
                return
            }
            if mode.hasSuffix("-quit") {
                report("writer released after Quit request")
                try await Task.sleep(for: .seconds(12))
                throw ShadowError.timeout("Quit did not complete after the save")
            }
            let end = ContinuousClock.now + .seconds(10)
            while try await c.draft(roomID: room.id)?.body != next || model.messages.isEmpty {
                guard model.error == nil, ContinuousClock.now < end else { throw ShadowError.timeout("Next draft was lost") }
                try await Task.sleep(for: .milliseconds(40))
            }
            guard editor.string == next, model.messages.map(\.body) == [first],
                  try await c.tasks(roomID: room.id).map(\.objective) == [first],
                  try await c.tasks(roomID: other.id).isEmpty, try await c.draft(roomID: other.id) == nil else {
                throw ShadowError.conflict("The first submission was changed or repeated")
            }
            try auditWindow(window, at: "send-again", expecting: ["Send"])
            report("delayed send recovered one task and the next draft")
            answerQuit("Quit") {}
            model.quit()
            return
        }
        throw ShadowError.timeout("The composer did not appear")
    }

    /// Insert text into our own editor and quit in the same turn of the run loop.
    /// Do not give the ordinary delayed autosave a chance to mask a lost edit.
    static func checkDraft(_ model: AppModel, project: URL, mode: String) async throws {
        let reopen = mode == "draft-reopen"
        let expected = "Unsent draft 🦉"
        let c = model.coordinator
        let room: Room
        let initial = reopen ? expected : (mode == "draft-older" ? "Older text" : "")
        if mode != "draft" {
            guard let first = model.rooms.first, model.rooms.count == 1,
                  try await c.draft(roomID: first.id)?.body ?? "" == initial,
                  try await c.messages(roomID: first.id).isEmpty,
                  model.allTasks.isEmpty else { throw ShadowError.conflict("Draft did not survive Quit.") }
            room = first
        } else {
            guard model.rooms.isEmpty else { throw CocoaError(.fileWriteFileExists) }
            let w = try await c.addWorkspace(name: "Studio", folder: project)
            room = try await c.createRoom(workspaceID: w.id, title: "Unsent", agentIDs: [])
            await model.reloadAll()
        }
        model.selection = .room(room.id)
        let limit = ContinuousClock.now + .seconds(8)
        while ContinuousClock.now < limit {
            if let view = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" && $0.isVisible })?.contentView,
               let text = field(view), text.string == initial {
                if !reopen {
                    text.insertText(expected, replacementRange: NSRange(location: 0, length: (initial as NSString).length))
                    guard text.string == expected else { throw ShadowError.conflict("Could not type into the composer.") }
                }
                report(reopen ? "draft reopened" : "draft typed")
                model.quit()
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        throw ShadowError.timeout("The expected draft was missing from the composer.")
    }

    static func inspectSetup(_ model: AppModel) async throws {
        guard model.agents.isEmpty, model.workspaces.isEmpty,
              let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" && $0.isVisible }) else {
            throw ShadowError.conflict("Setup requires a clean test workspace.")
        }
        let choices = ["Choose Agents…", "Get a Local Model…", "Open a Project Folder…"]
        try await Task.sleep(for: .milliseconds(400))
        try saveWindow(window, as: "start")
        try auditWindow(window, at: "start", expecting: choices, press: "Choose Agents…")
        try await Task.sleep(for: .milliseconds(600))
        guard model.showOnboarding, model.onboarding?.step == .welcome, model.onboarding?.located == false else {
            throw ShadowError.conflict("Setup did not open on Welcome before agent discovery.")
        }
        try auditWindow(window, at: "welcome", expecting: ["Skip Setup", "Get Started"], press: "Skip Setup")
        try await Task.sleep(for: .milliseconds(600))
        guard !model.showOnboarding, model.agents.isEmpty, model.installedModels.isEmpty else {
            throw ShadowError.conflict("Skip Setup did not return to an empty workspace.")
        }
        try auditWindow(window, at: "skipped", expecting: choices)
        // Starting from a specific agent should open that agent's discovery
        // step, without launching it or making the user pick it a second time.
        model.selection = .agents
        try await Task.sleep(for: .milliseconds(600))
        let card = "Hermes Agent, Found on this Mac"
        try auditWindow(window, at: "directory", expecting: [card], press: card)
        try await Task.sleep(for: .milliseconds(600))
        guard model.showAddAgent else { throw ShadowError.conflict("Directory did not open Add Agent") }
        if let sheet = window.attachedSheet {
            let prior = sheet.appearance
            defer { sheet.appearance = prior }
            for (name, appearance) in [("agent-discovery", NSAppearance.Name.aqua), ("agent-discovery-dark", .darkAqua)] {
                sheet.appearance = NSAppearance(named: appearance)
                try await Task.sleep(for: .milliseconds(250))
                try saveWindow(sheet, as: name)
            }
        }
        guard try await !model.coordinator.activityLog().contains(where: { $0.text.contains("handshake") }) else {
            throw ShadowError.conflict("Discovery started a connection check on its own")
        }
        try auditWindow(window, at: "discovery", expecting: ["Check Connection", "Back", "Cancel"], press: "Check Connection")
        let deadline = ContinuousClock.now + .seconds(15)
        while try await !model.coordinator.activityLog().contains(where: { $0.text == "Hermes handshake passed" }) {
            guard ContinuousClock.now < deadline else { throw ShadowError.timeout("Fixture connection did not finish") }
            try await Task.sleep(for: .milliseconds(50))
        }
        try await Task.sleep(for: .milliseconds(250))
        try auditWindow(window, at: "connection", expecting: ["Check Again", "Back", "Continue"])
        guard let sheet = window.attachedSheet else { throw ShadowError.conflict("No agent setup sheet") }
        try saveWindow(sheet, as: "agent-checked")
        try press(in: sheet, key: "\r", code: 36, modifiers: .command)
        let retryDeadline = ContinuousClock.now + .seconds(15)
        while try await model.coordinator.activityLog().filter({ $0.text == "Hermes handshake passed" }).count < 2 {
            guard ContinuousClock.now < retryDeadline else { throw ShadowError.timeout("Keyboard check did not finish") }
            try await Task.sleep(for: .milliseconds(50))
        }
        try await Task.sleep(for: .milliseconds(250))
        try auditWindow(window, at: "checked-again", expecting: ["Check Again", "Back", "Continue"], press: "Back")
        report("Command-Return repeated the fixture check. No agent saved.")
        try await Task.sleep(for: .milliseconds(450))
        try auditWindow(window, at: "choose-again", expecting: ["Cancel", "Hermes, Found on this Mac"], press: "Cancel")
        try await Task.sleep(for: .milliseconds(500))
        guard !model.showAddAgent, model.agents.isEmpty, model.workspaces.isEmpty else {
            throw ShadowError.conflict("Cancelling agent discovery changed the workspace")
        }
        try auditWindow(window, at: "directory-return", expecting: ["Add Agent"], press: "Add Agent")
        try await Task.sleep(for: .milliseconds(600))
        try auditWindow(window, at: "all-agents", expecting: ["Cancel", "Hermes, Found on this Mac"])
        guard let gallery = window.attachedSheet else { throw ShadowError.conflict("No gallery sheet") }
        try press(in: gallery, key: "\u{1b}", code: 53, modifiers: [])
        try await Task.sleep(for: .milliseconds(500))
        guard !model.showAddAgent, model.agents.isEmpty else {
            throw ShadowError.conflict("Generic Add Agent reused the last selection")
        }
        model.selection = nil
    }

    static func inspectEmptyRoom(_ room: Room, model: AppModel, expected: String) async throws {
        await model.reloadAll()
        model.selection = .room(room.id)
        try await Task.sleep(for: .milliseconds(400))
        guard let window = NSApp.windows.first(where: { $0.identifier?.rawValue == "main" && $0.isVisible }) else {
            throw CocoaError(.fileReadUnknown)
        }
        let name = model.agents.isEmpty ? "first-agent" : "choose-agents"
        try auditWindow(window, at: name, expecting: [expected, "Participants"])
        try saveWindow(window, as: name)
    }

    /// Walk only the fixture's window, on the actor that owns the SwiftUI graph.
    /// Avoid system menus and never request Accessibility access to other apps.
    static func auditWindow(_ window: NSWindow, at size: String, expecting required: [String], press: String? = nil) throws {
        func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
            var result: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, key as CFString, &result) == .success else { return nil }
            return result
        }
        func text(_ element: AXUIElement, _ key: String) -> String? {
            guard let value = attribute(element, key) as? String,
                  !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            return value
        }
        var targets: [AXUIElement] = []
        var names: [String] = []
        var unnamed = 0
        func visit(_ element: AXUIElement, depth: Int) {
            guard depth < 48, let role = text(element, kAXRoleAttribute), role != kAXMenuBarRole else { return }
            let title = text(element, kAXTitleAttribute) ?? text(element, kAXDescriptionAttribute)
            let subrole = text(element, kAXSubroleAttribute) ?? ""
            if [kAXButtonRole, kAXPopUpButtonRole, kAXMenuButtonRole, kAXCheckBoxRole].contains(role),
               !["AXCloseButton", "AXMinimizeButton", "AXZoomButton", "AXFullScreenButton",
                 "AXDecrementArrow", "AXIncrementArrow", "AXDecrementPage", "AXIncrementPage"].contains(subrole) {
                if let title {
                    names.append(title)
                    if title == press && role == kAXButtonRole { targets.append(element) }
                } else { unnamed += 1 }
            }
            let children = attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
            for child in children { visit(child, depth: depth + 1) }
        }
        let app = AXUIElementCreateApplication(getpid())
        let windows = attribute(app, kAXWindowsAttribute) as? [AXUIElement] ?? []
        for item in windows where text(item, kAXTitleAttribute) == window.title || windows.count == 1 {
            visit(item, depth: 0)
        }
        let missing = required.filter { !names.contains($0) }
        report("AX \(size) controls=\(names.count) unnamed=\(unnamed) missing=\(missing)")
        guard unnamed == 0, missing.isEmpty else {
            throw ShadowError.conflict("Accessibility check failed in \(size)")
        }
        if let press {
            guard targets.count == 1,
                  AXUIElementPerformAction(targets[0], kAXPressAction as CFString) == .success else {
                throw ShadowError.conflict("Could not activate \(press) in \(size)")
            }
        }
    }

    /// Render only the fixture view. The accessibility tree is checked separately
    /// because native window decorations need not appear in a view cache.
    static func saveWindow(_ window: NSWindow, as name: String) throws {
        guard let content = window.contentView else { throw CocoaError(.fileReadUnknown) }
        let view = content.superview ?? content
        view.layoutSubtreeIfNeeded()
        let rect = view.bounds
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: rect) else {
            throw CocoaError(.fileWriteUnknown)
        }
        view.cacheDisplay(in: rect, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try png.write(to: root.appendingPathComponent(name + ".png"))
    }

    /// Dispatch only inside the fixture window. No global events or permission dialogs.
    static func press(in target: NSWindow, key: String, code: UInt16, modifiers: NSEvent.ModifierFlags) throws {
        guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: target.windowNumber, context: nil,
            characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: code),
            target.performKeyEquivalent(with: event) else {
            throw ShadowError.conflict("Shortcut \(code) was not handled by the test window")
        }
    }

    static func reviewAndReturn(_ window: NSWindow, model: AppModel) async throws {
        guard let pending = model.pendingApprovals.first?.id, window.attachedSheet == nil else {
            throw ShadowError.conflict("Expected one pending review")
        }
        try press(in: window, key: "r", code: 15, modifiers: .command)
        try await Task.sleep(for: .milliseconds(450))
        guard let sheet = window.attachedSheet else { throw ShadowError.conflict("Review did not open") }
        try saveWindow(sheet, as: "approval-review")
        try press(in: sheet, key: "\u{1b}", code: 53, modifiers: [])
        try await Task.sleep(for: .milliseconds(450))
        guard window.attachedSheet == nil, model.pendingApprovals.map(\.id) == [pending] else {
            throw ShadowError.conflict("Closing the review changed the approval")
        }
        report("Command-R opened review. Escape returned to the same pending approval.")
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
            try auditWindow(window, at: name, expecting: ["Participants", "Deny", "Review…", "Approve Once",
                                                         "Pause", "Send", "Stop", "Attach files", "Message actions"])
            try saveWindow(window, as: name)
            guard model.transcriptAtEnd else {
                throw ShadowError.conflict("Approval controls are below the visible transcript in \(name)")
            }
        }
        try await reviewAndReturn(window, model: model)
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
        var environment = LaunchSpec.baseEnvironment(home: home.path)
        if ProcessInfo.processInfo.environment["SHADOWCODE_PROBE_STREAM"] == "1" {
            environment["FAKE_ACP_ROOM_STREAM"] = "1"
        }
        let spec = LaunchSpec(executable: file, environment: environment,
                              workingDirectory: workingDirectory, grace: 1)
        return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory, stderrLog: nil, knownSecrets: [])
    }
}
#endif
