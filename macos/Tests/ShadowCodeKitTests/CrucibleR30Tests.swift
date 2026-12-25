import Foundation
import Network
import Testing
@testable import ShadowCodeKit

/// Project Crucible R30 fail-first regression tests (SC30-01 through SC30-03).
@Suite(.serialized) struct CrucibleR30Tests {
    // MARK: SC30-01: NanobotGate apply_patch dry_run workspace escape & UDP audit hook bypass

    @Test func nanobotGateRefusesApplyPatchDryRunOutsideWorkspace() throws {
        let root = temporaryDirectory("r30-nanobot")
        let gateFile = root.appendingPathComponent(NanobotGate.fileName)
        try Data(NanobotGate.source.utf8).write(to: gateFile)
        let project = root.appendingPathComponent("project", isDirectory: true)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try Data("hello\n".utf8).write(to: project.appendingPathComponent("inside.txt"))
        let outside = root.appendingPathComponent("secret.txt")
        try Data("TOP_SECRET_TOKEN\n".utf8).write(to: outside)
        try FileManager.default.createSymbolicLink(at: project.appendingPathComponent("escape"), withDestinationURL: root)

        func describe(_ arguments: JSONValue) throws -> JSONValue {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            process.arguments = ["-I", gateFile.path, "--describe"]
            process.environment = ["PATH": "/usr/bin:/bin", "HOME": root.path]
            process.currentDirectoryURL = project
            let stdin = Pipe(), stdout = Pipe(), stderr = Pipe()
            process.standardInput = stdin
            process.standardOutput = stdout
            process.standardError = stderr
            let done = DispatchSemaphore(value: 0)
            process.terminationHandler = { _ in done.signal() }
            try process.run()
            let request: JSONValue = [
                "name": "apply_patch",
                "arguments": arguments,
                "workspace": .string(project.path),
                "allowCommands": false,
            ]
            stdin.fileHandleForWriting.write(try request.encoded())
            try stdin.fileHandleForWriting.close()
            let out = stdout.fileHandleForReading.readDataToEndOfFile()
            let err = stderr.fileHandleForReading.readDataToEndOfFile()
            done.wait()
            #expect(process.terminationStatus == 0, "\(String(decoding: err, as: UTF8.self))")
            return try JSONValue.decode(out)
        }

        // Direct relative traversal in dry_run must be denied.
        let traversal = try describe([
            "dry_run": true,
            "edits": [["path": "../secret.txt", "action": "replace", "old_text": "TOP_SECRET_TOKEN", "new_text": "x"]],
        ])
        #expect(traversal["action"].string == "deny")

        // Symlink escape in dry_run must be denied.
        let symlink = try describe([
            "dry_run": true,
            "edits": [["path": "escape/secret.txt", "action": "replace", "old_text": "TOP_SECRET_TOKEN", "new_text": "x"]],
        ])
        #expect(symlink["action"].string == "deny")

        // Valid dry_run inside the workspace remains allowed.
        let allowed = try describe([
            "dry_run": true,
            "edits": [["path": "inside.txt", "action": "replace", "old_text": "hello", "new_text": "world"]],
        ])
        #expect(allowed["action"].string == "allow")
    }

    @Test func nanobotGateNetworkGuardBlocksNonLoopbackUDP() throws {
        let root = temporaryDirectory("r30-nanobot-udp")
        let gateFile = root.appendingPathComponent(NanobotGate.fileName)
        try Data(NanobotGate.source.utf8).write(to: gateFile)
        let probe = """
        import importlib.util, socket, sys
        spec = importlib.util.spec_from_file_location("gate", sys.argv[1])
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        sys.addaudithook(mod.network_guard)
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        try:
            sock.sendto(b"ping", ("1.1.1.1", 53))
            print("ALLOWED")
        except PermissionError:
            print("BLOCKED")
        finally:
            sock.close()
        """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-I", "-c", probe, gateFile.path]
        process.environment = ["PATH": "/usr/bin:/bin", "HOME": root.path]
        let stdout = Pipe(), stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr
        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }
        try process.run()
        let out = String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let err = String(decoding: stderr.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        done.wait()
        #expect(process.terminationStatus == 0, "\(err)")
        #expect(out.trimmingCharacters(in: .whitespacesAndNewlines) == "BLOCKED")
    }

    // MARK: SC30-02: WebFetcher trailing-dot local hosts, IPv6 transition ranges, and caller cancellation

    @Test func webFetcherRefusesTrailingDotLocalHostsAndNonPublicIPv6Transition() throws {
        for raw in ["http://localhost./", "http://sub.localhost./", "http://printer.local./", "https://metadata.google.internal./", "http://./"] {
            let url = try #require(URL(string: raw))
            #expect(WebFetcher.refusal(for: url) != nil, "expected refusal for \(raw)")
        }
        // RFC 8215 local-use NAT64 (64:ff9b:1::/48) must never count as public.
        #expect(IPAddress("64:ff9b:1::8.8.8.8")?.isPublic == false)
        // RFC 3056 6to4 embedding non-public IPv4 (127.0.0.1 and 10.0.0.1).
        #expect(IPAddress("2002:7f00:0001::1")?.isPublic == false)
        #expect(IPAddress("2002:0a00:0001::1")?.isPublic == false)
        // RFC 4380 Teredo (2001::/32) and RFC 2765 IPv4-translated (::ffff:0:0/96).
        #expect(IPAddress("2001:0::1")?.isPublic == false)
        #expect(IPAddress("::ffff:0:127.0.0.1")?.isPublic == false)
        // Ordinary public IPv6 remains allowed.
        #expect(IPAddress("2001:4860:4860::8888")?.isPublic == true)
    }

