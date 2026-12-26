import Darwin
import Foundation

/// Runs one OpenClaw Gateway per OpenClaw agent, for as long as that agent has sessions.
///
/// OpenClaw's agent runtime lives in its Gateway; `openclaw acp` is a thin bridge that
/// connects to it over a loopback WebSocket. ShadowCode starts the Gateway itself
/// (`openclaw gateway run`, the documented embedding route), under the watchdog, on a
/// random loopback port with a random token that exists only in the environment of the
/// Gateway and the bridges. It is stopped 20 seconds after the agent's last session closes,
/// when the agent is removed, and at quit; stopping kills the whole process tree, including
/// children that left the Gateway's process group.
public actor OpenClawRuntime {
    public static let shared = OpenClawRuntime()

    public struct Endpoint: Sendable, Equatable {
        public var port: UInt16
        public var token: String
    }

    private struct Running: Sendable {
        var process: ManagedProcess
        var endpoint: Endpoint
        var signature: String
        var users: Int
        var idleStop: Task<Void, Never>?
        var logging: Task<Void, Never>
    }

    private let reservePort: @Sendable () throws -> UInt16
    private let isReady: @Sendable (UInt16) -> Bool

    init(reservePort: @escaping @Sendable () throws -> UInt16 = { try LlamaServerProvider.freeLoopbackPort() },
         isReady: @escaping @Sendable (UInt16) -> Bool = { OpenClawRuntime.accepts(port: $0) }) {
        self.reservePort = reservePort
        self.isReady = isReady
    }

    private var running: [String: Running] = [:]
    private var starting: [String: Task<Endpoint, Error>] = [:]
    private var stopping: [String: Task<Void, Never>] = [:]
    private var drainingAll = 0
    private let log = Log("openclaw")
    /// How long an unused Gateway stays up (a session often follows the connection check).
    var idleGrace: Duration = .seconds(20)

    public func setIdleGrace(_ grace: Duration) { idleGrace = grace }

    /// Starts the agent's Gateway (or reuses it) and counts one more user.
    /// `configuration` builds openclaw.json for a port; `environment` builds the environment
    /// for a Gateway token.
    public func acquire(layout: OpenClawProfile.Layout, installation: OpenClawInstallation, signature: String,
                        configuration: @escaping @Sendable (UInt16) -> JSONValue,
                        environment: @escaping @Sendable (String) -> [String: String]) async throws -> Endpoint {
        let key = layout.root.standardizedFileURL.path
        try Task.checkCancellation()
        guard drainingAll == 0, stopping[key] == nil else { throw CancellationError() }
        if var current = running[key], current.process.isRunning,
           current.signature == signature || current.users > 0 {
            current.users += 1
            current.idleStop?.cancel()
            current.idleStop = nil
            running[key] = current
            return current.endpoint
        }
        if let pending = starting[key] {
            let endpoint = try await pending.value
            // Stop can win as a successful launch resumes its waiters.
            try Task.checkCancellation()
            guard var current = running[key], current.endpoint == endpoint else { throw CancellationError() }
            current.users += 1
            current.idleStop?.cancel()
            current.idleStop = nil
            running[key] = current
            return endpoint
        }

        // Track replacement from the very first suspension, including the
        // previous process's teardown. A stop can then cancel the entire start.
        let previous = running.removeValue(forKey: key)
        previous?.idleStop?.cancel()
        let task = Task {
            if let previous { await Self.finish(previous) }
            try Task.checkCancellation()
            return try await self.launch(layout: layout, installation: installation, signature: signature,
                                         configuration: configuration, environment: environment)
        }
        starting[key] = task
        defer { if starting[key] == task { starting[key] = nil } }
        let endpoint = try await task.value
        guard running[key]?.endpoint == endpoint else { throw CancellationError() }
        if Task.isCancelled {
            release(layout.root, endpoint: endpoint)
            throw CancellationError()
        }
        return endpoint
    }

    private func launch(layout: OpenClawProfile.Layout, installation: OpenClawInstallation, signature: String,
                        configuration: @Sendable (UInt16) -> JSONValue,
                        environment: @Sendable (String) -> [String: String]) async throws -> Endpoint {
        let key = layout.root.standardizedFileURL.path
        let port = try reservePort()
        let token = Self.randomToken()
        try OpenClawProfile.write(layout: layout, configuration: configuration(port))
        let spec = LaunchSpec(executable: installation.node, arguments: [installation.launcher.path, "gateway", "run"],
                              environment: environment(token), workingDirectory: layout.workspace, grace: 5)
        let process = try ManagedProcess(spec: spec, stderrLog: layout.gatewayErrors)
        let logFile = layout.gatewayLog
        FileManager.default.createFile(atPath: logFile.path, contents: nil, attributes: [.posixPermissions: 0o600])
        let logging = Task.detached {
            let handle = try? FileHandle(forWritingTo: logFile)
            for await line in process.lines {
                try? handle?.write(contentsOf: Redactor.redact(String(decoding: line, as: UTF8.self), knownSecrets: [token]).data(using: .utf8) ?? Data())
                try? handle?.write(contentsOf: Data("\n".utf8))
            }
            try? handle?.close()
        }
        do {
            let started = ContinuousClock.now
            while ContinuousClock.now - started < .seconds(120) {
                try Task.checkCancellation()
                if !process.isRunning {
                    let code = await process.waitForExit()
                    let reason = code == 78
                        ? "OpenClaw refused ShadowCode's configuration (exit 78)."
                        : "OpenClaw's Gateway stopped while starting (exit \(code))."
                    throw ShadowError.unavailable(reason: "\(reason) \(process.recentErrors.split(separator: "\n").suffix(2).joined(separator: " "))",
                                                  nextStep: "See \(layout.gatewayErrors.path) for details.")
                }
                if isReady(port) {
                    log.info("openclaw_gateway_ready", "port \(port) after \(ContinuousClock.now - started)")
                    running[key] = Running(process: process, endpoint: Endpoint(port: port, token: token), signature: signature,
                                           users: 1, idleStop: nil, logging: logging)
                    return Endpoint(port: port, token: token)
                }
                try await Task.sleep(for: .milliseconds(250))
            }
            throw ShadowError.timeout("OpenClaw's Gateway didn't start within 2 minutes.")
        } catch {
            if process.isRunning { await Self.terminate(process) }
            logging.cancel()
            await logging.value
            throw error
        }
    }

    /// One user is done; the Gateway stops after `idleGrace` if nobody else uses it.
    /// A late close from an earlier launch cannot release its replacement.
    public func release(_ root: URL, endpoint: Endpoint) {
        let key = root.standardizedFileURL.path
        guard var current = running[key], current.endpoint == endpoint, current.users > 0 else { return }
        current.users -= 1
        if current.users == 0 {
            let grace = idleGrace
            current.idleStop = Task { [weak self] in
                try? await Task.sleep(for: grace)
                guard !Task.isCancelled else { return }
                await self?.stopIfUnused(root, endpoint: endpoint)
            }
        }
        running[key] = current
    }

    private func stopIfUnused(_ root: URL, endpoint: Endpoint) async {
        guard !Task.isCancelled, let current = running[root.standardizedFileURL.path],
              current.endpoint == endpoint, current.users == 0 else { return }
        await stop(root)
    }

    private static func finish(_ current: Running) async {
        await terminate(current.process)
        current.logging.cancel()
        await current.logging.value
    }

    /// Fence a profile before suspending. Concurrent stops share the same
    /// cleanup, and no new process can start until its predecessor has exited.
    private func beginStop(_ key: String) -> Task<Void, Never>? {
        if let cleanup = stopping[key] { return cleanup }
        let launch = starting.removeValue(forKey: key)
        let current = running.removeValue(forKey: key)
        guard launch != nil || current != nil else { return nil }
        launch?.cancel()
        current?.idleStop?.cancel()
        let cleanup = Task {
            if let launch { _ = await launch.result }
            if let current { await Self.finish(current) }
            stopping[key] = nil
            log.info("openclaw_gateway_stopped", URL(fileURLWithPath: key).lastPathComponent)
        }
        stopping[key] = cleanup
        return cleanup
    }

    /// Stops the agent's Gateway now, with everything it started.
    public func stop(_ root: URL) async {
        if let cleanup = beginStop(root.standardizedFileURL.path) { await cleanup.value }
    }

    public func stopAll() async {
        drainingAll += 1
        defer { drainingAll -= 1 }
        let keys = Set(running.keys).union(starting.keys).union(stopping.keys)
        let cleanups = keys.compactMap { beginStop($0) }
        for cleanup in cleanups { await cleanup.value }
    }

    public func isRunning(_ root: URL) -> Bool { running[root.standardizedFileURL.path]?.process.isRunning ?? false }

    public func endpoint(_ root: URL) -> Endpoint? { running[root.standardizedFileURL.path]?.endpoint }

    /// The Gateway's process tree (watchdog first), for memory figures and tests.
    public func processIDs(_ root: URL) -> [pid_t] {
        guard let current = running[root.standardizedFileURL.path], current.process.isRunning else { return [] }
        return SystemMemory.tree(current.process.pid)
    }

    /// Stops the watchdog (which ends the process group), then kills anything of the tree
    /// that had moved to its own group or session and survived.
    static func terminate(_ process: ManagedProcess) async {
        let tree = SystemMemory.tree(process.pid).filter { $0 != process.pid }
        let identities = Dictionary(uniqueKeysWithValues: tree.map { ($0, ProcessArguments.of($0)) })
        await process.stop()
        for (pid, arguments) in identities where kill(pid, 0) == 0 && ProcessArguments.of(pid) == arguments && !arguments.isEmpty {
            kill(pid, SIGKILL)
        }
    }

    static func accepts(port: UInt16) -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) == 0 }
        }
    }

    static func randomToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 24)
        arc4random_buf(&bytes, bytes.count)
        return "oc-" + bytes.map { String(format: "%02x", $0) }.joined()
    }
}
