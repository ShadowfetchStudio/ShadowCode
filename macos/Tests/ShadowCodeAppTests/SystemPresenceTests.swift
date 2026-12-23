import Carbon.HIToolbox
import Foundation
import Testing
@testable import ShadowCodeApp

/// Whether a copy of ShadowCode may take the global shortcut and add a menu bar item
/// (SC-089). A Mac has one of each for every copy, the installed app included.
@MainActor @Suite(.serialized) struct SystemPresenceTests {
    @Test func probeBuildsAndScriptedStartsLeaveTheShortcutAndMenuBarAlone() {
        #expect(SystemPresence.allowed(probeBuild: false, environment: [:]))
        #expect(SystemPresence.allowed(probeBuild: false, environment: ["SHADOWCODE_SKIP_ONBOARDING": "1"]))
        // A probe build drives itself and then quits.
        #expect(!SystemPresence.allowed(probeBuild: true, environment: [:]))
        // check-start.sh and room-quit.py set the variable.
        #expect(!SystemPresence.allowed(probeBuild: false, environment: [SystemPresence.variable: "1"]))
        #expect(!SystemPresence.allowed(probeBuild: true, environment: [SystemPresence.variable: "1"]))
        #expect(SystemPresence.variable == "SHADOWCODE_SKIP_SYSTEM_UI")
    }

    @Test func aStartThatMayNotTakeTheShortcutRegistersNothing() async throws {
        // Never the person's default shortcut: an unusual one is stored for the length of the test.
        let saved = UserDefaults.standard.string(forKey: QuickChatSettings.key)
        defer { UserDefaults.standard.set(saved, forKey: QuickChatSettings.key) }
        QuickChatSettings.shortcut = GlobalShortcut(keyCode: UInt32(kVK_F18), modifiers: UInt32(controlKey | optionKey | shiftKey | cmdKey))
        let (model, _) = try await AppModelTests().makeModel()
        HotKeyCenter.shared.unregister()
        let outcome = QuickChatSettings.apply(model: model, allowed: false)
        let held = HotKeyCenter.shared.isRegistered
        HotKeyCenter.shared.unregister()
        #expect(outcome == .off)
        #expect(!held)
        await model.shutdown()
    }
}