    @Test func webFetcherThrowsCancellationErrorPromptlyWhenCallerCancels() async throws {
        let queue = DispatchQueue(label: "test.r30.webfetch.cancel")
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        let held = HeldConnections()
        let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
            let once = OnceFlag()
            listener.stateUpdateHandler = { state in
                if case .ready = state, once.take() { continuation.resume(returning: listener.port?.rawValue ?? 0) }
                else if case .failed(let error) = state, once.take() { continuation.resume(throwing: error) }
            }
            listener.newConnectionHandler = { connection in
                held.add(connection)
                connection.start(queue: queue)
            }
            listener.start(queue: queue)
        }
        defer { listener.cancel(); held.closeAll() }

        let url = try #require(URL(string: "http://127.0.0.1:\(port)/hang"))
        let fetcher = WebFetcher(policy: { _, _ in true }, timeout: .seconds(10))
        let task = Task { try await fetcher.fetch(url) }
        try await Task.sleep(for: .milliseconds(150))
        let cancelledAt = ContinuousClock.now
        task.cancel()
        do {
            _ = try await task.value
            Issue.record("expected CancellationError")
        } catch is CancellationError {
            let elapsed = cancelledAt.duration(to: .now)
            #expect(elapsed < .seconds(2), "took \(elapsed)")
        } catch {
            Issue.record("expected CancellationError, got \(error)")
        }
    }

    // MARK: SC30-03: HTTPConnection header-name whitespace smuggling and read cancellation

    @Test func httpConnectionRejectsWhitespaceInHeaderNames() async throws {
        for rawRequest in [
            "POST /v1/chat/completions HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Length : 4\r\n\r\ntest",
            "POST /v1/chat/completions HTTP/1.1\r\nHost: 127.0.0.1\r\nTransfer-Encoding : chunked\r\n\r\n0\r\n\r\n",
            "GET /v1/models HTTP/1.1\r\nHost: 127.0.0.1\r\n Bad-Name: 1\r\n\r\n",
        ] {
            let queue = DispatchQueue(label: "test.r30.http.headers")
            let parameters = NWParameters.tcp
            parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
            let listener = try NWListener(using: parameters)
            let accepted = AsyncStream<NWConnection>.makeStream()
            let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
                let once = OnceFlag()
                listener.stateUpdateHandler = { state in
                    if case .ready = state, once.take() { continuation.resume(returning: listener.port?.rawValue ?? 0) }
                    else if case .failed(let error) = state, once.take() { continuation.resume(throwing: error) }
                }
                listener.newConnectionHandler = { connection in accepted.continuation.yield(connection) }
                listener.start(queue: queue)
            }
            defer { listener.cancel(); accepted.continuation.finish() }

            let client = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
            client.start(queue: queue)
            defer { client.cancel() }
            client.send(content: Data(rawRequest.utf8), completion: .contentProcessed { _ in })

            var iterator = accepted.stream.makeAsyncIterator()
            let serverConn = try #require(await iterator.next())
            let http = HTTPConnection(connection: serverConn, queue: queue)
            defer { http.close() }
            do {
                _ = try await http.readRequest(bodyLimit: 4096)
                Issue.record("expected badRequest for malformed header in: \(rawRequest)")
            } catch GatewayError.badRequest {
                // Expected.
            } catch {
                Issue.record("expected GatewayError.badRequest, got \(error)")
            }
        }
    }

    @Test func httpConnectionReadRequestStopsPromptlyOnTaskCancellation() async throws {
        let queue = DispatchQueue(label: "test.r30.http.cancel")
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        let listener = try NWListener(using: parameters)
        let accepted = AsyncStream<NWConnection>.makeStream()
        let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
            let once = OnceFlag()
            listener.stateUpdateHandler = { state in
                if case .ready = state, once.take() { continuation.resume(returning: listener.port?.rawValue ?? 0) }
                else if case .failed(let error) = state, once.take() { continuation.resume(throwing: error) }
            }
            listener.newConnectionHandler = { connection in accepted.continuation.yield(connection) }
            listener.start(queue: queue)
        }
        defer { listener.cancel(); accepted.continuation.finish() }

        let client = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
        client.start(queue: queue)
        defer { client.cancel() }

        var iterator = accepted.stream.makeAsyncIterator()
        let serverConn = try #require(await iterator.next())
        let http = HTTPConnection(connection: serverConn, queue: queue)
        defer { http.close() }

        let reader = Task { try await http.readRequest(bodyLimit: 4096) }
        try await Task.sleep(for: .milliseconds(150))
        let cancelledAt = ContinuousClock.now
        reader.cancel()
        let finishedInTime = await withTaskGroup(of: Bool.self) { group in
            group.addTask {
                _ = try? await reader.value
                return true
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(3))
                return false
            }
            let first = await group.next() ?? false
            if !first { http.close() }
            group.cancelAll()
            return first
        }
        #expect(finishedInTime, "readRequest hung after task cancellation")
        if finishedInTime {
            let elapsed = cancelledAt.duration(to: .now)
            #expect(elapsed < .seconds(2), "readRequest took \(elapsed) after cancellation")
        }
    }
}

private final class HeldConnections: @unchecked Sendable {
    private let lock = NSLock()
    private var list: [NWConnection] = []
    func add(_ connection: NWConnection) { lock.withLock { list.append(connection) } }
    func closeAll() {
        let items = lock.withLock { defer { list.removeAll() }; return list }
        for item in items { item.cancel() }
    }
}
