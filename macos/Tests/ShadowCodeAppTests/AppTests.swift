import Foundation
import Testing
@testable import ShadowCodeApp
import ShadowCodeKit

/// View-model tests: the app model against a real coordinator with an isolated data folder,
/// an in-memory secret store and no agents (nothing is launched).
@MainActor @Suite(.serialized) struct AppModelTests {
    func makeModel() async throws -> (AppModel, URL) {
        let root = URL(fileURLWithPath: NSTemporaryDirectory()).resolvingSymlinksInPath()
            .appendingPathComponent("sc-app-tests-\(UUID().uuidString.prefix(8))")
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: coordinator)
        await model.start()
        return (model, project)
    }

    func eventually(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<100 {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return condition()
    }

    @Test func firstLaunchShowsWelcomeWithNothingSelected() async throws {
        let (model, _) = try await makeModel()
        #expect(model.ready)
        #expect(model.selection == nil)
        #expect(model.startupFailure == nil)
        await model.shutdown()
    }

    @Test func openingAFolderCreatesAProjectAndARoomAndSelectsIt() async throws {
        let (model, project) = try await makeModel()
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        #expect(model.workspaces.map(\.name) == ["project"])
        #expect(model.currentRoom?.title == "project")
        // Opening the same folder again goes back to its room instead of adding another.
        model.selection = .agents
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        #expect(model.workspaces.count == 1 && model.rooms.count == 1)
        await model.shutdown()
    }

    @Test func deletingTheSelectedRoomClearsTheSelection() async throws {
        let (model, project) = try await makeModel()
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        let room = try #require(model.currentRoom)
        let contents = try await model.coordinator.roomContents(room.id)
        #expect(contents == RoomContents(messages: 0, tasks: 0, activeTasks: 0))
        model.deleteRoom(room)
        #expect(await eventually { model.selection == nil && model.rooms.isEmpty })
        #expect(FileManager.default.fileExists(atPath: project.path))
        await model.shutdown()
    }

    @Test func anUnknownModelFileIsRefusedWithANextStep() async throws {
        let (model, project) = try await makeModel()
        let file = project.appendingPathComponent("random.gguf")
        try Data("not a model".utf8).write(to: file)
        model.importModelFile(file)
        #expect(model.error?.message.contains("doesn't know this model") == true)
        #expect(model.error?.nextStep != nil)
        #expect(model.installedModels.isEmpty)
        await model.shutdown()
    }

    @Test func pauseHoldsTheRoom() async throws {
        let (model, project) = try await makeModel()
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        model.togglePause()
        #expect(await eventually { model.currentRoom?.paused == true })
        model.togglePause()
        #expect(await eventually { model.currentRoom?.paused == false })
        await model.shutdown()
    }
}

@Suite struct RoomDeletionTextTests {
    @Test func namesWhatIsDeletedAndThatProjectFilesStay() {
        let text = RoomDeletionText.message(title: "Docs", contents: RoomContents(messages: 12, tasks: 1, activeTasks: 0))
        #expect(text.contains("12 messages"))
        #expect(text.contains("1 task,") || text.contains("1 task "))
        #expect(text.contains("not touched"))
        #expect(text.contains("can't be undone"))
    }

    @Test func refusesWhileAgentsWork() {
        let text = RoomDeletionText.message(title: "Docs", contents: RoomContents(messages: 3, tasks: 2, activeTasks: 2))
        #expect(text.contains("2 agents are working"))
        #expect(text.contains("Stop the work first"))
    }
}

@Suite struct AppIconTests {
    @Test func iconRendersAtEverySizeOfTheIconSet() throws {
        for size in [16, 32, 64, 128, 256, 512, 1024] {
            let image = try #require(AppIconArt.render(size: size))
            #expect(image.width == size && image.height == size)
        }
    }

    @Test func agentBadgeMastersAreOriginalSVG() {
        for kind in AgentKind.allCases {
            let svg = AgentArtExport.svg(kind, compact: false)
            #expect(svg.hasPrefix("<svg"))
            #expect(svg.contains("not an official logo"))
            #expect(svg.contains("<path d=\"M"))
        }
    }
}
