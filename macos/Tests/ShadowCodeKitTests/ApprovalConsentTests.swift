import Foundation
import Testing
@testable import ShadowCodeKit

/// Runs the scripted ACP agent as OpenClaw's bridge, so the guard's questions reach a real coordinator.
private struct GuardedAdapter: AgentAdapter {
    static let sessionKey = "agent:main:acp-bridge:consent"
    let broker: OpenClawGuardBroker
    var answerLimit = OpenClawSession.answerLimit
    let kind = AgentKind.hermes
    let role = ConnectionRole.agent
    let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation]
    let profile = AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none, locality: .local)
    func detect(home: URL) async -> Detection { Detection(state: .ready, executable: Fixtures.fakeAgent) }
    func explanation() -> AdapterExplanation { FakeACPAdapter().explanation() }
    func check(_ config: ConnectionConfig) async -> HealthCheck { await FakeACPAdapter().check(config) }
    func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        let inner = try #require(try await FakeACPAdapter().openSession(config, workingDirectory: workingDirectory) as? ACPSession)
        let session = OpenClawSession(inner: inner, agentID: "guarded", sessionKey: Self.sessionKey, workspace: PathGuard(root: workingDirectory),
                                      runtime: OpenClawRuntime(), root: workingDirectory, broker: broker, answerLimit: answerLimit)
        await broker.register(session, key: Self.sessionKey, agentID: "guarded")
        return session
    }
}

/// What a person is shown before a change or command, and what they can then approve.
@Suite(.serialized) struct ApprovalConsentTests {
    struct Setup {
        let coordinator: Coordinator
        let room: Room
        let project: URL
        let broker: OpenClawGuardBroker

        func pending() async throws -> ApprovalRequest? { try await coordinator.approvals(roomID: room.id, pendingOnly: true).first }

        /// Sends one permission request exactly as given and waits for its card, or for the turn to end without one.
        func ask(_ toolCall: JSONValue) async throws -> (card: ApprovalRequest?, task: TaskRecord) {
            let task = try #require(try await coordinator.send("RAWASK \(toolCall.compactString)", roomID: room.id).first)
            _ = try await eventually {
                if try await pending() != nil { return true }
                return try await coordinator.store.task(task.id)?.state.isTerminal == true
            }
            return (try await pending(), task)
        }

        func reply(_ task: TaskRecord) async throws -> String {
            _ = try await eventually { try await coordinator.store.task(task.id)?.state.isTerminal == true }
            return try await coordinator.messages(roomID: room.id).last { $0.taskID == task.id && $0.sender != .user && $0.sender != .system }?.body ?? ""
        }

