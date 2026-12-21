import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct BridgeRollbackTests {
    @Test func encodingFailureRestoresEarlierThreadInBatch() async throws {
        let store = try Store(url: temporaryDirectory().appendingPathComponent("bridge.sqlite"))
        let original = T3Thread(id: "one", projectID: "p", title: "Original", status: .completed,
                                providerInstanceID: "local", model: "fixture")
        _ = try await store.saveBridgeThreads([original])
        var changed = original
        changed.title = "Changed"
        var invalid = original
        invalid.id = "two"
        invalid.updatedAt = Date(timeIntervalSince1970: .infinity)
        do {
            _ = try await store.saveBridgeThreads([changed, invalid])
            Issue.record("Nonfinite date was accepted")
        } catch is EncodingError {}
        #expect(try await store.bridgeThreads() == [original])
        _ = try await store.saveBridgeThreads([changed])
        #expect(try await store.bridgeThreads() == [changed])
    }

    @Test func pruneFailureRollsBackInsertAndAllowsRetry() async throws {
        let url = temporaryDirectory().appendingPathComponent("bridge.sqlite")
        let store = try Store(url: url)
        let db = try SQLiteConnection(path: url.path)
        try db.execute("""
            WITH RECURSIVE ids(n) AS (VALUES(1) UNION ALL SELECT n+1 FROM ids WHERE n<2000)
            INSERT INTO bridge_events(milestone_id,event_id,type,occurred_at,received_at,data)
                SELECT n,n,'fixture',n,n,'{}' FROM ids;
            CREATE TRIGGER stop_prune BEFORE DELETE ON bridge_events
                BEGIN SELECT RAISE(ABORT,'forced prune failure'); END;
            """)
        let event = T3Milestone(id: "latest", eventID: "e", type: "turn.completed",
                                occurredAt: Date(timeIntervalSince1970: 3000), projectID: "p", threadID: "t")
        await #expect(throws: (any Error).self) { try await store.recordBridgeEvent(event) }
        #expect(try db.query("SELECT milestone_id FROM bridge_events WHERE milestone_id='latest'").isEmpty)
        try db.execute("DROP TRIGGER stop_prune")
        #expect(try await store.recordBridgeEvent(event))
        #expect(try db.query("SELECT milestone_id FROM bridge_events").count == 2000)
        #expect(try db.query("SELECT milestone_id FROM bridge_events WHERE milestone_id='1'").isEmpty)
    }
}
