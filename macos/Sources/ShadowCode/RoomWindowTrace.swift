#if SHADOWCODE_ROOM_PROBE
import AppKit
import ShadowCodeKit

/// Only in the diagnostic .test process, only when explicitly enabled. Trace
/// actual AppKit layout, without forcing a layout or inserting any new views.
@MainActor
enum RoomWindowTrace {
    static func start() throws -> () -> Void {
        guard RoomTrace.enabled else { return {} }
        guard let appKit = class_getInstanceMethod(NSWindow.self, #selector(NSWindow.layoutIfNeeded)),
              let diagnostic = class_getInstanceMethod(NSWindow.self, #selector(NSWindow.traceRoomLayout)) else {
            throw ShadowError.conflict("No window layout method to measure.")
        }
        RoomTrace.begin()
        method_exchangeImplementations(appKit, diagnostic)
        // SwiftUI can update its graph in observers outside beforeWaiting.
        // Bracket each observer phase separately, including nested run loops.
        let phases = CFRunLoopActivity.entry.rawValue | CFRunLoopActivity.exit.rawValue |
            CFRunLoopActivity.beforeWaiting.rawValue
        let mask = phases | CFRunLoopActivity.beforeSources.rawValue | CFRunLoopActivity.afterWaiting.rawValue
        let observer = CFRunLoopObserverCreateWithHandler(nil, mask, true, CFIndex.min) { _, activity in
            switch activity {
            case .entry: RoomTrace.mark("entryObservers.begin")
            case .exit: RoomTrace.mark("exitObservers.begin")
            case .beforeSources: RoomTrace.mark("loop.sources")
            case .beforeWaiting: RoomTrace.mark("flush.begin")
            case .afterWaiting: RoomTrace.mark("loop.wake")
            default: break
            }
        }
        let last = CFRunLoopObserverCreateWithHandler(nil, phases, true, CFIndex.max) { _, activity in
            switch activity {
            case .entry: RoomTrace.mark("entryObservers.end")
            case .exit: RoomTrace.mark("exitObservers.end")
            case .beforeWaiting: RoomTrace.mark("flush.end")
            default: break
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        CFRunLoopAddObserver(CFRunLoopGetMain(), last, .commonModes)
        // Sample only our own UI thread. TH_STATE_RUNNING includes runnable
        // threads waiting to run. Thread CPU clocks below the elapsed time do
        // not by themselves identify a scheduling stall or a blocking call.
        let mainThread = pthread_mach_thread_np(pthread_self())
        let sample = DispatchSource.makeTimerSource(queue: .global(qos: .userInitiated))
        sample.schedule(deadline: .now(), repeating: .milliseconds(4), leeway: .milliseconds(1))
        sample.setEventHandler { @Sendable in
            var info = thread_basic_info_data_t()
            var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.size)
            let status = withUnsafeMutablePointer(to: &info) { pointer in
                pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                    thread_info(mainThread, thread_flavor_t(THREAD_BASIC_INFO), $0, &count)
                }
            }
            guard status == KERN_SUCCESS else { RoomTrace.mark("main.sampleError"); return }
            switch info.run_state {
            case TH_STATE_RUNNING: RoomTrace.mark("main.runningOrReady")
            case TH_STATE_WAITING: RoomTrace.mark("main.waiting")
            case TH_STATE_UNINTERRUPTIBLE: RoomTrace.mark("main.uninterruptible")
            default: RoomTrace.mark("main.other", count: Int(info.run_state))
            }
        }
        sample.resume()
        return {
            sample.cancel()
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), last, .commonModes)
            CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
            method_exchangeImplementations(appKit, diagnostic)
        }
    }
}

private extension NSWindow {
    @objc dynamic func traceRoomLayout() {
        let main = identifier?.rawValue == "main"
        if main { RoomTrace.mark("layout.begin") }
        traceRoomLayout() // The original NSWindow implementation while tracing.
        if main { RoomTrace.mark("layout.end") }
    }
}
#endif
