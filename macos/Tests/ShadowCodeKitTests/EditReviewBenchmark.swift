import Foundation
import Testing
@testable import ShadowCodeKit

/// The other room must keep accepting turns during a long comparison.
/// Timings are diagnostic. File contents, review results and delivery order are gates.
struct EditReviewBenchmark {
    @Test(.enabled(if: QueueFillBenchmark.enabled))
    func sendDuringOverlappingFileReviews() async throws {
        let fixture = try await EditConflictTests().persistenceFixture()
        do {
            try await measure(fixture)
        } catch {
            await fixture.coordinator.shutdown()
            throw error
        }
        await fixture.coordinator.shutdown()
    }

    private func measure(_ fixture: EditConflictTests.PersistenceFixture) async throws {
        let c = fixture.coordinator
        let room = try #require(try await c.store.room(fixture.roomID))
        let authors = [fixture.conflict.first.agentID, fixture.conflict.second.agentID]
        let other = try await c.createRoom(workspaceID: room.workspaceID, title: "Notes", agentIDs: [authors[0]])
        try await c.setPaused(true, roomID: other.id)
        let lines = (0..<2_600).map { "Line \($0) — reviewed rule" }
        let original = lines.joined(separator: "\n") + "\n"
        let folder = fixture.file.deletingLastPathComponent()
        for index in 0..<32 {
            let file = folder.appending(path: "item-\(index).txt")
            try original.write(to: file, atomically: true, encoding: .utf8)
            for (side, agent) in authors.enumerated() {
                let id = "review-\(index)-\(side)"
                let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: agent,
                                      correlationID: id, objective: "Edit \(index)", state: .running)
                try await c.store.createTask(task, message: nil)
                var edit = lines
                edit[1_300] = "Shared line from \(id)"
                edit[side == 0 ? 1 : 2_598] = "Separate edit from \(id)"
                let diff = FileDiff(path: file.path, oldText: original, newText: edit.joined(separator: "\n") + "\n",
                                    insideWorkspace: true)
                try await c.store.openApproval(ApprovalRequest(
                    id: id, taskID: task.id, agentID: agent, roomID: room.id, kind: .edit, title: "Review", detail: "",
                    diffs: [diff], options: [ApprovalOption(id: "deny", kind: "reject_once", name: "Deny")],
                    state: .pending, createdAt: Date(timeIntervalSince1970: Double(index * 2 + side))))
            }
        }
        let expected = try await c.detectEditConflicts(roomID: room.id)
        try #require(expected.count == 33 && expected.contains(fixture.conflict))
        let inbox = try await c.approvals()
        try #require(inbox.count == 66)
        let notes = (0..<6).map { "Note \($0)" }
        let updates = (0..<6).map { "Update \($0)" }
        try await measureSends(c, to: other.id, messages: notes, label: "EDIT-REVIEW", expecting: expected) {
            try await c.detectEditConflicts(roomID: room.id)
        }
        try await measureSends(c, to: other.id, messages: updates, label: "APPROVAL-INBOX", expecting: inbox) {
            try await c.approvals()
        }
        let saved = try await c.messages(roomID: other.id)
        #expect(saved.map(\.body) == notes + updates)
        #expect(try await c.approvals(roomID: room.id, pendingOnly: true).count == 66)
        for conflict in expected {
            let saved = try String(contentsOfFile: conflict.path, encoding: .utf8)
            #expect(saved == conflict.baseText)
        }
    }

    private func measureSends<Value: Equatable & Sendable>(
        _ c: Coordinator, to roomID: String, messages: [String], label: String,
        expecting expected: Value, read: @Sendable () async throws -> Value
    ) async throws {
        for (index, text) in messages.enumerated() {
            async let pending = timed(read)
            try await Task.sleep(for: .milliseconds(9))
            let start = ContinuousClock.now
            let sent = try await c.send(text, roomID: roomID)
            let end = ContinuousClock.now
            let (first, last, result) = try await pending
            print("\(label) i=\(index) overlap=\(first <= start && start < last) earlier=\(end < last) "
                  + "send_ms=\((end - start) / .milliseconds(1)) read_ms=\((last - first) / .milliseconds(1))")
            #expect(result == expected)
            #expect(sent.count == 1 && sent.first?.state == .paused)
        }
    }

    private func timed<Value: Sendable>(_ read: @Sendable () async throws -> Value) async throws
        -> (ContinuousClock.Instant, ContinuousClock.Instant, Value) {
        let start = ContinuousClock.now
        let result = try await read()
        return (start, .now, result)
    }
}
