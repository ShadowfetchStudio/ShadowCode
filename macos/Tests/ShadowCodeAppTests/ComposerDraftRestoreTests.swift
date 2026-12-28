import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct ComposerDraftRestoreTests {
    @Test func initialFocusWaitsForWindowAttachmentAndIsConsumedOnce() async throws {
        let scroll = ComposerTextView.MessageField.scrollableTextView()
        let field = try #require(scroll.documentView as? ComposerTextView.MessageField)
        let window = NSWindow(contentRect: NSRect(x: -30000, y: -30000, width: 480, height: 120),
                              styleMask: .borderless, backing: .buffered, defer: false)
        defer { window.contentView = nil }
        var deliveries = 0
        field.requestFocus { deliveries += 1; return true }
        await Task.yield()
        #expect(deliveries == 0)
        window.contentView = scroll
        let focused = await eventually { window.firstResponder === field && deliveries == 1 }
        try #require(focused)
        window.contentView = nil
        window.contentView = scroll
        await Task.yield()
        #expect(deliveries == 1)
    }

    private func withDraft(_ check: (InterfaceFixture, Room, Draft) async throws -> Void) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let room = try await app.room("Restore")
            app.model.selection = .room(room.id)
            let file = app.project.appendingPathComponent("notes.txt")
            try "fixture".write(to: file, atomically: true, encoding: .utf8)
            let original = Draft(roomID: room.id, body: "@Ada\nReview this 🌲", mentions: ["ada"],
                                 attachments: [file.path], updatedAt: Date(timeIntervalSince1970: 123))
            try #require(try await app.coordinator.saveDraft(original))
            try await check(app, room, original)
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    private func checkLocked(_ view: HostedView) async {
        let labels = await view.elements().map(\.label)
        #expect(view.views(NSTextView.self).allSatisfy { !$0.isEditable })
        for action in ["Attach files", "Recipients", "Dictate", "Send"] {
            #expect(!labels.contains(action))
        }
    }

    private func delayedComposer(_ room: Room, waiting: AsyncStream<Void>) -> ComposerView {
        ComposerView(room: room, readDraft: { model, id in
            let saved = try await model.roomDraft(id)
            for await _ in waiting {}
            return saved
        })
    }

    @Test func delayedReadProtectsTheOriginalThenAutosavesEdits() async throws {
        try await withDraft { app, room, original in
            let (wait, gate) = AsyncStream<Void>.makeStream()
            defer { gate.finish() }
            let view = HostedView(delayedComposer(room, waiting: wait), model: app.model)
            defer { view.close() }
            await checkLocked(view)
            try await app.model.prepareToQuit()
            #expect(try await app.coordinator.draft(roomID: room.id) == original)
            gate.finish()
            let restored = await eventually { view.views(NSTextView.self).first?.string == original.body }
            try #require(restored)
            let field = try #require(view.views(NSTextView.self).first)
            #expect(await view.elements().contains { $0.label == "Remove attachment notes.txt" })
            #expect(field.isEditable && view.window.firstResponder === field)
            #expect(field.enclosingScrollView?.frame.height ?? 0 > ComposerTextView.minTextHeight)
            field.insertText(" please", replacementRange: NSRange(location: original.body.utf16.count, length: 0))
            let updated = original.body + " please"
            #expect(try await app.model.roomDraft(room.id)?.body == updated)
            let autosaved = try await eventually { try await app.coordinator.draft(roomID: room.id)?.body == updated }
            try #require(autosaved)
            let saved = try #require(try await app.coordinator.draft(roomID: room.id))
            #expect(saved.mentions == original.mentions && saved.attachments == original.attachments)
            #expect(saved.updatedAt > original.updatedAt)
            #expect(try await app.coordinator.tasks(roomID: room.id).isEmpty)
        }
    }

    private struct SearchAndComposer: View {
        @Environment(AppModel.self) private var model
        let composer: ComposerView

        var body: some View {
            VStack {
                if model.showFind { FindBar() }
                composer
            }
        }
    }

    enum FocusOrder: CaseIterable, Sendable { case findOnly, findThenEditor, editorThenFind, reopenFind }

    @Test(arguments: FocusOrder.allCases)
    func delayedReadLeavesFocusWithTheLatestRequest(order: FocusOrder) async throws {
        try await withDraft { app, room, original in
            let (wait, gate) = AsyncStream<Void>.makeStream()
            defer { gate.finish() }
            let content = SearchAndComposer(composer: delayedComposer(room, waiting: wait))
            let view = HostedView(content, model: app.model)
            defer { view.close() }
            await checkLocked(view)
            if order == .editorThenFind { app.model.composerFocusToken += 1 }
            if order == .reopenFind {
                app.model.showFind = true
                await view.settle()
                try #require(await view.press("Done"))
                await view.settle()
            }
            app.model.showFind = true
            await view.settle()
            let search = try #require(view.views(NSTextField.self).first { $0.isEditable })
            try #require(view.window.makeFirstResponder(search))
            let query = try #require(view.window.firstResponder as? NSTextView)
            query.insertText("review", replacementRange: NSRange(location: 0, length: 0))
            if order == .findThenEditor { app.model.composerFocusToken += 1 }
            gate.finish()
            let restored = await eventually { view.views(NSTextView.self).contains { $0.string == original.body } }
            try #require(restored)
            await view.settle()
            let editor = try #require(view.views(NSTextView.self).first { $0.string == original.body })
            if order == .findThenEditor {
                #expect(view.window.firstResponder === editor)
            } else {
                #expect(view.window.firstResponder === query)
                #expect(query.string == "review")
            }
            try #require(await view.press("Done"))
            let returnedToEditor = await eventually { !app.model.showFind && view.window.firstResponder === editor }
            #expect(returnedToEditor)
            #expect(try await app.model.roomDraft(room.id) == original)
            #expect(try await app.coordinator.tasks(roomID: room.id).isEmpty)
        }
    }

    @Test func restoredEditorDoesNotTakeFocusBehindInspector() async throws {
        try await withDraft { app, room, original in
            let (wait, gate) = AsyncStream<Void>.makeStream()
            defer { gate.finish() }
            let content = delayedComposer(room, waiting: wait).environment(\.approvalCovered, true)
            let view = HostedView(content, model: app.model)
            defer { view.close() }
            await checkLocked(view)
            gate.finish()
            let restored = await eventually { view.views(NSTextView.self).first?.string == original.body }
            try #require(restored)
            await view.settle()
            let editor = try #require(view.views(NSTextView.self).first)
            #expect(view.window.firstResponder !== editor)
            #expect(try await app.model.roomDraft(room.id) == original)
        }
    }

    @Test func unreadableDraftStaysProtectedUntilRetrySucceeds() async throws {
        try await withDraft { app, room, original in
            let db = try SQLiteConnection(path: app.coordinator.paths.database.path)
            try db.execute("UPDATE drafts SET mentions = 'broken'")
            let view = HostedView(ComposerView(room: room), model: app.model)
            defer { view.close() }
            let failureShown = await eventually { app.model.error != nil }
            try #require(failureShown)
            app.model.error = nil
            await checkLocked(view)
            try await app.model.prepareToQuit()
            try db.execute(#"UPDATE drafts SET mentions = '["ada"]' WHERE mentions = 'broken'"#)
            #expect(try await app.coordinator.draft(roomID: room.id) == original)
            try #require(await view.press("Retry Loading Draft"))
            let restored = await eventually { view.views(NSTextView.self).first?.string == original.body }
            try #require(restored)
            #expect(await view.elements().contains { $0.label == "Remove attachment notes.txt" })
            #expect(try await app.model.roomDraft(room.id) == original)
            #expect(app.model.error == nil)
            #expect(try await app.coordinator.tasks(roomID: room.id).isEmpty)
        }
    }
}
