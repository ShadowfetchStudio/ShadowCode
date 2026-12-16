import Foundation
import Testing
@testable import ShadowCodeKit

/// Regression tests for the defects found in the Crucible cycle of 2026-12-16
/// (`.ai-learning/CRUCIBLE_2026-12-16.md`, defect ids in each test's comment).

/// C1: JSON nested a few hundred levels deep overflowed the stack of the thread decoding it
/// (SIGBUS, the whole app gone). Every message from an agent, a tool client or the model
/// runtime is decoded with `JSONValue.decode`, so one hostile or broken line was enough.
@Suite struct DeepJSONTests {
    static func nested(_ depth: Int, object: Bool) -> Data {
        object ? Data((String(repeating: #"{"a":"#, count: depth) + "1" + String(repeating: "}", count: depth)).utf8)
            : Data((String(repeating: "[", count: depth) + String(repeating: "]", count: depth)).utf8)
    }

    /// Decodes on a cooperative thread (512 KB stack), where agent lines are decoded.
    static func decodeDetached(_ data: Data) async -> Result<JSONValue, Error> {
        await Task.detached { Result { try JSONValue.decode(data) } }.value
    }

    @Test(arguments: [300, 400, 511, 600, 100_000])
    func deepNestingIsRefusedNotACrash(depth: Int) async {
        for object in [false, true] {
            let result = await Self.decodeDetached(Self.nested(depth, object: object))
            guard case .failure(let error) = result else {
                Issue.record("depth \(depth) (object \(object)) was decoded")
                continue
            }
            #expect(error as? ShadowError == .invalidInput("Message is nested more than \(JSONValue.maxDepth) levels deep"))
        }
    }

    @Test func ordinaryNestingStillDecodes() async throws {
        for object in [false, true] {
            let value = try await Self.decodeDetached(Self.nested(JSONValue.maxDepth, object: object)).get()
            #expect(value != .null)
        }
        // Brackets inside strings (and escaped quotes) aren't nesting.
        let text = #"{"s":"[[[[\"{{{{","n":[1,{"b":[2]}]}"# + String(repeating: " ", count: 10)
        let value = try JSONValue.decode(Data((String(repeating: "[", count: 60) + text + String(repeating: "]", count: 60)).utf8))
        #expect(value[0][0].array != nil)
        #expect(JSONValue.nestingDepth(Data(#""[[[[""#.utf8)) == 0)
        #expect(JSONValue.nestingDepth(Data(#"[{"a":"\\"},[["x"]]]"#.utf8)) == 3)
    }
}

/// C2: ShadowCode didn't ignore SIGPIPE, so a write to a helper's input after the helper (and
/// its watchdog) had gone, but before ShadowCode had noticed, killed the whole app. ACP
/// sessions write on Stop, on Approve/Deny and when a turn ends with a card still open, so an
/// agent that crashed with a card on screen could take ShadowCode down with it.
@Suite(.serialized) struct BrokenPipeTests {
    @Test func writingToAHelperThatHasGoneThrowsInsteadOfKillingTheApp() async throws {
        // A program that never reads its input and ends after 0.3 s; its watchdog ends with it,
        // and then nothing holds the read end of the pipe.
        let process = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sleep"), arguments: ["0.3"], grace: 1))
        #expect(process.isRunning)
        // More than the pipe holds, so the write is still blocked when the reader goes away
        // and the kernel answers EPIPE (and, unless it is suppressed, SIGPIPE).
        let chunk = Data(repeating: 0x41, count: 512 * 1024)
        let result = await Task.detached { Result { try process.write(chunk) } }.value
        guard case .failure(let error) = result else {
            Issue.record("the write to a program that had gone succeeded")
            return
        }
        #expect((error as? ShadowError)?.errorDescription?.contains("stopped accepting input") == true)
        _ = await process.waitForExit()
        #expect(throws: ShadowError.self) { try process.write(Data("x".utf8)) }
    }
}

/// C2, the path users meet: an agent crashes while its card is on screen. Ending the turn
/// answers the open request, and the person's Approve or Stop comes right after; each of
/// those writes to an agent that has gone.
@Suite(.serialized) struct AgentCrashWithCardTests {
    @Test(arguments: 1...2)
    func anAgentThatDiesWithACardOpenDoesNotTakeShadowCodeWithIt(run: Int) async throws {
        let folder = temporaryDirectory()
        let session = try await FakeACPAdapter().openSession(
            ConnectionConfig(agentID: "a", executable: Fixtures.fakeAgent, modelID: nil, profileDirectory: folder,
                             gatewayBaseURL: nil, gatewayToken: nil, contextLength: 8_192, allowCommands: false, home: folder),
            workingDirectory: folder)
        var askID: String?
        var ended: Error?
        do {
            for try await event in await session.prompt("ASKDIE") {
                if case .permission(let ask) = event { askID = ask.requestID }
            }
        } catch {
            ended = error
        }
        #expect(askID != nil)
        #expect(ended != nil, "the turn should end with the agent's exit")
        // What the person does next reaches an agent that has gone: nothing may crash.
        if let askID { await session.answer(permission: askID, optionID: "allow") }
        await session.cancel()
        await session.close()
        #expect(await !session.isAlive)
    }
}

/// C3: a line longer than the limit was dropped only up to the moment it went over; the rest of
/// it, up to its newline, then arrived as a line of its own. The message was lost either way,
/// but its tail was handed to the protocol as if it were the next message.
@Suite(.serialized) struct RunawayLineTests {
    @Test func aRunawayLineIsDroppedWholeAndTheNextLineStillArrives() async throws {
        let script = #"head -c 3000000 /dev/zero | tr '\0' 'a'; printf 'TAIL\n{"ok":1}\n'; head -c 10 /dev/zero | tr '\0' 'b'"#
        let process = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", script], grace: 1),
                                         maxLineBytes: 1 << 20)
        var lines: [String] = []
        for await line in process.lines { lines.append(String(decoding: line.prefix(64), as: UTF8.self)) }
        #expect(lines == [#"{"ok":1}"#, "bbbbbbbbbb"])
        #expect(await process.waitForExit() == 0)
    }

    @Test func linesSplitAcrossManyReadsAreJoined() async throws {
        let script = #"for i in 1 2 3 4 5; do printf '{"part":'; sleep 0.02; printf "$i}\n"; done"#
        let process = try ManagedProcess(spec: LaunchSpec(executable: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", script], grace: 1))
        var lines: [String] = []
        for await line in process.lines { lines.append(String(decoding: line, as: UTF8.self)) }
        #expect(lines == (1...5).map { #"{"part":\#($0)}"# })
    }
}
