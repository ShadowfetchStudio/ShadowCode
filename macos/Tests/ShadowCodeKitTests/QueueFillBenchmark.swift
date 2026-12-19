import Foundation
import Testing
@testable import ShadowCodeKit

/// Opt-in: `SHADOWCODE_BENCH=1 swift test --filter QueueFillBenchmark`. Times sending
/// SHADOWCODE_QUEUE_SIZES messages (default 30,230,500) to a room whose agent waits on an
/// approval, the same fill the packaged room probe measures, while a reader refreshes the
/// task list and transcript the way the app's coalesced listener does (16 ms, doubling to 80).
/// Set SHADOWCODE_QUEUE_HISTORY to seed up to 50,000 existing messages before timing.
/// Wall times are diagnostic. Queue order, admission and visibility are correctness gates.
@Suite(.serialized) struct QueueFillBenchmark {
    static let enabled = ProcessInfo.processInfo.environment["SHADOWCODE_BENCH"] == "1"

    @Test(.enabled(if: enabled)) func fillBehindAnApproval() async throws {
        let environment = ProcessInfo.processInfo.environment
        let sizes = (environment["SHADOWCODE_QUEUE_SIZES"] ?? "30,230,500").split(separator: ",").compactMap { Int($0) }
        let rounds = Int(environment["SHADOWCODE_BENCH_ROUNDS"] ?? "") ?? 3
        let history = Int(environment["SHADOWCODE_QUEUE_HISTORY"] ?? "") ?? 0
        try #require((0...50_000).contains(history) && rounds > 0 && !sizes.isEmpty && sizes.allSatisfy { $0 > 0 })
        for round in 1...rounds {
            for size in sizes {
                let setup = try await CoordinatorTests().make()
                let c = setup.coordinator
                do {
                    try await measure(setup, size: size, history: history, round: round,
                                      readerOn: environment["SHADOWCODE_QUEUE_READER"] != "0")
                } catch {
                    await c.shutdown()
                    throw error
                }
                await c.shutdown()
            }
        }
    }

    private func measure(_ setup: CoordinatorTests.Setup, size: Int, history: Int, round: Int, readerOn: Bool) async throws {
        let c = setup.coordinator
        if history > 0 {
            try await c.store.seedQueueHistory(history, room: setup.room)
        }
        let gate = try #require(try await c.send("EDIT note.txt", roomID: setup.room.id).first)
        #expect(try await eventually { try await c.tasks(roomID: setup.room.id).first { $0.id == gate.id }?.state == .awaitingApproval })
        let reader = Reader(coordinator: c, roomID: setup.room.id)
        let events = readerOn ? await c.events() : nil
        let listening = Task { if let events { try await reader.listen(events) } }
        defer { listening.cancel() }
        try await Task.sleep(for: .milliseconds(50))
        let start = ContinuousClock.now
        var samples: [Duration] = []
        var slowAt: [Int] = []
        var sent: [String] = []
        samples.reserveCapacity(size)
        sent.reserveCapacity(size)
        for i in 1...size {
            let one = ContinuousClock.now
            let result = try await c.send("Waiting \(i)", roomID: setup.room.id)
            let took = one.duration(to: .now)
            samples.append(took)
            if let task = result.first { sent.append(task.id) }
            if took > .milliseconds(50) { slowAt.append(i) }
        }
        let elapsed = start.duration(to: .now)
        listening.cancel()
        try await listening.value
        let reloads = await reader.reloads
        samples.sort()
        let slowest = samples[size - 1]
        let p99 = samples[(size * 99 - 1) / 100] / .milliseconds(1)
        let tasks = try await c.tasks(roomID: setup.room.id)
        #expect(tasks.count == size + 1)
        #expect(tasks.filter { $0.state == .queued && $0.dispatchedAt == nil }.count == size)
        let order = try await c.store.queuedForBenchmark(setup.room.id)
        #expect(order == sent)
        let last = try await c.messages(roomID: setup.room.id).last
        #expect(last?.taskID == sent.last)
        print("QUEUE-FILL round=\(round) size=\(size) ms=\(String(format: "%.1f", Double(elapsed / .microseconds(1)) / 1000)) reloads=\(reloads) slowestMs=\(slowest / .milliseconds(1)) over50ms=\(slowAt.count) at=\(slowAt) p99Ms=\(p99) history=\(history)")
    }

    /// The app's refresh: the first change at once, then at most every 16 → 80 ms.
    actor Reader {
        let coordinator: Coordinator
        let roomID: String
        var reloads = 0
        init(coordinator: Coordinator, roomID: String) { self.coordinator = coordinator; self.roomID = roomID }

        func listen(_ events: AsyncStream<CoordinatorEvent>) async throws {
            var pending = false
            var interval = 16
            var next = ContinuousClock.now
            for await event in events {
                guard !Task.isCancelled else { return }
                switch event {
                case .messagesChanged, .tasksChanged: pending = true
                default: continue
                }
                guard pending, ContinuousClock.now >= next else { continue }
                pending = false
                _ = try await coordinator.tasks()
                _ = try await coordinator.tasks(roomID: roomID)
                _ = try await coordinator.messages(roomID: roomID)
                reloads += 1
                next = ContinuousClock.now + .milliseconds(interval)
                interval = min(80, interval * 2)
            }
        }
    }
}

private extension Store {
    func seedQueueHistory(_ count: Int, room: Room) throws {
        try db.transaction {
            for index in 1...count {
                try insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .room(room.id),
                                   correlationID: "prior", createdAt: Date(timeIntervalSince1970: Double(index)), body: "Earlier \(index)"))
            }
        }
    }

    func queuedForBenchmark(_ roomID: String) throws -> [String] {
        try db.query("SELECT id FROM tasks WHERE room_id = ? AND state = 'queued' ORDER BY rowid", [roomID])
            .compactMap { $0.string("id") }
    }
}
