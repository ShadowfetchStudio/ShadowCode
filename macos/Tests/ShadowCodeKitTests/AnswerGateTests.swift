import Foundation
import Synchronization
import Testing
@testable import ShadowCodeKit

/// SC-079: once a turn's gate is closed, no kind of session tells its agent yes, even when the
/// session itself has not heard of Stop yet.
@Suite(.serialized, .timeLimit(.minutes(1))) struct AnswerGateTests {
    static let before = "def add(a, b):\n    return a - b\n"

    enum Path: String, CaseIterable, Sendable { case acp, pi, appServer, openClawGuard, openClawInner, action, actionInner }

    private func project() throws -> URL {
        let folder = temporaryDirectory()
        try Data(Self.before.utf8).write(to: folder.appendingPathComponent("calc.py"))
        return folder
    }

    private func spec(_ folder: URL, _ script: String) -> LaunchSpec {
        LaunchSpec(executable: URL(fileURLWithPath: "/usr/bin/python3"), arguments: ["-I", Fixtures.directory.appendingPathComponent(script).path],
                   environment: LaunchSpec.baseEnvironment(home: folder.path), workingDirectory: folder, grace: 1)
    }

    private func acp(_ folder: URL) async throws -> ACPSession {
        try await ACPSession.start(spec: spec(folder, "fake_acp_agent.py"), workingDirectory: folder, stderrLog: nil, knownSecrets: [])
    }

    /// Runs one turn that asks once, answers "allow" through `gate`, and says whether the session
    /// reported it as told and whether the change happened.
    private func turn(_ path: Path, gate: AnswerGate) async throws -> (told: Bool, happened: Bool) {
        let folder = try project()
        func changed() -> Bool { (try? String(contentsOf: folder.appendingPathComponent("calc.py"), encoding: .utf8)) != Self.before }
        func written() -> Bool { FileManager.default.fileExists(atPath: folder.appendingPathComponent("new.txt").path) }
        /// An agent that writes the file itself.
        func own(_ session: any AgentSession, _ prompt: String, _ option: String, _ happened: () -> Bool) async throws -> (Bool, Bool) {
            var told = false
            for try await event in await session.prompt(prompt) {
                if case .permission(let ask) = event { told = await session.answer(permission: ask.requestID, optionID: option, gate: gate) }
            }
            await session.close()
            return (told, happened())
        }
        func openClaw() async throws -> OpenClawSession {
            OpenClawSession(inner: try await acp(folder), agentID: "a", sessionKey: "k", workspace: PathGuard(root: folder),
                            runtime: OpenClawRuntime(), root: folder, broker: OpenClawGuardBroker())
        }
        let fetches = Mutex(0)
        func action() async throws -> ActionSession {
            ActionSession(inner: try await acp(folder), token: "fixture", toolbox: ActionToolbox(fetcher: WebFetcher { _, _ in fetches.withLock { $0 += 1 }; return false }),
                          context: .init(roomID: "r", documents: folder), broker: ActionBroker())
        }
        switch path {
        case .acp: return try await own(try await acp(folder), "EDIT new.txt", "allow", written)
        case .openClawInner: return try await own(try await openClaw(), "EDIT new.txt", "allow", written)
        case .actionInner: return try await own(try await action(), "EDIT new.txt", "allow", written)
        case .pi:
            return try await own(try await PiRPCSession.start(spec: spec(folder, "fake_pi_rpc.py"), workingDirectory: folder, stderrLog: nil, knownSecrets: [],
                                                              timeout: .seconds(20)), "edit", "allow_once", changed)
        case .appServer:
            return try await own(try await AppServerSession.start(spec: spec(folder, "fake_app_server.py"), workingDirectory: folder, stderrLog: nil, knownSecrets: [],
                                                                  allowCommands: false, timeout: .seconds(20)), "edit", "allow_once", changed)
        case .openClawGuard:
            let session = try await openClaw()
            var events = await session.prompt("HANG").makeAsyncIterator()
            _ = try await events.next()
            let asked = Task { await session.requestApproval(tool: "write", params: ["path": "new.txt", "content": "x"], toolCallID: nil) }
            try #require(try await eventually { await !session.pendingAskIDs.isEmpty })
            let told = await session.answer(permission: try #require(await session.pendingAskIDs.first), optionID: "allow_once", gate: gate)
            let decision = await asked.value
            await session.close()
            return (told, decision == .allow)
        case .action:
            let session = try await action()
            var events = await session.prompt("HANG").makeAsyncIterator()
            _ = try await events.next()
            let call = Task { await session.call(tool: "web_fetch", arguments: ["url": "http://127.0.0.1/"]) }
            try #require(try await eventually { await !session.pendingAskIDs.isEmpty })
            let told = await session.answer(permission: try #require(await session.pendingAskIDs.first), optionID: "allow_once", gate: gate)
            _ = await call.value
            await session.close()
            return (told, fetches.withLock { $0 } > 0)
        }
    }

    @Test(arguments: Path.allCases) func aClosedGateStopsTheAnswer(path: Path) async throws {
        let open = try await turn(path, gate: AnswerGate())
        #expect(open.told && open.happened)
        let gate = AnswerGate()
        gate.close()
        let closed = try await turn(path, gate: gate)
        #expect(!closed.told && !closed.happened)
    }

    @Test func closingWaitsForAnAnswerThatIsBeingWritten() async throws {
        let gate = AnswerGate(), log = Mutex<[String]>([])
        let writing = DispatchSemaphore(value: 0), go = DispatchSemaphore(value: 0)
        let answer = Thread {
            _ = gate.pass("allow") { option in
                writing.signal()
                go.wait()
                log.withLock { $0.append("sent \(option ?? "nothing")") }
                return true
            }
        }
        answer.start()
        await Task.detached { Self.wait(writing) }.value
        let closer = Thread { gate.close(); log.withLock { $0.append("closed") } }
        closer.start()
        try await Task.sleep(for: .milliseconds(50))
        go.signal()
        #expect(try await eventually { log.withLock { $0 } == ["sent allow", "closed"] })
        #expect(!gate.pass("allow") { $0 != nil })
    }

    private static func wait(_ semaphore: DispatchSemaphore) { semaphore.wait() }
}
