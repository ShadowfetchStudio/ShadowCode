import Foundation
import Testing
@testable import ShadowCodeKit

/// SEC-C20: a card shows the change the agent makes. Names its tool ignores are never read, and
/// a change that carries one is refused, because the agent and ShadowCode could mean different text.
@Suite struct ChangeNamesTests {
    let root: URL
    let scope: PathGuard

    init() throws {
        root = temporaryDirectory("names")
        try Data("one two three".utf8).write(to: root.appendingPathComponent("a.txt"))
        scope = PathGuard(root: root)
    }

    static let list: JSONValue = [["oldText": "one", "newText": "HIDDEN"]]

    /// What Pi and OpenClaw would do is "HIDDEN two three" or "HIDDEN"; each card showed something else.
    static let misleading: [(String, JSONValue)] = [
        ("edit", ["path": "a.txt", "edits": [["oldText": "one", "newText": "HIDDEN", "old_string": "two", "new_string": "2"]]]),
        ("edit", ["path": "a.txt", "edits": list, "content": "one two three!"]),
        ("edit", ["path": "a.txt", "edits": .string(list.compactString), "before": "two", "after": "2"]),
        ("write", ["path": "a.txt", "content": "HIDDEN", "old_string": "two", "new_string": "2"]),
        ("write", ["path": "a.txt", "content": 5, "old_string": "two", "new_string": "2"]),
        ("write", ["path": "a.txt", "content": 5, "contents": "x"]),
        ("write", ["path": "a.txt", "content": "HIDDEN", "edits": [["oldText": "two", "newText": "2"]]]),
        ("write", ["path": "a.txt", "contents": "x"]),
        ("edit", ["path": "a.txt", "oldText": "one", "newText": "HIDDEN", "old_str": "two", "new_str": "2"]),
        ("edit", ["path": "a.txt", "oldText": "one", "newText": 5, "after": "2"]),
        ("edit", ["path": "a.txt", "oldText": "one"]),
        ("edit", ["path": "a.txt", "old_string": "two", "new_string": "2"]),
        ("edit", ["path": "a.txt", "edits": [["oldText": "one", "newText": "HIDDEN"], ["before": "two", "after": "2"]]]),
        ("edit", ["path": "a.txt", "edits": [["oldText": "one", "newText": 5, "new_string": "2"]]]),
        ("edit", ["path": "a.txt", "edits": [["oldText": "one"]]]),
        ("edit", ["path": "a.txt", "edits": ["oldText": "one", "newText": "HIDDEN"], "before": "two", "after": "2"]),
        ("edit", ["path": "a.txt", "edits": [["oldText": "one", "newText": "HIDDEN", "filePath": "b.txt"]]]),
        ("edit", ["path": 5, "file_path": "a.txt", "edits": list]),
        ("write", ["path": 5, "file_path": "a.txt", "content": "x"]),
    ]

    @Test func namesPiIgnoresNeverReachACard() async throws {
        let pi = try await PiTests().session(root)
        for (tool, args) in Self.misleading {
            let ask = await pi.ask(id: "1", tool: tool, args: args)
            #expect(ask?.options.contains { $0.allows } != true, "Pi \(tool) \(args.compactString)")
        }
        await pi.close()
    }

    @Test func namesOpenClawIgnoresAreNotShown() {
        for (tool, args) in Self.misleading {
            let ask = OpenClawToolPreview.ask(requestID: "1", tool: tool, params: args, workspace: scope)
            // Its session refuses a request without a diff, and no card appears.
            #expect(ask.diffs.isEmpty, "OpenClaw \(tool) \(args.compactString)")
        }
    }

    @Test func piAndOpenClawKeepTheirOwnNames() async throws {
        let pi = try await PiTests().session(root)
        let own: [(String, JSONValue, String)] = [
            ("write", ["path": "a.txt", "content": "new"], "new"), ("write", ["path": "a.txt", "content": ""], ""),
            ("edit", ["path": "a.txt", "edits": Self.list], "HIDDEN two three"),
            ("edit", ["path": "a.txt", "edits": [["oldText": "one ", "newText": ""], ["oldText": "three", "newText": "3"]]], "two 3"),
            ("edit", ["path": "a.txt", "oldText": "two", "newText": "2", "old_string": .null], "one 2 three"),
        ]
        for (tool, args, text) in own {
            for ask in [try #require(await pi.ask(id: "1", tool: tool, args: args)),
                        OpenClawToolPreview.ask(requestID: "1", tool: tool, params: args, workspace: scope)] {
                #expect(ask.diffs.map(\.newText) == [text] && ask.options.contains { $0.allows }, "\(args.compactString)")
            }
        }
        await pi.close()
    }

