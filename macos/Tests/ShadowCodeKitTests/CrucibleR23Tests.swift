import Testing
@testable import ShadowCodeKit

struct CrucibleR23Tests {
    @Test func scopedPathsDoNotAddRecipients() async throws {
        let s = try await ConversationTests().make()
        defer { Task { await s.c.shutdown() } }
        let agents = [s.agent, s.other]
        for path in ["@Fake/library", "@Fake\\notes", "(@Fake/utils)"] {
            let recipients = Coordinator.addressed("@Fake Two, inspect \(path)", mentions: [], agents: agents)
            #expect(recipients.map(\.id) == [s.other.id])
        }
        #expect(Coordinator.addressed("@Fake Two/file", mentions: [], agents: agents).isEmpty)
        let tasks = try await s.c.send("Inspect @Fake/library", roomID: s.room.id, mentions: [s.other.id])
        #expect(tasks.map(\.ownerAgentID) == [s.other.id])
        try await ConversationTests().settle(s)
        #expect(Coordinator.addressed("@Fake: review @Fake/library", mentions: [], agents: agents).map(\.id) == [s.agent.id])
    }
}
