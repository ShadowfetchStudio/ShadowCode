import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// SC-007, SC-034, SC-032: real key events sent to the real window content.
@MainActor @Suite(.serialized) struct ApprovalKeyTests {
    @Test func queuedTextFastPathExcludesMarkupAndWhitespace() {
        #expect(MessageRow.plainLine("Review this file 42"))
        for text in ["# title", "1. item", "a_b", "a\nb", " x", "a ", "[link](url)", "a@b.com", "`code`"] {
            #expect(!MessageRow.plainLine(text))
        }
    }

    @Test func movingAnAncestorOrResizingACardRestartsClickDelay() {
        var time = ContinuousClock.now
        ApprovalGate.now = { time }
        defer { ApprovalGate.now = { .now } }
        let gate = ApprovalGate()
        let parent = NSView(frame: NSRect(x: 0, y: 0, width: 300, height: 400))
        let card = NSView(frame: parent.bounds)
        parent.addSubview(card)
        gate.place(card, for: "a")
        time += ApprovalGate.settling
        parent.setBoundsOrigin(NSPoint(x: 0, y: 80))
        #expect(!gate.takesClick())
        time += ApprovalGate.settling
        card.setFrameSize(NSSize(width: 300, height: 200))
        #expect(!gate.takesClick())
        time += ApprovalGate.settling
        #expect(gate.takesClick())
    }

    static let y: CGKeyCode = 16, d: CGKeyCode = 2, z: CGKeyCode = 6, delete: CGKeyCode = 51