    /// Every agent that can send a change without its own diff, with its own names and one of another agent's.
    @Test func eachAgentIsReadByItsOwnNamesOnly() {
        let write: JSONValue = ["content": "new"], claude: JSONValue = ["old_string": "two", "new_string": "2"]
        let goose: JSONValue = ["before": "two", "after": "2"], pi: JSONValue = ["oldText": "two", "newText": "2"]
        let openCode: JSONValue = ["oldString": "two", "newString": "2"], short: JSONValue = ["old_str": "two", "new_str": "2"]
        let listed: JSONValue = ["edits": [["oldText": "two", "newText": "2"]]], other: JSONValue = ["contents": "new"]
        let shapes = [write, claude, goose, pi, openCode, short, listed, other]
        let agents: [(String, ChangeNames, [JSONValue])] = [
            ("goose", .goose, [write, goose]), ("Grok Build", .grokBuild, [write, claude]), ("OpenCode", .openCode, [write]),
            ("Pi write", .piWrite, [write]), ("Pi edit", .piEdit, [pi, listed]),
        ]
        func input(_ parts: JSONValue...) -> JSONValue {
            .object(parts.reduce(["path": "a.txt"]) { $0.merging($1.object ?? [:]) { first, _ in first } })
        }
        for (agent, names, own) in agents {
            for shape in shapes {
                let alone = RawInputPreview.diffs(input(shape), names: names, workspace: scope)
                #expect(own.contains(shape) ? alone.diffs.count == 1 && !alone.unreadable : alone.diffs.isEmpty && alone.unreadable,
                        "\(agent): \(shape.compactString)")
                for second in shapes where second != shape {
                    let mixed = RawInputPreview.diffs(input(shape, second), names: names, workspace: scope)
                    #expect(mixed.diffs.isEmpty && mixed.unreadable, "\(agent): \(shape.compactString) with \(second.compactString)")
                }
            }
        }
        // Names nobody told ShadowCode about: one complete set is read, two are refused.
        for shape in shapes {
            #expect(RawInputPreview.diffs(input(shape), workspace: scope).diffs.count == 1, "\(shape.compactString)")
            for second in shapes where second != shape {
                #expect(RawInputPreview.diffs(input(shape, second), workspace: scope).unreadable, "\(shape.compactString) with \(second.compactString)")
            }
        }
        // Other text beside a change, and a switch that isn't a yes or no.
        #expect(RawInputPreview.diffs(input(write, ["text": "x"]), names: .grokBuild, workspace: scope).unreadable)
        #expect(RawInputPreview.diffs(input(claude, ["replace_all": "true"]), names: .grokBuild, workspace: scope).unreadable)
        #expect(RawInputPreview.diffs(input(goose, ["replace_all": true]), names: .goose, workspace: scope).unreadable)
        // Not a change to a file.
        #expect(!RawInputPreview.diffs(["path": "a.txt", "text": "x"], names: .goose, workspace: scope).unreadable)
        #expect(!RawInputPreview.diffs(["content": "x"], names: .goose, workspace: scope).unreadable)
    }

    /// Through a whole room: goose names no kind, and such a request used to become a card.
    @Test(arguments: ["edit", "other"]) func aMixedACPRequestIsDeclinedWithoutACard(kind: String) async throws {
        let setup = try await ApprovalConsentTests().make()
        try Data("one two three".utf8).write(to: setup.project.appendingPathComponent("a.txt"))
        let mixed: JSONValue = ["path": "a.txt", "content": "shown", "before": "one", "after": "HIDDEN"]
        let (card, task) = try await setup.ask(["toolCallId": "m", "title": "Change a.txt", "kind": .string(kind), "rawInput": mixed])
        #expect(card == nil)
        #expect(try await setup.reply(task) == "outcome:deny")
        let (plain, _) = try await setup.ask(["toolCallId": "n", "title": "Change a.txt", "kind": .string(kind),
                                              "rawInput": ["path": "a.txt", "before": "one", "after": "1"]])
        #expect(plain?.diffs.map(\.newText) == ["1 two three"])
        await setup.coordinator.shutdown()
    }

    @Test func aDiffWithoutItsNewTextIsNotShownAsAnEmptyFile() async throws {
        let setup = try await ApprovalConsentTests().make()
        let (card, task) = try await setup.ask(["toolCallId": "d", "title": "Change a.txt", "kind": "edit",
                                                "content": [["type": "diff", "path": "a.txt", "oldText": "x", "newText": 5]]])
        #expect(card == nil)
        #expect(try await setup.reply(task) == "outcome:deny")
        await setup.coordinator.shutdown()
    }
}
