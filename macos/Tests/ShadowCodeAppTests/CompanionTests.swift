import AppKit
import Carbon.HIToolbox
import Foundation
import Testing
@testable import ShadowCodeApp
import ShadowCodeKit

/// Which changes become notifications (and which never do).
@Suite struct NotificationPlannerTests {
    let agent = AgentRecord(id: "a1", kind: .hermes, name: "Hermes", executablePath: "/bin/true", modelID: nil,
                            state: .connected, lastCheckAt: nil, lastCheckSummary: "")
    let room = Room(id: "r1", workspaceID: "w", title: "Fix the parser")

    func task(_ id: String, _ state: TaskState, reason: String? = nil) -> TaskRecord {
        var task = TaskRecord(id: id, workspaceID: "w", roomID: "r1", ownerAgentID: "a1", correlationID: "c", objective: "Add tests", state: state)
        task.failureReason = reason
        return task
    }

    func approval(_ id: String, state: ApprovalState = .pending) -> ApprovalRequest {
        ApprovalRequest(id: id, taskID: "t1", agentID: "a1", roomID: "r1", kind: .edit, title: "Edit parser.py", detail: "",
                        diffs: [], options: [], state: state, createdAt: .now)
    }

    func plan(_ before: [String: TaskState], _ tasks: [TaskRecord], approvalsBefore: Set<String> = [], _ approvals: [ApprovalRequest] = []) -> [PlannedNotification] {
        NotificationPlanner.plan(previousStates: before, tasks: tasks, previousApprovalIDs: approvalsBefore, approvals: approvals,
                                 agents: ["a1": agent], rooms: ["r1": room])
    }

    @Test func aFinishedTaskOpensItsRoom() {
        let result = plan(["t1": .running], [task("t1", .succeeded)])
        #expect(result.count == 1)
        #expect(result.first?.title == "Hermes finished in Fix the parser")
        #expect(result.first?.target == .room("r1"))
    }

    @Test func aFailureGoesToTheInboxWithItsReason() {
        let result = plan(["t1": .running], [task("t1", .failed, reason: "The agent stopped responding.\nDetails follow")])
        #expect(result.first?.title == "Hermes couldn't finish in Fix the parser")
        #expect(result.first?.body == "The agent stopped responding.")
        #expect(result.first?.target == .inbox)
    }

    @Test func aNewApprovalIsAnnouncedOnce() {
        let first = plan([:], [], approvalsBefore: [], [approval("p1")])
        #expect(first.map(\.id) == ["approval-p1"])
        #expect(first.first?.title == "Hermes is waiting for you")
        #expect(plan([:], [], approvalsBefore: ["p1"], [approval("p1")]).isEmpty)
    }

    @Test func nothingIsAnnouncedForUnseenStoppedOrUnchangedTasks() {
        // Unknown before (e.g. finished before launch), stopped by the user, or no change.
        #expect(plan([:], [task("t1", .succeeded)]).isEmpty)
        #expect(plan(["t1": .running], [task("t1", .cancelled)]).isEmpty)
        #expect(plan(["t1": .running], [task("t1", .running)]).isEmpty)
        // Already finished before: a later change isn't news.
        #expect(plan(["t1": .failed], [task("t1", .succeeded)]).isEmpty)
    }

    @Test func targetsRoundTrip() {
        for target in [NotificationTarget.inbox, .room("abc:def")] {
            #expect(NotificationTarget(encoded: target.encoded) == target)
        }
        #expect(NotificationTarget(encoded: "nonsense") == nil)
    }

    @Test func longTextIsShortened() {
        let text = String(repeating: "x", count: 300)
        #expect(NotificationPlanner.summary(text).count == 140)
        #expect(NotificationPlanner.summary(text).hasSuffix("…"))
    }
}

/// The Quick Chat shortcut: display, recording rules and storage.
@MainActor @Suite(.serialized) struct ShortcutTests {
    @Test func theStandardShortcutReadsAsMacOSShowsIt() {
        #expect(GlobalShortcut.standard.displayString == "⌃⌥⌘Space")
        #expect(GlobalShortcut(keyCode: UInt32(kVK_Return), modifiers: UInt32(cmdKey | shiftKey)).displayString == "⇧⌘↩")
    }

