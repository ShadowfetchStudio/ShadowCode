import Foundation
import Testing
@testable import ShadowCodeKit

struct CrucibleR22Tests {
    @Test func approvalDeadlineIncludesTimeSpentOpeningCard() async throws {
        let setup = try await CoordinatorTests().make()
        let coordinator = setup.coordinator
        defer { Task { await coordinator.shutdown() } }
        await coordinator.setApprovalExpiryOverride(.milliseconds(800))
        await coordinator.setBeforeApprovalWait { id in
            let expired = try? await eventually(.seconds(4)) {
                try await coordinator.approvals().first { $0.id == id }?.state == .expired
            }
            #expect(expired == true)
        }
        let task = try #require(try await coordinator.send("EDIT delayed.txt", roomID: setup.room.id).first)
        let finished = try await eventually(.seconds(10)) {
            try await coordinator.tasks(roomID: setup.room.id).first { $0.id == task.id }?.state.isTerminal == true
        }
        #expect(finished)
        let cards = try await coordinator.approvals(roomID: setup.room.id)
        #expect(cards.first { $0.taskID == task.id }?.state == .expired)
    }
}