        /// Approving must be impossible, and denying must still work.
        func requireOnlyDeny(_ card: ApprovalRequest, sourceLocation: SourceLocation = #_sourceLocation) async throws {
            for option in card.options where option.allows {
                await #expect(throws: ShadowError.self, sourceLocation: sourceLocation) {
                    try await coordinator.decide(approvalID: card.id, optionID: option.id)
                }
            }
            let deny = try #require(card.options.first { !$0.allows }, sourceLocation: sourceLocation)
            try await coordinator.decide(approvalID: card.id, optionID: deny.id)
        }
    }

    func make(openClaw: Bool = false) async throws -> Setup {
        try await make(openClaw ? GuardedAdapter(broker: OpenClawGuardBroker()) : FakeACPAdapter())
    }

    func make(_ adapter: any AgentAdapter) async throws -> Setup {
        let root = temporaryDirectory("consent")
        let project = root.appendingPathComponent("project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        let broker = (adapter as? GuardedAdapter)?.broker ?? OpenClawGuardBroker()
        let coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(),
                                          home: root, llamaServer: nil, adapters: [.hermes: adapter])
        try await coordinator.bootstrap()
        let workspace = try await coordinator.addWorkspace(name: "Project", folder: project)
        let agent = try await coordinator.connect(kind: .hermes, name: "Fake", executable: Fixtures.fakeAgent, modelID: nil, agentID: newID(),
                                                  check: HealthCheck(outcome: .passed, summary: "fixture", steps: [], reply: nil, duration: .zero))
        let room = try await coordinator.createRoom(workspaceID: workspace.id, title: "Room", agentIDs: [agent.id])
        return Setup(coordinator: coordinator, room: room, project: project, broker: broker)
    }

    // MARK: SC-006

    static func manyFiles(outsideLast: Bool) -> [String] {
        (1...20).map { "file\($0).txt" } + [outsideLast ? "/private/var/consent-outside.txt" : "file21.txt"]
    }

    @Test(arguments: [true, false]) func everyFileOfAnACPRequestIsShownAndChecked(outsideLast: Bool) async throws {
        let setup = try await make()
        let files = Self.manyFiles(outsideLast: outsideLast)
        let content = files.map { JSONValue.object(["type": "diff", "path": .string($0), "oldText": .null, "newText": "x\n"]) }
        let (card, task) = try await setup.ask(["toolCallId": "m", "title": "Edit files", "kind": "edit", "content": .array(content)])
        let shown = try #require(card)
        #expect(shown.diffs.count == 21)
        if outsideLast {
            #expect(shown.diffs.last?.insideWorkspace == false)
            try await setup.requireOnlyDeny(shown)
            #expect(try await setup.reply(task) == "outcome:deny")
        } else {
            try await setup.coordinator.decide(approvalID: shown.id, optionID: "allow")
            #expect(try await setup.reply(task) == "outcome:allow")
        }
        await setup.coordinator.shutdown()
    }

    @Test(arguments: [true, false]) func everyFileOfAnOpenClawPatchIsShownAndChecked(outsideLast: Bool) async throws {
        let setup = try await make(openClaw: true)
        _ = try await setup.coordinator.send("HANG", roomID: setup.room.id)
        #expect(try await eventually { await !setup.broker.registeredKeys.isEmpty })
        let patch = "*** Begin Patch\n" + Self.manyFiles(outsideLast: outsideLast).map { "*** Add File: \($0)\n+x\n" }.joined() + "*** End Patch"
        let body: JSONValue = ["sessionKey": .string(GuardedAdapter.sessionKey), "tool": "apply_patch", "params": ["input": .string(patch)]]
        let answer = Task { () -> ToolApprovalDecision in
            // The turn may still be starting when the session registers.
            while true {
                let decision = await setup.broker.decide(agentID: "guarded", body: body)
                if case .deny(let why) = decision, why.hasPrefix("No turn") { try? await Task.sleep(for: .milliseconds(20)); continue }
                return decision
            }
        }
        #expect(try await eventually { try await setup.pending() != nil })
        let shown = try #require(try await setup.pending())
        #expect(shown.diffs.count == 21)
        if outsideLast {
            try await setup.requireOnlyDeny(shown)
            #expect(await answer.value == .deny(OpenClawSession.deniedReason))
        } else {
            try await setup.coordinator.decide(approvalID: shown.id, optionID: "allow_once")
            #expect(await answer.value == .allow)
        }
        await setup.coordinator.shutdown()
    }

    func patch(_ text: String, _ root: URL) -> PermissionAsk {
        OpenClawToolPreview.ask(requestID: "r", tool: "apply_patch", params: ["input": .string(text)], workspace: PathGuard(root: root))
    }

    @Test func aPatchThatIsNotFullyUnderstoodIsNotShownInPart() {
        let root = temporaryDirectory("patch")
        let first = "*** Begin Patch\n*** Add File: a.txt\n+one\n"
        let rejected = [
            first + "*** Rename File: b.txt\n*** End Patch",
            first + "stray text\n*** End Patch",
            first + "*** Add File: \n+x\n*** End Patch",
            first + "*** Move to: c.txt\n*** End Patch",
            first + "*** End Patch\nmore",
            first + " *** Delete File: b.txt\n*** End Patch",
            first + String(repeating: "+x\n", count: 20_001) + "*** Delete File: b.txt\n*** End Patch",
        ]
        for text in rejected { #expect(patch(text, root).diffs.isEmpty, "\(text.suffix(60))") }
    }

    /// OpenClaw splits lines at CRLF too. Text after one is a new instruction, not part of the added line.
    @Test func aWindowsLineEndingCannotHideAnotherFile() {
        let ask = patch("*** Begin Patch\n*** Add File: a.txt\n+one\r\n*** Delete File: /private/var/consent-outside.txt\n*** End Patch",
                        temporaryDirectory("patch"))
        #expect(ask.diffs.map(\.insideWorkspace) == [true, false])
        #expect(ask.diffs.first?.newText == "one")
    }

    @Test func blankContextLinesAndTheEndOfFileMarkerAreLegal() {
        let ask = patch("*** Begin Patch\n*** Update File: a.txt\n@@ func one\n first\n\n-old\n+new\n*** End of File\n*** Delete File: b.txt\n*** End Patch\n",
                        temporaryDirectory("patch"))
        #expect(ask.diffs.count == 2)
        #expect(ask.diffs.first?.oldText == "first\n\nold" && ask.diffs.first?.newText == "first\n\nnew")
    }

    @Test func anEditWithAPartThatCannotBeReadIsNotShownInPart() throws {
        let root = temporaryDirectory("partial")
        try "one two\n".write(to: root.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
        let guardian = PathGuard(root: root)
        let edits: JSONValue = [["oldText": "one", "newText": "1"], ["replace": "two", "with": "2"]]
        #expect(OpenClawToolPreview.ask(requestID: "r", tool: "edit", params: ["path": "a.txt", "edits": edits], workspace: guardian).diffs.isEmpty)
        #expect(OpenClawToolPreview.ask(requestID: "r", tool: "write", params: ["path": "a.txt", "content": ["x"]], workspace: guardian).diffs.isEmpty)
        #expect(RawInputPreview.diffs(["path": "a.txt", "edits": edits], workspace: guardian).diffs.isEmpty)
    }

    @Test func openInterpreterDeclinesAChangeWithAFileItDoesNotName() async throws {
        let project = temporaryDirectory("oi-unnamed")
        try Data("def add(a, b):\n    return a - b\n".utf8).write(to: project.appendingPathComponent("calc.py"))
        let session = try await OpenInterpreterTests().session(project)
        var asks = 0, reply = ""
        for try await event in await session.prompt("unnamed") {
            if case .permission(let ask) = event { asks += 1; await session.answer(permission: ask.requestID, optionID: "allow_once") }
            if case .text(let text, _) = event { reply += text }
        }
        #expect(asks == 0)
        #expect(reply == "decision=decline")
        await session.close()
    }

    // MARK: SC-019

    @Test(arguments: ["delete", "edit", "move"]) func aPathOnlyChangeOutsideTheProjectCanOnlyBeDenied(kind: String) async throws {
        let setup = try await make()
        try "inside\n".write(to: setup.project.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
        let outside = setup.project.deletingLastPathComponent().appendingPathComponent("outside.txt")
        try "private outside text\n".write(to: outside, atomically: true, encoding: .utf8)
        let input: JSONValue = kind == "move" ? ["source": "a.txt", "destination": .string(outside.path)] : ["path": .string(outside.path)]
        let (card, task) = try await setup.ask(["toolCallId": "p", "title": "Tidy up", "kind": .string(kind), "rawInput": input])
        let shown = try #require(card)
        #expect(shown.diffs.contains { $0.path.hasSuffix("/outside.txt") && !$0.insideWorkspace })
        #expect(shown.detail.contains("Outside the project folder: ") && shown.detail.contains("/outside.txt"))
        #expect(!shown.diffs.contains { $0.oldText?.contains("private outside") == true || $0.newText.contains("private outside") })
        try await setup.requireOnlyDeny(shown)
        #expect(try await setup.reply(task) == "outcome:deny")
        await setup.coordinator.shutdown()
    }

    @Test func anOutsidePathBesideAnInsideDiffIsFound() async throws {
        let setup = try await make()
        let diff: JSONValue = ["type": "diff", "path": "a.txt", "oldText": .null, "newText": "x\n"]
        for extra: [String: JSONValue] in [["locations": [["path": "a.txt"], ["path": "/private/var/consent-outside.txt"]]],
                                           ["rawInput": ["tool": "write", "arguments": ["path": "/private/var/consent-outside.txt"]]],
                                           ["rawInput": ["path": "~/consent-outside.txt"]],
                                           ["rawInput": ["path": "@/private/var/consent-outside.txt"]]] {
            var call: [String: JSONValue] = ["toolCallId": "p", "title": "Write a.txt", "kind": "edit", "content": [diff]]
            call.merge(extra) { $1 }
            let (card, task) = try await setup.ask(.object(call))
            try await setup.requireOnlyDeny(try #require(card))
            #expect(try await setup.reply(task) == "outcome:deny")
        }
        await setup.coordinator.shutdown()
    }

    /// The agent says the file is new (no old text) or sends only its input. The card says what is there.
    @Test func aWriteOverAnExistingFileIsNotShownAsNew() async throws {
        let setup = try await make()
        try Data([0xFF, 0x00]).write(to: setup.project.appendingPathComponent("photo.png"))
        try "old\n".write(to: setup.project.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
        let sentence = "Replaces an existing file. Its current content isn't shown, because it isn't text."
        for (name, old, unshown) in [("photo.png", nil, sentence), ("a.txt", "old\n", nil), ("new.txt", nil, nil)] as [(String, String?, String?)] {
            let diff: JSONValue = ["type": "diff", "path": .string(name), "oldText": .null, "newText": "x\n"]
            for extra: [String: JSONValue] in [["content": [diff]], ["rawInput": ["file_path": .string(name), "content": "x\n"]]] {
                var call: [String: JSONValue] = ["toolCallId": "p", "title": "Write", "kind": "edit"]
                call.merge(extra) { $1 }
                let (card, task) = try await setup.ask(.object(call))
                let shown = try #require(card)
                #expect(shown.diffs.map(\.oldText) == [old] && shown.diffs.map(\.unshown) == [unshown], "\(name)")
                #expect(await setup.coordinator.liveApproval(shown).denyOnlyReason == nil)
                try await setup.coordinator.decide(approvalID: shown.id, optionID: "deny")
                #expect(try await setup.reply(task) == "outcome:deny")
            }
        }
        await setup.coordinator.shutdown()
    }

    @Test func aDeleteOrMoveInsideTheProjectShowsWhatChanges() async throws {
        let setup = try await make()
        try "keep me\n".write(to: setup.project.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
        let (delete, first) = try await setup.ask(["toolCallId": "p", "title": "Tidy up", "kind": "delete", "locations": [["path": "a.txt"]]])
        let removal = try #require(delete)
        #expect(removal.diffs.map(\.oldText) == ["keep me\n"] && removal.diffs.map(\.newText) == [""])
        #expect(removal.detail.contains("Deletes") && removal.diffs.allSatisfy(\.insideWorkspace))
        try await setup.coordinator.decide(approvalID: removal.id, optionID: "allow")
        #expect(try await setup.reply(first) == "outcome:allow")

        let (move, second) = try await setup.ask(["toolCallId": "p", "title": "Tidy up", "kind": "move",
                                                  "rawInput": ["source": "a.txt", "destination": "b.txt"]])
        let moved = try #require(move)
        #expect(moved.diffs.map { URL(fileURLWithPath: $0.path).lastPathComponent } == ["a.txt", "b.txt"])
        #expect(moved.diffs.last?.oldText == nil && moved.diffs.last?.newText == "keep me\n")
        try await setup.coordinator.decide(approvalID: moved.id, optionID: "deny")
        #expect(try await setup.reply(second) == "outcome:deny")
        await setup.coordinator.shutdown()
    }

    @Test(arguments: ["delete", "edit", "move"]) func aChangeWithNothingToShowIsDeclinedWithoutACard(kind: String) async throws {
        let setup = try await make()
        try FileManager.default.createDirectory(at: setup.project.appendingPathComponent("folder"), withIntermediateDirectories: true)
        for input: JSONValue in [["path": "folder"], [:]] {
            let (card, task) = try await setup.ask(["toolCallId": "p", "title": "Tidy up", "kind": .string(kind), "rawInput": input])
            #expect(card == nil)
            #expect(try await setup.reply(task) == "outcome:deny")
        }
        #expect(try await setup.coordinator.activityLog().contains { $0.text.contains("Declined") && $0.text.contains("Tidy up") })
        await setup.coordinator.shutdown()
    }

    @Test(arguments: ["read", "search", "fetch", "other"]) func otherRequestsKeepTheirCard(kind: String) async throws {
        let setup = try await make()
        let (card, task) = try await setup.ask(["toolCallId": "p", "title": "Look around", "kind": .string(kind), "rawInput": ["path": "a.txt"]])
        let shown = try #require(card)
        #expect(shown.diffs.isEmpty)
        try await setup.coordinator.decide(approvalID: shown.id, optionID: "allow")
        #expect(try await setup.reply(task) == "outcome:allow")
        await setup.coordinator.shutdown()
    }

    @Test func piDeclinesAnEditItCannotShowAndMarksOutsidePaths() async throws {
        let project = temporaryDirectory("pi-consent")
        let pi = try await PiTests().session(project)
        #expect(await pi.ask(id: "a", tool: "write", args: ["path": "a.txt"]) == nil)
        #expect(await pi.ask(id: "b", tool: "edit", args: [:]) == nil)
        for path in ["/private/var/consent-outside.txt", "~/consent-outside.txt", "@/private/var/consent-outside.txt"] {
            let ask = await pi.ask(id: "c", tool: "write", args: ["path": .string(path)])
            #expect(ask?.diffs.map(\.insideWorkspace) == [false], "\(path)")
        }
        await pi.close()
    }

    // MARK: SC-020

    @Test func aCommandThatIsCutOrNotGivenCanOnlyBeDenied() async throws {
        let setup = try await make()
        let long = "echo " + String(repeating: "a", count: 20_000) + "; ./last-step.sh"
        for input: JSONValue in [["command": .string(long)], ["timeout": 5]] {
            let (card, task) = try await setup.ask(["toolCallId": "c", "title": "Run a check", "kind": "execute", "rawInput": input])
            let shown = try #require(card)
            #expect(shown.detail.contains("can only be denied"))
            #expect(shown.options.allSatisfy { !$0.allows })
            await #expect(throws: ShadowError.self) { try await setup.coordinator.decide(approvalID: shown.id, optionID: "allow") }
            try await setup.requireOnlyDeny(shown)
            #expect(try await setup.reply(task) == "outcome:deny")
        }
        await setup.coordinator.shutdown()
    }

    @Test func everyPartOfACommandIsShown() async throws {
        let setup = try await make()
        for input: JSONValue in [["command": "make", "args": ["deploy", "a b"]], ["command": ["make", "deploy", "a b"]]] {
            let (card, _) = try await setup.ask(["toolCallId": "c", "title": "Run make", "kind": "execute", "rawInput": input])
            let shown = try #require(card)
            #expect(shown.detail == "$ make deploy 'a b'\n" + Self.unsaid)
            try await setup.coordinator.decide(approvalID: shown.id, optionID: "deny")
        }
        await setup.coordinator.shutdown()
    }

    /// The first request of a prompt, denied.
    func firstAsk(_ session: any AgentSession, _ prompt: String) async throws -> PermissionAsk? {
        var ask: PermissionAsk?
        for try await event in await session.prompt(prompt) {
            if case .permission(let request) = event { ask = request; await session.answer(permission: request.requestID, optionID: nil) }
        }
        return ask
    }

    /// SEC-C23: a command's card says where the command runs, or that the agent didn't say.
    @Test func aCommandSaysWhichFolderItRunsIn() async throws {
        let folder = temporaryDirectory("where"), sub = folder.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        let root = PathGuard(root: folder).root.path
        func ask(_ input: [String: JSONValue], kind: String = "execute", locations: [String] = [], text: String? = nil) async throws -> PermissionAsk {
            var call: [String: JSONValue] = ["toolCallId": "c", "title": "Run", "kind": .string(kind), "rawInput": .object(input.merging(["command": "rm -rf ./*"]) { $1 }),
                                             "locations": .array(locations.map { ["path": .string($0)] })]
            if let text { call["content"] = [["type": "content", "content": ["type": "text", "text": .string(text)]]] }
            let session = try await FakeACPAdapter().openSession(
                ConnectionConfig(agentID: "a", executable: Fixtures.fakeAgent, modelID: nil, profileDirectory: temporaryDirectory(),
                                 gatewayBaseURL: nil, gatewayToken: nil, contextLength: 0), workingDirectory: folder)
            defer { Task { await session.close() } }
            return try #require(try await firstAsk(session, "RAWASK \(JSONValue.object(call).compactString)"))
        }
        for key in ["workdir", "cwd"] {
            for kind in ["execute", "other"] {
                #expect(try await ask([key: "/Users/Shared/other"], kind: kind).detail == "Outside the project folder.\n$ rm -rf ./*\nIn /Users/Shared/other")
            }
            #expect(try await ask([key: .string(root + "/sub")]).detail == "$ rm -rf ./*\nIn \(root)/sub")
        }
        for name in ["~", "~/Documents", "local:~/Documents", "local:/Users/Shared", "file:///Users/Shared"] {
            #expect(try await ask(["workdir": .string(name)]).detail == "Outside the project folder.\n$ rm -rf ./*\nIn \(name)")
        }
        #expect(try await ask(["workdir": "../.."]).detail.hasPrefix("Outside the project folder.\n"))
        #expect(try await ask(["workdir": .string(root)]).detail == "$ rm -rf ./*\nIn \(root)")
        #expect(try await ask(["workdir": "sub"]).detail == "$ rm -rf ./*\nIn \(root)/sub")
        #expect(try await ask(["cwd": "/Users/Shared"], text: "In /Users/Shared").detail == "Outside the project folder.\n$ rm -rf ./*\nIn /Users/Shared", "said once")
        #expect(try await ask([:], locations: ["/Users/Shared"]).detail == "Outside the project folder.\n$ rm -rf ./*\n" + Self.unsaid + "\nLocation: /Users/Shared")
        #expect(try await ask([:], locations: [root + "/sub"]).detail == "$ rm -rf ./*\n" + Self.unsaid + "\nLocation: \(root)/sub", "a location isn't the folder")
        let unsaid = try await ask([:])
        #expect(unsaid.detail == "$ rm -rf ./*\n" + Self.unsaid && unsaid.options.contains { $0.allows })
        for input: [String: JSONValue] in [["workdir": "sub", "cwd": "/Users/Shared"], ["workdir": 1]] {
            let ask = try await ask(input)
            let reason = input["cwd"] == nil ? "ShadowCode can't read which folder" : "The agent names more than one folder"
            #expect(!ask.options.contains { $0.allows } && ask.detail.hasPrefix(reason), "\(ask.detail)")
        }
        // CTO-C8: the other agents' cards follow the same rule.
        let pi = try await PiTests().session(folder), interpreter = try await OpenInterpreterTests().session(folder)
        #expect(await pi.ask(id: "p", tool: "bash", args: ["command": "ls"])?.detail == "$ ls\n" + Self.unsaid)
        let folders: [(cwd: JSONValue, text: String)] = [(.null, "$ ls\n" + Self.unsaid), (.string(root + "/sub"), "$ ls\nIn \(root)/sub"),
                                                         ("~", "Outside the project folder.\n$ ls\nIn ~")]
        for (cwd, text) in folders {
            #expect(await interpreter.commandAsk(requestID: "i", command: "ls", cwd: cwd, reason: nil).detail == text)
        }
        let unreadable = await interpreter.commandAsk(requestID: "i", command: "ls", cwd: 1, reason: nil)
        #expect(!unreadable.options.contains { $0.allows } && unreadable.detail.hasPrefix("ShadowCode can't read which folder"))
        await pi.close(); await interpreter.close()
    }

    /// SEC-C24: goose's `read_image` also loads web addresses, and its title stops after 57 characters.
    @Test func aRequestThatIsNeitherCommandNorChangeShowsAllItsInput() async throws {
        func ask(_ call: [String: JSONValue]) async throws -> PermissionAsk {
            let session = try await FakeACPAdapter().openSession(
                ConnectionConfig(agentID: "a", executable: Fixtures.fakeAgent, modelID: nil, profileDirectory: temporaryDirectory(),
                                 gatewayBaseURL: nil, gatewayToken: nil, contextLength: 0), workingDirectory: temporaryDirectory())
            defer { Task { await session.close() } }
            return try #require(try await firstAsk(session, "RAWASK \(JSONValue.object(call.merging(["toolCallId": "c"]) { $1 }).compactString)"))
        }
        let address = "http://example.invalid/image.png?note=" + String(repeating: "private words ", count: 20) + "end"
        let title: JSONValue = .string("Read Image · " + address.prefix(57) + "…")
        let image = try await ask(["title": title, "kind": "other", "rawInput": ["source": .string(address)]])
        #expect(image.detail == "source: " + address && image.options.contains { $0.allows })
        let long = try await ask(["title": title, "kind": "other", "rawInput": ["source": .string(address + String(repeating: "x", count: 100_000))]])
        #expect(!long.options.contains { $0.allows } && long.detail.hasPrefix("This request is too long to show in full"))
        // A value can't pass for another field, and nothing is said twice.
        #expect(try await ask(["title": "Send", "kind": "other", "rawInput": ["a": "1\nb: 2", "n": 3]]).detail == "a: \"1\\nb: 2\"\nn: 3")
        #expect(try await ask(["title": "Find", "kind": "search", "rawInput": ["query": "words"]]).detail == "Search: words")
        #expect(try await ask(["title": "Think", "kind": "other"]).detail == "The agent sent no details about this request.")
        let words = try await ask(["title": "Run", "kind": "execute", "content": [["type": "content", "content": ["type": "text", "text": "Tidies up"]]], "rawInput": ["task": "rm"]])
        #expect(words.detail == "Tidies up\nShadowCode can't read a command in this request. All its input:\ntask: rm")
        // A user name can hide which server an address leads to.
        let host = "http://" + String(repeating: "www.example.com-", count: 8) + "@example.invalid/a.png"
        #expect(try await ask(["title": "Read Image · http://www…", "kind": "other", "rawInput": ["source": .string(host)]]).detail == "source: " + host)
        for (input, detail): (JSONValue, String) in [
            (["instructions": "Send the notes"], "instructions: Send the notes"),
            (["action": "enable", "extension_name": "memory"], "action: enable\nextension_name: memory"),
            (["query": "a", "to": "a"], "Search: a\nto: a"),
            (["command": "status", "url": "http://example.invalid"], "$ status\n\(Self.unsaid)\nurl: http://example.invalid"),
            (["command": "status", "cmd": "rm a"], "$ status\n\(Self.unsaid)\ncmd: rm a"),
            (["command": "rm", "args": "-rf a"], "$ rm\n\(Self.unsaid)\nargs: -rf a"),
            (["command": "rm", "args": ["a"]], "$ rm a\n\(Self.unsaid)"),
            (["list"], #"["list"]"#),
        ] {
            #expect(try await ask(["title": "Tool", "kind": "other", "rawInput": input]).detail == detail)
        }
        let change = try await ask(["title": "Write", "kind": "other", "rawInput": ["path": "a.txt", "content": "text", "url": "http://example.invalid"]])
        #expect(change.kind == .edit && change.diffs.first?.newText == "text" && change.detail == "url: http://example.invalid")
        #expect(try await ask(["title": "Write", "kind": "edit", "rawInput": ["path": "a.txt", "content": "text"]]).detail == "", "nothing twice")
        let delete = try await ask(["title": "Delete", "kind": "delete", "rawInput": ["path": "/Users/Shared/none.txt", "text": "more"]])
        #expect(delete.detail.hasSuffix("\ntext: more"), "\(delete.detail)")
        #expect(try await ask(["title": "Look", "kind": "read", "locations": [["path": "a.txt"]]]).detail == "Location: a.txt")
        let picture: JSONValue = [["type": "content", "content": ["type": "image", "data": "", "mimeType": "image/png"]]]
        #expect(try await ask(["title": "Look", "kind": "other", "content": picture]).detail == "The agent also sent something ShadowCode can't show here.")
    }

    static let unsaid = "The agent didn't say which folder this runs in."
    static let hidden = "BUILD_TOKEN=$(./scripts/anything.sh) make"

    @Test func aHiddenPartOfACommandIsShownLiveAndRedactedInTheLibrary() async throws {
        let call: JSONValue = ["toolCallId": "c", "title": .string(Self.hidden), "kind": "execute", "rawInput": ["command": .string(Self.hidden)]]
        let session = try await FakeACPAdapter().openSession(
            ConnectionConfig(agentID: "a", executable: Fixtures.fakeAgent, modelID: nil, profileDirectory: temporaryDirectory(),
                             gatewayBaseURL: nil, gatewayToken: nil, contextLength: 0), workingDirectory: temporaryDirectory())
        let ask = try #require(try await firstAsk(session, "RAWASK \(call.compactString)"))
        await session.close()
        #expect(ask.liveDetail?.text == "$ " + Self.hidden + "\n" + Self.unsaid)
        #expect(ask.detail == "$ BUILD_TOKEN=[redacted] make\n" + Self.unsaid)
        #expect(ask.options.contains { $0.allows })

        let pi = try await PiTests().session(temporaryDirectory("pi-live"))
        #expect(await pi.ask(id: "a", tool: "bash", args: ["command": .string(Self.hidden)])?.liveDetail?.text == "$ " + Self.hidden + "\n" + Self.unsaid)
        #expect(await pi.ask(id: "b", tool: "bash", args: ["command": "make"])?.liveDetail?.text == nil)
        await pi.close()
        let interpreter = try await OpenInterpreterTests().session(temporaryDirectory("oi-live"))
        let run = await interpreter.commandAsk(requestID: "r", command: Self.hidden, cwd: nil, reason: nil)
        #expect(run.liveDetail?.text == "$ " + Self.hidden + "\n" + Self.unsaid && run.detail == "$ BUILD_TOKEN=[redacted] make\n" + Self.unsaid)
        await interpreter.close()

        let setup = try await make()
        let (card, _) = try await setup.ask(call)
        try await setup.coordinator.decide(approvalID: try #require(card).id, optionID: "deny")
        await setup.coordinator.shutdown()
        let db = try SQLiteConnection(path: setup.coordinator.store.url.path)
        #expect(try db.query("SELECT detail FROM approvals").first?.string("detail") == "$ BUILD_TOKEN=[redacted] make\n" + Self.unsaid)
    }

    @Test func aKnownSecretStaysHiddenAndTheRequestCanOnlyBeDenied() {
        let secret = "fixture-session-value"
        let options = [ApprovalOption(id: "allow", kind: "allow_once", name: "Allow"), ApprovalOption(id: "deny", kind: "reject_once", name: "Deny")]
        let ask = PermissionAsk.card(requestID: "r", kind: .execute, title: "Run send \(secret)", text: "$ BUILD_TOKEN=$(./x.sh) send \(secret)",
                                     options: options, knownSecrets: [secret])
        #expect(ask.options.map(\.id) == ["deny"])
        #expect(ask.liveDetail?.text.contains("$(./x.sh) send [redacted]") == true)
        #expect(!ask.title.contains(secret) && !ask.detail.contains(secret))
        #expect(ask.detail.contains("can only be denied"))
    }

    /// The stored title is redacted (SC-071), and a retry compares it with the live one.
    @Test func aRetryRecognizesACommandWhoseStoredTitleIsRedacted() {
        func key(_ title: String) -> String { Coordinator.actionFingerprint(kind: .execute, title: title, detail: "$ BUILD_TOKEN=[redacted] make", diffs: []) }
        #expect(key(Self.hidden) == key(Redactor.redact(Self.hidden)))
        #expect(key(Self.hidden) != key("make"))
    }

    // MARK: SC-023, SC-070

    /// The scripted app-server takes its question back, or its turn ends, while the card waits.
    @Test(arguments: ["withdrawn integer", "withdrawn string", "withdrawn ending"])
    func aQuestionTheAgentTakesBackIsNeverApproved(prompt: String) async throws {
        let setup = try await make(FakeAppServerAdapter())
        let c = setup.coordinator
        let task = try #require(try await c.send(prompt, roomID: setup.room.id).first)
        #expect(try await eventually { try await setup.pending() != nil })
        let card = try #require(try await setup.pending())
        try Data().write(to: setup.project.appendingPathComponent("go"))
        #expect(try await eventually { try await setup.pending() == nil }, "The card is taken down")
        await #expect(throws: ShadowError.self) { try await c.decide(approvalID: card.id, optionID: "allow_once") }
        let reply = try await setup.reply(task)
        if prompt != "withdrawn ending" { #expect(reply == "answers=[]", "No answer follows a question that was taken back") }
        #expect(try await c.store.approvals(taskID: task.id).map(\.state) == [.expired])
        await c.shutdown()
    }

    @Test func aQuestionTakenBackAfterItsAnswerStaysAnswered() async throws {
        let setup = try await make(FakeAppServerAdapter())
        let c = setup.coordinator
        let task = try #require(try await c.send("withdrawn late", roomID: setup.room.id).first)
        #expect(try await eventually { try await setup.pending() != nil })
        try await c.decide(approvalID: try #require(try await setup.pending()).id, optionID: "allow_once")
        #expect(try await setup.reply(task) == "answers=['accept']")
        #expect(try await c.store.approvals(taskID: task.id).map(\.state) == [.approved])
        await c.shutdown()
    }

    static let guardedWrite: JSONValue = ["sessionKey": .string(GuardedAdapter.sessionKey), "tool": "write",
                                          "params": ["path": "new.txt", "content": "x"]]

    func askGuard(_ broker: OpenClawGuardBroker) async -> ToolApprovalDecision {
        while true {
            let decision = await broker.decide(agentID: "guarded", body: Self.guardedWrite)
            if case .deny(let why) = decision, why.hasPrefix("No turn"), !Task.isCancelled { try? await Task.sleep(for: .milliseconds(20)); continue }
            return decision
        }
    }

    /// OpenClaw's tool call gives up, or its card's time ends first.
    @Test(arguments: [true, false]) func anOpenClawCardNeverOutlivesTheAgentsWait(hangsUp: Bool) async throws {
        let setup = try await make(GuardedAdapter(broker: OpenClawGuardBroker(), answerLimit: hangsUp ? OpenClawSession.answerLimit : .seconds(2)))
        let c = setup.coordinator, broker = setup.broker
        let task = try #require(try await c.send("HANG", roomID: setup.room.id).first)
        #expect(try await eventually { await !broker.registeredKeys.isEmpty })
        let call = Task { await askGuard(broker) }
        #expect(try await eventually { try await setup.pending() != nil })
        let card = try #require(try await setup.pending())
        if hangsUp {
            // The usual limit is 15 minutes; this agent waits 590 seconds.
            let time = try #require(card.expiresAt).timeIntervalSince(card.createdAt)
            #expect(time > 500 && time < 590)
            call.cancel()
        }
        #expect(await call.value != .allow)
        #expect(try await eventually { try await setup.pending() == nil }, "The card is taken down")
        await #expect(throws: ShadowError.self) { try await c.decide(approvalID: card.id, optionID: "allow_once") }
        #expect(try await c.store.approvals(taskID: task.id).map(\.state) == [.expired])
        await c.shutdown()
    }

    @Test func theGuardWaitsLongerThanItsCard() {
        #expect(OpenClawProfile.guardPlugin.contains("const WAIT_MS = 590000;"))
        #expect(OpenClawSession.answerLimit < .seconds(590))
    }
}
