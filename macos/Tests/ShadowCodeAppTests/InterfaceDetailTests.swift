import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// Find, drafts with files, undo, project removal and the consent text.
@MainActor @Suite(.serialized) struct InterfaceDetailTests {
    func say(_ text: String, in room: Room, _ app: InterfaceFixture, at date: Date = .now) async throws -> Message {
        let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: "ada", correlationID: "c-\(UUID())", objective: text, state: .succeeded)
        let message = Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .agent("ada"), correlationID: task.correlationID,
                              createdAt: date, body: text, taskID: task.id)
        try await app.coordinator.store.createTask(task, message: message)
        return message
    }

    // MARK: SC-049, SC-010

    @Test func findReadsTheMessagesOncePerChange() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let first = try await say("apple pie", in: room, app, at: .now.addingTimeInterval(-3))
        let second = try await say("pear and apple", in: room, app, at: .now.addingTimeInterval(-2))
        await app.model.reloadAll()
        app.model.selection = .room(room.id)
        #expect(await eventually { app.model.messages.count == 2 })
        let finder = MessageFinder()
        let view = HostedView(VStack { FindBar(finder: finder); Color.clear }, model: app.model, size: CGSize(width: 600, height: 300))
        await view.settle(0.5)
        let field = try #require(view.views(NSTextField.self).first)
        view.window.makeFirstResponder(field)
        func type(_ text: String) { (view.window.firstResponder as? NSTextView)?.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0)) }
        type("app")
        await view.settle(0.5)
        #expect(await eventually { finder.scans == 1 && finder.needle == "app" })
        #expect(finder.matches == [first.id, second.id])
        #expect(app.model.findMatchID == first.id)
        #expect(await eventually { app.spoken.map(\.text) == ["2 matches"] })
        // Quick typing is one search.
        // The pause is long here: on a slow Mac the letters themselves take longer than the usual one.
        finder.pause = .seconds(2)
        for letter in ["l", "e", " "] { type(letter); await view.settle(0.03) }
        #expect(await eventually { finder.needle == "apple" })
        await view.settle(0.3)
        finder.pause = .milliseconds(120)
        #expect(finder.scans == 2)
        #expect(finder.needle == "apple")
        #expect(await view.press("Next match"))
        await view.settle(0.3)
        #expect(app.model.findMatchID == second.id)
        #expect(await eventually { app.spoken.last?.text == "2 of 2" })
        #expect(finder.scans == 2, "moving between matches reads nothing")
        // A reply arriving while Find is open is found, and the place is kept.
        let third = try await say("another apple", in: room, app)
        await app.model.loadRoom(room.id)
        await view.settle(0.5)
        #expect(await eventually { finder.scans == 3 && finder.matches.count == 3 })
        #expect(finder.matches == [first.id, second.id, third.id])
        #expect(app.model.findMatchID == second.id)
        type("zzz")
        await view.settle(0.5)
        #expect(await eventually { finder.matches.isEmpty && app.model.findMatchID == nil })
        #expect(await eventually { app.spoken.last?.text == "Not found" })
        view.close()
        await app.close()
    }

    // MARK: SC-031

    @Test func attachedFilesStayWithTheDraftAndMissingOnesAreMarked() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let kept = app.project.appendingPathComponent("kept.txt"), lost = app.project.appendingPathComponent("lost.txt")
        for file in [kept, lost] { try "x".write(to: file, atomically: true, encoding: .utf8) }
        app.model.stageDraft(Draft(roomID: room.id, body: "Look at these", attachments: [kept.path, lost.path]))
        try await app.model.flushDraft(room.id)
        try FileManager.default.removeItem(at: lost)
        app.model.selection = .room(room.id)
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1)
        #expect(view.views(NSTextView.self).contains { $0.string == "Look at these" })
        let labels = await view.elements().map(\.label)
        #expect(labels.contains("Remove attachment kept.txt"))
        #expect(await view.elements().contains { $0.label == "Remove attachment lost.txt" && $0.value == "Missing" })
        try view.shoot("composer-attachments")
        // Removing one is saved, and so is a draft with files and no text yet.
        #expect(await view.press("Remove attachment lost.txt"))
        await view.settle(1)
        #expect(try await app.coordinator.draft(roomID: room.id)?.attachments == [kept.path])
        view.close()
        await app.close()
    }

    @Test func aDraftKeepsItsFilesInTheLibrary() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let start = Date.now
        try await app.coordinator.saveDraft(Draft(roomID: room.id, body: "", attachments: ["/x/a.txt"], updatedAt: start))
        #expect(try await app.coordinator.draft(roomID: room.id)?.attachments == ["/x/a.txt"])
        // Sending clears both, and a late autosave of the same moment does not bring them back.
        try await app.coordinator.saveDraft(Draft(roomID: room.id, body: "", updatedAt: start))
        #expect(try await app.coordinator.draft(roomID: room.id) == nil)
        try await app.coordinator.saveDraft(Draft(roomID: room.id, body: "old", attachments: ["/x/a.txt"], updatedAt: start))
        #expect(try await app.coordinator.draft(roomID: room.id) == nil)
        #expect(try await app.coordinator.store.schemaVersion() == 8, "older versions can still open the library")
        await app.close()
    }

    // MARK: SC-074

    @Test(arguments: [("completed", "Completed"), ("in_progress", "In progress"), ("failed", "Failed"), ("pending", "Waiting")])
    func aToolRowSaysHowItWent(status: String, words: String) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let call = ToolCallRecord(id: 1, taskID: "t", roomID: "r", callID: "c", title: "Read notes.md", kind: "read", status: status, startedAt: .now, updatedAt: .now)
        let view = HostedView(ToolCallRow(call: call), model: app.model, size: CGSize(width: 400, height: 60))
        let elements = await view.elements()
        let row = try #require(elements.first { ($0.label + $0.value).contains("Read notes.md") })
        #expect(row.value.contains(words), "\(row.label) | \(row.value)")
        #expect(!elements.contains { ($0.label + $0.value).contains("Selected") || ($0.label + $0.value).contains("Dotted") })
        view.close()
        await app.close()
    }

    /// The same rows where the app shows them, under a reply whose tool log is open. Each is one
    /// piece of text: its label names the call and its value says how the call went. (With the
    /// app's design version, a combined element that holds selectable text has no role unless it
    /// is marked as text, and macOS then files the words under another attribute.)
    @Test func toolRowsInARoomAreTextThatSaysHowEachCallWent() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Tools")
        let agent = app.agents[0]
        let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: agent.id, correlationID: "c-tools", objective: "Read the notes", state: .succeeded)
        try await app.coordinator.store.createTask(task, message: Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .agent(agent.id),
                                                                           correlationID: task.correlationID, createdAt: .now.addingTimeInterval(-60), body: "Read the notes", taskID: task.id))
        try await app.coordinator.store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .agent(agent.id), recipient: .user,
                                                       correlationID: task.correlationID, createdAt: .now.addingTimeInterval(-30), body: "Done reading.", taskID: task.id, complete: true))
        let statuses = [("completed", "Completed"), ("in_progress", "In progress"), ("failed", "Failed"), ("pending", "Waiting")]
        for (status, _) in statuses {
            try await app.coordinator.store.recordToolCall(taskID: task.id, roomID: room.id, callID: "call-\(status)", title: "Open \(status).md", kind: "read", status: status)
        }
        await app.model.reloadAll()
        app.model.selection = .room(room.id)
        await app.model.loadRoom(room.id)
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1)
        #expect(await eventually { await view.press("4 tool calls") }, "the tool log opens the way VoiceOver opens it")
        #expect(await eventually { await view.elements().contains { ($0.label + $0.value).contains("Open pending.md") } })
        let elements = await view.elements()
        for (status, words) in statuses {
            let row = try #require(elements.first { ($0.label + $0.value).contains("Open \(status).md") }, "no row for the \(status) call")
            #expect(row.role == "AXStaticText", "\(status): \(row.role)")
            #expect(row.label == "Open \(status).md, read", "\(status): \(row.label)")
            #expect(row.value == words, "\(status): \(row.label) | \(row.value)")
        }
        // No status symbol is read by its own name anywhere in the window.
        #expect(!elements.contains { ($0.label + $0.value).contains("Selected") || ($0.label + $0.value).contains("Dotted") })
        view.close()
        await app.close()
    }

    /// A room's row in the sidebar is built the same way, without selectable text. It says
    /// pinned, paused and archived in words; its symbol alone would not be read.
    @Test func aRoomRowSaysPinnedPausedAndArchived() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        _ = try await app.room("Plain room")
        let pinned = try await app.room("Pinned room"), paused = try await app.room("Paused room")
        let archived = try await app.room("Archived room"), both = try await app.room("Pinned paused room")
        try await app.coordinator.setPinned(true, roomID: pinned.id)
        try await app.coordinator.setPaused(true, roomID: paused.id)
        try await app.coordinator.setArchived(true, roomID: archived.id)
        try await app.coordinator.setPinned(true, roomID: both.id)
        try await app.coordinator.setPaused(true, roomID: both.id)
        await app.model.reloadAll()
        app.model.showArchived = true
        let view = HostedView(SidebarView(), model: app.model, size: CGSize(width: 260, height: 600))
        #expect(await eventually { await view.elements().contains { $0.label == "Archived room" } })
        let elements = await view.elements()
        for (title, words) in [("Plain room", ""), ("Pinned room", "Pinned"), ("Paused room", "Paused"), ("Archived room", "Archived"), ("Pinned paused room", "Pinned, Paused")] {
            let row = try #require(elements.first { $0.label == title }, "no row for \(title)")
            #expect(row.role == "AXStaticText", "\(title): \(row.role)")
            #expect(row.value == words, "\(title): \(row.value)")
        }
        view.close()
        await app.close()
    }

    /// The result of a connection check: a tick or a cross alone tells a VoiceOver user nothing.
    @Test func aConnectionCheckSaysWhichStepFailed() async throws {
        let app = try await InterfaceFixture(agents: [])
        let check = HealthCheck(outcome: .failed, summary: "The agent did not answer.", steps: [
            .init(name: "Find the program", passed: true, detail: "/opt/agent"), .init(name: "Start a session", passed: false, detail: "No reply")], reply: nil, duration: .zero)
        let view = HostedView(CheckResultView(check: check).padding(20), model: app.model, size: CGSize(width: 420, height: 300))
        let elements = await view.elements()
        for (name, words) in [("Find the program", "Find the program: passed. /opt/agent"), ("Start a session", "Start a session: failed. No reply")] {
            let found = elements.filter { ($0.label + $0.value).contains(name) }
            #expect(found.count == 1 && found[0].role == "AXStaticText" && found[0].label + found[0].value == words,
                    "\(name): \(found.map { "\($0.role) \($0.label) | \($0.value)" })")
        }
        #expect(!elements.contains { $0.value == "No reply" || $0.value == "/opt/agent" }, "a step's detail is read with its name, not again")
        view.close()
        await app.close()
    }

    /// An agent's picture beside its name would be read as the name a second time, and a tool
    /// call without a title already shows its kind in the title's place.
    @Test func aRowReadsANameOnce() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Work"), agent = app.agents[0]
        let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: agent.id, correlationID: "c-once", objective: "Sort the files", state: .running)
        func read(_ view: some View) async -> [String] {
            let hosted = HostedView(view.padding(), model: app.model, size: CGSize(width: 520, height: 260))
            let words = await hosted.elements().map { $0.label.isEmpty ? $0.value : $0.label }
            hosted.close()
            return words
        }
        for (place, words) in [("a compact task", await read(CompactTaskRow(task: task))), ("an agent's row", await read(ConnectedAgentRow(agent: agent))),
                               ("a mention", await read(ComposerView(room: room).suggestion(agent, chosen: false, directory: app.model.agents))), ("an activity row", await read(ActivityTaskRow(task: task)))] {
            let names = words.flatMap { $0.components(separatedBy: ", ") }.filter { $0 == "Ada" }
            #expect(names.count == 1, "\(place): \(words)")
        }
        let approval = try await app.approval("a", in: room)
        let hand = await read(HStack { WaitingHand(count: 2) })
        #expect(hand.contains("2 approval requests waiting"), "\(hand)")
        let card = await read(ApprovalCard(approval: approval))
        #expect(card.contains { $0.hasPrefix("Ada wants to") } && !card.contains("Ada"), "a request's card: \(card)")

        for (title, words) in [("", "execute"), ("Read notes.md", "Read notes.md, execute")] {
            let call = ToolCallRecord(id: 1, taskID: "t", roomID: "r", callID: "c", title: title, kind: "execute", status: "failed", startedAt: .now, updatedAt: .now)
            let row = await read(ToolCallRow(call: call))
            #expect(row.contains(words), "a tool call titled \"\(title)\": \(row)")
        }
        await app.close()
    }

    /// The other rows that are read as one element and hold selectable text, and the memory bar.
    /// Each is text in every style, with all of its words where VoiceOver looks for them.
    @Test func rowsReadAsOneElementAreText() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        func check(_ view: some View, opening section: String? = nil, _ words: [String], label: String = "") async throws {
            let hosted = HostedView(view.padding(), model: app.model, size: CGSize(width: 620, height: 620))
            await hosted.settle()
            if let section { #expect(await eventually { await hosted.press(section) }, "\(section) opens the way VoiceOver opens it") }
            #expect(await eventually { await hosted.elements().contains { ($0.label + $0.value).contains(words[0]) || (!label.isEmpty && $0.label == label) } })
            let elements = await hosted.elements()
            for word in words {
                let row = try #require(elements.first { ($0.label + $0.value).contains(word) || (!label.isEmpty && $0.label == label) }, "no element says \(word)")
                #expect(row.role == "AXStaticText", "\(word): \(row.role)")
                #expect(row.label == label && row.value.contains(word), "\(word): \(row.label) | \(row.value)")
            }
            hosted.close()
        }

        let release = try #require(RuntimeInstall.release(for: .opencode))
        try await check(RuntimeInstallPanel(release: release, done: {}), opening: "Source and checksum", [release.sha256])
        try await check(OpenClawSetupPanel(done: {}), opening: "Checksums ShadowCode expects", OpenClawInstall.pinned.map(\.sha256))

        let room = try await app.room("Quick")
        _ = try await say("Read the notes aloud", in: room, app)
        await app.model.loadQuickChat()
        try await check(QuickChatView(focusToken: 0, close: {}), ["Read the notes aloud"])

        let thread: JSONValue = .object(["threadId": .string("1"), "projectId": .string("a"), "title": .string("Thread")])
        let item: JSONValue = .object(["type": .string("assistant_message"), "text": .string("All tests ran."), "textTruncated": .bool(true)])
        app.model.bridge.snapshot.threads = [T3Thread(id: "1", projectID: "a", title: "Thread", status: .completed, providerInstanceID: "codex", model: "gpt")]
        app.model.bridge.selectedThreadID = "1"
        app.model.bridge.detail = T3ThreadDetail(.object(["thread": thread, "items": .array([item])]))
        try #require(app.model.bridge.detail?.items.count == 1)
        try await check(ThreadDetailView(), ["Agent reply, All tests ran., Shortened by T3 Code."])

        let memory = ResourceSnapshot(measuredAt: .now, totalBytes: 16 << 30, availableBytes: 4 << 30, modelBytes: nil, modelID: nil, appBytes: 1 << 30,
                                      agentBytes: 0, agentProcesses: 0, generation: nil, activeRequests: 0, waitingRequests: 0)
        try await check(MemoryBar(snapshot: memory), ["12 GB of 16 GB"], label: "Memory in use")
        await app.close()
    }

    /// Every other place that gives VoiceOver its words as a value of their own.
    @Test func valuesInWordsReachVoiceOver() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Plan")
        app.model.plans["\(room.id):\(app.agents[0].id)"] = [PlanStep(id: 1, text: "Read", status: "completed"), PlanStep(id: 2, text: "Write", status: "in_progress")]
        app.model.openClawSetup = OpenClawSetupState(folder: app.root, step: .verifying("Node.js", fraction: 0.4))
        let release = try #require(RuntimeInstall.release(for: .opencode))
        app.model.runtimeInstalls[.opencode] = RuntimeInstallState(release: release, step: .downloading(received: 30, total: 100))
        let view = HostedView(VStack(alignment: .leading, spacing: 12) {
            PlanSection(room: room)
            SpokenTimer("Working for", since: .now.addingTimeInterval(-3600))
            OpenClawSetupPanel(done: {})
            RuntimeInstallPanel(release: release, done: {})
            ShortcutRecorder()
        }.padding(), model: app.model, size: CGSize(width: 620, height: 900))
        let elements = await view.elements()
        func spoken(_ element: HostedView.Element) -> String {
            element.value + "|" + (element.object.perform(NSSelectorFromString("accessibilityValueDescription"))?.takeUnretainedValue() as? String ?? "")
        }
        for (role, name, words) in [("AXStaticText", "Read", "completed|"), ("AXStaticText", "Write", "in progress|"), ("AXStaticText", "Working for", "1 hour"),
                                    ("AXProgressIndicator", "Node.js", "0.4|40 percent"), ("AXProgressIndicator", "Downloading", "0.3|30 percent")] {
            let element = try #require(elements.first { $0.role == role && $0.label.contains(name) }, "no \(role) for \(name)")
            #expect(spoken(element).hasPrefix(words), "\(name): \(spoken(element))")
        }
        let shortcut = try #require(elements.first { $0.role == "AXButton" && $0.label == "Quick Chat shortcut" })
        #expect(!shortcut.value.isEmpty)
        view.close()
        await app.close()
    }

    // MARK: SC-032, SC-029

    @Test(arguments: ["Ada", "Both", "both"])
    func matchingDisplayNamesStillOfferTwoDistinctEdits(first: String) async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        let path = app.project.appendingPathComponent("notes.md").path
        func proposed(_ id: String, _ line: String) -> EditConflict.Candidate {
            .init(approvalID: id, taskID: id, agentID: id, agentName: id == "one" ? first : "Ada",
                  diff: .init(path: path, oldText: "Old\n", newText: line + "\n", insideWorkspace: true),
                  changedLineRange: 1...1)
        }
        let conflict = EditConflict(id: "overlap", roomID: "one", path: path, baseText: "Old\n",
                                    first: proposed("one", "Left"), second: proposed("two", "Right"),
                                    overlappingLines: 1...1, hunks: [])
        let view = HostedView(ConflictResolutionSheet(conflict: conflict), model: app.model,
                              size: CGSize(width: 720, height: 640))
        let elements = await view.elements()
        let choices = elements.filter { $0.role == "AXButton" }.map(\.label)
        let both = first == "Ada" ? "Keep both edits by Ada" : "Keep both \(first) and Ada"
        for label in ["Keep \(first) (first)", "Keep Ada (second)", both] {
            #expect(choices.filter { $0 == label }.count == 1)
        }
        #expect(!choices.contains("Keep Ada"))
        #expect(!choices.contains { $0.lowercased() == "keep both" })
        view.close()
        await app.close()
    }

    @Test func theConflictResultSaysWhoseEditWasKept() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        do {
            let room = try await app.room("Overlap")
            let banner = HostedView(ConflictBanner(room: room), model: app.model, size: CGSize(width: 488, height: 100))
            defer { banner.close() }
            let cases: [(EditConflictResolution, String, String)] = [
                (.keepFirst, "Bo", "Kept Ada’s edit"),
                (.keepSecond, "Bo", "Kept Bo’s edit"),
                (.keepBoth, "Bo", "Kept both edits"),
                (.keepBase, "Bo", "Kept the original lines"),
                (.keepFirst, "Ada", "Kept Ada’s first edit"),
                (.keepSecond, "Ada", "Kept Ada’s second edit")
            ]
            for (choice, second, outcome) in cases {
                app.model.lastConflictResolution = ResolvedEditConflict(
                    conflictID: "c", roomID: room.id, path: "/x/notes.md", firstAgentName: "Ada",
                    secondAgentName: second, choice: choice, beforeResolutionText: "", afterResolutionText: "")
                let elements = await banner.elements()
                #expect(elements.contains { ($0.label + $0.value).contains("\(outcome) in notes.md.") })
                let undo = try #require(elements.first { $0.label == "Undo conflict resolution in notes.md" })
                let frame = banner.frame(of: undo)
                #expect(!frame.isEmpty && banner.hosting.bounds.contains(frame))
            }
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test(arguments: [false, true])
    func theWideInspectorShowsCurrentWorkAfterBeingHidden(initiallyOpen: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let first = try await app.room("First")
            let second = try await app.room("Second")
            let model = app.model
            model.selection = .room(first.id)
            model.showInspector = initiallyOpen
            await model.loadRoom(first.id)
            let view = HostedView(RootView(), model: model, size: CGSize(width: 1180, height: 760))
            defer { view.close() }
            func panelCount() async -> Int {
                await view.settle(0.5)
                return await view.elements().filter { $0.label == "Changed files" || $0.value == "Changed files" }.count
            }
            #expect(await panelCount() == (initiallyOpen ? 1 : 0))
            if !initiallyOpen {
                model.inspectorVisible = true
                #expect(await panelCount() == 1)
            }
            model.inspectorVisible = false
            #expect(await panelCount() == 0)
            model.selection = .room(second.id)
            await model.loadRoom(second.id)
            let update = PlanStep(id: 1, text: "Check the new room", status: "in_progress")
            await model.handle(.plan(roomID: second.id, agentID: app.agents[0].id, steps: [update]))
            model.inspectorVisible = true
            #expect(await panelCount() == 1)
            #expect(await view.elements().contains { ($0.label + $0.value).contains("Check the new room") })
            model.presentationMode = true
            #expect(await panelCount() == 0)
            #expect(model.showInspector)
            model.presentationMode = false
            #expect(await panelCount() == 1)
            model.selection = .room(first.id)
            await model.loadRoom(first.id)
            #expect(await panelCount() == 1)
            #expect(await !view.elements().contains { ($0.label + $0.value).contains("Check the new room") })
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test func undoOfAConflictStaysInTheInspectorAfterItsBannerIsClosed() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        app.model.selection = .room(room.id)
        app.model.lastConflictResolution = ResolvedEditConflict(conflictID: "c", roomID: room.id, path: "/x/notes.md", firstAgentName: "Ada",
                                                                secondAgentName: "Bo", choice: .keepFirst, beforeResolutionText: "", afterResolutionText: "")
        app.model.showInspector = false
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1)
        let undo = "Undo conflict resolution in notes.md"
        #expect(await view.elements().filter { $0.label == undo }.count == 1)
        #expect(await view.press("Dismiss"))
        await view.settle(0.5)
        #expect(await !view.elements().contains { $0.label == undo })
        app.model.showInspector = true
        await view.settle(1)
        #expect(await view.elements().contains { $0.label == undo })
        #expect(await view.elements().contains { ($0.label + $0.value).contains("Kept Ada’s edit") })
        view.close()
        await app.close()
    }

    @Test func closingADeletionBannerKeepsItsUndo() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let first = try await app.room("First"), second = try await app.room("Second")
        for room in [first, second] {
            app.model.deleteRoom(room)
            #expect(await eventually { app.model.pendingDeletion?.room.id == room.id })
        }
        app.model.closeDeletionBanner(try #require(app.model.deletionInBanner))
        #expect(app.model.deletionInBanner?.room.id == first.id)
        app.model.undoDelete()
        #expect(await eventually { app.model.rooms.map(\.id) == [second.id] })
        await app.close()
    }

    // MARK: SC-005

    @Test func memoryFollowsSearchAndTheProjectPicker() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let folder = app.root.appendingPathComponent("Second")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let second = try await app.coordinator.addWorkspace(name: "Second", folder: folder)
        for (project, title) in [(app.workspace, "Alpha"), (second, "Beta")] {
            try await app.coordinator.saveMemory(MemoryRecord(workspaceID: project.id, kind: .observation, title: title, body: "Body", source: "You"))
        }
        let room = try await app.room("One")
        app.model.selection = .room(room.id)
        app.model.selection = .memory
        #expect(await eventually { app.model.memories.map(\.title) == ["Alpha"] })
        app.model.showMemory(of: second.id)
        #expect(app.model.memories.isEmpty && !app.model.memoriesLoaded)
        #expect(await eventually { app.model.memories.map(\.title) == ["Beta"] })
        // It stays there after another page, and after a change in the other project.
        app.model.selection = .projects
        app.model.selection = .memory
        try await app.coordinator.saveMemory(MemoryRecord(workspaceID: app.workspace.id, kind: .observation, title: "Gamma", body: "Body", source: "You"))
        await app.model.reloadAll()
        #expect(app.model.memoryWorkspace?.id == second.id)
        #expect(app.model.memories.map(\.title) == ["Beta"])
        let view = HostedView(RootView(), model: app.model)
        #expect(await view.elements().contains { ($0.label + $0.value).contains("Beta") })
        view.close()
        await app.close()
    }

    // MARK: SC-113

    @Test func aRememberedNoteIsListedWhateverMemoryShowedLast() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        try await app.coordinator.saveMemory(MemoryRecord(workspaceID: app.workspace.id, kind: .observation, title: "Alpha", body: "Body", source: "You"))
        _ = try await app.coordinator.send("Remember the milk", roomID: room.id)
        app.model.selection = .room(room.id)
        #expect(await eventually { app.model.messages.contains { $0.body == "Remember the milk" } })
        let message = try #require(app.model.messages.first { $0.body == "Remember the milk" })

        // Nothing is approved. The page says why it is empty, and one button shows the rest.
        app.model.memoryFilter = MemoryView.Filter.approved.rawValue
        app.model.selection = .memory
        #expect(await eventually { app.model.memoriesLoaded })
        let view = HostedView(RootView(), model: app.model)
        func words() async -> String { await view.elements().map { $0.label + $0.value }.joined(separator: "\n") }
        let empty = await words()
        #expect(empty.contains("Nothing under “Approved”") && !empty.contains("Alpha"), "\(empty)")
        #expect(!empty.contains("Check the spelling"), "nothing was searched")
        #expect(await view.press("Show All"))
        #expect(await words().contains("Alpha"))
        #expect(app.settings.string(forKey: "memory.filter") == MemoryView.Filter.all.rawValue, "the choice is remembered")

        app.model.memoryFilter = MemoryView.Filter.approved.rawValue
        app.model.selection = .room(room.id)
        app.model.remember(message)
        #expect(await eventually { app.model.selection == .memory && app.model.memories.count == 2 })
        #expect(await words().contains("Remember the milk"))
        view.close()
        await app.close()
    }

    // MARK: SC-040

    @Test func removingAProjectTakesItsRoomsAndMemoriesButNotItsFolder() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let folder = app.root.appendingPathComponent("Second")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "keep".write(to: folder.appendingPathComponent("keep.txt"), atomically: true, encoding: .utf8)
        let second = try await app.coordinator.addWorkspace(name: "Second", folder: folder)
        let room = try await app.coordinator.createRoom(workspaceID: second.id, title: "Second", agentIDs: ["ada"])
        try await app.coordinator.saveMemory(MemoryRecord(workspaceID: second.id, kind: .observation, title: "Beta", body: "Body", source: "You"))
        let kept = try await app.room("Kept")
        app.model.selection = .room(room.id)
        let view = HostedView(ProjectsView(), model: app.model)
        #expect(await view.elements().contains { $0.label == "Remove project Second" })
        view.close()
        let contents = try await app.coordinator.workspaceContents(second.id)
        #expect(ProjectRemovalText.message(contents) == "This deletes 1 room and 1 memory. It can't be undone. The project folder and its files are not touched.")
        app.model.removeProject(second)
        #expect(await eventually { app.model.workspaces.map(\.id) == [app.workspace.id] && app.model.rooms.map(\.id) == [kept.id] })
        #expect(app.model.selection == nil)
        #expect(try await app.coordinator.memories(workspaceID: second.id).isEmpty)
        #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent("keep.txt").path))
        #expect(app.model.error == nil)
        await app.close()
    }

    @Test func aProjectWithWorkIsNotRemoved() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        try await app.approval("busy", in: room)
        #expect(ProjectRemovalText.message(try await app.coordinator.workspaceContents(app.workspace.id)).contains("Stop its work first"))
        app.model.removeProject(app.workspace)
        #expect(await eventually { app.model.error != nil })
        #expect(app.model.workspaces.count == 1 && app.model.rooms.count == 1)
        await app.close()
    }

    @Test func aSavedTemplateCanBeDeleted() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let mine = try await app.coordinator.saveTemplate(name: "Mine", from: room.id)
        for (id, offered) in [("", false), (RoomTemplate.builtIns[0].id, false), (mine.id, true)] {
            let view = HostedView(RoomEditorSheet(request: .create(workspaceID: nil), templateID: id), model: app.model, size: CGSize(width: 480, height: 620))
            await view.settle(0.6)
            #expect(await view.elements().contains { $0.label.hasPrefix("Delete template") } == offered)
            if offered {
                try await app.coordinator.deleteTemplate(id)
                #expect(try await app.coordinator.roomTemplates().map(\.id) == RoomTemplate.builtIns.map(\.id))
            }
            view.close()
        }
        await app.close()
    }

    // MARK: SC-037

    @Test func thePaletteSpeaksResultsAndMoves() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        for name in ["Plan one", "Plan two"] { _ = try await app.room(name) }
        let view = HostedView(CommandPalette(), model: app.model, size: CGSize(width: 560, height: 420))
        await view.settle(0.6)
        let field = try #require(view.views(NSTextField.self).first)
        view.window.makeFirstResponder(field)
        (view.window.firstResponder as? NSTextView)?.insertText("Plan", replacementRange: NSRange(location: NSNotFound, length: 0))
        await view.settle(0.9)
        let spoken = try #require(app.spoken.last?.text)
        #expect(spoken.hasPrefix("2 results, Plan "), "\(app.spoken)")
        view.close()
        await app.close()
    }

    // MARK: SC-052

    @Test func quickChatReadsOnlyTheEndOfTheConversation() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        for index in 0..<9 { _ = try await say("message \(index)", in: room, app, at: .now.addingTimeInterval(Double(index - 20))) }
        #expect(try await app.coordinator.recentMessages(roomID: room.id, limit: 6).map(\.body) == (3...8).map { "message \($0)" })
        // With an edit, the end of the version shown.
        let all = try await app.coordinator.messages(roomID: room.id)
        try await app.model.editMessage(all[8], newText: "edited")
        let shown = try await app.coordinator.messages(roomID: room.id)
        #expect(try await app.coordinator.recentMessages(roomID: room.id, limit: 6).map(\.id).first == shown.suffix(6).map(\.id).first)
        await app.close()
    }

    // MARK: SC-020

    @Test func theWholeRequestCanBeReadOnTheCard() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let detail = "$ " + (1...40).map { "step\($0)" }.joined(separator: " \\\n  ")
        let request = try await app.approval("long", in: room, detail: detail)
        let view = HostedView(ApprovalCard(approval: request), model: app.model, size: CGSize(width: 600, height: 420))
        await view.settle(0.6)
        let box = try #require(view.views(NSScrollView.self).max { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) })
        #expect(box.frame.height == 160)
        #expect(try #require(box.documentView).frame.height > 500, "every line is laid out, and the box scrolls")
        try view.shoot("card-long-command")
        view.close()
        // The title is never cut either.
        let long = try await app.approval("title", in: room, title: (1...60).map { "word\($0)" }.joined(separator: " "))
        let titled = HostedView(ApprovalCard(approval: long), model: app.model, size: CGSize(width: 600, height: 300))
        await titled.settle(0.6)
        #expect(titled.views(NSScrollView.self).contains { ($0.documentView?.frame.height ?? 0) > 60 && $0.frame.height <= 60 }, "four or more lines, and the title scrolls")
        try titled.shoot("card-long-title")
        titled.close()
        // Hidden text: Approve is off and the card says why.
        let hidden = try await app.approval("hidden", in: room, detail: "$ BUILD_NAME=\(Redactor.placeholder) make")
        let card = HostedView(ApprovalCard(approval: hidden), model: app.model, size: CGSize(width: 600, height: 300))
        await card.settle(0.6)
        #expect(await card.elements().contains { ($0.label + $0.value).contains("can only be denied") })
        await card.press("Approve Once")
        await card.settle(0.3)
        #expect(try await app.coordinator.approvals().allSatisfy { $0.state == .pending })
        try card.shoot("card-hidden-text")
        card.close()
        await app.close()
    }

    // MARK: SC-035

    /// The icon menus say what they are for, not the name of their symbol ("filter", "More").
    @Test func iconMenusSayWhatTheyAreFor() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        try await app.approval("a", in: try await app.room("One"))
        let thread = T3Thread(id: "t", projectID: "p", title: "Fix", status: .completed, providerInstanceID: "codex", model: "test")
        for (view, words) in [(AnyView(InboxView()), "Room filter, All Rooms"), (AnyView(ThreadDetailView().header(thread)), "More actions for this thread")] {
            let hosted = HostedView(view, model: app.model, size: CGSize(width: 700, height: 500))
            await hosted.settle(0.8)
            // macOS 15 has pop-up buttons for these menus.
            let all = await hosted.elements(), menus = all.filter { $0.role.contains("Menu") || $0.role.contains("PopUp") }
            #expect(menus.contains { $0.label == words }, "\(all.map { "\($0.role): \($0.label)" })")
            hosted.close()
        }
        await app.close()
    }

    /// Vivid system colours belong to symbols. Words use the inks.
    @Test func wordsDoNotUseVividColours() throws {
        let views = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/ShadowCodeApp/Views")
        let names = ["RoomView", "InspectorView", "Composer", "Companion", "SidebarView", "WorkspaceViews", "ActivityInboxMemory", "RootView", "RoomEditorSheet", "MissionControlView"]
        let raw = try NSRegularExpression(pattern: #"(?:Text|Label)\((?:[^\n]*)\)(?:\s*\.[a-zA-Z]+(?:\([^\n]*?\))?)*?\s*\.foregroundStyle\((?:Color)?\.(?:orange|red|green|yellow|tertiary)\)"#)
        for name in names {
            let source = try String(contentsOf: views.appendingPathComponent("\(name).swift"), encoding: .utf8)
            for match in raw.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
                let text = String(source[Range(match.range, in: source)!])
                // A dot between two labels.
                if !text.hasPrefix(#"Text("·")"#) { Issue.record("\(name): \(text)") }
            }
        }
    }
}
