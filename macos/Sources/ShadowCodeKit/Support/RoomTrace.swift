#if SHADOWCODE_ROOM_PROBE
import Darwin
import Foundation
import Synchronization

/// Compiled only into the explicitly requested test probe. Nothing is written
/// until the passive display check ends, and no IDs, message text or paths
/// are collected. Ordinal zero denotes the rest of the window's activity.
public enum RoomTrace {
    public static let enabled = ProcessInfo.processInfo.environment["SHADOWCODE_PROBE_TRACE"] == "1"
    @TaskLocal public static var ordinal = 0

    public struct Event: Codable, Sendable {
        let name: String
        let send: Int
        let ns: Int64
        let cpuNS: UInt64
        let thread: UInt32
        let main: Bool
        let count: Int
    }
    private struct Trace: Sendable {
        var origin: ContinuousClock.Instant?
        var events: [Event] = []
        var overflow = false
    }
    private static let buffer = Mutex(Trace())
    private static let capacity = 32_768
    // One process per measured fill. The counter also applies to untraced
    // qualification runs. A successful eventual refresh cannot erase a loss.
    private static let losses = Mutex(0)
    public static var observerDrops: Int { losses.withLock { $0 } }

    static func dropped(_ event: CoordinatorEvent) {
        losses.withLock { $0 += 1 }
        guard enabled else { return }
        switch event {
        case .approvalsChanged: mark("drop.approval")
        case .messagesChanged: mark("drop.messages")
        case .tasksChanged: mark("drop.tasks")
        case .streaming: mark("drop.streaming")
        default: mark("drop.other")
        }
    }

    public static func begin() {
        guard enabled else { return }
        buffer.withLock {
            $0.events.reserveCapacity(capacity)
            $0.origin = .now
        }
    }

    public static func mark(_ name: String, send: Int? = nil, at: ContinuousClock.Instant? = nil, count: Int = 0) {
        guard enabled else { return }
        let instant = at ?? .now
        let cpu = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        let index = send ?? ordinal
        buffer.withLock { trace in
            guard let origin = trace.origin else { return }
            guard trace.events.count < capacity else { trace.overflow = true; return }
            trace.events.append(Event(name: name, send: index,
                                      ns: Int64((origin.duration(to: instant) / .nanoseconds(1)).rounded()),
                                      cpuNS: cpu, thread: pthread_mach_thread_np(pthread_self()),
                                      main: pthread_main_np() != 0, count: count))
        }
    }

    /// The fixture has already assigned each waiting prompt a consecutive
    /// number. An observer can publish several at once. Retain only the
    /// highest prompt in the snapshot, never its text or object identity.
    public static func tail(_ name: String, in messages: [Message]) {
        guard enabled, let body = messages.last(where: { $0.sender == .user })?.body,
              body.hasPrefix("Waiting "), let value = Int(body.dropFirst(8)) else { return }
        mark(name, count: value)
    }

    public static func finish() throws -> [Event] {
        try buffer.withLock { trace in
            trace.origin = nil
            guard !trace.overflow else { throw ShadowError.conflict("Room trace exceeded its bounded buffer.") }
            return trace.events
        }
    }
}
#endif
