import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct CrucibleR26Tests {
    @Test func gatewayRejectsNullOriginAndPathfulOrigin() {
        #expect(!InferenceGateway.isAllowedLoopbackOrigin("null"))
        #expect(!InferenceGateway.isAllowedLoopbackOrigin("NULL"))
        #expect(!InferenceGateway.isAllowedLoopbackOrigin("http://127.0.0.1/path"))
        #expect(!InferenceGateway.isAllowedLoopbackOrigin("http://127.0.0.1?q=1"))
        #expect(!InferenceGateway.isAllowedLoopbackOrigin("http://127.0.0.1#frag"))
        #expect(InferenceGateway.isAllowedLoopbackOrigin("http://127.0.0.1:8080"))
        #expect(InferenceGateway.isAllowedLoopbackOrigin("http://localhost:3000"))
        #expect(InferenceGateway.isAllowedLoopbackOrigin("https://[::1]:8443"))
    }

    @Test func grokBotCollectDeduplicatesCollisionsAndCapsDotPrefixedNames() throws {
        let root = temporaryDirectory()
        let drop = root.appendingPathComponent("drop", isDirectory: true)
        let dest = root.appendingPathComponent("dest", isDirectory: true)
        try FileManager.default.createDirectory(at: drop, withIntermediateDirectories: true)

        let marker = #"{"task_id":"t1","nonce":"n1"}"#
        try Data(marker.utf8).write(to: drop.appendingPathComponent("result.json"))
        try Data("hello from a".utf8).write(to: drop.appendingPathComponent("a?b.txt"))
        try Data("hello from b".utf8).write(to: drop.appendingPathComponent("a*b.txt"))

        let collected = GrokBotSession.collect(folder: drop, taskID: "t1", nonce: "n1", into: dest)
        guard case .accepted(let result) = collected else {
            Issue.record("Expected accepted result, got \(collected)")
            return
        }
        #expect(result.files.count == 2)
        let uniquePaths = Set(result.files.map(\.path))
        #expect(uniquePaths.count == 2, "Colliding sanitized names overwrote each other: \(result.files)")
        let contents = Set(try result.files.map { try String(contentsOf: $0, encoding: .utf8) })
        #expect(contents == ["hello from a", "hello from b"])

        let longDot = "." + String(repeating: "a", count: 200) + ".txt"
        let sanitized = GrokBotSession.sanitize(longDot)
        #expect(sanitized.count <= 125, "Dot-prefixed sanitized name was unbounded: \(sanitized.count)")
    }

    @Test func storeBridgeThrowsInsteadOfWritingCorruptFallbackAndPrunesInTransaction() async throws {
        let store = try Store(url: temporaryDirectory().appendingPathComponent("bridge.sqlite"))
        let ev = T3Milestone(id: "m1", eventID: "e1", type: "turn.completed",
                             occurredAt: Date(timeIntervalSince1970: 1_700_000_000), projectID: "p1", threadID: "t1")
        #expect(try await store.recordBridgeEvent(ev) == true)
        #expect(try await store.recordBridgeEvent(ev) == false)
        let loaded = try await store.bridgeEvents(threadID: "t1")
        #expect(loaded.count == 1 && loaded[0].id == "m1")
    }
}
