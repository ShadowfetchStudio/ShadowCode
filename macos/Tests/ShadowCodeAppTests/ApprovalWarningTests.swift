import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// SC-080 through the real window: a separate agent process asks to write a file, and writes it
/// only when it is told yes.
@MainActor @Suite(.serialized) struct ApprovalWarningTests {
    static let returnKey: CGKeyCode = 36, escape: CGKeyCode = 53
    static let written = "written by fake agent\n"

    struct Scene {
        let app: InterfaceFixture, room: Room, view: HostedView, file: URL
        var text: String? { try? String(contentsOf: file, encoding: .utf8) }
        @MainActor var state: ApprovalState? { get async throws { try await app.coordinator.approvals().first?.state } }
        /// Return the fixture to a waiting request before tearing down the
        /// window. An unanswered alert can keep its host attached to AppKit.
        @MainActor func cancelWarning() async throws {
            #expect(await choose("Cancel"))
            #expect(await eventually { view.window.attachedSheet == nil && app.model.approvalWarning == nil })
            #expect(try await state == .pending)
        }
        @MainActor func close() async {
            if let sheet = view.window.attachedSheet {
                if sheet.accessibilityLabel() == "alert" { _ = await choose("Cancel") }
                else { _ = await view.press("Close") }
                #expect(await eventually { view.window.attachedSheet == nil })
            }
            view.close()
            await app.close()
            #expect(await eventually { view.window.attachedSheet == nil })
        }
        /// The alert, once it is up.
        @MainActor func alert() async -> NSWindow? {
            _ = await eventually { view.window.attachedSheet?.accessibilityLabel() == "alert" }
            await view.settle(0.5)
            return view.window.attachedSheet
        }
        /// Presses a button of the alert itself; the card behind it has a Deny too. A system alert
        /// takes no synthetic mouse events, so invoke the enabled command directly.
        @MainActor func choose(_ title: String) async -> Bool {
            func buttons(_ view: NSView) -> [NSButton] { ((view as? NSButton).map { [$0] } ?? []) + view.subviews.flatMap(buttons) }
            guard let button = await alert()?.contentView.map(buttons)?.first(where: { $0.title == title }) else { return false }
            return view.invoke(button)
        }
    }

    private func scene(inbox: Bool, dark: Bool) async throws -> Scene {
        let app = try await InterfaceFixture(agents: ["Ada"])
        var hosted: HostedView?
        do {
            let room = try await app.room("Edits")
            let file = app.project.appendingPathComponent("notes.md")
            try "one\n".write(to: file, atomically: true, encoding: .utf8)
            app.model.selection = inbox ? .inbox : .room(room.id)
            let view = HostedView(RootView(), model: app.model, dark: dark)
            hosted = view
            _ = try await app.coordinator.send("@Ada EDIT notes.md", roomID: room.id, mentions: [app.agents[0].id])
            // Do not edit the fixture before the agent has proposed its change.
            let ready = await eventually { app.model.pendingApprovals.count == 1 }
            if !ready {
                let task = try await app.coordinator.tasks().first
                let approval = try await app.coordinator.approvals().first
                AppExitProbe.mark("approval-not-ready task=\(String(describing: task?.state)) request=\(String(describing: approval?.state))")
            }
            try #require(ready, "The edit request was not ready before the existing deadline")
            await view.settle(1.5)
            return Scene(app: app, room: room, view: view, file: file)
        } catch {
            hosted?.close()
            await app.close()
            throw error
        }
    }

    /// A failed screenshot or a thrown requirement must not leave the
    /// alert attached during the next test. Preserve the original error.
    private func withWarningScene(inbox: Bool, dark: Bool = false,
                                  check: (Scene) async throws -> Void) async throws {
        let fixture = try await scene(inbox: inbox, dark: dark)
        do {
            try await check(fixture)
        } catch {
            await fixture.close()
            throw error
        }
        await fixture.close()
    }

