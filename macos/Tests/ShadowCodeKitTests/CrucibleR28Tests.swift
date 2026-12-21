import Foundation
import os
import Testing
@testable import ShadowCodeKit

@Suite struct CrucibleR28Tests {
    @Test func lateToolResultStaysWithTheOriginalTurn() async throws {
        let folder = temporaryDirectory()
        let spec = LaunchSpec(executable: Fixtures.fakeAgent, environment: LaunchSpec.baseEnvironment(home: NSHomeDirectory()),
                              workingDirectory: folder, grace: 1)
        let inner = try await ACPSession.start(spec: spec, workingDirectory: folder, stderrLog: nil, knownSecrets: [])
        // Pause the approved fetch before any I/O. Deny it only once the next turn is running.
        let started = OSAllocatedUnfairLock(initialState: false)
        let gate = DispatchSemaphore(value: 0)
        let fetcher = WebFetcher { _, _ in
            started.withLock { $0 = true }
            if gate.wait(timeout: .now() + 10) == .timedOut { Issue.record("The next turn never started") }
            return false
        }
        let session = ActionSession(inner: inner, token: "fixture", toolbox: ActionToolbox(fetcher: fetcher),
                                    context: .init(roomID: "r", documents: folder), broker: ActionBroker())
        do {
            var first = await session.prompt("HANG").makeAsyncIterator()
            _ = try #require(await first.next())
            let call = Task { await session.call(tool: "web_fetch", arguments: ["url": "http://127.0.0.1/"]) }
            defer { call.cancel(); gate.signal() }
            try #require(try await eventually { await !session.pendingAskIDs.isEmpty })
            let id = try #require(await session.pendingAskIDs.first)
            await session.answer(permission: id, optionID: "allow_once")
            try #require(try await eventually(.seconds(5)) { started.withLock { $0 } })
            await session.cancel()
            while try await first.next() != nil {}
            var second = await session.prompt("HANG").makeAsyncIterator()
            _ = try #require(await second.next())
            gate.signal()
            #expect(await call.value.isError)
            await session.cancel()
            while let event = try await second.next() {
                if case .toolUpdate(let updateID, _, _) = event {
                    #expect(updateID != id, "The cancelled turn leaked its late tool result into the next turn")
                }
            }
        } catch {
            await session.close()
            throw error
        }
        await session.close()
    }
}
