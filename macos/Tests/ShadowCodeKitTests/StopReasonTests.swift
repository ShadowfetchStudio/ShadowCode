import Foundation
import Testing
@testable import ShadowCodeKit

/// SC-011: every way each agent's connection can end a turn, and what the task then shows.
/// The rows run the session type the adapter opens, against its scripted stand-in.
@Suite(.serialized, .timeLimit(.minutes(2))) struct StopReasonTests {
    struct Ending: Sendable {
        /// What the agent sends at the end, as its stand-in understands it.
        var sends: String
        var state: TaskState
        /// Part of the reason shown when it isn't Done.
        var says = ""
    }

    /// Opens the stand-in with the real adapter's profile and session type.
    struct StandIn: AgentAdapter {
        let real: any AgentAdapter
        let open: @Sendable (URL) async throws -> any AgentSession
        var kind: AgentKind { real.kind }
        var role: ConnectionRole { real.role }
        var capabilities: AdapterCapabilities { real.capabilities }
        var profile: AdapterProfile { real.profile }
        func detect(home: URL) async -> Detection { Detection(state: .ready, executable: Fixtures.fakeAgent) }
        func explanation() -> AdapterExplanation { real.explanation() }
        func check(_ config: ConnectionConfig) async -> HealthCheck { ScriptedRoom.passed }
        func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession { try await open(workingDirectory) }
    }

    /// The Agent Client Protocol: the answer to `session/prompt` is the finish, and it may carry a
    /// reason. The protocol's own words are used as they are; any other word is not guessed at.
    static let acp = [
        Ending(sends: #"ENDWITH {"stopReason": "end_turn"}"#, state: .succeeded),
        Ending(sends: "ENDWITH {}", state: .succeeded),
        Ending(sends: #"ENDWITH {"stopReason": null}"#, state: .succeeded),
        Ending(sends: #"ENDWITH {"stopReason": "max_tokens"}"#, state: .failed, says: "length limit"),
        Ending(sends: #"ENDWITH {"stopReason": "max_turn_requests"}"#, state: .failed, says: "limit of steps"),
        Ending(sends: #"ENDWITH {"stopReason": "refusal"}"#, state: .failed, says: "refused"),
        Ending(sends: #"ENDWITH {"stopReason": "cancelled"}"#, state: .failed, says: "stopped before it finished"),
        Ending(sends: #"ENDWITH {"stopReason": "some_other_word"}"#, state: .failed, says: "some_other_word"),
        Ending(sends: "DIE", state: .failed),
    ]

    private static func piText(_ text: String) -> String {
        #"{"type": "message_update", "assistantMessageEvent": {"type": "text_delta", "delta": "\#(text)"}}"#
    }
    private static func piEnd(_ reason: String, error: String = "") -> String {
        #"{"type": "message_end", "message": {"role": "assistant", "stopReason": "\#(reason)", "errorMessage": "\#(error)"}}"#
    }
    private static let piSettled = #"{"type": "agent_settled", "aborted": false}"#

    /// Every kind is listed, so a new agent doesn't compile until its endings are written down.
    static func endings(_ kind: AgentKind) -> [Ending] {
        switch kind {
        case .hermes, .grok, .openclaw, .opencode, .goose, .nanobot: acp
        case .pi: [
            // `agent_settled` is the finish. It has no reason of its own.
            Ending(sends: "ENDWITH [\(piText("Half")), \(piEnd("stop")), \(piSettled)]", state: .succeeded),
            Ending(sends: #"ENDWITH [{"type": "agent_settled"}]"#, state: .succeeded),
            Ending(sends: "ENDWITH []", state: .succeeded),
            Ending(sends: #"ENDWITH [{"type": "agent_settled", "aborted": true}]"#, state: .failed, says: "stopped before it finished"),
            Ending(sends: "ENDWITH [\(piEnd("error", error: "connection refused")), \(piSettled)]", state: .failed, says: "connection refused"),
            // The last model request failed after some text had arrived.
            Ending(sends: "ENDWITH [\(piText("Half")), \(piEnd("error", error: "connection refused")), \(piSettled)]", state: .failed, says: "connection refused"),
            // A failed request that Pi repeated with success.
            Ending(sends: "ENDWITH [\(piEnd("error", error: "connection refused")), \(piText("All")), \(piEnd("stop")), \(piSettled)]", state: .succeeded),
        ]
        case .openinterpreter: [
            // `turn/completed` is the finish; the turn's status says how.
            Ending(sends: #"ENDWITH {"id": "turn-1", "status": "completed"}"#, state: .succeeded),
            Ending(sends: #"ENDWITH {"id": "turn-1"}"#, state: .succeeded),
            Ending(sends: #"ENDWITH {"id": "turn-1", "status": "failed", "error": {"message": "stream disconnected"}}"#, state: .failed, says: "stream disconnected"),
            Ending(sends: #"ENDWITH {"id": "turn-1", "status": "interrupted"}"#, state: .failed, says: "stopped before it finished"),
            Ending(sends: #"ENDWITH {"id": "turn-1", "status": "some_other_word"}"#, state: .failed, says: "some_other_word"),
        ]
        case .grokBot: [
            // The accepted result file is the finish.
            Ending(sends: "deliver", state: .succeeded),
            Ending(sends: "none", state: .failed, says: "No result came back"),
        ]
        case .muse, .dot: []  // No connection yet, so no turn to end.
        }
    }

    private func standIn(_ kind: AgentKind, bot: FakeGrokBot?) -> StandIn {
        let real = AdapterRegistry.adapter(for: kind)
        @Sendable func spec(_ folder: URL, _ script: String) -> LaunchSpec {
            LaunchSpec(executable: URL(fileURLWithPath: "/usr/bin/python3"), arguments: ["-I", Fixtures.directory.appendingPathComponent(script).path],
                       environment: LaunchSpec.baseEnvironment(home: folder.path), workingDirectory: folder, grace: 1)
        }
        return StandIn(real: real) { folder in
            switch kind {
            case .hermes, .grok, .opencode, .goose, .nanobot:
                return try await ACPSession.start(spec: spec(folder, "fake_acp_agent.py"), workingDirectory: folder, stderrLog: nil, knownSecrets: [])
            case .openclaw:
                let inner = try await ACPSession.start(spec: spec(folder, "fake_acp_agent.py"), workingDirectory: folder, stderrLog: nil, knownSecrets: [])
                return OpenClawSession(inner: inner, agentID: "a", sessionKey: "agent:main:acp-bridge:endings", workspace: PathGuard(root: folder),
                                       runtime: OpenClawRuntime(), root: folder, broker: OpenClawGuardBroker())
            case .pi:
                return try await PiRPCSession.start(spec: spec(folder, "fake_pi_rpc.py"), workingDirectory: folder, stderrLog: nil, knownSecrets: [], timeout: .seconds(20))
            case .openinterpreter:
                return try await AppServerSession.start(spec: spec(folder, "fake_app_server.py"), workingDirectory: folder, stderrLog: nil, knownSecrets: [],
                                                        allowCommands: false, timeout: .seconds(20))
            case .grokBot:
                let bot = try #require(bot)
                return try await GrokBotAdapter(resultTimeout: .seconds(2), limiter: GrokBotRateLimiter()).openSession(
                    ConnectionConfig(agentID: "a", executable: Fixtures.fakeAgent, modelID: nil, profileDirectory: folder.appendingPathComponent("profile"),
                                     gatewayBaseURL: nil, gatewayToken: nil, contextLength: 0, allowCommands: false, home: folder,
                                     credential: FakeGrokBot.testKey, endpoint: bot.webhook), workingDirectory: folder)
            case .muse, .dot:
                throw ShadowError.unavailable(reason: "No connection.", nextStep: nil)
            }
        }
    }

    @Test(arguments: AgentKind.allCases) func everyEndingOfEveryAgentIsShownAsWhatItWas(kind: AgentKind) async throws {
        let endings = Self.endings(kind)
        guard !endings.isEmpty else {
            let adapter = AdapterRegistry.adapter(for: kind)
            let folder = temporaryDirectory()
            await #expect(throws: ShadowError.self) {
                _ = try await adapter.openSession(ConnectionConfig(agentID: "a", executable: Fixtures.fakeAgent, modelID: nil, profileDirectory: folder,
                                                                   gatewayBaseURL: nil, gatewayToken: nil, contextLength: 0), workingDirectory: folder)
            }
            return
        }
        #expect(endings.contains { $0.state == .succeeded })
        let bot = kind == .grokBot ? try FakeGrokBot() : nil
        let room = try await ScriptedRoom([standIn(kind, bot: bot)])
        let c = room.coordinator
        for ending in endings {
            if let bot { try await bot.configure(["mode": .string(ending.sends)]) }
            let task = try await room.send(ending.sends)
            let ended = try #require(try await c.ended(task.id), "\(kind) \(ending.sends)")
            #expect(ended.state == ending.state, "\(kind) \(ending.sends): \(ended.failureReason ?? "-")")
            if ending.state == .failed {
                let reason = ended.failureReason ?? ""
                #expect(!reason.isEmpty && (ending.says.isEmpty || reason.contains(ending.says)), "\(kind) \(ending.sends): \(reason)")
            }
        }
        await c.shutdown()
    }
}
