import Foundation
import Testing
@testable import ShadowCodeKit

/// Opt in with SHADOWCODE_BENCH=1. Compare the order of completion only
/// when the send actually overlaps a read. Correctness has no timing gate.
struct ToolHistoryBenchmark {
    @Test(.enabled(if: QueueFillBenchmark.enabled))
    func sendWhileReadingToolsInAnotherRoom() async throws {
        let setup = try await CoordinatorTests().make(paused: true)
        do {
            try await measure(setup)
        } catch {
            await setup.coordinator.shutdown()
            throw error
        }
        await setup.coordinator.shutdown()
    }

    private func measure(_ setup: CoordinatorTests.Setup) async throws {
        let c = setup.coordinator
        let source = setup.room.id
        let target = try await c.createRoom(workspaceID: setup.workspace.id, title: "Next", agentIDs: [setup.agent.id])
        try await c.setPaused(true, roomID: target.id)
        let count = 50_000
        var ids: [String] = []
        for index in 0..<200 {
            let task = try #require(try await c.send("Run \(index)", roomID: source).first)
            ids.append(task.id)
        }
        try await c.store.seedTools(count, in: source, taskIDs: ids)
        let warm = try await c.toolCalls(roomID: source)
        try #require(warm.count == count)
        let bodies = (0..<6).map { "Send \($0)" }
        for (index, text) in bodies.enumerated() {
            let slot = index * 23
            let task = ids[slot % ids.count]
            try await c.store.recordToolCall(taskID: task, roomID: source, callID: "\(slot)",
                                             title: nil, kind: nil, status: "completed")
            async let snapshot = read(c, source)
            try await Task.sleep(for: .milliseconds(6))
            let start = ContinuousClock.now
            let sent = try await c.send(text, roomID: target.id)
            let end = ContinuousClock.now
            let (first, last, calls) = try await snapshot
            let overlap = first <= start && start < last
            print("TOOL-HISTORY i=\(index) overlap=\(overlap) earlier=\(end < last) "
                  + "send_ms=\((end - start) / .milliseconds(1)) read_ms=\((last - first) / .milliseconds(1))")
            #expect(sent.count == 1 && sent.first?.state == .paused)
            try #require(calls.count == count)
            #expect(calls[slot].id == warm[slot].id && calls[slot].taskID == task)
            #expect(calls[slot].title == "Read \(slot) 🌲" && calls[slot].status == "completed")
        }
        let saved = try await c.messages(roomID: target.id)
        #expect(saved.map(\.body) == bodies)
        #expect(try await c.toolCalls(roomID: target.id).isEmpty)
    }

    private func read(_ c: Coordinator, _ id: String) async throws
        -> (ContinuousClock.Instant, ContinuousClock.Instant, [ToolCallRecord]) {
        let start = ContinuousClock.now
        let calls = try await c.toolCalls(roomID: id)
        return (start, .now, calls)
    }
}

private extension Store {
    func seedTools(_ count: Int, in room: String, taskIDs: [String]) throws {
        try db.transaction {
            for i in 0..<count {
                try recordToolCall(taskID: taskIDs[i % taskIDs.count], roomID: room, callID: "\(i)",
                                   title: "Read \(i) 🌲", kind: "read", status: "pending")
            }
        }
    }
}
