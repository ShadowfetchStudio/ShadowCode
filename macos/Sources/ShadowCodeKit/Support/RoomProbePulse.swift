#if SHADOWCODE_ROOM_PROBE
/// Measure the longest main-actor gap from the start of the fill through model readiness.
@MainActor
package final class RoomProbePulse {
    private var lastTick: ContinuousClock.Instant?
    private var longest = Duration.zero

    package init(start: ContinuousClock.Instant) { lastTick = start }

    package func tick(at now: ContinuousClock.Instant) {
        guard let lastTick else { return }
        longest = max(longest, lastTick.duration(to: now))
        self.lastTick = now
    }

    package func finish(at ready: ContinuousClock.Instant) -> Duration {
        tick(at: ready)
        lastTick = nil
        return longest
    }
}
#endif
