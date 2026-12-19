import Foundation

/// Share the earliest wake-up across a coordinator's budget and idle timers.
/// On macOS a cancelled long sleep can keep its scheduling storage until
/// the original deadline. A completed turn should free its own wait now.
actor DeadlineScheduler {
    typealias Instant = ContinuousClock.Instant

    private struct Wait {
        let deadline: Instant
        let continuation: CheckedContinuation<Void, Never>
    }

    private var waits: [UUID: Wait] = [:]
    private var alarm: Task<Void, Never>?
    private(set) var nextWake: Instant?
    var count: Int { waits.count }

    deinit { alarm?.cancel() }

    func sleep(until deadline: Instant) async throws {
        try Task.checkCancellation()
        guard deadline > .now else { return }
        let id = UUID()
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled else { continuation.resume(); return }
                waits[id] = Wait(deadline: deadline, continuation: continuation)
                if let nextWake, nextWake <= deadline { return }
                arm(deadline)
            }
        } onCancel: {
            Task { await self.finish(id) }
        }
        try Task.checkCancellation()
    }

    private func finish(_ id: UUID) {
        // Keep the alarm even if this was the last client. A subsequent turn
        // can reuse it. Only the instant and a weak reference survive.
        waits.removeValue(forKey: id)?.continuation.resume()
    }

    private func arm(_ deadline: Instant) {
        alarm?.cancel()
        nextWake = deadline
        alarm = Task { [weak self] in
            do { try await Task.sleep(until: deadline, clock: .continuous) }
            catch { return }
            await self?.fire(at: deadline)
        }
    }

    private func fire(at deadline: Instant) {
        guard nextWake == deadline else { return }
        alarm = nil
        nextWake = nil
        let now = Instant.now
        for (id, wait) in waits where wait.deadline <= now { finish(id) }
        if let next = waits.values.lazy.map(\.deadline).min() { arm(next) }
    }
}
