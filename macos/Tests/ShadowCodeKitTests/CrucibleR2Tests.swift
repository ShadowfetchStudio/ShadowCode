import Foundation
import Testing
@testable import ShadowCodeKit

/// Regression tests for Project Crucible Round 2 (`.ai-learning/CRUCIBLE_2026-12-16_R2.md`).

/// R2-D1: ManagedProcess.consumeError used ObjC `FileHandle.write(_:)` without locking against
/// `finish()` closing `stderrLog`, risking an uncaught `NSFileHandleOperationException` crash.
@Suite(.serialized) struct StderrLogLifecycleTests {
    @Test func rapidStderrOutputAndExitWithLogNeverCrashes() async throws {
        let dir = temporaryDirectory()
        for i in 0..<20 {
            let logURL = dir.appendingPathComponent("stderr-\(i).log")
            let process = try ManagedProcess(
                spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sh"),
                                 arguments: ["-c", "for j in $(seq 1 40); do echo \"err-$j\" >&2; done"], grace: 1),
                stderrLog: logURL)
            let code = await process.waitForExit()
            #expect(code == 0)
        }
    }
}

/// R2-D2 (R1 O1, KNOWN_ISSUES 58): Sending >64 KB to a stalled agent that stopped reading stdin
/// must not block the session actor or stall Stop/close.
@Suite(.serialized) struct StalledAgentWriteTests {
    @Test func cancelAndCloseDoNotHangWhenAgentStopsReadingStdin() async throws {
        let dir = temporaryDirectory()
        // A script that completes initialize + session/new, then stops reading stdin forever.
        let script = dir.appendingPathComponent("stalled_agent.py")
        try """
        #!/usr/bin/env python3
        import json, sys, time
        for _ in range(2):
            line = sys.stdin.readline()
            if not line:
                sys.exit(0)
            msg = json.loads(line)
            rid = msg.get("id")
            method = msg.get("method")
            if method == "initialize":
                sys.stdout.write(json.dumps({"jsonrpc": "2.0", "id": rid, "result": {"protocolVersion": 1, "agentInfo": {"name": "stalled", "version": "1"}}}) + "\\n")
            elif method == "session/new":
                sys.stdout.write(json.dumps({"jsonrpc": "2.0", "id": rid, "result": {"sessionId": "s1"}}) + "\\n")
            sys.stdout.flush()
        # Now stop reading stdin completely while staying alive.
        time.sleep(30)
        """.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)

        let session = try await ACPSession.start(
            spec: LaunchSpec(executable: URL(fileURLWithPath: "/usr/bin/python3"), arguments: [script.path], grace: 1),
            workingDirectory: dir, stderrLog: nil, knownSecrets: [])

        // Prompt larger than the 64 KB macOS pipe buffer.
        let hugePrompt = String(repeating: "A", count: 256 * 1024)
        let stream = await session.prompt(hugePrompt)
        let drain = Task {
            do { for try await _ in stream {} } catch {}
        }

        // Wait briefly for the prompt write to start, then cancel & close.
        // Without non-blocking writes, `session.cancel()` / `session.close()` would hang for 30s.
        try await Task.sleep(for: .milliseconds(150))
        let started = ContinuousClock.now
        await session.cancel()
        await session.close()
        let elapsed = ContinuousClock.now - started
        drain.cancel()
        #expect(elapsed < .seconds(5), "cancel/close hung for \(elapsed) on a stalled agent")
        #expect(await !session.isAlive)
    }
}

/// R2-D3 (R1 O3, KNOWN_ISSUES 60): Damaged databases should be caught on open via quick_check,
/// and `Store.quarantineDatabase(at:)` should preserve damaged files + sidecars so a fresh DB opens.
@Suite(.serialized) struct StoreRecoveryTests {
    @Test func failedBackupMoveLeavesTheLibraryAndSidecarsTogether() throws {
        for failAt in 1...3 {
            let root = temporaryDirectory()
            let db = root.appendingPathComponent("shadowcode.sqlite")
            let files = ["", "-wal", "-shm"].map { URL(fileURLWithPath: db.path + $0) }
            for file in files { try Data(file.lastPathComponent.utf8).write(to: file) }
            var count = 0
            do {
                _ = try Store.quarantineDatabase(at: db) { source, destination in
                    count += 1
                    if count == failAt { throw CocoaError(.fileWriteOutOfSpace) }
                    try FileManager.default.moveItem(at: source, to: destination)
                }
                Issue.record("Moving the library should have failed")
            } catch let error as CocoaError {
                #expect(error.code == .fileWriteOutOfSpace)
            }
            for file in files {
                #expect(try Data(contentsOf: file) == Data(file.lastPathComponent.utf8))
            }
            #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).count == 3)
        }
    }

