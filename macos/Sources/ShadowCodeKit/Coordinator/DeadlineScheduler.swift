import Foundation

/// Share the earliest wake-up across a coordinator's budget and idle timers.
/// On macOS a cancelled long sleep can keep its scheduling storage until
/// the original deadline. A completed turn should free its own wait now.
/// The clock decides what counts: `ContinuousClock` goes on while the Mac sleeps,
/// `SuspendingClock` stops with it.
actor ClockScheduler<C: Clock> where C.Duration == Duration {
    typealias Instant = C.Instant

    nonisolated let clock: C

    private struct Wait {
        let deadline: Instant
        let continuation: CheckedContinuation<Void, Never>
    }

    private var waits: [UUID: Wait] = [:]
    private var alarm: Task<Void, Never>?
    private(set) var nextWake: Instant?
    var count: Int { waits.count }

    init(clock: C) { self.clock = clock }

    deinit { alarm?.cancel() }

    func sleep(until deadline: Instant) async throws {
        try Task.checkCancellation()
        guard deadline > clock.now else { return }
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
        alarm = Task { [weak self, clock] in
            do { try await clock.sleep(until: deadline, tolerance: nil) }
            catch { return }
            await self?.fire(at: deadline)
        }
    }

    private func fire(at deadline: Instant) {
        guard nextWake == deadline else { return }
        alarm = nil
        nextWake = nil
        let now = clock.now
        for (id, wait) in waits where wait.deadline <= now { finish(id) }
        if let next = waits.values.lazy.map(\.deadline).min() { arm(next) }
    }
}

typealias DeadlineScheduler = ClockScheduler<ContinuousClock>

extension ClockScheduler where C == ContinuousClock {
    init() { self.init(clock: ContinuousClock()) }
}

/// Keeps the Mac from going to sleep on its own while an agent works. The person can still put
/// it to sleep. `end` must be called once.
struct WakeHold {
    private let token: any NSObjectProtocol

    init(taskID: String) {
        token = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: Self.reason(taskID: taskID))
    }

    func end() { ProcessInfo.processInfo.endActivity(token) }

    /// Shown by `pmset -g assertions`, so it names no room or project.
    static func reason(taskID: String) -> String { "ShadowCode agent task \(taskID)" }
}
