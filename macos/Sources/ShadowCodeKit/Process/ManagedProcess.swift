import Darwin
import Foundation

/// How to start a helper program. Arguments are an array (never a shell string) and the
/// environment is built from scratch: the helper sees only what is listed here.
public struct LaunchSpec: Sendable {
    public var executable: URL
    public var arguments: [String]
    public var environment: [String: String]
    public var workingDirectory: URL?
    /// Seconds between SIGTERM and SIGKILL when stopping.
    public var grace: Int

    public init(executable: URL, arguments: [String] = [], environment: [String: String] = [:],
                workingDirectory: URL? = nil, grace: Int = 5) {
        self.executable = executable; self.arguments = arguments; self.environment = environment
        self.workingDirectory = workingDirectory; self.grace = grace
    }

    /// A minimal environment: a fixed PATH, the given HOME, temp folder and locale.
    public static func baseEnvironment(home: String, extraPath: [String] = []) -> [String: String] {
        let path = (extraPath + ["/usr/bin", "/bin", "/usr/sbin", "/sbin"]).joined(separator: ":")
        var environment = ["PATH": path, "HOME": home, "LANG": "en_US.UTF-8", "LC_ALL": "en_US.UTF-8",
                           "TMPDIR": NSTemporaryDirectory()]
        if let user = ProcessInfo.processInfo.environment["USER"] { environment["USER"] = user }
        return environment
    }
}

/// Finds the helper programs shipped inside the app (or next to the test binary).
public enum HelperLocator {
    public static func url(_ name: String) -> URL? {
        let manager = FileManager.default
        var candidates: [URL] = []
        if let override = ProcessInfo.processInfo.environment["SHADOWCODE_HELPERS"] {
            candidates.append(URL(fileURLWithPath: override).appendingPathComponent(name))
        }
        let bundle = Bundle.main.bundleURL
        candidates.append(bundle.appendingPathComponent("Contents/Helpers/\(name)"))
        candidates.append(bundle.appendingPathComponent("Contents/MacOS/\(name)"))
        if let executable = Bundle.main.executableURL {
            candidates.append(executable.deletingLastPathComponent().appendingPathComponent(name))
        }
        // Under `swift test` this library is linked into an .xctest bundle in the build products folder.
        let library = Bundle(for: ModelDownloader.self).bundleURL
        if library.pathExtension == "xctest" {
            candidates.append(library.deletingLastPathComponent().appendingPathComponent(name))
        }
        return candidates.first { manager.isExecutableFile(atPath: $0.path) }
    }
}

/// A running helper under `shadowcode-watchdog`: it cannot outlive ShadowCode, and
/// stopping it stops everything it started. Output arrives as lines on `lines`.
public final class ManagedProcess: @unchecked Sendable {
    public let spec: LaunchSpec
    public let lines: AsyncStream<Data>
    private let continuation: AsyncStream<Data>.Continuation
    private let process = Process()
    private let input = Pipe()
    private let output = Pipe()
    private let errors = Pipe()
    private let lock = NSLock()
    private var buffer = Data()
    private var stderrTail = Data()
    private var exitWaiters: [CheckedContinuation<Int32, Never>] = []
    private var exitCode: Int32?
    private let maxLine: Int
    private var stderrLog: FileHandle?
    private let writerQueue = DispatchQueue(label: "com.shadowfetch.shadowcode.process.write")
    private var pendingWriteBytes = 0
    private var writeBroken = false
    private var inputClosed = false
    private static let maxPendingWriteBytes = 8 << 20

    /// The watchdog's process id (stopping it stops the helper).
    public var pid: Int32 { process.processIdentifier }

    /// The helper program's own process id (the watchdog's child), for memory figures.
    public var programPID: Int32? {
        var children = [pid_t](repeating: 0, count: 8)
        let count = proc_listchildpids(pid, &children, Int32(children.count * MemoryLayout<pid_t>.size))
        return count > 0 ? children[0] : (HelperLocator.url("shadowcode-watchdog") == nil ? pid : nil)
    }

