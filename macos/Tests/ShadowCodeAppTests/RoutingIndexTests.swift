import Foundation
import Testing
@testable import ShadowCodeApp
import ShadowCodeKit

@MainActor @Suite(.serialized) struct RoutingIndexTests {
    private func makeModel() throws -> AppModel {
        let root = try appTestScratch.get().appendingPathComponent("routing-\(UUID())")
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")),
                                          secrets: MemorySecretStore(), home: root, llamaServer: nil, adapters: [:])
        return AppModel(coordinator: coordinator, settings: MemorySettings())
    }

    private func message(_ key: String) -> Message {
        Message(workspaceID: "w", roomID: "r", sender: .user, recipient: .room("r"), correlationID: key, body: "Prompt")
    }

    private func task(_ key: String, _ agent: String) -> TaskRecord {
        TaskRecord(workspaceID: "w", roomID: "r", ownerAgentID: agent, correlationID: key, objective: "Reply")
    }

    @Test func originalRoutesFollowSnapshotOrderAndRoomChanges() async throws {
        let model = try makeModel()
        let first = task("same", "a")
        let second = task("same", "b")
        var retry = task("same", "a")
        retry.revisionOf = first.id
        model.roomTasks = [second, task("other", "b"), retry, first]
        let prompt = message("same")
        #expect(model.tasks(for: prompt) == [second, first])
        #expect(model.tasks(for: message("missing")).isEmpty)
        model.roomTasks[0].state = .running
        #expect(model.tasks(for: prompt).first?.state == .running)
        model.roomTasks = [retry, first]
        #expect(model.tasks(for: prompt) == [first])
        model.selection = .missionControl
        #expect(model.tasks(for: prompt).isEmpty)
        await model.shutdown()
    }

    /// Compare the previous scan with the current implementation, including index construction.
    /// This measures routing work only. A lazy transcript may display just a few rows.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_BENCH"] == "1"))
    func compareRoutingCosts() async throws {
        let model = try makeModel()
        let tasks = (0..<500).map { task("send-\($0)", "agent") }
        let history = (0..<10_000).map { message("old-\($0)") }
        let recent = tasks.map { message($0.correlationID) }
        for prompts in [Array(recent.suffix(20)), history + recent] {
            for round in 0..<6 {
                for indexed in [round.isMultiple(of: 2), !round.isMultiple(of: 2)] {
                    model.roomTasks = []
                    var matches = 0
                    let elapsed = ContinuousClock().measure {
                        if indexed {
                            model.roomTasks = tasks
                            for prompt in prompts { matches += model.tasks(for: prompt).count }
                        } else {
                            for prompt in prompts {
                                matches += tasks.filter { $0.correlationID == prompt.correlationID && $0.revisionOf == nil }.count
                            }
                        }
                    }
                    #expect(matches == min(prompts.count, tasks.count))
                    print("ROUTING rows=\(prompts.count) round=\(round) indexed=\(indexed) ms=\(elapsed / .milliseconds(1))")
                }
            }
        }
        await model.shutdown()
    }
}
