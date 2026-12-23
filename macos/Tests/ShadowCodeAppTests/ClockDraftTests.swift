import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct ClockDraftTests {
    @Test(arguments: ["", "Yesterday"])
    func freshTextAfterTimeCorrection(_ previous: String) async throws {
        let root = try appTestScratch.get().appending(path: "date-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")),
                                secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let w = try await c.addWorkspace(name: "Clock", folder: project)
        let agent = AgentRecord(kind: .hermes, name: "Local", executablePath: "/fixture", modelID: nil,
                                state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        try await c.store.save(agent)
        let a = try await c.createRoom(workspaceID: w.id, title: "Home", agentIDs: [agent.id])
        try await c.setPaused(true, roomID: a.id)
        let old = Draft(roomID: a.id, body: previous, updatedAt: Date().addingTimeInterval(3600))
        try await c.saveDraft(old)
        let model = AppModel(coordinator: c, settings: MemorySettings())
        await model.start()
        #expect(model.ready)
        let restored = try await model.roomDraft(a.id)
        #expect(restored?.body == (previous.isEmpty ? nil : previous))
        let latest = Draft(roomID: a.id, body: "New text", updatedAt: .now)
        let stamp = model.stageDraft(latest)
        #expect(stamp > old.updatedAt)
        try await model.prepareToQuit()
        #expect(try await c.draft(roomID: a.id)?.body == latest.body)
        #expect(try await model.roomDraft(a.id)?.body == latest.body)
        let first = try #require(try await c.draft(roomID: a.id))
        model.selection = .room(a.id)
        #expect(await model.submit(first, attachmentList: "", quickChat: false)?.value == true)
        #expect(try await c.draft(roomID: a.id) == nil)
        // The same clock tick and text after Send still count as a new edit.
        let next = model.stageDraft(latest)
        #expect(next.timeIntervalSince1970 > first.updatedAt.timeIntervalSince1970)
        try await model.prepareToQuit()
        #expect(try await c.draft(roomID: a.id)?.updatedAt == next)
        // A delayed clear must not erase the new text.
        try await c.saveDraft(Draft(roomID: a.id, body: "", updatedAt: first.updatedAt))
        #expect(try await c.draft(roomID: a.id)?.body == latest.body)
        await model.shutdown()
    }

    @Test func competingDraftBlocksQuitUntilReviewed() async throws {
        let root = try appTestScratch.get().appending(path: "conflict-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appending(path: "project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let c = try Coordinator(paths: AppPaths(root: root.appending(path: "data")),
                                secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        let model = AppModel(coordinator: c, settings: MemorySettings())
        await model.start()
        let w = try await c.addWorkspace(name: "Conflict", folder: project)
        let room = try await c.createRoom(workspaceID: w.id, title: "Work", agentIDs: [])
        let local = Draft(roomID: room.id, body: "Not yet saved")
        model.stageDraft(local)
        let later = Draft(roomID: room.id, body: "External edit", updatedAt: local.updatedAt.addingTimeInterval(900))
        try await c.saveDraft(later)
        await #expect(throws: ShadowError.self) { try await model.prepareToQuit() }
        #expect(try await c.draft(roomID: room.id)?.body == later.body)
        #expect(try await model.roomDraft(room.id)?.body == local.body)
        model.stageDraft(Draft(roomID: room.id, body: "Reviewed text"))
        try await model.prepareToQuit()
        #expect(try await c.draft(roomID: room.id)?.body == "Reviewed text")
        await model.shutdown()
    }
}