    enum Way: CaseIterable { case click, key, reviewSheet }

    func approve(_ scene: Scene, _ way: Way) async throws {
        switch way {
        case .key: scene.view.press(ApprovalKeyTests.y)
        case .click:
            let button = try #require(await scene.view.elements().first { $0.label == "Approve Once" })
            let frame = scene.view.frame(of: button)
            scene.view.click(CGPoint(x: frame.midX, y: frame.midY))
        case .reviewSheet:
            #expect(await scene.view.press("Review…"))
            await scene.view.settle(1.5)
            let sheet = try #require(scene.view.window.attachedSheet)
            let button = try #require(await scene.view.elements().first { $0.label == "Approve Once" && $0.sheet })
            let frame = scene.view.frame(of: button)
            scene.view.click(CGPoint(x: frame.midX, y: frame.midY), in: sheet)
        }
    }

    @Test(arguments: [true, false], Way.allCases) func anUnchangedFileNeedsNoExtraStep(inbox: Bool, way: Way) async throws {
        AppExitProbe.mark("approval-enter anUnchangedFileNeedsNoExtraStep \(inbox) \(way)")
        defer { AppExitProbe.mark("approval-return anUnchangedFileNeedsNoExtraStep \(inbox) \(way)") }
        try await withWarningScene(inbox: inbox) { scene in
            try await approve(scene, way)
            #expect(await eventually { scene.text == Self.written })
            #expect(scene.app.model.approvalWarning == nil && scene.app.model.error == nil)
        }
    }