    /// Physical footprint of the helper program (includes Metal allocations in unified memory).
    public var footprintBytes: Int64? {
        guard let target = programPID else { return nil }
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(target, RUSAGE_INFO_V4, $0) }
        }
        return result == 0 ? Int64(info.ri_phys_footprint) : nil
    }
    public var isRunning: Bool { lock.withLock { exitCode == nil } }

    public init(spec: LaunchSpec, maxLineBytes: Int = Limits.agentLineBytes, stderrLog: URL? = nil) throws {
        self.spec = spec
        maxLine = maxLineBytes
        (lines, continuation) = AsyncStream.makeStream(of: Data.self, bufferingPolicy: .unbounded)
        if let stderrLog {
            FileManager.default.createFile(atPath: stderrLog.path, contents: nil, attributes: [.posixPermissions: 0o600])
            self.stderrLog = try? FileHandle(forWritingTo: stderrLog)
            _ = try? self.stderrLog?.seekToEnd()
        } else {
            self.stderrLog = nil
        }
        guard FileManager.default.isExecutableFile(atPath: spec.executable.path) else {
            throw ShadowError.unavailable(reason: "\(spec.executable.lastPathComponent) isn't installed at \(spec.executable.path).",
                                          nextStep: "Open the agent in Agents and choose Check Again, or install it again.")
        }
        if let watchdog = HelperLocator.url("shadowcode-watchdog") {
            process.executableURL = watchdog
            process.arguments = ["--parent", String(getpid()), "--grace", String(spec.grace), "--", spec.executable.path] + spec.arguments
        } else {
            // Only reachable in development builds; the app bundle always ships the watchdog.
            process.executableURL = spec.executable
            process.arguments = spec.arguments
        }
        process.environment = spec.environment
        process.currentDirectoryURL = spec.workingDirectory
        // A write after the helper (and its watchdog) has gone, but before ShadowCode has seen
        // the exit, must fail with EPIPE, not raise SIGPIPE: that signal ends the whole app.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors
        process.terminationHandler = { [weak self] finished in self?.finish(finished.terminationStatus) }
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil; self?.flush() } else { self?.consume(data) }
        }
        errors.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil } else { self?.consumeError(data) }
        }
        do { try process.run() } catch {
            throw ShadowError.processFailed("Couldn't start \(spec.executable.lastPathComponent): \(error.localizedDescription)")
        }
    }

    /// A line went over `maxLine`: everything up to its newline is dropped with it.
    private var discardingLine = false

    /// Splits output into lines. `buffer` never holds a newline between calls, so only the new
    /// bytes are searched. A runaway line is dropped whole, not buffered forever, and its
    /// tail is never taken for the next line.
    private func consume(_ data: Data) {
        var ready: [Data] = []
        lock.withLock {
            var rest = data[...]
            while let newline = rest.firstIndex(of: 0x0A) {
                let piece = rest[rest.startIndex..<newline]
                rest = rest[rest.index(after: newline)...]
                if discardingLine { discardingLine = false; continue }
                // A newline may arrive in the same read that crosses the limit.
                guard buffer.count + piece.count <= maxLine else {
                    buffer.removeAll()
                    continue
                }
                buffer.append(contentsOf: piece)
                if !buffer.isEmpty { ready.append(buffer) }
                buffer.removeAll(keepingCapacity: true)
            }
            if !discardingLine { buffer.append(contentsOf: rest) }
            if buffer.count > maxLine { buffer.removeAll(); discardingLine = true }
        }
        for line in ready { continuation.yield(line) }
    }

    private func flush() {
        let rest = lock.withLock { () -> Data in
            defer { buffer.removeAll(); discardingLine = false }
            return discardingLine ? Data() : buffer
        }
        if !rest.isEmpty { continuation.yield(rest) }
        continuation.finish()
    }

    private func consumeError(_ data: Data) {
        let redacted = Data(Redactor.redact(String(decoding: data, as: UTF8.self)).utf8)
        lock.withLock {
            if let log = stderrLog { try? log.write(contentsOf: redacted) }
            stderrTail.append(data)
            if stderrTail.count > 16_384 { stderrTail.removeFirst(stderrTail.count - 16_384) }
        }
    }

    private func finish(_ status: Int32) {
        let (waiters, logToClose) = lock.withLock { () -> ([CheckedContinuation<Int32, Never>], FileHandle?) in
            exitCode = status
            let log = stderrLog
            stderrLog = nil
            defer { exitWaiters.removeAll() }
            return (exitWaiters, log)
        }
        for waiter in waiters { waiter.resume(returning: status) }
        try? logToClose?.close()
    }

    /// The last part of the helper's error output, redacted, for an error message.
    public var recentErrors: String {
        let text = lock.withLock { String(decoding: stderrTail, as: UTF8.self) }
        return Redactor.redact(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    public func write(_ data: Data) throws {
        // A caller arriving after close must not queue behind a blocked write.
        try requireOpenInput()
        try writerQueue.sync {
            try writeIfOpen(data)
        }
    }

    private func requireOpenInput() throws {
        let open = lock.withLock { !inputClosed && !writeBroken && exitCode == nil }
        guard open else {
            throw ShadowError.processFailed("\(spec.executable.lastPathComponent) stopped accepting input.")
        }
    }

    /// Only the serial writer may touch the handle after launch. A state check alone
    /// cannot prevent Foundation from raising an exception if close races write.
    private func writeIfOpen(_ data: Data) throws {
        try requireOpenInput()
        do { try input.fileHandleForWriting.write(contentsOf: data) } catch {
            lock.withLock { writeBroken = true }
            throw ShadowError.processFailed("\(spec.executable.lastPathComponent) stopped accepting input.")
        }
    }

    /// Queues `data` to be written on a dedicated serial writer queue so a stalled helper
    /// (whose 64 KB pipe buffer is full) never blocks an actor or stalls Stop/close (O1).
    public func enqueueWrite(_ data: Data) throws {
        try lock.withLock {
            guard exitCode == nil else { throw ShadowError.processFailed("\(spec.executable.lastPathComponent) has stopped.") }
            guard !inputClosed && !writeBroken else {
                throw ShadowError.processFailed("\(spec.executable.lastPathComponent) stopped accepting input.")
            }
            guard pendingWriteBytes + data.count <= Self.maxPendingWriteBytes else {
                throw ShadowError.processFailed("\(spec.executable.lastPathComponent) isn't reading its input.")
            }
            pendingWriteBytes += data.count
        }
        writerQueue.async { [weak self] in
            guard let self else { return }
            try? self.writeIfOpen(data)
            self.lock.withLock { self.pendingWriteBytes -= data.count }
        }
    }

    public func closeInput() {
        let shouldClose = lock.withLock {
            guard !inputClosed else { return false }
            inputClosed = true
            return true
        }
        guard shouldClose else { return }
        // Reject new work now. Close after any in-flight write without waiting here:
        // stop() must still be able to signal a helper that has stopped reading.
        writerQueue.async { [input] in try? input.fileHandleForWriting.close() }
    }

    /// Waits for the helper to exit and returns its status.
    public func waitForExit() async -> Int32 {
        await withCheckedContinuation { waiter in
            let done = lock.withLock { () -> Int32? in
                if let exitCode { return exitCode }
                exitWaiters.append(waiter)
                return nil
            }
            if let done { waiter.resume(returning: done) }
        }
    }

    /// SIGTERM to the watchdog, which stops the helper's whole process group (SIGKILL
    /// after the grace period). Returns once the watchdog has exited.
    public func stop() async {
        closeInput()
        guard isRunning else { return }
        kill(process.processIdentifier, SIGTERM)
        let deadline = Task {
            try? await Task.sleep(for: .seconds(spec.grace + 3))
            if self.isRunning { kill(self.process.processIdentifier, SIGKILL) }
        }
        _ = await waitForExit()
        deadline.cancel()
    }
}


/// Reads another process's argument list (same user only) with sysctl KERN_PROCARGS2.
public enum ProcessArguments {
    public static func of(_ pid: pid_t) -> [String] {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return [] }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &buffer, &size, nil, 0) == 0 else { return [] }
        let argc = buffer.withUnsafeBytes { $0.load(as: Int32.self) }
        var index = MemoryLayout<Int32>.size
        while index < size, buffer[index] != 0 { index += 1 }   // executable path
        while index < size, buffer[index] == 0 { index += 1 }   // padding
        var arguments: [String] = []
        while index < size, arguments.count < argc {
            let start = index
            while index < size, buffer[index] != 0 { index += 1 }
            arguments.append(String(decoding: buffer[start..<index], as: UTF8.self))
            index += 1
        }
        return arguments
    }
}
