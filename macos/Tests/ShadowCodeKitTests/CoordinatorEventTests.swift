import Foundation
import Synchronization
import Testing
@testable import ShadowCodeKit

@Suite(.serialized) struct CoordinatorEventTests {
    private func drain(_ input: AsyncStream<CoordinatorEvent>) async -> [CoordinatorEvent] {
        var values: [CoordinatorEvent] = []
        for await event in input { values.append(event) }
        return values
    }

    /// The interface can be busy drawing a different room when an agent asks.
    /// Do not depend on how quickly the machine happens to drain the stream.
    @Test(.timeLimit(.minutes(1)))
    func aBusyRoomCannotDisplaceAnotherRoomsWaitingApproval() async throws {
        let fixture = try await ScriptedRoom([ScriptedAdapter { session, _ in
            try await session.edit("proposal.txt", to: "Needs approval")
            await session.finish()
        }])
        let c = fixture.coordinator
        do {
            let busy = try await c.createRoom(workspaceID: fixture.workspace.id, title: "Other work",
                                              agentIDs: fixture.agents.map(\.id))
            try await c.setPaused(true, roomID: busy.id)
            let backlog = await c.events()
            let witness = await c.events()
            let first = try #require(try await c.send("Draft", roomID: fixture.room.id).first)
            let pending = try #require(try await c.card(for: first.id))
            let announced = await witness.first { $0 == .approvalsChanged }
            try #require(announced != nil)
            // Subscribe after the request too. New observers must not see events
            // that were already in flight when they joined.
            let latest = await c.events()
            for index in 1...230 {
                _ = try await c.send("Waiting \(index)", roomID: busy.id)
            }
            #expect(try await c.tasks(roomID: busy.id).count == 230)
            #expect(try await c.approvals(pendingOnly: true).map(\.id) == [pending.id])
            // Shutdown finishes existing streams before cancelling the tasks,
            // allowing us to collect only the events emitted while running.
            await c.shutdown()
            let early = await drain(backlog)
            let late = await drain(latest)
            #expect(early.contains(.approvalsChanged))
            #expect(early.contains(.tasksChanged(roomID: fixture.room.id)))
            #expect(early.contains(.messagesChanged(roomID: fixture.room.id)))
            #expect(!late.contains(.approvalsChanged))
            for received in [early, late] {
                #expect(received.filter { $0 == .messagesChanged(roomID: busy.id) }.count == 1)
                #expect(received.filter { $0 == .tasksChanged(roomID: busy.id) }.count == 1)
            }
            #expect(!FileManager.default.fileExists(atPath: fixture.folder.appending(path: "proposal.txt").path))
        } catch {
            await c.shutdown()
            throw error
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func onlyOutstandingSnapshotRequestsCoalesce() async {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        let refresh = CoordinatorEvent.messagesChanged(roomID: "r")
        let other = CoordinatorEvent.messagesChanged(roomID: "s")
        let first = CoordinatorEvent.streaming(roomID: "r", messageID: "m", body: "A")
        let second = CoordinatorEvent.streaming(roomID: "r", messageID: "m", body: "AB")
        let warning = CoordinatorEvent.notSaved("Check disk space.")
        let batch: [CoordinatorEvent] = [.approvalsChanged, refresh, first, other, warning, refresh,
                                         second, .approvalsChanged, warning, refresh]
        for event in batch { #expect(updates.yield(event) == nil) }
        var reader = stream.makeAsyncIterator()
        #expect(await reader.next() == .approvalsChanged)
        // The next approval is a new request, as soon as the first leaves the queue.
        #expect(updates.yield(.approvalsChanged) == nil)
        updates.finish()
        var rest: [CoordinatorEvent] = []
        while let event = await reader.next() { rest.append(event) }
        #expect(rest == [first, other, warning, second, warning, refresh, .approvalsChanged])
    }

    @Test(.timeLimit(.minutes(1)))
    func anotherRoomsProgressCannotKeepMovingARefreshBehindIt() async {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        let messages = CoordinatorEvent.messagesChanged(roomID: "r")
        let tasks = CoordinatorEvent.tasksChanged(roomID: "r")
        var reader = stream.makeAsyncIterator()
        var first: [CoordinatorEvent] = []
        for step in 0...3 {
            let chunk = CoordinatorEvent.streaming(roomID: "s", messageID: "m", body: String(repeating: ".", count: step + 1))
            #expect(updates.yield(chunk) == nil)
            #expect(updates.yield(messages) == nil)
            #expect(updates.yield(tasks) == nil)
            if step > 0, let next = await reader.next() { first.append(next) }
        }
        updates.finish()
        #expect(first == [.streaming(roomID: "s", messageID: "m", body: "."), messages, tasks])
    }

    @Test(.timeLimit(.minutes(1)))
    func planSnapshotsInOneRoomCannotDisplaceAnotherRoomsInvalidations() async {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        let messages = CoordinatorEvent.messagesChanged(roomID: "r")
        let tasks = CoordinatorEvent.tasksChanged(roomID: "r")
        func plan(_ agent: String, _ number: Int) -> CoordinatorEvent {
            .plan(roomID: "s", agentID: agent,
                  steps: [PlanStep(id: number, text: "Step \(number)", status: "in_progress")])
        }
        for event in [messages, tasks, .approvalsChanged, plan("second", 5)] { updates.yield(event) }
        var lost = 0
        for index in 1...300 {
            if updates.yield(plan("first", index)) != nil { lost += 1 }
            if updates.yield(.tasksChanged(roomID: "s")) != nil { lost += 1 }
        }
        updates.finish()
        let received = await drain(stream)
        #expect(lost == 0)
        #expect(received.starts(with: [messages, tasks, .approvalsChanged, plan("second", 5)]))
        #expect(received.contains(plan("first", 300)))
    }

    @Test(.timeLimit(.minutes(1)))
    func aLateWriterCannotReorderAFinishedStream() async {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        let refresh = CoordinatorEvent.messagesChanged(roomID: "r")
        let body = CoordinatorEvent.streaming(roomID: "r", messageID: "m", body: "A")
        updates.yield(refresh)
        updates.yield(body)
        updates.finish()
        updates.yield(refresh)
        updates.yield(.approvalsChanged)
        #expect(await drain(stream) == [refresh, body])
    }

    @Test(.timeLimit(.minutes(1)))
    func aLongReplyUnderPressureRetainsTheLatestTextOfEachMessage() async throws {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        let refresh = CoordinatorEvent.messagesChanged(roomID: "r")
        let first = CoordinatorEvent.streaming(roomID: "r", messageID: "m1", body: "Hello")
        updates.yield(first)
        updates.yield(refresh)
        var losses = 0
        for step in 1...400 {
            let body = String(repeating: ".", count: step)
            if updates.yield(.streaming(roomID: "r", messageID: "m2", body: body)) != nil { losses += 1 }
        }
        if updates.yield(refresh) != nil { losses += 1 }
        updates.finish()
        let received = await drain(stream)
        #expect(losses == 0)
        #expect(received.count <= 256)
        #expect(received.first == first)
        #expect(received.last == refresh)
        let lengths: [Int] = received.compactMap {
            if case .streaming(_, "m2", let body) = $0 { return body.count }
            return nil
        }
        #expect(lengths == lengths.sorted())
        #expect(lengths.last == 400)
    }

    @Test(.timeLimit(.minutes(1)))
    func modelProgressCannotHideRoomStateOrTheLatestDownload() async {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        let room: CoordinatorEvent = .roomsChanged
        let request: CoordinatorEvent = .approvalsChanged
        updates.yield(room)
        updates.yield(request)
        let other: CoordinatorEvent = .download(.init(modelID: "B", phase: .installed, received: 5, total: 5))
        updates.yield(other)
        var lost = 0
        for i in 1...300 {
            let events: [CoordinatorEvent] = [
                .modelQueue(.init(loadingModelID: String(i))), .modelStatus(.loading(modelID: String(i))),
                .download(.init(modelID: "A", phase: .downloading, received: Int64(i), total: 300))
            ]
            for event in events where updates.yield(event) != nil { lost += 1 }
        }
        updates.finish()
        let received = await drain(stream)
        #expect(lost == 0)
        #expect(received.starts(with: [room, request, other]))
        #expect(received.contains(.modelQueue(.init(loadingModelID: "300"))))
        #expect(received.contains(.modelStatus(.loading(modelID: "300"))))
        #expect(received.contains(.download(.init(modelID: "A", phase: .downloading, received: 300, total: 300))))
    }

    @Test(.timeLimit(.minutes(1)))
    func manyDifferentRoomsCannotDisplaceGlobalInvalidations() async {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        let global: [CoordinatorEvent] = [.activity, .roomsChanged, .agentsChanged, .workspacesChanged,
                                          .sessionsChanged, .modelsChanged, .approvalsChanged]
        for event in global { updates.yield(event) }
        for i in 0..<300 { updates.yield(.tasksChanged(roomID: String(i))) }
        updates.finish()
        let received = await drain(stream)
        #expect(received.starts(with: global))
        #expect(received.last == .roomSnapshotsChanged)
    }

    @Test(.timeLimit(.minutes(1)))
    func anotherOverflowWhileDrainingReconcilesAfterTheLastBody() async throws {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        for index in 0...256 { updates.yield(.tasksChanged(roomID: String(index))) }
        var reader = stream.makeAsyncIterator()
        _ = try #require(await reader.next())
        let body = CoordinatorEvent.streaming(roomID: "s", messageID: "m", body: "Still working")
        #expect(updates.yield(body) != nil)
        updates.finish()
        var rest: [CoordinatorEvent] = []
        while let event = await reader.next() { rest.append(event) }
        #expect(rest.suffix(3) == [.roomSnapshotsChanged, body, .roomSnapshotsChanged])
    }

    @Test(.timeLimit(.minutes(1)))
    func overflowReportsTheExactLossAndPreservesNotices() async {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        let notices: [CoordinatorEvent] = [.approvalsChanged, .recovered(.init(uncleanExit: true)), .notSaved("Retrying")]
        for event in notices { #expect(updates.yield(event) == nil) }
        let progress = (0..<300).map { CoordinatorEvent.tasksChanged(roomID: String($0)) }
        let remaining = 256 - notices.count
        let evicted = progress.compactMap { updates.yield($0) }
        #expect(evicted == Array(progress.dropLast(remaining)))
        updates.finish()
        let received = await drain(stream)
        #expect(received == notices + progress.suffix(remaining) + [.roomSnapshotsChanged])
    }

    @Test(.timeLimit(.minutes(1)))
    func aDeferredChangeMakesProgressThroughContinuousWarnings() async throws {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        for n in 0..<256 { updates.yield(.notSaved(String(n))) }
        #expect(updates.yield(.agentsChanged) == .agentsChanged)
        var reader = stream.makeAsyncIterator()
        for n in 0..<256 {
            let event = try #require(await reader.next())
            #expect(event == .notSaved(String(n)))
            updates.yield(.notSaved("new-\(n)"))
        }
        #expect(await reader.next() == .agentsChanged)
        updates.finish()
        var count = 0
        while let event = await reader.next() {
            #expect(event == .notSaved("new-\(count)"))
            count += 1
        }
        #expect(count == 256)
    }

    @Test(.timeLimit(.minutes(1)))
    func warningFloodCannotEraseGlobalInvalidations() async {
        let global: [CoordinatorEvent] = [.agentsChanged, .workspacesChanged, .roomsChanged,
                                          .sessionsChanged, .modelsChanged, .activity,
                                          .modelQueue(.init(loadingModelID: "A")),
                                          .modelStatus(.loading(modelID: "A"))]
        for change in global {
            let (stream, updates) = CoordinatorUpdates.makeStream {}
            let warnings = (0..<255).map { CoordinatorEvent.notSaved(String($0)) }
            updates.yield(change)
            for warning in warnings { updates.yield(warning) }
            // This is a real eviction, even if the observer later recovers.
            #expect(updates.yield(.approvalsChanged) == change)
            updates.finish()
            let received = await drain(stream)
            #expect(received.prefix(255).elementsEqual(warnings))
            #expect(received.suffix(2) == [.approvalsChanged, change], "repair \(change)")
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func blockedObserverReceivesOnlyTheNewestGlobalSnapshots() async {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        let warnings = (0..<256).map { CoordinatorEvent.notSaved(String($0)) }
        for warning in warnings { updates.yield(warning) }
        for n in 1...400 {
            updates.yield(.workspacesChanged)
            updates.yield(.modelStatus(.loading(modelID: String(n))))
            updates.yield(.modelQueue(.init(loadingModelID: String(n))))
            updates.yield(.agentsChanged)
        }
        var reader = stream.makeAsyncIterator()
        #expect(await reader.next() == warnings.first)
        updates.yield(.agentsChanged)
        updates.yield(.modelStatus(.loading(modelID: "newest")))
        updates.finish()
        var rest: [CoordinatorEvent] = []
        while let event = await reader.next() { rest.append(event) }
        #expect(rest.prefix(255).elementsEqual(warnings.dropFirst()))
        #expect(rest.count == 259)
        #expect(rest.suffix(4) == [.workspacesChanged, .modelStatus(.loading(modelID: "newest")),
                                   .modelQueue(.init(loadingModelID: "400")), .agentsChanged])
    }

    @Test(.timeLimit(.minutes(1)))
    func hundredsOfLostMemoryNoticesNeedOneVisibleProjectRead() async {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        let warnings = (0..<256).map { CoordinatorEvent.notSaved(String($0)) }
        for warning in warnings { updates.yield(warning) }
        let notices = (0..<500).map { CoordinatorEvent.memoryChanged(workspaceID: "project-\($0)") }
        #expect(notices.compactMap { updates.yield($0) }.count == notices.count)
        updates.finish()
        let received = await drain(stream)
        #expect(received.prefix(256).elementsEqual(warnings))
        #expect(received.count == 257 && received.last == .memorySnapshotChanged)
    }

    @Test(.timeLimit(.minutes(1)))
    func progressCannotEvictSaveWarnings() async {
        let (stream, updates) = CoordinatorUpdates.makeStream {}
        let warnings = (0..<256).map { CoordinatorEvent.notSaved(String($0)) }
        for warning in warnings { #expect(updates.yield(warning) == nil) }
        #expect(updates.yield(.activity) == .activity)
        #expect(updates.yield(.approvalsChanged) == warnings.first)
        updates.finish()
        // The deferred activity refresh follows every original retained entry.
        #expect(await drain(stream) == Array(warnings.dropFirst()) + [.approvalsChanged, .activity])
    }

    @Test(.timeLimit(.minutes(1)))
    func cancellingAnIdleReaderUnregistersOnce() async throws {
        let calls = Mutex(0)
        let (stream, updates) = CoordinatorUpdates.makeStream { calls.withLock { $0 += 1 } }
        let started = AsyncStream<Void>.makeStream()
        let reader = Task {
            for await event in stream {
                #expect(event == .activity)
                started.continuation.yield()
            }
        }
        updates.yield(.activity)
        var start = started.stream.makeAsyncIterator()
        _ = await start.next()
        reader.cancel()
        await reader.value
        #expect(calls.withLock { $0 } == 1)
        updates.finish()
        #expect(calls.withLock { $0 } == 1)
    }

    @Test func droppingAnUnreadStreamUnregistersEvenWhenTheWriterIsKept() {
        let calls = Mutex(0)
        func subscribe() -> CoordinatorUpdates {
            CoordinatorUpdates.makeStream { calls.withLock { $0 += 1 } }.updates
        }
        let updates = subscribe()
        #expect(calls.withLock { $0 } == 1)
        updates.finish()
        #expect(calls.withLock { $0 } == 1)
    }
}
