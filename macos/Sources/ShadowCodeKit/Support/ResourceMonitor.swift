import Darwin
import Foundation

/// A measured picture of the Mac's unified memory and the local model's work, for the menu
/// bar companion. Every figure comes from the system or a process; nothing is estimated.
///
/// - Total: `hw.memsize`.
/// - Available: macOS's own "memory free" level (`kern.memorystatus_level`, the figure
///   `memory_pressure` prints), as a share of total. It counts memory macOS can give back
///   (file cache included).
/// - Loaded model: llama-server's resident memory, which includes the model weights it has
///   mapped from disk and its Metal buffers.
/// - ShadowCode and agents: the app's own physical footprint plus the footprint of every
///   process ShadowCode started for agents (each agent's process tree).
/// - macOS and other apps: what is in use and not one of the above (never below zero).
/// - Generation speed: tokens llama-server generated divided by the time it spent
///   generating them, between two readings of its `/metrics` counters; when nothing was
///   generated in between, the last measured value with its time.
public struct ResourceSnapshot: Sendable, Equatable {
    public var measuredAt: Date
    public var totalBytes: Int64
    public var availableBytes: Int64
    public var modelBytes: Int64?
    public var modelID: String?
    public var appBytes: Int64
    public var agentBytes: Int64
    public var agentProcesses: Int
    public var generation: GenerationSpeed?
    public var activeRequests: Int
    public var waitingRequests: Int
    /// The shared model slot: who holds it and who waits, in serve order.
    public var queue: ModelQueueSnapshot

    public var usedBytes: Int64 { max(0, totalBytes - availableBytes) }
    public var otherBytes: Int64 { max(0, usedBytes - (modelBytes ?? 0) - appBytes - agentBytes) }
    public var loadedModels: Int { modelBytes == nil ? 0 : 1 }

    public init(measuredAt: Date, totalBytes: Int64, availableBytes: Int64, modelBytes: Int64?, modelID: String?, appBytes: Int64,
                agentBytes: Int64, agentProcesses: Int, generation: GenerationSpeed?, activeRequests: Int, waitingRequests: Int,
                queue: ModelQueueSnapshot = ModelQueueSnapshot()) {
        self.measuredAt = measuredAt; self.totalBytes = totalBytes; self.availableBytes = availableBytes; self.modelBytes = modelBytes
        self.modelID = modelID; self.appBytes = appBytes; self.agentBytes = agentBytes; self.agentProcesses = agentProcesses
        self.generation = generation; self.activeRequests = activeRequests; self.waitingRequests = waitingRequests
        self.queue = queue
    }
}

public struct GenerationSpeed: Sendable, Equatable {
    public var tokensPerSecond: Double
    /// When the tokens behind this figure were generated (the end of the measuring interval).
    public var measuredAt: Date
    /// True when tokens were generated during the latest interval.
    public var isCurrent: Bool
    /// Not measured over an interval: the server's whole-life average (all tokens generated
    /// since the model loaded over the time spent generating them), shown until a fresh
    /// interval is measured.
    public var isAverageSinceLoad = false

    public init(tokensPerSecond: Double, measuredAt: Date, isCurrent: Bool, isAverageSinceLoad: Bool = false) {
        self.tokensPerSecond = tokensPerSecond; self.measuredAt = measuredAt; self.isCurrent = isCurrent
        self.isAverageSinceLoad = isAverageSinceLoad
    }
}

/// llama-server's Prometheus counters (`--metrics`).
public struct ServerMetrics: Sendable, Equatable {
    public var tokensPredicted: Double
    public var predictedSeconds: Double
    public var requestsProcessing: Double?
    public var requestsDeferred: Double?

    /// Parses `llamacpp:*` lines; nil when the generation counters are missing.
    public static func parse(_ text: String) -> ServerMetrics? {
        var values: [String: Double] = [:]
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let parts = line.split(separator: " ")
            guard parts.count >= 2, let value = Double(parts[1]) else { continue }
            values[String(parts[0])] = value
        }
        guard let tokens = values["llamacpp:tokens_predicted_total"],
              let seconds = values["llamacpp:tokens_predicted_seconds_total"] else { return nil }
        return ServerMetrics(tokensPredicted: tokens, predictedSeconds: seconds,
                             requestsProcessing: values["llamacpp:requests_processing"],
                             requestsDeferred: values["llamacpp:requests_deferred"])
    }

    /// Generation speed between two readings, or nil when nothing was generated.
    public static func speed(from earlier: ServerMetrics, to later: ServerMetrics) -> Double? {
        let tokens = later.tokensPredicted - earlier.tokensPredicted
        let seconds = later.predictedSeconds - earlier.predictedSeconds
        guard tokens > 0, seconds > 0 else { return nil }
        return tokens / seconds
    }
}

/// System and process memory readings (Mach and libproc).
public enum SystemMemory {
    public static var totalBytes: Int64 {
        var size: UInt64 = 0
        var length = MemoryLayout<UInt64>.size
        return sysctlbyname("hw.memsize", &size, &length, nil, 0) == 0 ? Int64(size) : 0
    }

    /// macOS's "memory free" percentage (0–100), as `memory_pressure` reports it.
    public static var freePercent: Int? {
        var level: Int32 = 0
        var length = MemoryLayout<Int32>.size
        return sysctlbyname("kern.memorystatus_level", &level, &length, nil, 0) == 0 ? Int(level) : nil
    }

    /// This process's physical footprint (what Activity Monitor shows as Memory).
    public static var ownFootprint: Int64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return result == KERN_SUCCESS ? Int64(info.phys_footprint) : 0
    }

    public static func usage(_ pid: pid_t) -> rusage_info_v4? {
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
        }
        return result == 0 ? info : nil
    }

    public static func footprint(_ pid: pid_t) -> Int64? { usage(pid).map { Int64($0.ri_phys_footprint) } }
    public static func resident(_ pid: pid_t) -> Int64? { usage(pid).map { Int64($0.ri_resident_size) } }

    /// The process and all its descendants that are still its children (bounded).
    public static func tree(_ root: pid_t) -> [pid_t] {
        var result: [pid_t] = []
        var queue = [root]
        while let pid = queue.popLast(), result.count < 64 {
            result.append(pid)
            var children = [pid_t](repeating: 0, count: 32)
            let count = proc_listchildpids(pid, &children, Int32(children.count * MemoryLayout<pid_t>.size))
            if count > 0 { queue += children.prefix(min(Int(count), children.count)).filter { $0 > 0 && !result.contains($0) } }
        }
        return result
    }
}
