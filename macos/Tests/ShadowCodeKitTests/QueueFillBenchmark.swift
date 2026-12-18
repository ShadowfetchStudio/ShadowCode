import Foundation
import Testing
@testable import ShadowCodeKit

/// Opt-in: `SHADOWCODE_BENCH=1 swift test --filter QueueFillBenchmark`. Times sending
/// SHADOWCODE_QUEUE_SIZES messages (default 30,230,500) to a room whose agent waits on an
/// approval, the same fill the packaged room probe measures, while a reader refreshes the
/// task list and transcript the way the app's coalesced listener does (16 ms, doubling to 80).
/// Prints one QUEUE-FILL line per round. Every message must stay queued behind the approval.
@Suite(.serialized) struct QueueFillBenchmark {
    static let enabled = ProcessInfo.processInfo.environment["SHADOWCODE_BENCH"] == "1"

    @Test(.enabled(if: enabled)) func fillBehindAnApproval() async throws {
        let environment = ProcessInfo.processInfo.environment
        let sizes = (environment["SHADOWCODE_QUEUE_SIZES"] ?? "30,230,500").split(separator: ",").compactMap { Int($0) }
        let rounds = Int(environment["SHADOWCODE_BENCH_ROUNDS"] ?? "") ?? 3
        for round in 1...rounds {
            for size in sizes {
                let setup = try await CoordinatorTests().make()
                let c = setup.coordinator
                let gate = try #require(try await c.send("EDIT note.txt", roomID: setup.room.id).first)
                #expect(try await eventually { try await c.tasks(roomID: setup.room.id).first { $0.id == gate.id }?.state == .awaitingApproval })
                let reader = Reader(coordinator: c, roomID: setup.room.id)
                let readerOn = environment["SHADOWCODE_QUEUE_READER"] != "0"
                let listening = Task { if readerOn { await reader.listen() } }
                try await Task.sleep(for: .milliseconds(50))
                let start = ContinuousClock.now
                var slowest = Duration.zero, slow = 0, slowAt: [Int] = []
                for i in 1...size {
                    let one = ContinuousClock.now
                    _ = try await c.send("Waiting \(i)", roomID: setup.room.id)
                    let took = one.duration(to: .now)
                    slowest = max(slowest, took)
                    if took > .milliseconds(50) { slow += 1; slowAt.append(i) }
                }
                let elapsed = start.duration(to: .now)
                listening.cancel()
                let reloads = await reader.reloads
                let tasks = try await c.tasks(roomID: setup.room.id)
                #expect(tasks.count == size + 1)
                #expect(tasks.filter { $0.state == .queued && $0.dispatchedAt == nil }.count == size)
                print("QUEUE-FILL round=\(round) size=\(size) ms=\(String(format: "%.1f", Double(elapsed / .microseconds(1)) / 1000)) reloads=\(reloads) slowestMs=\(slowest / .milliseconds(1)) over50ms=\(slow) at=\(slowAt)")
                await c.shutdown()
            }
        }
    }

    /// The app's refresh: the first change at once, then at most every 16 → 80 ms.
    actor Reader {
        let coordinator: Coordinator
        let roomID: String
        var reloads = 0
        init(coordinator: Coordinator, roomID: String) { self.coordinator = coordinator; self.roomID = roomID }

        func listen() async {
            var pending = false
            var interval = 16
            var next = ContinuousClock.now
            for await event in await coordinator.events() {
                guard !Task.isCancelled else { return }
                switch event {
                case .messagesChanged, .tasksChanged: pending = true
                default: continue
                }
                guard pending, ContinuousClock.now >= next else { continue }
                pending = false
                _ = try? await coordinator.tasks()
                _ = try? await coordinator.tasks(roomID: roomID)
                _ = try? await coordinator.messages(roomID: roomID)
                reloads += 1
                next = ContinuousClock.now + .milliseconds(interval)
                interval = min(80, interval * 2)
            }
        }
    }
}
