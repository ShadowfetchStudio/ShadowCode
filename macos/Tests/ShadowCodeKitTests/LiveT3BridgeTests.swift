import Foundation
import Testing
@testable import ShadowCodeKit

/// End-to-end against a real, isolated, throwaway T3 Code server (never the owner's): its
/// own data folder, port and auth, and no provider CLIs on PATH, so only the fake ACP
/// agent can run. Opt-in:
/// - SHADOWCODE_LIVE_T3_URL: the server's origin, e.g. http://127.0.0.1:47913
/// - SHADOWCODE_LIVE_T3_CLI: a script running T3 Code's own `t3` CLI against that server's data dir
/// - SHADOWCODE_LIVE_T3_PROJECT: a project folder registered with that server (threads start there)
/// - SHADOWCODE_LIVE_T3_BASE_DIR: that server's `--base-dir` (for pairing codes)
/// The person's approval in T3 Code's sign-in page is made through T3 Code's own decision
/// endpoint with a pairing code, which is what the page itself does.
@Suite(.serialized, .enabled(if: LiveT3.available)) struct LiveT3BridgeTests {
    @Test(.timeLimit(.minutes(5))) func connectsReadOnlyFollowsEventsAndMeasuresLatency() async throws {
        let live = try LiveT3()
        let store = try Store(url: temporaryDirectory().appendingPathComponent("db.sqlite"))
        let secrets = MemorySecretStore()
        let bridge = ShadowBridge(store: store, secrets: secrets)

        // 1. Sign in through T3 Code's official OAuth, choosing Read only.
        let start = ContinuousClock.now
        let authorize = try await bridge.beginSignIn(address: live.origin.absoluteString + "/mcp")
        try await live.approve(authorize, access: "read-only")
        let check = try await bridge.finishSignIn(timeout: .seconds(30))
        print("LIVE-T3 check passed=\(check.passed) duration=\(ContinuousClock.now - start) steps=\(check.steps.map { "\($0.name):\($0.passed):\($0.detail)" })")
        #expect(check.passed)
        let connection = try #require(await bridge.current().connection)
        #expect(connection.grantedScope == "orchestration:read")
        #expect(connection.supportsEvents)
        #expect(try secrets.read(connection.credentialAccount) != nil)

        // 2. Share one project only.
        let projects = await bridge.current().availableProjects
        print("LIVE-T3 projects=\(projects.map(\.title))")
        let project = try #require(projects.first { URL(fileURLWithPath: $0.workspaceRoot).standardizedFileURL.path == live.project.standardizedFileURL.path })
        try await bridge.setScope([project.id])
        #expect(try await eventually(.seconds(20)) { await bridge.current().link == .live })
        let before = await bridge.current().threads
        #expect(before.allSatisfy { $0.projectID == project.id })
        print("LIVE-T3 threads in scope=\(before.count)")

        // 3. Writes are refused by T3 Code too (not only by ShadowCode's allow-list).
        let client = MCPClient(url: connection.mcpURL, token: try #require(try secrets.read(connection.credentialAccount)), allowedTools: ["t3_thread_launch"])
        await #expect(throws: MCPError.self) {
            _ = try await client.callTool("t3_thread_launch", ["projectId": .string(project.id), "message": "x", "title": "x"])
        }

        // 4. A thread run elsewhere (T3 Code's own CLI, fake agent) reaches Mission Control by event.
        for round in 1...3 {
            let latenciesBefore = await bridge.current().latencies.count
            let launched = ContinuousClock.now
            let threadID = try live.startThread("ShadowBridge live round \(round)")
            #expect(try await eventually(.seconds(60)) { await bridge.current().latencies.count > latenciesBefore })
            let snapshot = await bridge.current()
            let latency = try #require(snapshot.latencies.last)
            let thread = snapshot.threads.first { $0.id == threadID }
            print("LIVE-T3 round=\(round) thread=\(threadID) status=\(thread?.status.raw ?? "-") event=\(latency.event) receivedMs=\(String(format: "%.1f", latency.receivedMs)) appliedMs=\(String(format: "%.1f", latency.appliedMs)) launchToApplied=\(ContinuousClock.now - launched)")
            #expect(thread != nil)
            #expect(try await store.bridgeThreads().contains { $0.id == threadID })
        }

        // 5. Disconnect revokes in T3 Code: the old token no longer works there.
        let token = try #require(try secrets.read(connection.credentialAccount))
        await bridge.disconnect()
        #expect(try secrets.read(connection.credentialAccount) == nil)
        let revoked = MCPClient(url: connection.mcpURL, token: token)
        await #expect(throws: MCPError.self) { _ = try await revoked.callTool("t3_project_list") }
        await bridge.stop()
    }
}

