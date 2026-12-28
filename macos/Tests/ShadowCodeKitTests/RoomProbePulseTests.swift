#if SHADOWCODE_ROOM_PROBE
import Testing
import ShadowCodeKit

@MainActor
struct RoomProbePulseTests {
    @Test func readinessIncludesBothPartialIntervals() {
        let start = ContinuousClock.now
        let short = RoomProbePulse(start: start)
        #expect(short.finish(at: start + .microseconds(999)) == .microseconds(999))

        let first = RoomProbePulse(start: start)
        first.tick(at: start + .milliseconds(40))
        #expect(first.finish(at: start + .milliseconds(50)) == .milliseconds(40))

        let last = RoomProbePulse(start: start)
        last.tick(at: start + .milliseconds(16))
        #expect(last.finish(at: start + .microseconds(53_500)) == .microseconds(37_500))
    }

    @Test func queuedWakeDuringStreamShutdownCannotChangeTheGap() async {
        let start = ContinuousClock.now
        let ticks = RoomProbePulse(start: start)
        ticks.tick(at: start + .milliseconds(16))
        ticks.tick(at: start + .milliseconds(38))
        ticks.tick(at: start + .milliseconds(55))

        // No suspension before finish. Even an uncancelled wake must be harmless.
        let wake = Task { @MainActor in
            ticks.tick(at: start + .milliseconds(82)) // 27 ms would fit the window but be wrong.
            return ticks.finish(at: start + .milliseconds(300))
        }
        let gap = ticks.finish(at: start + .milliseconds(70))
        let afterShutdown = await wake.value
        #expect(gap == .milliseconds(22))
        #expect(afterShutdown == gap)
    }
}
#endif
