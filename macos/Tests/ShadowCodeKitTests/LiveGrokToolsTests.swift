import Foundation
import Testing
@testable import ShadowCodeKit

/// Grok Build used as "Grok" with the owner's own sign-in: web research, an approved edit, a
/// denied edit and a cancelled turn, through the same ACP session ShadowCode's rooms use.
/// Opt-in: SHADOWCODE_LIVE_GROK_TOOLS=1 plus SHADOWCODE_LIVE_GROK (the `grok` program) and
/// SHADOWCODE_LIVE_GROK_HOME (the HOME whose sign-in the CLI uses; ShadowCode never reads it).
/// The project folder is a fresh scratch folder; every permission request is answered by the
/// test the way a person would on the approval card. Each prompt is small (owner's usage).
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_GROK_TOOLS"] != nil
                             && ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_GROK"] != nil
                             && ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_GROK_HOME"] != nil))
struct LiveGrokToolsTests {
    struct Turn {
        var reply = ""
        var tools: [(title: String, kind: String)] = []
        var asks: [PermissionAsk] = []
        var stopReason: String?
        var duration: Duration = .zero
        var firstTextAfter: Duration?
    }

    /// Runs one prompt; `decide` answers each permission request (nil = deny/withdraw).
    static func run(_ session: any AgentSession, _ text: String, cancelAfterFirstText: Bool = false,
                    decide: (PermissionAsk) -> String?) async throws -> Turn {
        var turn = Turn()
        let clock = ContinuousClock()
        let start = clock.now
        var cancelled = false
        for try await event in await session.prompt(text) {
            switch event {
            case .text(let chunk, _):
                turn.reply += chunk
                if turn.firstTextAfter == nil { turn.firstTextAfter = clock.now - start }
                if cancelAfterFirstText && !cancelled {
                    cancelled = true
                    await session.cancel()
                }
            case .toolCall(_, let title, let kind, _):
                turn.tools.append((title, kind))
            case .permission(let ask):
                turn.asks.append(ask)
                await session.answer(permission: ask.requestID, optionID: decide(ask))
            case .finished(let reason, _, _):
                turn.stopReason = reason
            default:
                break
            }
        }
        turn.duration = clock.now - start
        return turn
    }

    static func option(_ ask: PermissionAsk, _ kinds: [String]) -> String? {
        for kind in kinds { if let match = ask.options.first(where: { $0.kind == kind }) { return match.id } }
        return nil
    }

    @Test(.timeLimit(.minutes(10))) func grokResearchesEditsWithApprovalAndStops() async throws {
        let environment = ProcessInfo.processInfo.environment
        let scratch = URL(fileURLWithPath: environment["SHADOWCODE_LIVE_DATA"] ?? temporaryDirectory().path)
            .appendingPathComponent("grok-tools-\(UUID().uuidString.prefix(6))")
        let project = scratch.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try "# Scratch project for the Grok live test\n".write(to: project.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
        let config = ConnectionConfig(agentID: "live-grok-tools", executable: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_GROK"]!),
                                      modelID: nil, profileDirectory: scratch.appendingPathComponent("profile"),
                                      gatewayBaseURL: nil, gatewayToken: nil, contextLength: 0, allowCommands: false,
                                      home: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_GROK_HOME"]!))
        let session = try await GrokBuildAdapter().openSession(config, workingDirectory: project)
        defer { Task { await session.close() } }

        // 1. Web research with Grok's own tools. Reading and fetching are allowed; anything
        //    that would change the Mac is denied.
        let research = try await Self.run(session, "Use your web search or web fetch tool to find the newest Swift release listed on swift.org. Answer in one sentence with the version number and the page you used. Do not create or change any files and do not run commands.") { ask in
            ask.kind == .read || ask.kind == .fetch || ask.kind == .other ? Self.option(ask, ["allow_once"]) : Self.option(ask, ["reject_once"])
        }
        print("LIVE-GROK research duration=\(research.duration) stop=\(research.stopReason ?? "-") tools=\(research.tools.map { "\($0.kind):\($0.title)" }) asks=\(research.asks.map { "\($0.kind):\($0.title)" }) reply=\(research.reply.prefix(300))")
        #expect(research.stopReason == "end_turn")
        #expect(!research.tools.isEmpty, "Grok answered without a tool")
        #expect(research.reply.localizedCaseInsensitiveContains("swift"))

        // 2. An edit the person approves: the card carries the diff; the file appears.
        let note = project.appendingPathComponent("grok-note.txt")
        let approved = try await Self.run(session, "Create a file named grok-note.txt in the current folder containing exactly one line: Hello from Grok. Do nothing else.") { ask in
            ask.kind == .edit ? Self.option(ask, ["allow_once"]) : Self.option(ask, ["reject_once"])
        }
        let created = try? String(contentsOf: note, encoding: .utf8)
        print("LIVE-GROK approve duration=\(approved.duration) stop=\(approved.stopReason ?? "-") asks=\(approved.asks.map { "\($0.kind):\($0.title):diffs=\($0.diffs.map { "\($0.path)|\($0.newText.prefix(60))" }):options=\($0.options.map(\.kind))" }) file=\(created.map { String($0.prefix(80)) } ?? "absent")")
        let editAsk = approved.asks.first { $0.kind == .edit }
        #expect(editAsk != nil, "Grok changed or tried to change a file without asking")
        #expect(editAsk?.diffs.first?.newText.contains("Hello from Grok") == true)
        #expect(editAsk?.diffs.first?.insideWorkspace == true)
        #expect(created?.contains("Hello from Grok") == true)

        // 3. An edit the person denies: the file stays exactly as it was.
        let before = try Data(contentsOf: note)
        let denied = try await Self.run(session, "Replace the whole content of grok-note.txt with exactly: Changed by Grok. If you are not allowed, stop and say so; do not try another way.") { ask in
            Self.option(ask, ["reject_once"])
        }
        let after = try Data(contentsOf: note)
        print("LIVE-GROK deny duration=\(denied.duration) stop=\(denied.stopReason ?? "-") asks=\(denied.asks.map { "\($0.kind):\($0.title)" }) unchanged=\(before == after) reply=\(denied.reply.prefix(200))")
        #expect(denied.asks.contains { $0.kind == .edit })
        #expect(before == after)

        // 4. Stop: cancel right after the first words; the turn ends as cancelled and the
        //    session still answers afterwards.
        let stopped = try await Self.run(session, "Count from 1 to 300, one number per line, nothing else.", cancelAfterFirstText: true) { ask in
            Self.option(ask, ["reject_once"])
        }
        print("LIVE-GROK cancel firstText=\(stopped.firstTextAfter.map { "\($0)" } ?? "-") duration=\(stopped.duration) stop=\(stopped.stopReason ?? "-") chars=\(stopped.reply.count)")
        #expect(stopped.stopReason == "cancelled")
        #expect(!stopped.reply.contains("300"))
        let again = try await Self.run(session, "Reply with exactly: still here") { ask in Self.option(ask, ["reject_once"]) }
        print("LIVE-GROK after-cancel duration=\(again.duration) stop=\(again.stopReason ?? "-") reply=\(again.reply.prefix(80))")
        #expect(again.reply.localizedCaseInsensitiveContains("still here"))
        await session.close()
    }
}
