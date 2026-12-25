import Foundation
import Testing
@testable import ShadowCodeKit

/// Project Crucible R29 fail-first regression tests (SC29-01 through SC29-05).
@Suite(.serialized) struct CrucibleR29Tests {
    // MARK: SC29-01: PiRPCSession & AppServerSession EOF liveness + bounded approval bursts

    @Test func piSessionBoundsApprovalBurstAndDetectsEOFBeforeExit() async throws {
        let dir = temporaryDirectory("r29-pi")
        let script = dir.appendingPathComponent("burst_pi.py")
        let python = """
        import json, os, select, sys, time
        buf = b""
        def read_line(timeout=None):
            global buf
            deadline = None if timeout is None else time.monotonic() + timeout
            while b"\\n" not in buf:
                wait = None if deadline is None else max(0.0, deadline - time.monotonic())
                if deadline is not None and wait <= 0.0:
                    return None
                if not select.select([0], [], [], wait)[0]:
                    return None
                chunk = os.read(0, 4096)
                if not chunk:
                    return None
                buf += chunk
            line, buf = buf.split(b"\\n", 1)
            return line.decode("utf-8")
        while True:
            line = read_line()
            if line is None:
                break
            msg = json.loads(line)
            t = msg.get("type")
            if t == "get_state":
                print(json.dumps({"type": "response", "id": msg["id"], "success": True, "data": {}}), flush=True)
            elif t == "prompt":
                print(json.dumps({"type": "response", "id": msg["id"], "success": True, "data": {}}), flush=True)
                text = msg.get("message", "")
                if text == "BURST":
                    for i in range(10):
                        cid = f"c-{i}"
                        print(json.dumps({"type": "tool_execution_start", "toolCallId": cid, "toolName": "read", "args": {"path": "a.txt"}}), flush=True)
                        print(json.dumps({"type": "extension_ui_request", "id": f"d-{i}", "method": "select", "title": f"shadowcode-approval:{cid}"}), flush=True)
                    replies = []
                    for _ in range(6):
                        raw = read_line(2.0)
                        if raw is None:
                            break
                        r = json.loads(raw)
                        replies.append(r.get("value") or ("cancelled" if r.get("cancelled") else ""))
                    print(json.dumps({"type": "message_start", "message": {"role": "assistant"}}), flush=True)
                    print(json.dumps({"type": "message_update", "assistantMessageEvent": {"type": "text_delta", "delta": ",".join(replies)}}), flush=True)
                    print(json.dumps({"type": "agent_settled", "aborted": False}), flush=True)
                elif text == "EOF_HOLD":
                    sys.stdout.close()
                    time.sleep(5)
                    break
        """
        try Data(python.utf8).write(to: script)
        let spec = LaunchSpec(executable: URL(fileURLWithPath: "/usr/bin/python3"), arguments: ["-I", script.path],
                              environment: LaunchSpec.baseEnvironment(home: dir.path), workingDirectory: dir, grace: 1)
        let session = try await PiRPCSession.start(spec: spec, workingDirectory: dir, stderrLog: nil, knownSecrets: [], timeout: .seconds(10))

        // 1. Burst of 10 approval dialogs must be capped at 4 outstanding; the 6 overflow dialogs are immediately rejected.
        var cards = 0
        var reply = ""
        for try await event in await session.prompt("BURST") {
            if case .permission = event { cards += 1 }
            if case .text(let part, _) = event { reply += part }
        }
        #expect(cards == 4)
        #expect(reply.split(separator: ",").count == 6)

        // 2. Closing stdout while the child sleeps must immediately mark isAlive == false and fail follow-up prompts.
        do {
            for try await _ in await session.prompt("EOF_HOLD") {}
        } catch {}
        #expect(await session.isAlive == false)
        let started = ContinuousClock.now
        await #expect(throws: ShadowError.self) {
            for try await _ in await session.prompt("AFTER_EOF") {}
        }
        #expect(started.duration(to: .now) < .seconds(2))
        await session.close()
    }

    @Test func appServerSessionBoundsApprovalBurstAndDetectsEOFBeforeExit() async throws {
        let dir = temporaryDirectory("r29-oi")
        let script = dir.appendingPathComponent("burst_oi.py")
        let python = """
        import json, os, select, sys, time
        buf = b""
        def read_line(timeout=None):
            global buf
            deadline = None if timeout is None else time.monotonic() + timeout
            while b"\\n" not in buf:
                wait = None if deadline is None else max(0.0, deadline - time.monotonic())
                if deadline is not None and wait <= 0.0:
                    return None
                if not select.select([0], [], [], wait)[0]:
                    return None
                chunk = os.read(0, 4096)
                if not chunk:
                    return None
                buf += chunk
            line, buf = buf.split(b"\\n", 1)
            return line.decode("utf-8")
        while True:
            line = read_line()
            if line is None:
                break
            msg = json.loads(line)
            m = msg.get("method")
            if m == "initialize":
                print(json.dumps({"id": msg["id"], "result": {}}), flush=True)
            elif m == "thread/start":
                print(json.dumps({"id": msg["id"], "result": {"thread": {"id": "t1"}}}), flush=True)
            elif m == "turn/start":
                print(json.dumps({"id": msg["id"], "result": {"turn": {"id": "turn1"}}}), flush=True)
                text = msg["params"]["input"][0]["text"]
                if text == "BURST":
                    for i in range(10):
                        print(json.dumps({"id": 100 + i, "method": "item/commandExecution/requestApproval",
                                          "params": {"itemId": f"cmd-{i}", "command": f"echo {i}"}}), flush=True)
                    replies = []
                    for _ in range(6):
                        raw = read_line(2.0)
                        if raw is None:
                            break
                        r = json.loads(raw)
                        replies.append(r.get("result", {}).get("decision", ""))
                    print(json.dumps({"method": "item/agentMessage/delta", "params": {"delta": ",".join(replies)}}), flush=True)
                    print(json.dumps({"method": "turn/completed", "params": {"turn": {"status": "completed"}}}), flush=True)
                elif text == "EOF_HOLD":
                    sys.stdout.close()
                    time.sleep(5)
                    break
        """
        try Data(python.utf8).write(to: script)
        let spec = LaunchSpec(executable: URL(fileURLWithPath: "/usr/bin/python3"), arguments: ["-I", script.path],
                              environment: LaunchSpec.baseEnvironment(home: dir.path), workingDirectory: dir, grace: 1)
        let session = try await AppServerSession.start(spec: spec, workingDirectory: dir, stderrLog: nil, knownSecrets: [],
                                                       allowCommands: true, timeout: .seconds(10))

        // 1. Burst of 10 approval requests must be capped at 4 outstanding; the 6 overflow requests are immediately declined.
        var cards = 0
        var reply = ""
        for try await event in await session.prompt("BURST") {
            if case .permission = event { cards += 1 }
            if case .text(let part, _) = event { reply += part }
        }
        #expect(cards == 4)
        #expect(reply == Array(repeating: "decline", count: 6).joined(separator: ","))

        // 2. Closing stdout while the child sleeps must immediately mark isAlive == false and fail follow-up prompts.
        do {
            for try await _ in await session.prompt("EOF_HOLD") {}
        } catch {}
        #expect(await session.isAlive == false)
        let started = ContinuousClock.now
        await #expect(throws: ShadowError.self) {
            for try await _ in await session.prompt("AFTER_EOF") {}
        }
        #expect(started.duration(to: .now) < .seconds(2))
        await session.close()
    }

    // MARK: SC29-02: RuntimeInstall.run honours Task cancellation and stops child process

    @Test func runtimeInstallRunStopsChildPromptlyOnTaskCancellation() async throws {
        let started = ContinuousClock.now
        let task = Task {
            try await RuntimeInstall.run(("/bin/sleep", ["6"]), environment: ["PATH": "/usr/bin:/bin"],
                                         what: "sleep", timeout: .seconds(10))
        }
        try await Task.sleep(for: .milliseconds(150))
        task.cancel()
        do {
            try await task.value
            Issue.record("Expected cancellation")
        } catch is CancellationError {
            // Expected
        } catch {
            Issue.record("Expected CancellationError, got \(error)")
        }
        #expect(started.duration(to: .now) < .seconds(3))
    }

    // MARK: SC29-03: ModelDownloader refuses path traversal in fileName and HTTP downgrade redirects

    @Test func modelDownloaderRefusesPathTraversalInFileName() async throws {
        let dir = temporaryDirectory("r29-dl")
        let downloader = ModelDownloader()
        for bad in ["../escape.gguf", "sub/model.gguf", "", ".", "..", "a\0b.gguf", "/etc/passwd"] {
            do {
                _ = try await downloader.download(
                    id: "bad-\(UUID().uuidString)", name: "Bad",
                    from: URL(string: "http://127.0.0.1:9/model.gguf")!,
                    fileName: bad, sizeBytes: 4, sha256: String(repeating: "a", count: 64),
                    into: dir) { _ in }
                Issue.record("Expected invalidInput for \(bad)")
            } catch ShadowError.invalidInput {
                // Expected: rejected before touching disk or network
            } catch {
                Issue.record("Expected ShadowError.invalidInput for \(bad), got \(error)")
            }
        }
    }

    @Test func modelDownloaderRefusesRedirectToNonLoopbackHTTP() async throws {
        let dir = temporaryDirectory("r29-redir")
        let portFile = dir.appendingPathComponent("port")
        let serverScript = dir.appendingPathComponent("redir.py")
        let python = """
        import http.server, socketserver, sys
        class H(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                self.send_response(302)
                self.send_header("Location", "http://not-loopback.invalid/evil.gguf")
                self.end_headers()
            def log_message(self, *args): pass
        s = socketserver.TCPServer(("127.0.0.1", 0), H)
        open(sys.argv[1], "w").write(str(s.server_address[1]))
        s.handle_request()
        s.server_close()
        """
        try Data(python.utf8).write(to: serverScript)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        proc.arguments = ["-I", serverScript.path, portFile.path]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try proc.run()
        defer {
            if proc.isRunning { proc.terminate() }
            var st: Int32 = 0
            _ = waitpid(proc.processIdentifier, &st, 0)
        }
        let deadline = Date.now.addingTimeInterval(5)
        var port: String?
        while Date.now < deadline {
            if let text = try? String(contentsOf: portFile, encoding: .utf8), !text.isEmpty { port = text; break }
            try await Task.sleep(for: .milliseconds(20))
        }
        let bound = try #require(port)
        let downloader = ModelDownloader()
        let started = ContinuousClock.now
        do {
            _ = try await downloader.download(
                id: "redir-test", name: "Redir",
                from: URL(string: "http://127.0.0.1:\(bound)/model.gguf")!,
                fileName: "model.gguf", sizeBytes: 4, sha256: String(repeating: "a", count: 64),
                into: dir) { _ in }
            Issue.record("Expected redirect refusal")
        } catch let error as ShadowError {
            #expect(error.localizedDescription.contains("HTTPS"), "Got: \(error.localizedDescription)")
        }
        // Must refuse immediately on redirect instead of following to a disallowed host.
        #expect(started.duration(to: .now) < .seconds(5))
    }

    // MARK: SC29-04: LoopbackReceiver.stop() wakes waiting callback promptly

    @Test func loopbackReceiverStopWakesWaiterPromptly() async throws {
        let receiver = LoopbackReceiver()
        try await receiver.start()
        let started = ContinuousClock.now
        let waiter = Task {
            try await receiver.waitForCallback(timeout: .seconds(4))
        }
        try await Task.sleep(for: .milliseconds(100))
        receiver.stop()
        await #expect(throws: CancellationError.self) {
            _ = try await waiter.value
        }
        #expect(started.duration(to: .now) < .seconds(2))
    }

    // MARK: SC29-05: LinkPolicy refuses file:// URLs with a remote host

    @Test func linkPolicyRefusesRemoteFileHost() throws {
        let root = temporaryDirectory("r29-link")
        let pdf = root.appendingPathComponent("report.pdf")
        try Data("%PDF-1.4\n".utf8).write(to: pdf)
        let local = URL(fileURLWithPath: pdf.path)
        #expect(LinkPolicy.decide(local, dataRoot: root) == .open)
        let remote = try #require(URL(string: "file://evil.example" + pdf.path))
        if case .refuse = LinkPolicy.decide(remote, dataRoot: root) {
            // Expected
        } else {
            Issue.record("Expected remote file:// host to be refused")
        }
    }
}