    @Test func aFailedRestoreIdentifiesTheBackupWithoutReplacingANewFile() throws {
        let root = temporaryDirectory()
        let db = root.appendingPathComponent("shadowcode.sqlite")
        let wal = URL(fileURLWithPath: db.path + "-wal")
        try Data("library".utf8).write(to: db)
        try Data("original".utf8).write(to: wal)
        var backup: URL?
        do {
            _ = try Store.quarantineDatabase(at: db) { source, destination in
                if source == db {
                    try Data("replacement".utf8).write(to: wal)
                    throw CocoaError(.fileWriteNoPermission)
                }
                try FileManager.default.moveItem(at: source, to: destination)
                backup = destination
            }
            Issue.record("A partial backup must report its location")
        } catch let error as ShadowError {
            let copy = try #require(backup)
            #expect(error.localizedDescription.contains(String(copy.lastPathComponent.dropLast(4))))
            #expect(try Data(contentsOf: copy) == Data("original".utf8))
        }
        #expect(try Data(contentsOf: db) == Data("library".utf8))
        #expect(try Data(contentsOf: wal) == Data("replacement".utf8))
    }

    @Test func quickCheckDetectsScribbledDataPagesOnOpen() async throws {
        let url = try await StoreDamageTests.populated()
        var bytes = try [UInt8](Data(contentsOf: url))
        // Corrupt the interior of the last data page (keeping the SQLite header intact).
        let pageStart = max(4096, bytes.count - 4096)
        for i in pageStart..<min(bytes.count, pageStart + 512) {
            bytes[i] = 0xFF
        }
        try Data(bytes).write(to: url)
        #expect(throws: ShadowError.self) {
            _ = try Store(url: url)
        }
    }

    @Test func quarantineMovesDamagedDatabaseAndSidecarsAsideAndAllowsFreshOpen() async throws {
        let dir = temporaryDirectory()
        let url = dir.appendingPathComponent("shadowcode.sqlite")
        try Data("not a database".utf8).write(to: url)
        try Data("wal".utf8).write(to: URL(fileURLWithPath: url.path + "-wal"))
        try Data("shm".utf8).write(to: URL(fileURLWithPath: url.path + "-shm"))

        let backup = try Store.quarantineDatabase(at: url)
        #expect(FileManager.default.fileExists(atPath: backup.path))
        #expect(FileManager.default.fileExists(atPath: backup.path + "-wal"))
        #expect(FileManager.default.fileExists(atPath: backup.path + "-shm"))
        #expect(!FileManager.default.fileExists(atPath: url.path))

        let fresh = try Store(url: url)
        try await fresh.setSetting("recovered", "1")
        #expect(try await fresh.setting("recovered") == "1")
    }
}

/// R2-D4 (R1 O5, KNOWN_ISSUES 62): WebFetcher must check EVERY hop's connected address in
/// URLSessionTaskMetrics, not just the final hop.
@Suite(.serialized) struct WebFetcherMultiHopTests {
    @Test func intermediateHopAddressViolationIsRejectedEvenWhenFinalHopIsAllowed() async throws {
        // Two loopback servers: hop1 redirects to hop2.
        // Policy allows hop1 on pre-flight check, then simulates DNS rebinding by rejecting
        // hop1's port during post-fetch metrics verification while allowing hop2.
        let hop1 = try FakeWeb()
        let hop2 = try FakeWeb()

        final class Counter: @unchecked Sendable {
            private let lock = NSLock()
            private var value = 0
            func next() -> Int { lock.withLock { value += 1; return value } }
        }
        let hop1Checks = Counter()
        let hop1Port = hop1.port
        let hop2Port = hop2.port
        let fetcher = WebFetcher(policy: { _, port in
            if port == hop2Port { return true }
            if port == hop1Port {
                // Allow pre-flight check (1st call); reject post-connection metrics check (2nd call).
                return hop1Checks.next() == 1
            }
            return false
        })

        var components = URLComponents(url: hop1.base.appendingPathComponent("redirect"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "to", value: hop2.base.appendingPathComponent("plain").absoluteString)]
        let url = try #require(components.url)
        await #expect(throws: ShadowError.self) {
            _ = try await fetcher.fetch(url)
        }
    }
}

