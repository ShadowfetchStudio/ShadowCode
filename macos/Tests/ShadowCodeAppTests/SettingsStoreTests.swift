import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// A settings store that lives as long as one test. Nothing in it reaches the settings of
/// the program that runs the tests.
final class MemorySettings: SettingsStore {
    private(set) var values: [String: Any]
    /// Every key that was written, in order.
    private(set) var written: [String] = []

    init(_ values: [String: Any] = [:]) { self.values = values }

    func object(forKey key: String) -> Any? { values[key] }
    func string(forKey key: String) -> String? { values[key] as? String }
    func bool(forKey key: String) -> Bool { values[key] as? Bool ?? false }
    func set(_ value: Any?, forKey key: String) {
        written.append(key)
        values[key] = value
    }
}

/// The app model remembers a few choices between launches. In the app they are kept in the
/// standard settings. A test gives the model a store of its own, so a run neither depends
/// on what an earlier run left behind nor leaves anything in the settings of the program
/// that runs the tests, which every checkout on the Mac shares (review finding SC-094).
@MainActor @Suite struct SettingsStoreTests {
    private func makeCoordinator() throws -> (Coordinator, URL) {
        let root = try appTestScratch.get().appendingPathComponent("sc-settings-\(UUID().uuidString.prefix(8))")
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: [:])
        return (coordinator, project)
    }

    /// The inspector choice, which five interface tests change, goes to the store the
    /// model was given. So do the other three choices the model writes.
    @Test func whatTheModelRemembersGoesToItsOwnStore() throws {
        let settings = MemorySettings()
        let model = AppModel(coordinator: try makeCoordinator().0, settings: settings)
        // Making a model reads its store and writes nothing.
        #expect(settings.written.isEmpty, "making a model wrote \(settings.written)")
        #expect(!model.showInspector && model.menuBarEnabled && model.quickChatRoomID == nil && model.dismissedConflictUndo == nil)

        model.showInspector = true
        #expect(settings.bool(forKey: "inspector.visible"))
        model.showInspector = false
        #expect(!settings.bool(forKey: "inspector.visible"))
        model.quickChatRoomID = "room-1"
        model.dismissedConflictUndo = "undo-1"
        model.selection = .room("room-2")
        #expect(settings.string(forKey: "quickChat.room") == "room-1")
        #expect(settings.string(forKey: "conflict.dismissedUndo") == "undo-1")
        #expect(settings.string(forKey: "selection.room") == "room-2")
        #expect(Set(settings.written) == ["inspector.visible", "quickChat.room", "conflict.dismissedUndo", "selection.room"])
        model.quickChatRoomID = nil
        #expect(settings.object(forKey: "quickChat.room") == nil)
    }

    /// A second launch sees what the first one chose: the model starts from its store.
    @Test func aNewModelStartsFromWhatItsStoreHolds() throws {
        let settings = MemorySettings(["inspector.visible": true, "quickChat.room": "room-7", "conflict.dismissedUndo": "undo-7",
                                       "menuBar.enabled": false])
        let model = AppModel(coordinator: try makeCoordinator().0, settings: settings)
        #expect(model.showInspector && model.quickChatRoomID == "room-7" && model.dismissedConflictUndo == "undo-7")
        #expect(!model.menuBarEnabled)
        #expect(settings.written.isEmpty, "reading the choices wrote \(settings.written)")
    }

    /// One test's choice is not what the next test starts with.
    @Test func modelsWithTheirOwnStoresDoNotSeeEachOthersChoices() throws {
        let first = AppModel(coordinator: try makeCoordinator().0, settings: MemorySettings())
        first.showInspector = true
        first.quickChatRoomID = "room-1"
        let second = AppModel(coordinator: try makeCoordinator().0, settings: MemorySettings())
        #expect(!second.showInspector && second.quickChatRoomID == nil)
    }

    /// The room to reopen is read from the store when the model starts.
    @Test func theRoomToReopenComesFromTheStore() async throws {
        let (coordinator, project) = try makeCoordinator()
        let workspace = try await coordinator.addWorkspace(name: "Project", folder: project)
        let agent = AgentRecord(kind: .hermes, name: "Local", executablePath: "/fixture", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await coordinator.store.save(agent)
        let first = try await coordinator.createRoom(workspaceID: workspace.id, title: "First", agentIDs: [agent.id])
        let second = try await coordinator.createRoom(workspaceID: workspace.id, title: "Second", agentIDs: [agent.id])
        for room in [first, second] { try await coordinator.setPaused(true, roomID: room.id) }

        let fresh = AppModel(coordinator: coordinator, settings: MemorySettings())
        await fresh.start()
        let opened = try #require(fresh.currentRoom?.id)
        let other = opened == first.id ? second.id : first.id
        await fresh.shutdown()

        // With nothing remembered the model opened one room. A launch on the same library
        // that remembers the other room opens that one.
        let relaunched = try Coordinator(paths: coordinator.paths, secrets: MemorySecretStore(), home: coordinator.home,
                                         llamaServer: nil, adapters: [:])
        let returning = AppModel(coordinator: relaunched, settings: MemorySettings(["selection.room": other]))
        await returning.start()
        #expect(returning.currentRoom?.id == other)
        await returning.shutdown()
    }

    /// The model itself reaches the standard settings in one place only: the default of the
    /// store it is given.
    @Test func theAppModelReachesSettingsOnlyThroughItsStore() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let source = try String(contentsOf: package.appendingPathComponent("Sources/ShadowCodeApp/Model/AppModel.swift"), encoding: .utf8)
        let uses = source.components(separatedBy: "\n").filter { $0.contains("UserDefaults") }
        #expect(uses.count == 1 && uses[0].contains("settings: any SettingsStore = "), "AppModel.swift names UserDefaults in \(uses)")
    }
}
