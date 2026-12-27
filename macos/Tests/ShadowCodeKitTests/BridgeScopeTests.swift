import Foundation
import Testing
@testable import ShadowCodeKit

/// All traffic stays inside FakeT3. Wait for a held reply, not for a guessed network delay.
@Suite(.serialized) struct BridgeScopeTests {
    private func held(_ fake: FakeT3, name: String) async throws {
        try await fake.control("config", ["hold_once": .string(name)])
    }

    private func waitForRequest(_ fake: FakeT3) async throws {
        try #require(try await eventually { try await fake.stats()["stats"]["holding"].bool == true })
    }

    @Test func aReplyAfterDisconnectCannotRepopulateTheCacheOrUI() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [gammaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        try await held(fake, name: "t3_thread_list")
        let pending = Task { await bridge.refreshNow() }
        try await waitForRequest(fake)
        await bridge.disconnect()
        try await fake.control("release")
        await pending.value
        #expect(await bridge.current() == BridgeSnapshot())
        #expect(try await store.bridgeThreads().isEmpty)
        #expect(try await store.bridgeProjects().isEmpty)
        #expect(try await store.setting(ShadowBridge.connectionKey) == nil)
    }

    @Test func changingScopeDiscardsHeldDetailsAndUnsharedHistory() async throws {
        let fake = try FakeT3()
        let (bridge, store, secrets) = try await connectedBridge(scope: [gammaProject, alphaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let old = T3Milestone(id: "earlier", eventID: "before", type: "thread.run_settled", occurredAt: .now,
                              projectID: gammaProject, threadID: waitingThread)
        try await bridge.receive(old, receivedAt: .now)
        try #require(try await store.bridgeEvents().count == 1)
        try await held(fake, name: "t3_thread_read")
        let pending = Task { try await bridge.threadDetail(waitingThread) }
        try await waitForRequest(fake)
        try await bridge.setScope([alphaProject, alphaProject])
        try await fake.control("release")
        await #expect(throws: (any Error).self) { _ = try await pending.value }
        let snapshot = await bridge.current()
        #expect(snapshot.connection?.projectScope == [alphaProject])
        #expect(snapshot.threads.allSatisfy { $0.projectID == alphaProject })
        #expect(snapshot.recentEvents.isEmpty)
        #expect(try await store.bridgeEvents().isEmpty)
        #expect(try await store.bridgeThreads().allSatisfy { $0.projectID == alphaProject })
        await bridge.stop()
        let next = ShadowBridge(store: store, secrets: secrets)
        await next.start()
        #expect(await next.current().recentEvents.isEmpty)
        await next.stop()
    }

    @Test func changedPagesCoalesceProjectsAndHonorLaterArchival() async throws {
        let fake = try FakeT3()
        let (bridge, _, secrets) = try await connectedBridge(scope: [alphaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let account = try #require(await bridge.current().connection?.credentialAccount)
        let token = try #require(try secrets.read(account))
        let client = MCPClient(url: try #require(URL(string: fake.mcpAddress)), token: token)
        try await fake.control("config", ["project_pages": [
            ["projects": [["id": "a", "title": "before"], ["id": "b"], ["id": "c"]], "nextCursor": 3],
            ["projects": [["id": "c", "archivedAt": "2026-12-24"], ["id": "a", "title": "after"]], "nextCursor": .null]
        ]])
        let found = try await ShadowBridge.listProjects(client)
        #expect(found.map(\.id) == ["a", "b"])
        #expect(found.map(\.title) == ["after", "b"])
    }

    @Test func cancelledManualRefreshDoesNotOverwriteTheLastCompleteResult() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [alphaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let before = await bridge.current()
        let saved = try await store.bridgeProjects()
        try await fake.control("config", ["hold_once": "t3_thread_list", "project_pages": [
            ["projects": [["id": .string(alphaProject), "title": "interrupted"]], "nextCursor": .null]
        ]])
        let pending = Task { await bridge.refreshNow() }
        try await waitForRequest(fake)
        pending.cancel()
        try await fake.control("release")
        await pending.value
        #expect(await bridge.current() == before)
        #expect(try await store.bridgeProjects() == saved)
    }

    @Test func duplicateThreadPagesUseTheLastVersionAndSurviveRestart() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [alphaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let pid = JSONValue.string(alphaProject)
        try await fake.control("config", ["thread_pages": [
            ["projectId": pid, "threads": [["threadId": "one", "projectId": pid, "title": "original"]], "nextCursor": 21],
            ["projectId": pid, "threads": [["threadId": "one", "projectId": pid, "title": "updated"],
                                            ["threadId": "two", "projectId": pid, "title": "second"]], "nextCursor": .null]
        ]])
        try await bridge.refreshAll()
        let threads = await bridge.current().threads
        #expect(threads.map(\.id).sorted() == ["one", "two"])
        #expect(threads.first { $0.id == "one" }?.title == "updated")
        #expect(try await fake.stats()["stats"]["thread_cursors"] == [.null, 21])
        #expect(try await store.bridgeThreads().map(\.id).sorted() == ["one", "two"])
    }

    @Test func repeatedThreadCursorLeavesBothListsUntouched() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [alphaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let before = await bridge.current()
        let saved = try await store.bridgeProjects()
        let pid = JSONValue.string(alphaProject)
        let page: JSONValue = ["projectId": pid, "threads": [], "nextCursor": 7]
        try await fake.control("config", ["thread_pages": [page, page],
                                          "project_pages": [["projects": [["id": pid, "title": "partial"]], "nextCursor": .null]]])
        await #expect(throws: MCPError.self) { try await bridge.refreshAll() }
        #expect(await bridge.current() == before)
        #expect(try await store.bridgeProjects() == saved)
    }

    @Test func mismatchedThreadCannotSupplyPrivateDetailsOrEventState() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [gammaProject, alphaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let before = await bridge.current()
        try await fake.control("config", ["read_other": .string(alphaCompleted)])
        await #expect(throws: (any Error).self) { _ = try await bridge.threadDetail(waitingThread) }
        let event = T3Milestone(id: "wrong-detail", eventID: "fixture-event", type: "thread.run_settled", occurredAt: .now,
                                projectID: gammaProject, threadID: waitingThread)
        await #expect(throws: (any Error).self) { try await bridge.receive(event, receivedAt: .now) }
        #expect(await bridge.current() == before)
        #expect(try await store.bridgeEvents().isEmpty)
        try await fake.control("config", ["read_other": .null])
        try await bridge.receive(event, receivedAt: .now)
        try await bridge.receive(event, receivedAt: .now)
        #expect(try await store.bridgeEvents().map(\.id) == ["wrong-detail"])
        #expect(await bridge.current().latencies.count == 1)
    }

    @Test func cancelledSignInCannotPublishAHeldConnectionTest() async throws {
        let fake = try FakeT3()
        let store = try Store(url: temporaryDirectory().appendingPathComponent("bridge.sqlite"))
        let secrets = MemorySecretStore()
        let bridge = ShadowBridge(store: store, secrets: secrets)
        let url = try await bridge.beginSignIn(address: fake.base.absoluteString)
        try await approveInBrowser(url)
        try await held(fake, name: "t3_project_list")
        let pending = Task { try await bridge.finishSignIn(timeout: .seconds(10)) }
        try await waitForRequest(fake)
        await bridge.cancelSignIn()
        try await fake.control("release")
        await #expect(throws: CancellationError.self) { _ = try await pending.value }
        #expect(await bridge.current() == BridgeSnapshot())
        #expect(try secrets.read(ShadowBridge.tokenAccount) == nil)
        #expect(try await store.setting(ShadowBridge.connectionKey) == nil)
        #expect(try await store.bridgeProjects().isEmpty)
        await bridge.stop()
    }

    @Test func anEarlierListingCannotUndoAPublishedEvent() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [gammaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        try await held(fake, name: "t3_thread_list")
        let pending = Task { try await bridge.refreshAll() }
        try await waitForRequest(fake)
        try await fake.control("emit", ["type": "thread.run_settled", "threadId": .string(waitingThread), "status": "completed"])
        let event = T3Milestone(id: "newer", eventID: "newer-fixture", type: "thread.run_settled", occurredAt: .now,
                                projectID: gammaProject, threadID: waitingThread)
        let key = ShadowBridge.cursorKey(event.type)
        try await bridge.receive(event, receivedAt: .now, cursor: (key, "c.1"))
        try await fake.control("release")
        try await pending.value
        #expect(await bridge.current().threads.first { $0.id == waitingThread }?.phase == .done)
        #expect(try await store.bridgeThreads().first { $0.id == waitingThread }?.phase == .done)
        // A replay must be able to advance the stream even after the thread becomes unavailable.
        try await fake.control("config", ["read_other": .string(alphaCompleted)])
        try await bridge.receive(event, receivedAt: .now, cursor: (key, "c.2"))
        #expect(try await store.setting(key) == "c.2")
        #expect(await bridge.current().latencies.count == 1)
        #expect(try await store.bridgeEvents().map(\.id) == ["newer"])
    }

    @Test func previousGrantCleanupKeepsTheActiveEventStreamAndCursorTogether() async throws {
        let fake = try FakeT3()
        let (first, store, secrets) = try await connectedBridge(scope: [gammaProject], fake: fake)
        await first.stop()
        var saved = try #require(await first.current().connection)
        saved.retiredAccounts = [ShadowBridge.tokenAccount]
        try secrets.write("old", for: ShadowBridge.tokenAccount)
        try await store.setSetting(ShadowBridge.connectionKey, String(decoding: JSONEncoder().encode(saved), as: UTF8.self))
        let key = ShadowBridge.cursorKey("thread.run_settled")
        try await store.setSetting(key, nil)
        let bridge = ShadowBridge(store: store, secrets: secrets)
        await bridge.start()
        defer { Task { await bridge.stop() } }
        try #require(try await eventually { try await store.setting(key) == "c.0" })

        let gate = AsyncStream.makeStream(of: Void.self)
        defer { gate.continuation.finish() }
        let retry = Task {
            await bridge.retryPreviousCleanup(beforeSave: { for await _ in gate.stream { break } })
        }
        try #require(try await eventually { try secrets.read(ShadowBridge.tokenAccount) == nil })
        await #expect(throws: ShadowError.self) { try await bridge.setScope([alphaProject]) }
        let event: JSONValue = ["type": "thread.run_settled", "threadId": .string(waitingThread),
                                "status": "completed", "outcome": "completed"]
        try await fake.control("emit", event)
        try #require(try await eventually { try await store.setting(key) == "c.1" })
        gate.continuation.finish()
        await retry.value
        try await fake.control("emit", event)
        try #require(try await eventually { try await store.setting(key) == "c.2" })
        #expect(try await store.bridgeEvents().count == 2)
        #expect(await bridge.current().connection?.projectScope == [gammaProject])
        #expect(await bridge.current().connection?.needsPreviousCleanup == false)
    }

    @Test func choosingNoProjectsNeverSubscribesToAnUnfilteredStream() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        try await bridge.refreshAll()
        let stats = try await fake.stats()["stats"]
        #expect(stats["streams_opened"].int == 0)
        #expect(stats["calls"]["t3_thread_list"].isNull)
        #expect(try await store.bridgeThreads().isEmpty)
        #expect(await bridge.current().threads.isEmpty)
        await bridge.stop()
    }

    @Test func failingToCommitScopeKeepsThePreviousConnectionAndCache() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [gammaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let saved = try await store.setting(ShadowBridge.connectionKey)
        let threads = try await store.bridgeThreads().map(\.id).sorted()
        try #require(!threads.isEmpty)
        try await store.rejectBridgeConnectionForTest()
        await #expect(throws: (any Error).self) { try await bridge.setScope([alphaProject]) }
        #expect(try await store.setting(ShadowBridge.connectionKey) == saved)
        #expect(try await store.bridgeThreads().map(\.id).sorted() == threads)
        #expect(await bridge.current().connection?.projectScope == [gammaProject])
        await bridge.stop()
    }

    @Test func restoringAnOlderProfileCannotSendANewerGrantToTheOldServer() async throws {
        let first = try FakeT3()
        let (bridge, store, secrets) = try await connectedBridge(scope: [alphaProject], fake: first)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let previous = try #require(try await store.setting(ShadowBridge.connectionKey))
        let second = try FakeT3()
        try await approveInBrowser(try await bridge.beginSignIn(address: second.base.absoluteString))
        try #require(try await bridge.finishSignIn(timeout: .seconds(10)).passed)
        await bridge.stop()
        try await store.setSetting(ShadowBridge.connectionKey, previous)
        let restored = ShadowBridge(store: store, secrets: secrets)
        await restored.start()
        #expect(await restored.current().link == .expired)
        await restored.stop()
    }

    @Test func aFreshGrantRequiresAProjectChoiceEvenAtTheSameAddress() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [alphaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        try await approveInBrowser(try await bridge.beginSignIn(address: fake.base.absoluteString))
        try #require(try await bridge.finishSignIn(timeout: .seconds(10)).passed)
        #expect(await bridge.current().connection?.scopeChosen == false)
        #expect(await bridge.current().connection?.projectScope == [])
        #expect(await bridge.current().link == .choosingProjects)
        #expect(try await store.bridgeThreads().isEmpty)
        await bridge.stop()
    }
    @Test func anUnboundLegacyGrantCannotBeForwardedOnLaunchOrDisconnect() async throws {
        let fake = try FakeT3()
        let (bridge, store, secrets) = try await connectedBridge(scope: [gammaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        var legacy = try #require(await bridge.current().connection)
        let current = legacy.credentialAccount
        try #require(current != ShadowBridge.tokenAccount)
        try secrets.delete(current)
        try secrets.write("fixture-for-another-server", for: ShadowBridge.tokenAccount)
        legacy.grantID = nil
        let data = try JSONEncoder().encode(legacy)
        #expect(!String(decoding: data, as: UTF8.self).contains("grantID"))
        try await store.setSetting(ShadowBridge.connectionKey, String(decoding: data, as: UTF8.self))
        let restored = ShadowBridge(store: store, secrets: secrets)
        await restored.start()
        #expect(await restored.current().link == .expired)
        #expect(await restored.current().connection?.projectScope == [gammaProject])
        let revocations = try await fake.stats()["revoked"]
        await restored.disconnect()
        #expect(try await fake.stats()["revoked"] == revocations)
        #expect(try secrets.read(ShadowBridge.tokenAccount) == nil)
        #expect(try await store.setting(ShadowBridge.connectionKey) == nil)
    }

    @Test func changedDestinationOrIssuerCannotSelectAnExistingCredential() async throws {
        let fake = try FakeT3()
        let (bridge, store, secrets) = try await connectedBridge(scope: [alphaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let connection = try #require(await bridge.current().connection)
        let other = try FakeT3()
        for field in ["resource", "issuer", "revoke"] {
            var edited = connection
            switch field {
            case "resource": edited.mcpURL = try #require(URL(string: other.mcpAddress))
            case "issuer": edited.server.issuer = other.base.absoluteString
            default: edited.server.revocationEndpoint = other.base.appending(path: "revoke")
            }
            #expect(edited.credentialAccount != connection.credentialAccount)
            try await store.setSetting(ShadowBridge.connectionKey, String(decoding: try JSONEncoder().encode(edited), as: UTF8.self))
            let restored = ShadowBridge(store: store, secrets: secrets)
            await restored.start()
            #expect(await restored.current().link == .expired)
            await restored.stop()
        }
        await bridge.disconnect()
    }

    @Test func aTruncatedStreamOnlyAdvancesAfterACurrentRefresh() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [gammaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let type = "thread.run_settled"
        try await fake.control("config", ["truncate_once": .string(type)])
        await bridge.startMonitoring()
        try await waitForRequest(fake)
        var row = try #require(try fixtureJSON("thread_list_all")["threads"].array?.first { $0["threadId"].string == waitingThread }?.object)
        row["threadId"] = "new-while-held"
        try await fake.control("thread", .object(row))
        let event = T3Milestone(id: "other", eventID: "other", type: "thread.needs_input", occurredAt: .now,
                                projectID: gammaProject, threadID: waitingThread)
        try await bridge.receive(event, receivedAt: .now)
        try await fake.control("release")
        let key = ShadowBridge.cursorKey(type)
        try #require(try await eventually { try await store.setting(key) == "c.770" })
        #expect(try await store.bridgeThreads().contains { $0.id == "new-while-held" })
        #expect(await bridge.current().threads.contains { $0.id == "new-while-held" })
        await bridge.stop()
    }

    @Test func anOffsetShiftCannotLeaveAHoleEvenWhenTheTotalMatches() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [alphaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let pid = JSONValue.string(alphaProject)
        func page(_ ids: [String], next: JSONValue, total: JSONValue) -> JSONValue {
            let rows: [JSONValue] = ids.map { ["projectId": pid, "threadId": .string($0)] }
            return ["projectId": pid, "total": total, "threads": .array(rows), "nextCursor": next]
        }
        // The first item vanished between pages. The new total matches the wrong combination a, b, d.
        let now = [page(["b", "c"], next: 2, total: 3), page(["d"], next: .null, total: 3)]
        let first = [page(["a", "b"], next: 2, total: 4), page(["d"], next: .null, total: 3)]
        try await fake.control("config", ["thread_pages": .array(first + now + now)])
        try await bridge.refreshAll()
        #expect(await bridge.current().threads.map(\.id).sorted() == ["b", "c", "d"])
        #expect(try await store.bridgeThreads().map(\.id).sorted() == ["b", "c", "d"])
    }

    @Test func eventsOutsideTheRetentionWindowCannotBeReplayedAsNew() async throws {
        let fake = try FakeT3()
        let (bridge, store, _) = try await connectedBridge(scope: [alphaProject], fake: fake)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        try await store.fillBridgeHistoryForTest(project: alphaProject)
        let event = T3Milestone(id: "too-old", eventID: "discarded", type: "thread.run_settled",
                                occurredAt: Date(timeIntervalSince1970: 100), projectID: alphaProject, threadID: nil)
        let key = ShadowBridge.cursorKey(event.type)
        for cursor in ["c.5", "c.6"] { try await bridge.receive(event, receivedAt: .now, cursor: (key, cursor)) }
        #expect(try await store.setting(key) == "c.6")
        #expect(await bridge.current().latencies.isEmpty)
        #expect(await bridge.current().recentEvents.isEmpty)
    }

    @Test func aFailedGrantSwapLeavesThePreviousCredentialUsable() async throws {
        let first = try FakeT3()
        let (bridge, store, secrets) = try await connectedBridge(scope: [gammaProject], fake: first)
        try #require(try await eventually { await bridge.current().link == .live })
        await bridge.stop()
        let previous = try #require(await bridge.current().connection)
        let token = try #require(try secrets.read(previous.credentialAccount))
        try await store.rejectBridgeConnectionForTest()
        let second = try FakeT3()
        try await approveInBrowser(try await bridge.beginSignIn(address: second.base.absoluteString))
        await #expect(throws: (any Error).self) { _ = try await bridge.finishSignIn(timeout: .seconds(10)) }
        #expect(try secrets.read(previous.credentialAccount) == token)
        #expect(try await second.stats()["revoked"].array?.count == 1)
        #expect(await bridge.current().connection == previous)
        await bridge.stop()
        let restored = ShadowBridge(store: store, secrets: secrets)
        await restored.start()
        try #require(try await eventually { await restored.current().link == .live })
        #expect(await restored.current().connection?.mcpURL == previous.mcpURL)
        await restored.disconnect()
        #expect(try secrets.read(previous.credentialAccount) == nil)
    }

    @Test func reusedThreadIDsDoNotShareDetailHistoryBetweenProjects() async throws {
        let store = try Store(url: temporaryDirectory().appendingPathComponent("bridge.sqlite"))
        for project in [alphaProject, gammaProject] {
            let item = T3Milestone(id: project, eventID: "event-" + project, type: "thread.run_settled",
                                   occurredAt: .now, projectID: project, threadID: "reused-id")
            try #require(try await store.recordBridgeEvent(item))
        }
        let history = try await store.bridgeEvents(threadID: "reused-id", projectID: gammaProject)
        #expect(history.map(\.projectID) == [gammaProject])
    }

    @Test func publicLinkMetricsOmitPrivateReconnectReasons() {
        let link = BridgeLink.reconnecting(attempt: 3, retryAt: .now, reason: "fixture-private-path")
        #expect(link.metricName == "reconnecting")
        #expect(!link.metricName.contains("fixture-private-path"))
    }

}

private extension Store {
    func fillBridgeHistoryForTest(project: String) throws {
        try db.run("""
            WITH RECURSIVE history(x) AS (SELECT 1 UNION ALL SELECT x+1 FROM history WHERE x<2000)
            INSERT INTO bridge_events(milestone_id,event_id,type,project_id,occurred_at,received_at,data)
            SELECT 'e'||x,'f'||x,'thread.run_settled',?,1000+x,1000+x,'{}' FROM history
            """, [project])
    }


    func rejectBridgeConnectionForTest() throws {
        try db.execute("""
            CREATE TEMP TRIGGER reject_scope BEFORE INSERT ON settings
            WHEN NEW.key = 'bridge.connection'
            BEGIN SELECT RAISE(ABORT, 'synthetic storage failure'); END;
            """)
    }
}