struct LiveT3 {
    static var available: Bool {
        let env = ProcessInfo.processInfo.environment
        return env["SHADOWCODE_LIVE_T3_URL"] != nil && env["SHADOWCODE_LIVE_T3_CLI"] != nil && env["SHADOWCODE_LIVE_T3_PROJECT"] != nil && env["SHADOWCODE_LIVE_T3_BASE_DIR"] != nil
    }

    let origin: URL
    let cli: URL
    let project: URL
    let baseDir: String

    init() throws {
        let env = ProcessInfo.processInfo.environment
        guard let origin = URL(string: env["SHADOWCODE_LIVE_T3_URL"] ?? ""), let host = origin.host, ["127.0.0.1", "localhost"].contains(host) else {
            throw ShadowError.invalidInput("SHADOWCODE_LIVE_T3_URL must be a loopback throwaway server")
        }
        self.origin = origin
        cli = URL(fileURLWithPath: env["SHADOWCODE_LIVE_T3_CLI"]!)
        project = URL(fileURLWithPath: env["SHADOWCODE_LIVE_T3_PROJECT"]!)
        baseDir = env["SHADOWCODE_LIVE_T3_BASE_DIR"] ?? ""
    }

    @discardableResult
    func run(_ arguments: [String], in directory: URL? = nil) throws -> String {
        let process = Process()
        process.executableURL = cli
        process.arguments = arguments
        if let directory { process.currentDirectoryURL = directory }
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw ShadowError.processFailed("t3 \(arguments.prefix(2).joined(separator: " ")) exited \(process.terminationStatus)") }
        return String(decoding: data, as: UTF8.self)
    }

    /// What the person does on T3 Code's sign-in page: choose an access level and enter a
    /// pairing code from T3 Code. Then the browser follows the redirect to ShadowCode.
    func approve(_ authorize: URL, access: String) async throws {
        let pairing = try JSONValue.decode(Data(run(["auth", "pairing", "create", "--base-dir", baseDir, "--scope", "orchestration:read", "--scope", "orchestration:operate", "--ttl", "5m", "--json"]).utf8))
        let code = try #require(pairing["credential"].string)
        let items = URLComponents(url: authorize, resolvingAgainstBaseURL: false)?.queryItems ?? []
        var authorization: [String: JSONValue] = [:]
        for item in items { authorization[item.name] = .string(item.value ?? "") }
        var request = URLRequest(url: origin.appendingPathComponent("oauth/mcp/decision"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONValue.object(["authorization": .object(authorization),
                                                 "decision": .object(["_tag": "pairing-code", "access": .string(access), "code": .string(code)])]).encoded()
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw ShadowError.processFailed("decision: \(String(decoding: data, as: UTF8.self))") }
        let redirect = try #require(URL(string: try JSONValue.decode(data)["redirectTo"].string ?? ""))
        _ = try await URLSession.shared.data(from: redirect)
    }

    /// Starts a thread on the fake ACP agent with T3 Code's own CLI and returns its ID.
    func startThread(_ message: String) throws -> String {
        let output = try run(["thread", "start", ".", message, "--provider", "fakeacp", "--model", "default", "--json"], in: project)
        let json = try JSONValue.decode(Data(output.utf8))
        return try #require(json["threadId"].string)
    }
}
