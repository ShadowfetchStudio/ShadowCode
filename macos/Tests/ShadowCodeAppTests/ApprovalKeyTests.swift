import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// SC-007, SC-034, SC-032: real key events sent to the real window content.
@MainActor @Suite(.serialized) struct ApprovalKeyTests {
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
        let (app, view) = try await waiting(inbox: true)
        view.press(Self.y)
        await view.settle(0.25)
        view.press(Self.y)
        await view.settle(0.5)
        #expect(try await states(app) == [.approved: 1, .pending: 2])
        #expect(app.model.error == nil)
        view.close()
        await app.close()
    }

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
