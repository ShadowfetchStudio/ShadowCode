import Foundation
import Testing
@testable import ShadowCodeKit

/// Regression tests for defects uncovered in Crucible Round 21 (2026-12-20).
@Suite(.serialized) struct CrucibleR21Tests {

    // MARK: - R21-1 (Critical): Coordinator.requestApproval actor-reentrancy deadlock

    @Test func approvalExpiryDuringOpenDoesNotDeadlockCoordinatorOrSessionQueue() async throws {
        let setup = try await CoordinatorTests().make()
        defer { Task { await setup.coordinator.shutdown() } }

        // Deterministically expire the approval during the actor-reentrancy window
        // (after store.openApproval commits and before approvalWaiters[task.id] is registered).
        let coordinator = setup.coordinator
        await coordinator.setBeforeApprovalWait { approvalID in
            await coordinator.expire(approvalID)
        }

        let first = try #require(try await coordinator.send("EDIT note-reentrancy.txt", roomID: setup.room.id).first)
        let firstDone = try await eventually(.seconds(5)) {
            guard let state = try await coordinator.tasks(roomID: setup.room.id).first(where: { $0.id == first.id })?.state else { return false }
            return state.isTerminal
        }
        #expect(firstDone, "Task deadlocked when expire() interleaved before approvalWaiters registration")

        // Verify the agent's TurnQueue is not wedged: a follow-up turn must dispatch and finish.
        await coordinator.setBeforeApprovalWait(nil)
        let followUp = try #require(try await coordinator.send("Hello after expiry", roomID: setup.room.id).first)
        let followUpDone = try await eventually(.seconds(5)) {
            try await coordinator.tasks(roomID: setup.room.id).first(where: { $0.id == followUp.id })?.state == .succeeded
        }
        #expect(followUpDone, "Follow-up turn was wedged behind a deadlocked approval")
    }

    // MARK: - R21-2 (High): PathGuard dangling symlink escape & symlink/.. traversal

    @Test func pathGuardRejectsDanglingSymlinkEscapeAndSymlinkTraversal() throws {
        let base = temporaryDirectory("pathguard-r21")
        let root = base.appendingPathComponent("workspace")
        let outside = base.appendingPathComponent("outside")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)

        let guardian = PathGuard(root: root)

        // Dangling symlink pointing to a not-yet-created file outside workspace.
        let danglingFile = root.appendingPathComponent("link.txt")
        try FileManager.default.createSymbolicLink(atPath: danglingFile.path, withDestinationPath: outside.appendingPathComponent("created.txt").path)
        #expect(guardian.resolve("link.txt") == nil)
        #expect(!guardian.contains("link.txt"))

        // Dangling directory symlink pointing to a not-yet-created directory outside workspace.
        let danglingDir = root.appendingPathComponent("dirlink")
        try FileManager.default.createSymbolicLink(atPath: danglingDir.path, withDestinationPath: outside.appendingPathComponent("newdir").path)
        #expect(guardian.resolve("dirlink/sub.txt") == nil)
        #expect(!guardian.contains("dirlink/sub.txt"))