/// R2-D6c: AppServerSession.cancel() called before `turn/start` returns `turnID` must still
/// send `turn/interrupt` once `turnID` arrives.
@Suite(.serialized) struct AppServerEarlyCancelTests {
    @Test func earlyCancelBeforeTurnIDStillSendsTurnInterrupt() async throws {
        let dir = temporaryDirectory()
        let script = dir.appendingPathComponent("fake_app_server.py")
        try """
        #!/usr/bin/env python3
        import json, sys, time
        for line in sys.stdin:
            msg = json.loads(line)
            method = msg.get("method")
            rid = msg.get("id")
            if method == "initialize":
                sys.stdout.write(json.dumps({"id": rid, "result": {}}) + "\\n")
            elif method == "thread/start":
                sys.stdout.write(json.dumps({"id": rid, "result": {"thread": {"id": "th-1"}}}) + "\\n")
            elif method == "turn/start":
                # Delay replying so client calls cancel() before turnID is known.
                time.sleep(0.25)
                sys.stdout.write(json.dumps({"id": rid, "result": {"turn": {"id": "turn-42"}}}) + "\\n")
            elif method == "turn/interrupt":
                sys.stdout.write(json.dumps({"method": "turn/completed", "params": {"turn": {"id": "turn-42", "status": "interrupted"}}}) + "\\n")
            sys.stdout.flush()
        """.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)

        let session = try await AppServerSession.start(
            spec: LaunchSpec(executable: URL(fileURLWithPath: "/usr/bin/python3"), arguments: [script.path], grace: 1),
            workingDirectory: dir, stderrLog: nil, knownSecrets: [], allowCommands: false)

        let stream = await session.prompt("hello")
        // Cancel immediately before turn/start's 0.25s response arrives.
        try await Task.sleep(for: .milliseconds(50))
        await session.cancel()

        var stopReason: String?
        for try await event in stream {
            if case .finished(let reason, _, _) = event { stopReason = reason }
        }
        #expect(stopReason == "cancelled")
        await session.close()
    }
}

/// R2-D5: Gateway MCP `actions` Origin check must parse the URL host, not use `hasPrefix`.
@Suite(.serialized) struct GatewayOriginSecurityTests {
    @Test func spoofedLocalhostOriginPrefixIsRejected() async throws {
        let harness = try await GatewayTests().makeHarness()
        defer { Task { await harness.gateway.stop() } }
        await harness.gateway.setActionHandler { _, _ in (200, ["ok": true]) }

        let mcpURL = URL(string: ActionServer.path, relativeTo: harness.base)!.absoluteURL
        for evilOrigin in [
            "http://127.0.0.1.evil.com",
            "http://localhost.attacker.example",
            "http://localhost@evil.com",
            "https://evil.com",
        ] {
            var req = URLRequest(url: mcpURL)
            req.httpMethod = "POST"
            req.setValue(evilOrigin, forHTTPHeaderField: "Origin")
            req.httpBody = Data("{}".utf8)
            let (_, response) = try await URLSession.shared.data(for: req)
            #expect((response as? HTTPURLResponse)?.statusCode == 403, "Origin \(evilOrigin) must be 403")
        }

        for okOrigin in ["http://127.0.0.1", "http://127.0.0.1:8080", "http://localhost", "http://localhost:3000", "http://[::1]:9000", "null"] {
            var req = URLRequest(url: mcpURL)
            req.httpMethod = "POST"
            req.setValue(okOrigin, forHTTPHeaderField: "Origin")
            req.httpBody = Data("{}".utf8)
            let (_, response) = try await URLSession.shared.data(for: req)
            #expect((response as? HTTPURLResponse)?.statusCode == 200, "Origin \(okOrigin) should be allowed")
        }
    }
}

/// R2-D7 (R1 O2, KNOWN_ISSUES 59): Hostile ACP session updates from another session, duplicate
/// permission request ids, and tool_call_update for unknown tool calls must be ignored/rejected.
@Suite(.serialized) struct HostileACPStrictTests {
    @Test func hostileForeignSessionDuplicateRequestAndUnknownToolUpdateAreFiltered() async throws {
        let folder = temporaryDirectory()
        let session = try await FakeACPAdapter().openSession(
            ConnectionConfig(agentID: "a", executable: Fixtures.fakeAgent, modelID: nil, profileDirectory: folder,
                             gatewayBaseURL: nil, gatewayToken: nil, contextLength: 8_192, allowCommands: false, home: folder),
            workingDirectory: folder)
        var text = "", asks: [PermissionAsk] = [], updates: [String] = []
        for try await event in await session.prompt("HOSTILE") {
            switch event {
            case .text(let part, _): text += part
            case .permission(let ask):
                asks.append(ask)
                // Only answer after the turn yields, simulating a pending card when the duplicate arrives.
            case .toolUpdate(let id, _, _): updates.append(id)
            default: break
            }
        }
        #expect(!text.contains("OTHER-SESSION"), "Updates for another sessionId must be ignored")
        #expect(asks.filter { $0.requestID == "79" }.count == 1, "Duplicate pending permission requestID must not create two cards")
        #expect(!updates.contains("never-started"), "tool_call_update for unknown toolCallId must be ignored")
        await session.close()
    }
}