    @Test(arguments: [true, false], Way.allCases) func aChangedFileAsksAndReturnLeavesItWaiting(inbox: Bool, way: Way) async throws {
        AppExitProbe.mark("approval-enter aChangedFileAsksAndReturnLeavesItWaiting \(inbox) \(way)")
        defer { AppExitProbe.mark("approval-return aChangedFileAsksAndReturnLeavesItWaiting \(inbox) \(way)") }
        try await withWarningScene(inbox: inbox) { scene in
            try "by hand\n".write(to: scene.file, atomically: true, encoding: .utf8)
            try await approve(scene, way)
            let alert = try #require(await scene.alert())
            let read = await scene.view.elements().filter(\.sheet).map { $0.label + $0.value }
            #expect(read.contains("“notes.md” has changed"))
            #expect(read.contains("It changed after this was proposed. Approving could replace those changes."))
            #expect(read.filter { ["Cancel", "Deny", "Approve Anyway"].contains($0) }.count == 3)
            // ⌘Y again, in the alert and in the page behind it, never picks "Approve Anyway".
            for window in [alert, scene.view.window] { scene.view.press(ApprovalKeyTests.y, in: window); await scene.view.settle(0.4) }
            #expect(try await scene.state == .pending)
            scene.view.press(Self.returnKey, [], in: alert)
            #expect(await eventually { scene.view.window.attachedSheet == nil })
            #expect(try await scene.state == .pending)
            #expect(scene.text == "by hand\n")
            // The card is still there, and the question comes again. Escape is the same as Cancel.
            await scene.view.settle(1)
            try await approve(scene, .click)
            let again = try #require(await scene.alert())
            // Through the app, like a real key: Escape is read before a window gets it.
            #expect(again.isVisible)
            let key = CGEvent(keyboardEventSource: nil, virtualKey: Self.escape, keyDown: true)!
            AppExitProbe.mark("escape-enter")
            NSApplication.shared.sendEvent(try #require(NSEvent(cgEvent: key)))
            AppExitProbe.mark("escape-return")
            #expect(await eventually { scene.view.window.attachedSheet == nil })
            #expect(try await scene.state == .pending)
            await scene.view.settle(1)
            // Deny from the alert.
            try await approve(scene, .click)
            #expect(await scene.choose("Deny"))
            #expect(try await eventually { try await scene.state == .denied })
            #expect(scene.text == "by hand\n")
            #expect(scene.app.model.error == nil)
        }
    }

    /// A press on "Approve Anyway" that was already on its way when the alert came up.
    @Test(arguments: [true, false]) func aRepeatedPressNeverApprovesAnyway(inbox: Bool) async throws {
        defer { ApprovalGate.pause = .milliseconds(750) }
        try await withWarningScene(inbox: inbox) { scene in
            try "by hand\n".write(to: scene.file, atomically: true, encoding: .utf8)
            try await approve(scene, .click)
            _ = try #require(await scene.alert())
            // Far longer than a test, so only the pause decides, not the speed of the Mac.
            ApprovalGate.pause = .seconds(60)
            for _ in 1...3 {
                let shown = try #require(scene.app.model.approvalWarning?.shown)
                #expect(await scene.choose("Approve Anyway"))
                // The press got there, and the question was asked again.
                #expect(await eventually { scene.app.model.approvalWarning.map { $0.shown > shown } == true })
                #expect(try await scene.state == .pending)
                #expect(scene.text == "by hand\n")
            }
            // After a pause, one press on purpose does it.
            ApprovalGate.pause = .zero
            await scene.view.settle(1)
            #expect(await scene.choose("Approve Anyway"))
            #expect(await eventually { scene.text == Self.written })
            #expect(try await scene.state == .approved)
            #expect(await eventually { scene.view.window.attachedSheet == nil })
            #expect(scene.app.model.error == nil)
        }
    }

    @Test(arguments: [true, false]) func anotherChangeAsksAgain(inbox: Bool) async throws {
        try await withWarningScene(inbox: inbox) { scene in
            try FileManager.default.removeItem(at: scene.file)
            try await approve(scene, .click)
            _ = try #require(await scene.alert())
            #expect(await scene.view.elements().contains { $0.value == "“notes.md” was deleted or moved" })
            try "back again\n".write(to: scene.file, atomically: true, encoding: .utf8)
            await scene.view.settle(1)
            #expect(await scene.choose("Approve Anyway"))
            #expect(await eventually { scene.app.model.approvalWarning?.changes.files.first?.change == .changed })
            _ = try #require(await scene.alert())
            #expect(await scene.view.elements().contains { $0.value == "“notes.md” has changed" })
            #expect(try await scene.state == .pending)
            #expect(scene.text == "back again\n")
            try await scene.cancelWarning()
            #expect(scene.text == "back again\n")
        }
    }

    @Test(arguments: [true, false]) func stopTakesTheQuestionAway(inbox: Bool) async throws {
        try await withWarningScene(inbox: inbox) { scene in
            try "by hand\n".write(to: scene.file, atomically: true, encoding: .utf8)
            try await approve(scene, .click)
            _ = try #require(await scene.alert())
            let task = try #require(try await scene.app.coordinator.tasks().first)
            try await scene.app.coordinator.stop(taskID: task.id)
            #expect(await eventually { scene.view.window.attachedSheet == nil && scene.app.model.approvalWarning == nil })
            #expect(try await eventually { try await scene.app.coordinator.tasks().first?.state == .cancelled })
            #expect(try await scene.state == .expired)
            #expect(scene.text == "by hand\n")
            #expect(scene.app.model.error == nil)
        }
    }

    /// Pictures for the review record.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_SHOTS"] != nil), arguments: [true, false], [true, false])
    func warningPictures(inbox: Bool, dark: Bool) async throws {
        try await withWarningScene(inbox: inbox, dark: dark) { scene in
            try "by hand\n".write(to: scene.file, atomically: true, encoding: .utf8)
            try await approve(scene, .click)
            _ = try #require(await scene.alert())
            try scene.view.shootWithSheet("newer-changes-\(inbox ? "inbox" : "room")-\(dark ? "dark" : "light")")
            try await scene.cancelWarning()
            #expect(scene.text == "by hand\n")
        }
    }
}