    /// Three requests waiting, in one room or one room each (Inbox).
    func waiting(inbox: Bool) async throws -> (InterfaceFixture, HostedView) {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo", "Cy"])
        let shared = try await app.room("Review")
        for (index, agent) in app.agents.enumerated() {
            let room = inbox ? try await app.room("Room \(index)") : shared
            try await app.approval("request-\(index)", in: room, agent: agent, detail: "$ make step\(index)")
        }
        app.model.selection = inbox ? .inbox : .room(shared.id)
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1.5)
        return (app, view)
    }

    func states(_ app: InterfaceFixture) async throws -> [ApprovalState: Int] {
        Dictionary(grouping: try await app.coordinator.approvals(), by: \.state).mapValues(\.count)
    }

    @Test(arguments: [true, false], [true, false]) func aHeldKeyAnswersOneRequest(inbox: Bool, approve: Bool) async throws {
        let (app, view) = try await waiting(inbox: inbox)
        let key = approve ? Self.y : Self.d
        view.press(key)
        await view.settle(0.4)
        for _ in 0..<14 {
            view.press(key, repeated: true)
            await view.settle(0.09)
        }
        await view.settle(0.5)
        #expect(try await states(app) == [approve ? .approved : .denied: 1, .pending: 2])
        // A new press answers the next one.
        view.press(key)
        await view.settle(0.5)
        #expect(try await states(app) == [approve ? .approved : .denied: 2, .pending: 1])
        view.close()
        await app.close()
    }

    @Test func aQuickDoublePressAnswersOneRequest() async throws {
        var time = ContinuousClock.now
        ApprovalGate.now = { time }
        defer { ApprovalGate.now = { .now } }
        let (app, view) = try await waiting(inbox: true)
        time += ApprovalGate.settling
        view.press(Self.y)
        time += .milliseconds(250)
        await view.settle(0.25)
        view.press(Self.y)
        await view.settle(0.5)
        #expect(try await states(app) == [.approved: 1, .pending: 2])
        #expect(app.model.error == nil)
        view.close()
        await app.close()
    }

    // MARK: Clicks

    /// Impatient clicks on one spot: the next card slides under the pointer.
    @Test(arguments: [true, false], [true, false]) func quickClicksAnswerOneRequest(inbox: Bool, approve: Bool) async throws {
        // The test's own time: the clicks are quick however slow the Mac is.
        var time = ContinuousClock.now
        ApprovalGate.now = { time }
        defer { ApprovalGate.now = { .now } }
        let (app, view) = try await waiting(inbox: inbox)
        await view.settle(1)
        time += ApprovalGate.settling
        let name = approve ? "Approve Once" : "Deny", state: ApprovalState = approve ? .approved : .denied
        let button = try #require(await view.elements().first { $0.label == name })
        let frame = view.frame(of: button), point = CGPoint(x: frame.midX, y: frame.midY)
        // Longer than the pause in all: a refused click has to start the pause again.
        for count in 1...8 {
            view.click(point, count: count)
            time += .milliseconds(200)
            await view.settle(0.3)
        }
        await view.settle(0.5)
        #expect(try await states(app) == [state: 1, .pending: 2])
        // A separate click after a pause answers the next one.
        time += ApprovalGate.settling
        let next = try #require(await view.elements().first { $0.label == name })
        view.click(CGPoint(x: view.frame(of: next).midX, y: view.frame(of: next).midY))
        await view.settle(0.5)
        #expect(try await states(app) == [state: 2, .pending: 1])
        view.close()
        await app.close()
    }

    @Test func aRequestThatJustAppearedDoesNotTakeTheClick() async throws {
        var time = ContinuousClock.now
        ApprovalGate.now = { time }
        defer { ApprovalGate.now = { .now } }
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        let room = try await app.room("Review")
        try await app.approval("early", in: room, detail: "$ make early")
        app.model.selection = .room(room.id)
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1.5)
        let button = try #require(await view.elements().first { $0.label == "Approve Once" })
        let point = CGPoint(x: view.frame(of: button).midX, y: view.frame(of: button).midY)
        time += ApprovalGate.settling
        // Another card takes the first one's place just before the click.
        try await app.coordinator.decide(approvalID: "early", optionID: "deny")
        try await app.approval("late", in: room, agent: app.agents[1], detail: "$ make late")
        #expect(await eventually { app.model.pendingApprovals.map(\.id) == ["late"] })
        await view.settle(0.25)
        time += .milliseconds(250)
        view.click(point)
        await view.settle(0.4)
        #expect(try await app.coordinator.approvals().first { $0.id == "late" }?.state == .pending)
        view.close()
        await app.close()
    }

    /// Far longer than a test, so only the pause decides, not the speed of the Mac.
    static let longPause = Duration.seconds(60)

    @Test func aDoubleClickInTheReviewSheetDoesNotReachTheCardBehindIt() async throws {
        defer { ApprovalGate.pause = .milliseconds(750) }
        let (app, view) = try await waiting(inbox: false)
        await view.settle(1)
        let card = try #require(await view.elements().first { $0.label == "Approve Once" })
        let behind = CGPoint(x: view.frame(of: card).midX, y: view.frame(of: card).midY)
        #expect(await view.press("Review…"))
        await view.settle(1.5)
        let sheet = try #require(view.window.attachedSheet)
        let button = try #require(await view.elements().first { $0.label == "Approve Once" && $0.sheet })
        let frame = view.frame(of: button)
        ApprovalGate.pause = Self.longPause
        view.click(CGPoint(x: frame.midX, y: frame.midY), in: sheet)
        // The next card takes the answered one's place, under the pointer.
        #expect(await eventually { view.window.attachedSheet == nil && app.model.pendingApprovals.count == 2 })
        await view.settle(0.25)
        for count in 1...4 {
            view.click(behind, count: count)
            await view.settle(0.25)
        }
        #expect(try await states(app) == [.approved: 1, .pending: 2])
        #expect(app.model.error == nil)
        view.close()
        await app.close()
    }

    /// Two agents change the same line, and a third request waits behind the sheet.
    @Test(arguments: ["Keep Ada", "Keep Bo", "Keep both Ada and Bo", "Keep Ada (first)", "Keep Ada (second)"])
    func theConflictSheetNeedsAFreshClick(choice: String) async throws {
        defer { ApprovalGate.pause = .milliseconds(750) }
        let app = try await InterfaceFixture(agents: ["Ada", "Bo", "Cy"])
        let room = try await app.room("Edits")
        let file = app.project.appendingPathComponent("notes.md")
        if choice.hasSuffix(")") {
            // Different agent IDs and edits. Reopening a review can reveal the
            // same display name for both if someone renamed the second agent.
            var renamed = app.agents[1]
            renamed.name = app.agents[0].name
            try await app.coordinator.store.save(renamed)
        }
        try "Original\n".write(to: file, atomically: true, encoding: .utf8)
        for agent in app.agents.prefix(2) {
            try await app.approval("edit-\(agent.name)", in: room, agent: agent, kind: .edit,
                                   diffs: [FileDiff(path: file.path, oldText: "Original\n", newText: "\(agent.name)\n", insideWorkspace: true)])
        }
        try await app.approval("command", in: room, agent: app.agents[2], detail: "$ make")
        app.model.selection = .room(room.id)
        let view = HostedView(RootView(), model: app.model)
        #expect(await eventually { app.model.editConflicts.count == 1 })
        await view.settle(1)
        ApprovalGate.pause = Self.longPause
        #expect(await view.press("Resolve Conflict…"))
        #expect(await eventually { view.window.attachedSheet != nil })
        await view.settle(0.8)
        let sheet = try #require(view.window.attachedSheet)
        let button = try #require(await view.elements().first { $0.label == choice && $0.sheet })
        let spot = CGPoint(x: view.frame(of: button).midX, y: view.frame(of: button).midY)
        // The sheet has just opened, so a click meant for the page does not choose a version.
        view.click(spot, in: sheet)
        await view.settle(0.5)
        #expect(view.window.attachedSheet === sheet)
        #expect(try await states(app) == [.pending: 3])
        #expect(try String(contentsOf: file, encoding: .utf8) == "Original\n")
        // After a pause, one click does.
        ApprovalGate.pause = .zero
        view.click(spot, in: sheet)
        await view.settle(1)
        #expect(try await states(app) == [.pending: 3])
        ApprovalGate.pause = Self.longPause
        view.click(spot, in: sheet)
        #expect(await eventually { view.window.attachedSheet == nil && app.model.pendingApprovals.map(\.id) == ["command"] })
        let written = try String(contentsOf: file, encoding: .utf8)
        let kept: String
        switch choice {
        case "Keep Ada":
            #expect(written == "Ada\n")
            kept = "Kept Ada’s edit"
        case "Keep Bo":
            #expect(written == "Bo\n")
            kept = "Kept Bo’s edit"
        case "Keep Ada (first)":
            #expect(written == "Ada\n")
            kept = "Kept Ada’s first edit"
        case "Keep Ada (second)":
            #expect(written == "Bo\n")
            kept = "Kept Ada’s second edit"
        default:
            #expect(written == "Ada\nBo\n")
            kept = "Kept both edits"
        }
        let outcome = "\(kept) in notes.md."
        // The sheet has just closed, so the card behind it does not take a click either.
        await view.settle(0.5)
        let card = try #require(await view.elements().first { $0.label == "Approve Once" })
        view.click(CGPoint(x: view.frame(of: card).midX, y: view.frame(of: card).midY))
        await view.settle(0.5)
        #expect(app.model.pendingApprovals.map(\.id) == ["command"])
        #expect(app.model.error == nil)
        #expect(await view.elements().contains { ($0.label + $0.value).contains(outcome) })
        #expect(await eventually(.seconds(2)) { app.spoken.contains { $0.text.contains(outcome) } })
        #expect(try await app.coordinator.activityLog().contains { $0.kind == "conflict" && $0.text.contains(outcome) })
        view.close()
        await app.close()
    }

    // MARK: Inbox

    /// The Inbox is not a room, so its buttons cannot rely on one being open.
    @Test func inboxButtonsWorkWithoutAnOpenRoom() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Review")
        try await app.approval("request", in: room, detail: "$ make")
        var failed = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: app.agents[0].id, correlationID: "failed",
                                objective: "Broken work", state: .failed)
        failed.branchID = room.activeBranchID
        try await app.coordinator.store.createTask(failed, message: nil)
        await app.model.reloadAll()
        app.model.selection = .inbox
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1.5)
        #expect(app.model.attentionTasks.count == 1)
        #expect(await view.press("Review…"))
        #expect(await eventually { view.window.attachedSheet != nil })
        #expect(await view.press("Close"))
        #expect(await eventually { view.window.attachedSheet == nil })
        #expect(await view.press("Dismiss"))
        #expect(await eventually { app.model.attentionTasks.isEmpty })
        #expect(app.model.selection == .inbox)
        #expect(await view.press("In Review"))
        #expect(app.model.selection == .room(room.id))
        #expect(app.model.error == nil)
        view.close()
        await app.close()
    }

    // MARK: Requests out of view

    @Test(arguments: [true, false], [true, false]) func aKeyShowsARequestThatIsOutOfViewBeforeItAnswers(inbox: Bool, approve: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo", "Cy"])
        let shared = try await app.room("Review")
        for (index, agent) in app.agents.enumerated() {
            let room = inbox ? try await app.room("Room \(index)") : shared
            try await app.approval("request-\(index)", in: room, agent: agent, detail: (1...20).map { "$ make step\(index) part\($0)" }.joined(separator: "\n"))
        }
        app.model.selection = inbox ? .inbox : .room(shared.id)
        let view = HostedView(RootView(), model: app.model, size: Layout.minWindow)
        await view.settle(1.5)
        let first = try #require(app.model.pendingApprovals.first)
        let list = try #require(view.views(NSScrollView.self).filter { $0.frame.width > 300 }.max { ($0.documentView?.frame.height ?? 0) < ($1.documentView?.frame.height ?? 0) })
        let document = try #require(list.documentView)
        document.scroll(NSPoint(x: 0, y: document.isFlipped ? document.frame.height : 0))
        await view.settle(0.8)
        let bottom = list.contentView.bounds.minY
        #expect(bottom > 100, "the first card is out of view")
        let key = approve ? Self.y : Self.d
        view.press(key)
        await view.settle(0.3)
        // A second quick press is still not an answer.
        view.press(key)
        await view.settle(1)
        #expect(try await states(app) == [.pending: 3])
        #expect(list.contentView.bounds.minY < bottom - 100, "the first card is in view: \(list.contentView.bounds.minY)")
        view.press(key)
        await view.settle(0.5)
        #expect(try await states(app) == [approve ? .approved : .denied: 1, .pending: 2])
        #expect(try await app.coordinator.approvals().first { $0.id == first.id }?.state != .pending)
        view.close()
        await app.close()
    }

    // MARK: Text

    @Test(arguments: [true, false]) func approvalKeysWorkWhileWritingAndDeleteStaysWithTheText(focused: Bool) async throws {
        let (app, view) = try await waiting(inbox: false)
        let text = try #require(view.views(NSTextView.self).first)
        #expect(view.window.makeFirstResponder(focused ? text : nil))
        text.insertText("half a thought", replacementRange: NSRange(location: 0, length: 0))
        await view.settle(0.2)
        view.press(Self.delete)
        await view.settle(0.4)
        #expect(try await states(app) == [.pending: 3])
        view.press(Self.d)
        await view.settle(1)
        #expect(try await states(app) == [.denied: 1, .pending: 2])
        view.press(Self.y)
        await view.settle(0.5)
        #expect(try await states(app) == [.denied: 1, .approved: 1, .pending: 1])
        #expect(text.string == "half a thought")
        view.close()
        await app.close()
    }

    @Test func aRequestOutsideTheProjectCannotBeApprovedByKey() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Review")
        try await app.approval("outside", in: room, kind: .edit,
                               diffs: [FileDiff(path: "/elsewhere/file", oldText: nil, newText: "x", insideWorkspace: false)])
        app.model.selection = .room(room.id)
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1.5)
        view.press(Self.y)
        await view.settle(0.4)
        #expect(try await states(app) == [.pending: 1])
        #expect(app.model.error == nil)
        view.press(Self.d)
        await view.settle(0.4)
        #expect(try await states(app) == [.denied: 1])
        view.close()
        await app.close()
    }

    /// The Undo offer for a resolved conflict stays visible, but ⌘Z is text undo.
    @Test func undoKeyBelongsToTheTextWhileAConflictUndoIsOffered() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Review")
        app.model.selection = .room(room.id)
        app.model.lastConflictResolution = ResolvedEditConflict(conflictID: "c", roomID: room.id, path: "/x/notes.md", firstAgentName: "Ada",
                                                                secondAgentName: "Bo", choice: .keepFirst, beforeResolutionText: "", afterResolutionText: "")
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1)
        let text = try #require(view.views(NSTextView.self).first)
        #expect(view.window.makeFirstResponder(text))
        text.insertText("typed", replacementRange: NSRange(location: 0, length: 0))
        await view.settle(0.3)
        // The window leaves the key to the Edit menu, whose Undo goes to the text.
        #expect(!view.press(Self.z))
        await view.settle(0.5)
        #expect(app.model.error == nil, "the coordinator was asked to undo the conflict")
        #expect(app.model.lastConflictResolution != nil)
        text.undoManager?.undo()
        #expect(text.string.isEmpty)
        view.close()
        await app.close()
    }
}
