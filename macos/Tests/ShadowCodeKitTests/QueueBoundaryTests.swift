import Foundation
import Testing
@testable import ShadowCodeKit

@Suite(.serialized)
struct QueueBoundaryTests {
    /// Insert enough durable work to push the oldest turn beyond the history page.
    private func setup(count: Int) async throws -> (CoordinatorTests.Setup, Store, [String]) {
        let fixture = try await CoordinatorTests().make()
        let c = fixture.coordinator
        let store = try Store(url: c.paths.database)
        var ids: [String] = []
        for i in 0..<count {
            let task = TaskRecord(workspaceID: fixture.workspace.id, roomID: fixture.room.id,
                                  ownerAgentID: fixture.agent.id, correlationID: newID(), objective: "Turn \(i)")
            try await store.createTask(task, message: nil)
            ids.append(task.id)
        }
        return (fixture, store, ids)
    }

    @Test func pauseAndStopCoverEveryTurnBeyondRecentHistory() async throws {
        let (fixture, store, ids) = try await setup(count: 231)
        let c = fixture.coordinator
        let displayed = try await c.tasks(roomID: fixture.room.id)
        #expect(displayed.count == ids.count)
        #expect(Set(displayed.map(\.id)).count == ids.count)
        try await c.setPaused(true, roomID: fixture.room.id)
        let held = try await store.tasks(limit: 500)
        #expect(held.filter { $0.state == .paused && $0.dispatchedAt == nil }.count == ids.count)
        await c.stopAll()
        let stopped = try await store.tasks(limit: 500)
        #expect(stopped.filter { $0.state == .cancelled }.count == ids.count)
        await c.shutdown()
    }

    @Test func quitCoversHiddenApprovalAndEveryUnsentTurnBeforeRelaunch() async throws {
        let (fixture, store, ids) = try await setup(count: 231)
        let c = fixture.coordinator
        _ = try await store.transition(ids[0], to: .running, reason: "Sent", dispatch: true)
        _ = try await store.transition(ids[0], to: .awaitingApproval, reason: "Review")
        let visible = try await c.tasks()
        #expect(visible.contains { $0.id == ids[0] && $0.state == .awaitingApproval })
        let start = ContinuousClock.now
        await c.shutdown()
        let elapsed = start.duration(to: .now)
        let records = try await store.tasks(limit: 500)
        print("QUIT-BOUNDARY rows=\(records.count) ms=\(elapsed / .milliseconds(1))")
        #expect(records.filter { $0.state == .paused && $0.dispatchedAt == nil }.count == ids.count - 1)
        #expect(try await store.task(ids[0])?.state == .failed)
        let next = try await store.recoverAfterRestart()
        #expect(next.held.count == 0)
        #expect(next.interrupted.count == 0)
    }

    @Test func olderOpenWorkSurvivesFinishingMoreThanOnePageOfHistory() async throws {
        let (fixture, store, ids) = try await setup(count: 211)
        for id in ids.dropFirst() { _ = try await store.transition(id, to: .cancelled, reason: "Finished") }
        let recent = try await fixture.coordinator.tasks()
        #expect(recent.filter { $0.state.isTerminal }.count <= 200)
        #expect(recent.filter { !$0.state.isTerminal }.map(\.id) == [ids[0]])
        await fixture.coordinator.shutdown()
    }

    @Test func pendingCardsAreIndependentOfTheApprovalHistoryLimit() async throws {
        let (fixture, store, ids) = try await setup(count: 202)
        let c = fixture.coordinator
        for id in ids {
            _ = try await store.transition(id, to: .running, reason: "Sent", dispatch: true)
            try await store.openApproval(ApprovalRequest(id: id, taskID: id, agentID: fixture.agent.id,
                roomID: fixture.room.id, kind: .edit, title: "Review", detail: "", diffs: [], options: [],
                state: .pending, createdAt: .now))
        }
        let pending = try await c.approvals(pendingOnly: true)
        #expect(pending.count == ids.count)
        for id in ids.dropFirst() {
            try await store.decide(approvalID: id, optionID: "deny", approved: false)
        }
        let roomHistory = try await c.approvals(roomID: fixture.room.id)
        #expect(roomHistory.filter { $0.state == .pending }.map(\.id) == [ids[0]])
        #expect(roomHistory.filter { $0.state == .denied }.count == 200)
        await c.shutdown()
        #expect(try await store.approvals(pendingOnly: true).isEmpty)
        #expect(try await store.approvals(taskID: ids[0]).first?.state == .expired)
    }

    @Test func cardOrderUsesCreationTimeThenInsertionAcrossTheHistoryBoundary() async throws {
        let (fixture, store, ids) = try await setup(count: 2)
        let c = fixture.coordinator
        let room = fixture.room.id
        for id in ids { _ = try await store.transition(id, to: .running, reason: "Sent", dispatch: true) }
        func add(_ number: Int, task: String, time: TimeInterval) async throws {
            let card = ApprovalRequest(id: "review-\(number)", taskID: task, agentID: fixture.agent.id,
                roomID: room, kind: .edit, title: "Review", detail: "", diffs: [], options: [],
                state: .pending, createdAt: Date(timeIntervalSince1970: time))
            try await store.openApproval(card)
        }
        // One unusually new card followed by 201 tied cards. History must
        // keep the first card and the last 199 tied cards, plus all live work.
        for n in 0..<202 {
            try await add(n, task: ids[0], time: n == 0 ? 3 : 1)
            try await store.decide(approvalID: "review-\(n)", optionID: "deny", approved: false)
        }
        try await add(202, task: ids[0], time: 2)
        try await add(203, task: ids[1], time: 1)
        let expected = [0, 202, 203] + Array((3...201).reversed())
        #expect(try await c.approvals(roomID: room).map(\.id) == expected.map { "review-\($0)" })
        #expect(try await c.approvals().map(\.id) == expected.map { "review-\($0)" })
        #expect(try await c.approvals(pendingOnly: true).map(\.id) == ["review-202", "review-203"])
        let taskOrder = Array(1...202) + [0]
        #expect(try await store.approvals(taskID: ids[0]).map(\.id) == taskOrder.map { "review-\($0)" })
        await c.shutdown()
    }
}
