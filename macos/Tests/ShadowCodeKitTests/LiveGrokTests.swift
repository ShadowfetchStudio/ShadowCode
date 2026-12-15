import Foundation
import Testing
@testable import ShadowCodeKit

/// One connection check and one minimal synthetic reply through the real Grok Build CLI,
/// on the owner's own sign-in (approved once by the owner, 2026-12-15). Runs only when
/// SHADOWCODE_LIVE_GROK (the `grok` program) and SHADOWCODE_LIVE_GROK_HOME (the HOME whose
/// sign-in the CLI should use) are set. ShadowCode never reads that sign-in; the CLI uses its
/// own. The working folder and ShadowCode's files are in a scratch folder; the check asks
/// for a fixed sentence and denies any tool request, so no files change.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_GROK"] != nil
                             && ProcessInfo.processInfo.environment["SHADOWCODE_LIVE_GROK_HOME"] != nil))
struct LiveGrokTests {
    @Test(.timeLimit(.minutes(3))) func grokBuildHandshakeAndOneReply() async throws {
        let environment = ProcessInfo.processInfo.environment
        let scratch = URL(fileURLWithPath: environment["SHADOWCODE_LIVE_DATA"] ?? temporaryDirectory().path)
            .appendingPathComponent("grok-\(UUID().uuidString.prefix(6))")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        let config = ConnectionConfig(agentID: "live-grok", executable: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_GROK"]!),
                                      modelID: nil, profileDirectory: scratch.appendingPathComponent("profile"),
                                      gatewayBaseURL: nil, gatewayToken: nil, contextLength: 0, allowCommands: false,
                                      home: URL(fileURLWithPath: environment["SHADOWCODE_LIVE_GROK_HOME"]!))
        let adapter = GrokBuildAdapter()
        let probe = await ConnectionCheck.probe(adapter: adapter, config: config)
        print("LIVE grok probe outcome=\(probe.outcome) duration=\(probe.duration) detail=\(probe.steps.map(\.detail))")
        try #require(probe.outcome == .passed, "\(probe.summary)")
        let check = await adapter.check(config)
        print("LIVE grok check outcome=\(check.outcome) duration=\(check.duration) reply=\(check.reply ?? "-") steps=\(check.steps.map { "\($0.name):\($0.passed)" }) summary=\(check.summary)")
        #expect(check.outcome == .passed)
    }
}