        // Existing symlink followed by ".." traversal out of workspace.
        let outsideSub = outside.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: outsideSub, withIntermediateDirectories: true)
        let subLink = root.appendingPathComponent("sublink")
        try FileManager.default.createSymbolicLink(atPath: subLink.path, withDestinationPath: outsideSub.path)
        #expect(guardian.resolve("sublink/../secret.txt") == nil)

        // Symlink loop must fail closed instead of looping forever.
        try FileManager.default.createSymbolicLink(atPath: root.appendingPathComponent("loopA").path, withDestinationPath: "loopB")
        try FileManager.default.createSymbolicLink(atPath: root.appendingPathComponent("loopB").path, withDestinationPath: "loopA")
        #expect(guardian.resolve("loopA") == nil)

        // Valid in-workspace non-existent file still resolves inside workspace.
        let valid = guardian.resolve("newdir/file.txt")
        #expect(valid != nil)
        #expect(valid?.path.hasPrefix(guardian.root.path + "/") == true)

        // macOS symlinked system roots (/tmp -> /private/tmp, /var -> /private/var) must stay consistent.
        let tmpGuard = PathGuard(root: URL(fileURLWithPath: "/tmp"))
        #expect(tmpGuard.contains("notes.txt"))
        #expect(tmpGuard.contains("/tmp/sub/new.txt"))
        #expect(tmpGuard.contains("/private/tmp/sub/new.txt"))
        #expect(!tmpGuard.contains("../etc/hosts"))
    }

    // MARK: - R21-3 (High): Out-of-workspace Move targets & unsafe pre-reads

    @Test func openClawAndAppServerMarkOutOfWorkspaceMoveTargetsOutsideWorkspace() async throws {
        let base = temporaryDirectory("move-r21")
        let root = base.appendingPathComponent("workspace")
        let outside = base.appendingPathComponent("outside")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try "hello\n".write(to: root.appendingPathComponent("inside.txt"), atomically: true, encoding: .utf8)
        let secret = outside.appendingPathComponent("secret.txt")
        try "TOP_SECRET_VALUE\n".write(to: secret, atomically: true, encoding: .utf8)

        let guardian = PathGuard(root: root)
        let outsideTarget = outside.appendingPathComponent("escaped.txt").path

        // OpenClaw apply_patch *** Move to: outside
        let patch = """
        *** Begin Patch
        *** Update File: inside.txt
        *** Move to: \(outsideTarget)
        @@
        -hello
        +moved
        *** End Patch
        """
        let openClawAsk = OpenClawToolPreview.ask(
            requestID: "r1",
            tool: "apply_patch",
            params: ["input": .string(patch)],
            workspace: guardian
        )
        #expect(!openClawAsk.diffs.isEmpty)
        #expect(openClawAsk.diffs.contains { !$0.insideWorkspace }, "Move to outside workspace must mark diff outside workspace")

        // OpenClaw Delete File outside workspace must not read out-of-workspace secret bytes into diff.
        let deletePatch = """
        *** Begin Patch
        *** Delete File: \(secret.path)
        *** End Patch
        """
        let deleteAsk = OpenClawToolPreview.ask(
            requestID: "r2",
            tool: "apply_patch",
            params: ["input": .string(deletePatch)],
            workspace: guardian
        )
        #expect(deleteAsk.diffs.first?.insideWorkspace == false)
        #expect(deleteAsk.diffs.first?.oldText?.contains("TOP_SECRET_VALUE") != true)

        // AppServerSession fileAsk with move_path outside workspace.
        let session = try await OpenInterpreterTests().session(root)
        defer { Task { await session.close() } }
        let moveChanges: JSONValue = .array([.object([
            "path": .string("inside.txt"),
            "kind": .object(["type": .string("update"), "move_path": .string(outsideTarget)]),
            "diff": .string("@@ -1 +1 @@\n-hello\n+moved\n"),
        ])])
        let appServerAsk = await session.fileAsk(requestID: "r3", changes: moveChanges, reason: nil)
        #expect(!appServerAsk.diffs.isEmpty)
        #expect(appServerAsk.diffs.contains { !$0.insideWorkspace }, "move_path outside workspace must mark diff outside workspace")
        #expect(appServerAsk.alsoNames == [outsideTarget])

        // AppServerSession must not pre-read out-of-workspace secret files into diffs.
        let deleteChanges: JSONValue = .array([.object([
            "path": .string(secret.path),
            "kind": .object(["type": .string("delete")]),
            "diff": .string(""),
        ])])
        let outsideDelete = await session.fileAsk(requestID: "r4", changes: deleteChanges, reason: nil)
        #expect(outsideDelete.diffs.first?.insideWorkspace == false)
        #expect(outsideDelete.diffs.first?.oldText?.contains("TOP_SECRET_VALUE") != true)
    }

    // MARK: - R21-4 (High): Gateway maxConnections bypass during drain & stop() handler leaks

    @Test func gatewayEnforcesMaxConnectionsDuringHalfOpenDrainAndCancelsOnStop() async throws {
        let harness = try await GatewayTests().makeHarness {
            $0.maxConnections = 3
            $0.requestReadTimeout = .seconds(5)
        }
        defer { Task { await harness.gateway.stop() } }
        let port = UInt16(harness.base.port!)

        // Open 12 sockets, send a valid fast request, read the response, and keep client sockets open (no FIN).
        // Because the server still holds sockets open in http.finish(), connections past maxConnections must be refused.
        var sockets: [Int32] = []
        defer { for fd in sockets where fd >= 0 { close(fd) } }
        let req = "GET /v1/models HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n"
        for _ in 0..<12 {
            let fd = GatewayConnectionLimitTests.connectLoopback(port: port)
            sockets.append(fd)
            if fd >= 0 { _ = req.withCString { send(fd, $0, strlen($0), 0) } }
        }
        #expect(try await eventually(.seconds(3)) { await harness.gateway.stats.refusedConnections >= 7 },
                "Half-open draining connections must count against maxConnections")
        #expect(await harness.gateway.openSockets <= 3)

        // Close half-open sockets and verify stop() cancels an in-flight toolApproval handler promptly.
        for fd in sockets where fd >= 0 { close(fd) }
        sockets.removeAll()
        #expect(try await eventually(.seconds(4)) { await harness.gateway.openSockets == 0 })

        let (enteredStream, entered) = AsyncStream.makeStream(of: Void.self)
        let (cancelledStream, cancelled) = AsyncStream.makeStream(of: Void.self)
        await harness.gateway.setToolApprovalHandler { _, _ in
            entered.yield()
            do {
                try await Task.sleep(for: .seconds(30))
            } catch {
                cancelled.yield()
            }
            return .deny("cancelled")
        }

        let approvalFD = GatewayConnectionLimitTests.connectLoopback(port: port)
        defer { if approvalFD >= 0 { close(approvalFD) } }
        let body = #"{"tool":"edit"}"#
        let post = "POST \(ToolApprovalRequest.path) HTTP/1.1\r\nHost: 127.0.0.1\r\nAuthorization: Bearer \(harness.token)\r\nContent-Length: \(body.utf8.count)\r\n\r\n\(body)"
        _ = post.withCString { send(approvalFD, $0, strlen($0), 0) }
        for await _ in enteredStream { break }

        let stopStart = ContinuousClock.now
        await harness.gateway.stop()
        let sawCancel = await withTaskGroup(of: Bool.self) { group in
            group.addTask { for await _ in cancelledStream { return true }; return false }
            group.addTask { try? await Task.sleep(for: .seconds(2)); return false }
            let result = await group.next() ?? false
            group.cancelAll()
            return result
        }
        #expect(sawCancel, "gateway.stop() must cancel active toolApproval handlers")
        #expect(ContinuousClock.now - stopStart < .seconds(2))
        #expect(try await eventually(.seconds(2)) { await harness.gateway.openConnections == 0 })
    }

    // MARK: - R21-5 (High): T3OAuth.discover revocation_endpoint and scheme/port validation

    private final class MockOAuthProtocol: URLProtocol, @unchecked Sendable {
        nonisolated(unsafe) static var handler: ((URLRequest) -> (Int, Data))?
        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func startLoading() {
            guard let url = request.url, let (status, data) = Self.handler?(request) else {
                client?.urlProtocol(self, didFailWithError: URLError(.badURL))
                return
            }
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        }
        override func stopLoading() {}
    }

    @Test func t3OAuthDiscoverRejectsForeignRevocationAndSchemeOrPortMismatch() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockOAuthProtocol.self]
        let session = URLSession(configuration: config)
        defer { MockOAuthProtocol.handler = nil; session.invalidateAndCancel() }

        let mcpURL = URL(string: "https://t3.example.test:443/mcp")!

        func runDiscover(authMeta: [String: JSONValue]) async throws -> T3OAuth.AuthorizationServer {
            let resourceData = try JSONValue.object([
                "resource": .string(mcpURL.absoluteString),
                "authorization_servers": .array([.string("https://t3.example.test:443")]),
            ]).encoded()
            let authData = try JSONValue.object(authMeta).encoded()
            MockOAuthProtocol.handler = { req in
                if req.url?.path.contains("oauth-protected-resource") == true { return (200, resourceData) }
                return (200, authData)
            }
            return try await T3OAuth.discover(mcpURL: mcpURL, session: session)
        }

        // Foreign revocation_endpoint must be rejected.
        await #expect(throws: ShadowError.self) {
            _ = try await runDiscover(authMeta: [
                "issuer": "https://t3.example.test:443",
                "authorization_endpoint": "https://t3.example.test:443/authorize",
                "token_endpoint": "https://t3.example.test:443/token",
                "registration_endpoint": "https://t3.example.test:443/register",
                "revocation_endpoint": "https://evil.example.test/revoke",
                "code_challenge_methods_supported": ["S256"],
            ])
        }

        // Scheme downgrade (https -> http) on token_endpoint must be rejected.
        await #expect(throws: ShadowError.self) {
            _ = try await runDiscover(authMeta: [
                "issuer": "https://t3.example.test:443",
                "authorization_endpoint": "https://t3.example.test:443/authorize",
                "token_endpoint": "http://t3.example.test:443/token",
                "registration_endpoint": "https://t3.example.test:443/register",
                "code_challenge_methods_supported": ["S256"],
            ])
        }

        // Non-HTTP scheme (file://) on authorization_endpoint must be rejected.
        await #expect(throws: ShadowError.self) {
            _ = try await runDiscover(authMeta: [
                "issuer": "https://t3.example.test:443",
                "authorization_endpoint": "file://t3.example.test/authorize",
                "token_endpoint": "https://t3.example.test:443/token",
                "registration_endpoint": "https://t3.example.test:443/register",
                "code_challenge_methods_supported": ["S256"],
            ])
        }

        // Port mismatch on registration_endpoint must be rejected.
        await #expect(throws: ShadowError.self) {
            _ = try await runDiscover(authMeta: [
                "issuer": "https://t3.example.test:443",
                "authorization_endpoint": "https://t3.example.test:443/authorize",
                "token_endpoint": "https://t3.example.test:443/token",
                "registration_endpoint": "https://t3.example.test:8443/register",
                "code_challenge_methods_supported": ["S256"],
            ])
        }
    }

    // MARK: - R21-6 (High): PiAdapter JS gate symlink and ~/ escape

    @Test func piGateBlocksTildeAndSymlinkEscapesOutsideWorkspace() throws {
        let base = temporaryDirectory("pigate-r21")
        let cwd = base.appendingPathComponent("workspace")
        let outside = base.appendingPathComponent("outside")
        try FileManager.default.createDirectory(at: cwd, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        try "ok".write(to: cwd.appendingPathComponent("ok.txt"), atomically: true, encoding: .utf8)
        try "secret".write(to: outside.appendingPathComponent("secret.txt"), atomically: true, encoding: .utf8)
        try FileManager.default.createSymbolicLink(atPath: cwd.appendingPathComponent("escape").path, withDestinationPath: outside.path)
        try FileManager.default.createSymbolicLink(atPath: cwd.appendingPathComponent("dangling").path, withDestinationPath: outside.appendingPathComponent("future.txt").path)

        let gateURL = base.appendingPathComponent("gate.mjs")
        try PiAdapter.gate.write(to: gateURL, atomically: true, encoding: .utf8)

        let runner = """
        import gate from \(try String(decoding: JSONEncoder().encode(gateURL.path), as: UTF8.self));
        const cwd = \(try String(decoding: JSONEncoder().encode(cwd.path), as: UTF8.self));
        let handler;
        gate({ on(ev, fn) { if (ev === "tool_call") handler = fn; } });
        async function askedFor(p) {
          let asked = false;
          const ctx = { cwd, ui: { async select() { asked = true; return "Decline"; } } };
          await handler({ toolName: "read", toolCallId: "1", input: { path: p } }, ctx);
          return asked;
        }
        const results = {
          tilde: await askedFor("~/.ssh/id_rsa"),
          tildeRoot: await askedFor("~"),
          symlink: await askedFor("escape/secret.txt"),
          dangling: await askedFor("dangling"),
          inside: await askedFor("ok.txt"),
        };
        console.log(JSON.stringify(results));
        """
        let runnerURL = base.appendingPathComponent("run.mjs")
        try runner.write(to: runnerURL, atomically: true, encoding: .utf8)

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        proc.arguments = ["node", runnerURL.path]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        try proc.run()
        proc.waitUntilExit()
        #expect(proc.terminationStatus == 0)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let json = try JSONValue.decode(data)
        #expect(json["tilde"].bool == true, "Pi gate must ask approval for ~/.ssh/id_rsa")
        #expect(json["tildeRoot"].bool == true, "Pi gate must ask approval for ~")
        #expect(json["symlink"].bool == true, "Pi gate must ask approval for symlink escaping workspace")
        #expect(json["dangling"].bool == true, "Pi gate must ask approval for dangling symlink escaping workspace")
        #expect(json["inside"].bool == false, "Pi gate should still allow normal workspace read")
    }

    // MARK: - R21-7 (Medium-High): LinkPolicy symlink target extension check

    @Test func linkPolicyChecksResolvedTargetExtensionNotSymlinkExtension() throws {
        let root = temporaryDirectory("linkpolicy-r21")
        let payload = root.appendingPathComponent("payload.command")
        try "#!/bin/sh\necho hi\n".write(to: payload, atomically: true, encoding: .utf8)
        let disguise = root.appendingPathComponent("report.pdf")
        try FileManager.default.createSymbolicLink(atPath: disguise.path, withDestinationPath: payload.path)

        #expect(LinkPolicy.decide(disguise, dataRoot: root) != .open)
    }

    // MARK: - R21-8 (Medium): DownloadStaging 0-byte crash lease recovery

    @Test func downloadStagingRecoversFromEmptyLeaseFileLeftByCrash() throws {
        let folder = temporaryDirectory("download-lease-r21")
        let destination = folder.appendingPathComponent("model.gguf")
        let key = FileHash.sha256(data: Data(destination.lastPathComponent.utf8))
        let lease = folder.appendingPathComponent(".shadowcode-\(key).download")
        try Data().write(to: lease)

        let staging = try DownloadStaging(destination: destination)
        defer { staging.finish() }
        #expect(staging.ownsFiles)
        #expect(FileManager.default.fileExists(atPath: staging.file.path))
    }

    // MARK: - R21-9 (Medium): Redactor JSON-formatted secrets & ShadowCode local/tools tokens

    @Test func redactorRedactsJSONSecretsAndShadowCodeTokens() {
        let input = #"{"api_key": "super_secret_1234", "token": "tok_secret_value_99", "a": "sc-local-abcdefghijklmnopqrstuvwxyz012345", "b": "sc-tools-abcdefghijklmnopqrstuvwxyz012345"}"#
        let redacted = Redactor.redact(input)
        #expect(!redacted.contains("super_secret_1234"))
        #expect(!redacted.contains("tok_secret_value_99"))
        #expect(!redacted.contains("sc-local-abcdefghijklmnopqrstuvwxyz012345"))
        #expect(!redacted.contains("sc-tools-abcdefghijklmnopqrstuvwxyz012345"))
    }
}
