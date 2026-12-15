import AppKit
import ShadowCodeKit
import SwiftUI

/// Owns the coordinator for the app's lifetime and stops every helper on quit.
@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public var model: AppModel?

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    public func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model else { return .terminateNow }
        Task { @MainActor in
            await model.shutdown()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}

public enum AppBootstrap {
    @MainActor public static func makeModel() -> AppModel {
        let paths = AppPaths.standard()
        let service = Bundle.main.bundleIdentifier ?? "com.shadowfetch.shadowcode.dev"
        do {
            let coordinator = try Coordinator(paths: paths, secrets: Keychain(service: service))
            return AppModel(coordinator: coordinator)
        } catch {
            // The database couldn't open. Show the reason instead of crashing.
            let fallback = AppPaths(root: FileManager.default.temporaryDirectory.appendingPathComponent("ShadowCode-unavailable"))
            let model = AppModel(coordinator: try! Coordinator(paths: fallback, secrets: MemorySecretStore()))
            model.startupFailure = "\(error.localizedDescription) Data folder: \(paths.root.path)"
            return model
        }
    }
}

/// Menu bar commands. Everything here also has a visible control.
public struct ShadowCodeCommands: Commands {
    let model: AppModel

    public init(model: AppModel) { self.model = model }

    public var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Room…") { model.showNewRoom = true }.keyboardShortcut("n", modifiers: .command)
            Button("Open Project Folder…") { model.chooseProjectFolder() }.keyboardShortcut("o", modifiers: .command)
            Divider()
            Button("Add Agent…") { model.showAddAgent = true }.keyboardShortcut("a", modifiers: [.command, .shift])
        }
        CommandGroup(after: .sidebar) {
            Button(model.showInspector ? "Hide Inspector" : "Show Inspector") { model.showInspector.toggle() }
                .keyboardShortcut("0", modifiers: [.command, .option])
            Divider()
            Button("Agents") { model.selection = .agents }.keyboardShortcut("1", modifiers: [.command, .option])
            Button("Models") { model.selection = .models }.keyboardShortcut("2", modifiers: [.command, .option])
            Button("Tasks") { model.selection = .tasks }.keyboardShortcut("3", modifiers: [.command, .option])
            Button("Memory") { model.selection = .memory }.keyboardShortcut("4", modifiers: [.command, .option])
            Button("Activity") { model.selection = .activity }.keyboardShortcut("5", modifiers: [.command, .option])
        }
        CommandMenu("Room") {
            Button("Focus Message Field") { model.composerFocusToken += 1 }.keyboardShortcut("l", modifiers: .command)
                .disabled(model.currentRoom == nil)
            Button("Stop") { model.stopCurrentRoom() }.keyboardShortcut(".", modifiers: .command)
                .disabled(!model.activeTaskInRoom)
            Button(model.currentRoom?.paused == true ? "Resume Room" : "Pause Room") { model.togglePause() }
                .keyboardShortcut("p", modifiers: [.command, .shift])
                .disabled(model.currentRoom == nil)
            Divider()
            Button("Command Palette…") { model.showCommandPalette = true }.keyboardShortcut("k", modifiers: .command)
        }
        CommandGroup(replacing: .help) {
            Button("ShadowCode Help") {
                NSWorkspace.shared.open(URL(fileURLWithPath: Bundle.main.path(forResource: "Help", ofType: "html") ?? "/"))
            }
            .disabled(Bundle.main.path(forResource: "Help", ofType: "html") == nil)
        }
    }
}
