import Foundation
import Testing
@testable import ShadowCodeKit

extension StoreTests {
    @Test func delayedSessionCloseDoesNotUseTheUndoWindow() async throws {
        let adapter = ScriptedAdapter { session, _ in await session.finish() }
        let fixture = try await ScriptedRoom([adapter])
        let c = fixture.coordinator
        let id = fixture.room.id
        let task = try await fixture.send("Finish before closing")
        try #require(try await c.ended(task.id)?.state == .succeeded)
        let session = try #require(await adapter.agent.sessions.first)
        let pending = TaskRecord(workspaceID: fixture.workspace.id, roomID: id, ownerAgentID: task.ownerAgentID,
                                 correlationID: "pending", objective: "Must not start", state: .queued)
        try await c.store.createTask(pending, message: nil)
        await session.pauseClose()
        let deletion = Task { try await c.deleteRoomForUndo(id) }
        // Always release the gate before making any throwing assertions.
        let closing = try await eventually { await session.closePaused }
        let visible = try? await c.room(id)
        let during = try? await c.store.task(pending.id)
        let removed = try? await c.store.purgeDeletedRooms(before: Date.distantFuture)
        let deletedProject: Void? = try? await c.store.deleteWorkspace(fixture.workspace.id)
        let resumed = ContinuousClock.now
        await session.resumeClose()
        let deadline = try await deletion.value
        #expect(closing)
        #expect(visible == nil)
        #expect(during?.state == .cancelled)
        #expect(removed == [])
        #expect(deletedProject == nil)
        #expect(deadline.end >= resumed + Coordinator.deleteUndoWindow)
        #expect(try await c.undoDeleteRoom(id))
        #expect(try await c.room(id) != nil)
        #expect(try await c.store.task(pending.id)?.state == .cancelled)
        await c.shutdown()
    }

    @Test(arguments: ["mark", "cancel", "ignoreCancel", "ignoreLog"])
    func failedDeletionPreservesPendingWorkAndAllowsRetry(failure: String) async throws {
        let (store, workspace, initial, agent, url) = try makeStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        var room = initial
        try await seed(store, workspace, &room, agent)
        let id = room.id
        let first = TaskRecord(workspaceID: workspace.id, roomID: id, ownerAgentID: agent.id,
                               correlationID: "first", objective: "First")
        let second = TaskRecord(workspaceID: workspace.id, roomID: id, ownerAgentID: agent.id,
                                correlationID: "second", objective: "Second")
        try await store.createTask(first, message: nil)
        try await store.transition(first.id, to: .paused, reason: "Hold")
        try await store.createTask(second, message: nil)
        let reader = try Store(reading: store)
        let db = try SQLiteConnection(path: url.path)
        let refusal = switch failure {
        case "mark": "UPDATE OF deleted_at ON rooms WHEN NEW.deleted_at IS NOT NULL"
        case "ignoreLog": "INSERT ON task_transitions WHEN NEW.to_state = 'cancelled'"
        default: "UPDATE OF state ON tasks WHEN NEW.state = 'cancelled' AND EXISTS (SELECT 1 FROM tasks WHERE state = 'cancelled')"
        }
        let action = failure.hasPrefix("ignore") ? "IGNORE" : "ABORT, 'Refused deletion'"
        try db.execute("""
            CREATE TRIGGER refuse_delete BEFORE \(refusal)
            BEGIN SELECT RAISE(\(action)); END
            """)
        await #expect(throws: ShadowError.self) { try await store.markForUndo(id) }
        #expect(try await reader.room(id) != nil)
        #expect(try await reader.task(first.id)?.state == .paused)
        #expect(try await reader.task(second.id)?.state == .queued)
        for task in [first, second] {
            #expect(try await !reader.transitions(taskID: task.id).contains { $0.to == .cancelled })
        }
        #expect(try await !store.undoDelete(id))
        try db.execute("DROP TRIGGER refuse_delete")
        try await store.markForUndo(id)
        _ = await store.beginUndoWindow(id, window: .seconds(30))
        try db.execute("CREATE TRIGGER hold_room BEFORE DELETE ON rooms BEGIN SELECT RAISE(IGNORE); END")
        await #expect(throws: ShadowError.self) { try await store.purgeDeletedRooms(before: .distantFuture) }
        try db.execute("DROP TRIGGER hold_room")
        try db.execute("""
            CREATE TRIGGER hold_undo BEFORE UPDATE OF deleted_at ON rooms WHEN NEW.deleted_at IS NULL
            BEGIN SELECT RAISE(IGNORE); END
            """)
        await #expect(throws: ShadowError.self) { try await store.undoDelete(id) }
        try db.execute("DROP TRIGGER hold_undo")
        // Even if the wall clock jumps forward, the original live deadline still applies.
        #expect(try await store.purgeDeletedRooms(before: Date.now.addingTimeInterval(600)).isEmpty)
        #expect(try await reader.room(id) == nil)
        #expect(try await store.undoDelete(id))
        for task in [first, second] {
            #expect(try await reader.task(task.id)?.state == .cancelled)
            #expect(try await reader.transitions(taskID: task.id).filter { $0.to == .cancelled }.count == 1)
        }
    }
}