    func keyEvent(_ code: UInt16, _ flags: NSEvent.ModifierFlags) -> NSEvent {
        NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil,
                         characters: " ", charactersIgnoringModifiers: " ", isARepeat: false, keyCode: code)!
    }

    @Test func aShortcutNeedsCommandOptionOrControl() {
        #expect(GlobalShortcut(event: keyEvent(UInt16(kVK_Space), [])) == nil)
        #expect(GlobalShortcut(event: keyEvent(UInt16(kVK_Space), [.shift])) == nil)
        let recorded = GlobalShortcut(event: keyEvent(UInt16(kVK_Space), [.option, .shift]))
        #expect(recorded == GlobalShortcut(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey | shiftKey)))
    }

    @Test func theShortcutIsStoredAndCanBeTurnedOff() {
        let saved = UserDefaults.standard.string(forKey: QuickChatSettings.key)
        defer { UserDefaults.standard.set(saved, forKey: QuickChatSettings.key) }
        UserDefaults.standard.removeObject(forKey: QuickChatSettings.key)
        #expect(QuickChatSettings.shortcut == .standard)
        let custom = GlobalShortcut(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey | shiftKey))
        QuickChatSettings.shortcut = custom
        #expect(QuickChatSettings.shortcut == custom)
        QuickChatSettings.shortcut = nil
        #expect(QuickChatSettings.shortcut == nil)
    }

    @Test func registeringTwiceTheSameShortcutIsRefusedByMacOS() {
        // Both registrations are made by this one process, and that is the only case macOS
        // refuses. It shows that a refusal reaches the caller as a status other than "no
        // error". It does not stand for another app: a second process that registers the
        // same combination is not refused (measured, KNOWN_ISSUES 20), so Settings can't warn
        // about one. The combination is one unlikely to be in use.
        let shortcut = GlobalShortcut(keyCode: UInt32(kVK_F19), modifiers: UInt32(controlKey | optionKey | shiftKey | cmdKey))
        let first = HotKeyCenter.shared.register(shortcut) {}
        #expect(first == .registered)
        var second: EventHotKeyRef?
        let status = RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, EventHotKeyID(signature: 1, id: 9),
                                         GetApplicationEventTarget(), 0, &second)
        #expect(status != noErr)
        if let second { UnregisterEventHotKey(second) }
        HotKeyCenter.shared.unregister()
        #expect(HotKeyCenter.shared.register(nil) {} == .off)
    }

    @Test func theShortcutTextPromisesNoWarningAboutOtherApps() {
        // macOS accepts a shortcut that another app holds (KNOWN_ISSUES 20), so no warning can
        // come from it. The text for a refusal must not blame another app. The everyday text
        // says that there is no warning, and covers both things a person can notice: the other
        // app responds as well, or Quick Chat doesn't open (the other app took it for itself).
        let shortcut = GlobalShortcut(keyCode: UInt32(kVK_F19), modifiers: UInt32(controlKey | optionKey | shiftKey | cmdKey))
        let problem = ShortcutRecorder.problemText(shortcut)
        #expect(!problem.localizedCaseInsensitiveContains("another app"))
        #expect(problem.contains(shortcut.displayString))
        #expect(ShortcutRecorder.problemText(nil).contains("this shortcut"))
        let help = ShortcutRecorder.helpText(recording: false)
        #expect(help.contains("Another app can use the same shortcut without a warning"))
        #expect(help.contains("doesn't open") && help.contains("responds too") && help.contains("choose another"))
        #expect(ShortcutRecorder.helpText(recording: true).contains("Escape cancels"))
    }
}

/// App-model behaviour behind the 1.5b screens.
@MainActor @Suite(.serialized) struct CompanionModelTests {
    @Test func resourcesAreMeasuredOnlyWhileSomethingShowsThem() async throws {
        let (model, _) = try await AppModelTests().makeModel()
        #expect(!model.isMeasuringResources)
        model.showResources("menu bar", visible: true)
        model.showResources("models", visible: true)
        #expect(await AppModelTests().eventually { model.resources != nil })
        #expect((model.resources?.totalBytes ?? 0) > 0)
        model.showResources("menu bar", visible: false)
        #expect(model.isMeasuringResources) // Models still shows them
        model.showResources("models", visible: false)
        #expect(!model.isMeasuringResources)
        await model.shutdown()
    }
}
