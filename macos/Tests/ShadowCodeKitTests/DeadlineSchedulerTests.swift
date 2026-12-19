import Foundation
import Testing
@testable import ShadowCodeKit

@Suite(.serialized, .timeLimit(.minutes(1))) struct DeadlineSchedulerTests {
    @Test func completedTurnsDropTheirWaitsAndReuseOneWakeUp() async throws {
        let scheduler = DeadlineScheduler()
        let first = ContinuousClock.now + .seconds(600)
        for index in 0..<3 {
            let deadline = first + .seconds(index)
            let batch = (0..<128).map { _ in Task { try await scheduler.sleep(until: deadline) } }
            defer { for wait in batch { wait.cancel() } }
            try #require(try await eventually { await scheduler.count == batch.count })
            #expect(await scheduler.nextWake == first)
            for wait in batch { wait.cancel() }
            for wait in batch {
                do { try await wait.value; Issue.record("Cancelled wait fired") }
                catch is CancellationError {}
            }
            #expect(await scheduler.count == 0)
        }
    }

    @Test func urgentDeadlinePreemptsThenRearmsTheIdleTimer() async throws {
        let scheduler = DeadlineScheduler()
        let late = ContinuousClock.now + .seconds(600)
        let waiting = Task { try await scheduler.sleep(until: late) }
        defer { waiting.cancel() }
        try #require(try await eventually { await scheduler.nextWake == late })
        let early = ContinuousClock.now + .milliseconds(40)
        try await scheduler.sleep(until: early)
        #expect(ContinuousClock.now >= early)
        #expect(await scheduler.count == 1)
        #expect(await scheduler.nextWake == late)
        waiting.cancel()
        await #expect(throws: CancellationError.self) { try await waiting.value }
        #expect(await scheduler.count == 0)
    }

    @Test func cancellationAndExpiryCompleteEachWaitExactlyOnce() async throws {
        let scheduler = DeadlineScheduler()
        let deadline = ContinuousClock.now + .milliseconds(60)
        let pending = (0..<256).map { _ in
            Task {
                try await scheduler.sleep(until: deadline)
                return ContinuousClock.now
            }
        }
        for i in stride(from: 0, to: pending.count, by: 4) { pending[i].cancel() }
        try await Task.sleep(until: deadline, clock: .continuous)
        for i in stride(from: 2, to: pending.count, by: 4) { pending[i].cancel() }
        for (i, wait) in pending.enumerated() {
            do { #expect(try await wait.value >= deadline) }
            catch is CancellationError { #expect(i.isMultiple(of: 2)) }
        }
        try await scheduler.sleep(until: deadline)
        #expect(await scheduler.count == 0)
        #expect(await scheduler.nextWake == nil)
    }

    @Test func idleAlarmDoesNotRetainTheScheduler() async throws {
        weak var probe: DeadlineScheduler?
        do {
            let scheduler = DeadlineScheduler()
            probe = scheduler
            let wait = Task { try await scheduler.sleep(until: .now + .seconds(900)) }
            defer { wait.cancel() }
            try #require(try await eventually { await scheduler.count == 1 })
            wait.cancel()
            await #expect(throws: CancellationError.self) { try await wait.value }
        }
        #expect(try await eventually { probe == nil })
    }
}
