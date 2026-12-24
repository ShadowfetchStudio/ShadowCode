import Foundation
import Testing
@testable import ShadowCodeKit

/// UX-C9: when ShadowCode refuses a change itself, the room says so and nothing says that the person did it.
struct DeclinedChangeTests {
    @Test func theRoomSaysOnceThatShadowCodeDeclinedAndNobodyIsBlamed() async throws {
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in
            await session.emit(.declined(id: "1-declined", .unclearChange(title: "Edit notes.txt")))
            await session.emit(.declined(id: "2-declined", .unclearChange(title: "Edit notes.txt again")))
            await session.finish("denied")
        }])
        let c = room.coordinator
        let task = try await room.send("Work")
        let ended = try #require(try await c.ended(task.id))
        #expect(ended.state == .succeeded)
        #expect(ended.resultSummary == "Stopped after a request was denied.")
        let notices = try await c.messages(roomID: room.room.id).filter { $0.contentType == .notice }.map(\.body)
        #expect(notices == ["ShadowCode declined a request from Agent 1 without asking you, because it couldn't show exactly what would change: Edit notes.txt. That change was not made. Ask the agent for the file and the exact change."])
        let calls = try await c.toolCalls(roomID: room.room.id)
        #expect(calls.map(\.title) == ["Edit notes.txt", "Edit notes.txt again"].map { "Declined, because ShadowCode couldn't show the change: \($0)" })
        #expect(calls.allSatisfy { $0.status == "failed" })
        await c.shutdown()
    }

    /// "old_string" isn't a name this agent's own tool uses, so the change can't be shown truthfully.
    @Test(.timeLimit(.minutes(1))) func aChangeThatCannotBeShownIsDeclinedNotAsked() async throws {
        let folder = temporaryDirectory()
        let call: JSONValue = ["toolCallId": "c", "title": "Write new.txt", "kind": "edit",
                               "rawInput": ["path": .string(folder.appendingPathComponent("new.txt").path), "content": "shown", "old_string": "hidden", "patch": "other"]]
        let session = try await FakeACPAdapter().openSession(
            ConnectionConfig(agentID: "a", executable: Fixtures.fakeAgent, modelID: nil, profileDirectory: temporaryDirectory(),
                             gatewayBaseURL: nil, gatewayToken: nil, contextLength: 0), workingDirectory: folder)
        var events: [AgentEvent] = []
        for try await event in await session.prompt("RAWASK \(call.compactString)") { events.append(event) }
        await session.close()
        #expect(events.contains(.declined(id: "c-declined", .unclearChange(title: "Write new.txt"))))
        #expect(!events.contains { if case .permission = $0 { true } else { false } })
    }

    @Test func openClawsRefusedChangeIsReportedToo() async throws {
        let folder = temporaryDirectory()
        let spec = LaunchSpec(executable: URL(fileURLWithPath: "/usr/bin/python3"), arguments: ["-I", Fixtures.fakeAgent.path],
                              environment: LaunchSpec.baseEnvironment(home: folder.path), workingDirectory: folder, grace: 1)
        let session = OpenClawSession(inner: try await ACPSession.start(spec: spec, workingDirectory: folder, stderrLog: nil, knownSecrets: []),
                                      agentID: "a", sessionKey: "k", workspace: PathGuard(root: folder),
                                      runtime: OpenClawRuntime(), root: folder, broker: OpenClawGuardBroker())
        var events = await session.prompt("HANG").makeAsyncIterator()
        _ = try await events.next()
        let decision = await session.requestApproval(tool: "write", params: ["path": "new.txt", "contents": "x"], toolCallID: "w")
        #expect(decision != .allow)
        var declined = false
        while !declined, let event = try await events.next() {
            if case .declined("w-declined", _) = event { declined = true }
        }
        #expect(declined)
        await session.close()
    }
}
