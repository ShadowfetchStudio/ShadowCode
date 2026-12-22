import Foundation
import IOKit.pwr_mgt
import Synchronization
import Testing
@testable import ShadowCodeKit

/// SC-017: work goes on overnight, and the time a Mac sleeps isn't counted as work.
@Suite(.serialized, .timeLimit(.minutes(1))) struct CoordinatorSleepTests {
    /// Moves only when told to, like a clock that stands still while the Mac sleeps.
    final class ManualClock: Clock, Sendable {
        struct Instant: InstantProtocol {
            var offset: Duration
            func advanced(by duration: Duration) -> Instant { Instant(offset: offset + duration) }
            func duration(to other: Instant) -> Duration { other.offset - offset }
            static func < (a: Instant, b: Instant) -> Bool { a.offset < b.offset }
        }
        private let time = Mutex(Duration.zero)
        var now: Instant { Instant(offset: time.withLock { $0 }) }
        var minimumResolution: Duration { .milliseconds(1) }
        func advance(by duration: Duration) { time.withLock { $0 += duration } }
        func sleep(until deadline: Instant, tolerance: Duration?) async throws {
            while now < deadline { try await Task.sleep(for: .milliseconds(2)) }
        }
    }

    @Test func aSchedulerFollowsTheClockItIsGiven() async throws {
        let clock = ManualClock()
        let scheduler = ClockScheduler(clock: clock)
        let done = Mutex(false)
        let wait = Task { try await scheduler.sleep(until: clock.now.advanced(by: .seconds(900))); done.withLock { $0 = true } }
        try #require(try await eventually { await scheduler.count == 1 })
        clock.advance(by: .seconds(899))
        try await Task.sleep(for: .milliseconds(60))
        #expect(!done.withLock { $0 })
        clock.advance(by: .seconds(1))
        try await wait.value
        #expect(done.withLock { $0 })
    }

    @Test func aTaskOutlivesASleepLongerThanItsTimeLimit() async throws {
        let working = ManualClock()
        let scheduler = ClockScheduler(clock: working)
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in await session.untilCancelled(); await session.finish("cancelled") }])
        let c = room.coordinator
        await c.setWaitForWorkLimit { try await scheduler.sleep(until: working.now.advanced(by: $0)) }
        // One second of elapsed time passes, but no working time.
        let task = try await room.send("Work", budget: Budget(maxTurns: 50, maxTokens: 1_000_000, deadlineSeconds: 1))
        try #require(try await eventually { await scheduler.count == 1 })
        try await Task.sleep(for: .milliseconds(1_300))
        #expect(try await c.store.task(task.id)?.state == .running)
        working.advance(by: .seconds(1))
        let ended = try #require(try await c.ended(task.id))
        #expect(ended.state == .failed && ended.failureReason == "Stopped at the time limit of 1 second.")
        await c.shutdown()
    }

    /// The system's own list of what keeps this Mac awake, for this process and task.
    private func holds(_ taskID: String) -> Int {
        var all: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&all) == kIOReturnSuccess, let map = all?.takeRetainedValue() as? [Int: [[String: Any]]] else { return -1 }
        return (map[Int(getpid())] ?? []).filter {
            ($0[kIOPMAssertionNameKey] as? String) == WakeHold.reason(taskID: taskID)
        }.count
    }

    @Test(arguments: ["finish", "fail", "stop", "limit", "quit"])
    func theMacIsKeptAwakeExactlyWhileATaskRuns(ending: String) async throws {
        let gate = AsyncStream<Void>.makeStream()
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in
            switch ending {
            case "finish": for await _ in gate.stream { break }; await session.finish()
            case "fail": for await _ in gate.stream { break }; throw ShadowError.processFailed("The agent stopped unexpectedly.")
            default: await session.untilCancelled(); await session.finish("cancelled")
            }
        }])
        let c = room.coordinator
        let task = try await room.send("Work", budget: Budget(maxTurns: 50, maxTokens: 1_000_000, deadlineSeconds: ending == "limit" ? 1 : 600))
        #expect(try await eventually { holds(task.id) == 1 })
        switch ending {
        case "stop": try await c.stop(taskID: task.id)
        case "quit": await c.shutdown()
        default: gate.continuation.yield()
        }
        #expect(try await c.ended(task.id) != nil)
        #expect(try await eventually { holds(task.id) == 0 })
        if ending != "quit" { await c.shutdown() }
    }
}
