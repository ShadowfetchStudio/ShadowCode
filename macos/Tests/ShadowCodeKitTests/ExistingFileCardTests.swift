import Foundation
import Testing
@testable import ShadowCodeKit

/// A change that replaces a file never looks like a new file, also when its text can't be shown.
@Suite struct ExistingFileCardTests {
    struct Place {
        let root = temporaryDirectory("existing")
        let large = (2 << 20) + 1
        var scope: PathGuard { PathGuard(root: root, agentRewritesSpaces: true) }
        var why: [(String, String)] {
            [("photo.png", "Replaces an existing file. Its current content isn't shown, because it isn't text."),
             ("big.txt", "Replaces an existing file. Its current content isn't shown, because it is too large (\(Int64(large).formatted(.byteCount(style: .file))))."),
             ("locked.txt", "Replaces an existing file. Its current content isn't shown, because ShadowCode can't read it."),
             ("folder", "There is already a folder with this name, so the change may not work.")]
        }
        init() throws {
            func file(_ name: String) -> URL { root.appendingPathComponent(name) }
            try FileManager.default.createDirectory(at: file("folder"), withIntermediateDirectories: true)
            try Data([0x89, 0x50, 0xFF, 0x00]).write(to: file("photo.png"))
            try Data(repeating: 97, count: large).write(to: file("big.txt"))
            try Data("secret".utf8).write(to: file("locked.txt"))
            try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: file("locked.txt").path)
            try Data("old\n".utf8).write(to: file("a.txt"))
        }
    }

    private func check(_ ask: PermissionAsk, _ sentence: String, _ what: String) {
        #expect(ask.diffs.count == 1 && ask.diffs.first?.oldText == nil && ask.diffs.first?.unshown == sentence, "\(what)")
        #expect(!ask.title.hasPrefix("Create"), "\(what): \(ask.title)")
        #expect(ask.options.contains { $0.allows }, "\(what) can still be approved")
    }

    @Test func openClawAndPiSayThatAFileIsReplaced() async throws {
        let place = try Place(), pi = try await PiTests().session(place.root)
        func openClaw(_ tool: String, _ params: JSONValue) -> PermissionAsk {
            OpenClawToolPreview.ask(requestID: "1", tool: tool, params: params, workspace: place.scope)
        }
        func add(_ name: String) -> JSONValue { ["input": .string("*** Begin Patch\n*** Add File: \(name)\n+new\n*** End Patch\n")] }
        for (name, sentence) in place.why {
            let write: JSONValue = ["path": .string(name), "content": "new"]
            check(openClaw("write", write), sentence, "OpenClaw write \(name)")
            check(openClaw("apply_patch", add(name)), sentence, "OpenClaw patch \(name)")
            check(try #require(await pi.ask(id: "1", tool: "write", args: write)), sentence, "Pi write \(name)")
        }
        #expect(openClaw("write", ["path": "photo.png", "content": "new"]).title == "Replace photo.png")
        #expect(openClaw("apply_patch", add("a.txt")).diffs.first?.oldText == "old\n")
        let new = openClaw("write", ["path": "new.txt", "content": "new"])
        #expect(new.title == "Create new.txt" && new.diffs.first?.oldText == nil && new.diffs.first?.unshown == nil)
        await pi.close()
    }

    @Test func anEditSaysWhyTheFileIsNotShown() async throws {
        let place = try Place(), pi = try await PiTests().session(place.root)
        let why = [("photo.png", "it isn't text"), ("big.txt", "it is too large ("), ("locked.txt", "ShadowCode can't read it"), ("missing.txt", "there is no such file")]
        for (name, reason) in why {
            let edit: JSONValue = ["path": .string(name), "edits": [["oldText": "a", "newText": "b"]]]
            for ask in [OpenClawToolPreview.ask(requestID: "1", tool: "edit", params: edit, workspace: place.scope),
                        try #require(await pi.ask(id: "1", tool: "edit", args: edit))] {
                #expect(ask.detail.contains("This shows only the requested replacement, not the file, because \(reason)"), "\(ask.detail)")
            }
        }
        await pi.close()
    }

    @Test func openInterpreterSaysThatAFileIsReplaced() async throws {
        let place = try Place(), session = try await OpenInterpreterTests().session(place.root)
        func ask(_ name: String, _ type: String, _ diff: String) async -> PermissionAsk {
            await session.fileAsk(requestID: "1", changes: [["path": .string(name), "kind": ["type": .string(type)], "diff": .string(diff)]], reason: nil)
        }
        for (name, sentence) in place.why { check(await ask(name, "add", "new"), sentence, name) }
        #expect(await ask("a.txt", "add", "new").diffs.first?.oldText == "old\n")
        #expect(await ask("new.txt", "add", "new").diffs.first?.unshown == nil)
        for type in ["update", "delete"] {
            let detail = await ask("photo.png", type, "@@ -1 +1 @@\n-a\n+b\n").detail
            #expect(detail.contains("because it isn't text") && !detail.contains("don't match"), "\(detail)")
        }
        await session.close()
    }

    /// PSE-R4-1: a move onto a name in use says so, for each way in which agents ask for a move.
    @Test func aMoveSaysThatItMayReplaceWhatIsThere() async throws {
        let place = try Place(), session = try await OpenInterpreterTests().session(place.root)
        try Data("precious\n".utf8).write(to: place.root.appendingPathComponent("b.txt"))
        func warning(_ name: String) -> String {
            "There is already something at \(OpenClawToolPreview.absolute(name, place.scope)). This move may replace it."
        }
        func openInterpreter(_ target: String) async -> String {
            await session.fileAsk(requestID: "1", changes: [["path": "a.txt", "kind": ["type": "update", "move_path": .string(target)],
                                                             "diff": "@@ -1 +1 @@\n-old\n+new\n"]], reason: nil).detail
        }
        func openClaw(_ target: String) -> String {
            let patch = "*** Begin Patch\n*** Update File: a.txt\n*** Move to: \(target)\n@@\n-old\n+new\n*** End Patch\n"
            return OpenClawToolPreview.ask(requestID: "1", tool: "apply_patch", params: ["input": .string(patch)], workspace: place.scope).detail
        }
        func acp(_ target: String) throws -> String {
            let diff = FileDiff(path: place.root.appendingPathComponent("a.txt").path, oldText: "old\n", newText: "new\n", insideWorkspace: true)
            return try #require(ChangePreview.complete([diff], kind: "move", input: ["path": "a.txt", "new_path": .string(target)], locations: [],
                                                       files: CardFiles(place.scope))).notes.joined(separator: "\n")
        }
        for name in ["b.txt", "photo.png", "locked.txt", "folder"] {
            #expect(await openInterpreter(name).contains(warning(name)), "Open Interpreter \(name)")
            #expect(openClaw(name).contains(warning(name)), "OpenClaw \(name)")
            #expect(try acp(name).contains(warning(name)), "ACP \(name)")
        }
        // An agent may list the target among its locations, or send the diff for it, or both.
        func acp(diffFor name: String, _ input: JSONValue, _ locations: [String]) throws -> String {
            let diff = FileDiff(path: place.root.appendingPathComponent(name).path, oldText: "old\n", newText: "new\n", insideWorkspace: true)
            return try #require(ChangePreview.complete([diff], kind: "move", input: input, locations: locations, files: CardFiles(place.scope))).notes.joined(separator: "\n")
        }
        for name in ["a.txt", "b.txt"] {
            for locations in [[], ["b.txt"], ["a.txt", "b.txt"]] {
                for input: JSONValue in [["path": "a.txt", "new_path": "b.txt"], ["from": "a.txt", "to": "./b.txt"], ["to": "b.txt"]] {
                    #expect(try acp(diffFor: name, input, locations).contains(warning("b.txt")), "\(name) \(locations) \(input.compactString)")
                }
            }
        }
        // An edit that only names where the file goes.
        let edit = FileDiff(path: place.root.appendingPathComponent("a.txt").path, oldText: "old\n", newText: "new\n", insideWorkspace: true)
        func notes(_ target: String) throws -> String {
            try #require(ChangePreview.complete([edit], kind: "edit", input: ["move_path": .string(target)], locations: [], files: CardFiles(place.scope))).notes.joined()
        }
        #expect(try notes("b.txt").contains(warning("b.txt")) && !notes("a.txt").contains("already something"))
        #expect(try !acp(diffFor: "A.txt", ["path": "a.txt", "new_path": "A.txt"], ["a.txt", "A.txt"]).contains("already something"))
        // Nothing is there, or only the file itself: this disk may ignore capitals.
        for name in ["new.txt", "A.txt", "a.txt", "./a.txt"] {
            for text in [await openInterpreter(name), openClaw(name), try acp(name)] { #expect(!text.contains("already something"), "\(text)") }
        }
        // Outside the project ShadowCode doesn't look.
        #expect(!openClaw("/etc/hosts").contains("already something"))
        await session.close()
    }

    /// PSE-R4-2: every exact match is replaced, also where Swift sees one character.
    @Test func replacingEveryMatchFindsLineEndsAndPartsOfEmoji() throws {
        let root = temporaryDirectory("every"), scope = PathGuard(root: root)
        for (text, old, new, expected) in [
            ("a\r\nfoo\r\nb\nfoo\n", "\nfoo", "\nbar", "a\r\nbar\r\nb\nbar\n"),
            ("a\r\n\nb\n\nc\n", "\n\n", "\n", "a\r\nb\nc\n"),
            ("👩 👩\u{200D}💻", "👩", "X", "X X\u{200D}💻"),
            ("a\r\nfoo\r\n", "\nfoo", "\nbar", "a\r\nbar\r\n"),
            ("e\u{301} \u{E9}", "\u{E9}", "e", "e\u{301} e"),
            ("aaaa", "aa", "", ""), ("xax", "x", "yy", "yyayy")] {
            try Data(text.utf8).write(to: root.appendingPathComponent("a.txt"))
            let raw: JSONValue = ["file_path": "a.txt", "old_string": .string(old), "new_string": .string(new), "replace_all": true]
            let shown = RawInputPreview.diffs(raw, names: .grokBuild, workspace: scope)
            #expect(shown.diffs.first.map { Array($0.newText.utf8) } == Array(expected.utf8) && shown.notes.isEmpty, "\(text.debugDescription)")
        }
    }

    /// SEC-C21: Foundation cuts a long path, so the card would name notes.txt while notes.txt.keep changes.
    @Test func aNameTooLongForTheCardCanOnlyBeDenied() async throws {
        let place = try Place(), pi = try await PiTests().session(place.root)
        let interpreter = try await OpenInterpreterTests().session(place.root)
        try FileManager.default.createDirectory(at: place.root.appendingPathComponent("sub"), withIntermediateDirectories: true)
        for name in ["notes.txt", "notes.txt.keep"] { try Data("old\n".utf8).write(to: place.root.appendingPathComponent("sub/" + name)) }
        let base = place.scope.root.path.utf8.count + 1 + "sub/notes.txt.keep".utf8.count
        for length in (1_000...1_060).filter({ ($0 - base).isMultiple(of: 2) }) {
            let relative = "sub/" + String(repeating: "./", count: (length - base) / 2) + "notes.txt.keep"
            for path in [relative, place.scope.root.path + "/" + relative] {
                let write: JSONValue = ["path": .string(path), "content": "new"]
                let asks = [OpenClawToolPreview.ask(requestID: "1", tool: "write", params: write, workspace: place.scope),
                            try #require(await pi.ask(id: "1", tool: "write", args: write)),
                            await interpreter.fileAsk(requestID: "1", changes: [["path": .string(path), "kind": ["type": "add"], "diff": "new"]], reason: nil)]
                for ask in asks {
                    let diff = try #require(ask.diffs.first)
                    #expect(diff.insideWorkspace == (length < Int(PATH_MAX)), "\(length)")
                    #expect(!diff.insideWorkspace || diff.path.hasSuffix("notes.txt.keep"), "\(length): \(diff.path.suffix(30))")
                }
            }
        }
        await pi.close(); await interpreter.close()
    }

    /// SEC-C22: what ShadowCode says about the files is never cut from a card that can be approved.
    @Test func notesThatDoNotFitCanOnlyBeDenied() async throws {
        let place = try Place(), session = try await OpenInterpreterTests().session(place.root)
        try Data("precious\n".utf8).write(to: place.root.appendingPathComponent("b.txt"))
        func names(_ count: Int) -> [String] { (0..<count).map { "\($0)-" + String(repeating: "n", count: 100) } }
        func openClaw(_ count: Int) -> PermissionAsk {
            let moves = (names(count).map { ($0, $0 + "x") } + [("a.txt", "b.txt")]).flatMap { ["*** Update File: \($0.0)", "*** Move to: \($0.1)", "@@", "-old", "+new"] }
            return OpenClawToolPreview.ask(requestID: "1", tool: "apply_patch", params: ["input": .string((["*** Begin Patch"] + moves + ["*** End Patch"]).joined(separator: "\n"))],
                                           workspace: place.scope)
        }
        func interpreter(_ count: Int, reason: String? = nil) async -> PermissionAsk {
            let changes = (names(count).map { ($0, $0 + "x") } + [("a.txt", "b.txt")]).map {
                ["path": .string($0.0), "kind": ["type": "update", "move_path": .string($0.1)], "diff": "@@ -1 +1 @@\n-old\n+new\n"] as JSONValue
            }
            return await session.fileAsk(requestID: "1", changes: .array(changes), reason: reason)
        }
        func check(_ ask: PermissionAsk, approvable: Bool, _ what: String) {
            #expect(ask.options.contains { $0.allows } == approvable, "\(what)")
            #expect(ask.options.contains { !$0.allows }, "\(what)")
            let text = ask.liveDetail?.text ?? ask.detail
            if approvable { #expect(text.contains("b.txt. This move may replace it."), "\(what)") } else { #expect(text.hasPrefix("This request is too long"), "\(what)") }
        }
        check(openClaw(20), approvable: true, "OpenClaw, 20 moves")
        check(openClaw(300), approvable: false, "OpenClaw, 300 moves")
        check(await interpreter(10), approvable: true, "Open Interpreter, 10 moves")
        check(await interpreter(300), approvable: false, "Open Interpreter, 300 moves")
        // The agent's own words may still be cut.
        check(await interpreter(1, reason: String(repeating: "w", count: 30_000)), approvable: true, "a long reason")
        await session.close()
        #expect(PermissionAsk.card(requestID: "1", kind: .edit, title: "t", notes: String(repeating: "n", count: PermissionAsk.detailLimit + 1), text: "",
                                   diffs: [FileDiff(path: "a", oldText: "a", newText: "b", insideWorkspace: true)],
                                   options: [ApprovalOption(id: "a", kind: "allow_once", name: "Allow")]).options.isEmpty)
    }

    /// PERF-C15: each source is looked up once, not once for every destination.
    @Test func manyMovesInOneRequestAreCheckedQuickly() throws {
        let root = temporaryDirectory("moves"), scope = PathGuard(root: root), count = 400
        for index in 0..<count { try Data("x".utf8).write(to: root.appendingPathComponent("to\(index)")) }
        let list = { (name: String) in JSONValue.array((0..<count).map { .string("\(name)\($0)") }) }
        let given = [FileDiff(path: "from0", oldText: "a", newText: "b", insideWorkspace: true)]
        let start = clock()
        let whole = try #require(ChangePreview.complete(given, kind: "move", input: ["paths": list("from"), "to": list("to")], locations: [], files: CardFiles(scope)))
        #expect(whole.notes.count { $0.contains("already something") } == count)
        // About 0.2 s of processor time. One look for each pair would take over 10 s.
        #expect(Double(clock() - start) / Double(CLOCKS_PER_SEC) < 3)
    }

    /// PERF-C13 and SRE-C9: a short request can't fill a card with any amount of text.
    @Test func aShortRequestCannotLoadAnyAmountOfText() async throws {
        let root = temporaryDirectory("large"), scope = PathGuard(root: root, agentRewritesSpaces: true)
        let size = 2 << 20, count = 40
        for index in 0..<count { try Data(repeating: 97, count: size).write(to: root.appendingPathComponent("\(index).txt")) }
        func patch(_ lines: [String]) -> PermissionAsk {
            OpenClawToolPreview.ask(requestID: "1", tool: "apply_patch",
                                    params: ["input": .string((["*** Begin Patch"] + lines + ["*** End Patch"]).joined(separator: "\n"))], workspace: scope)
        }
        func text(_ diffs: [FileDiff]) -> Int { diffs.reduce(0) { $0 + ($1.oldText?.utf8.count ?? 0) + $1.newText.utf8.count } }
        // The same file again and again: no diffs, and OpenClawSession declines such a request without a card.
        for lines in [["*** Add File: 0.txt", "+x"], ["*** Delete File: 0.txt"], ["*** Delete File: 0.txt", "*** Delete File: ./0.txt"]] {
            #expect(patch(Array(repeating: lines, count: 400).flatMap { $0 }).diffs.isEmpty, "\(lines)")
        }
        // Many files: the first are shown, the rest say why not.
        let added = patch((0..<count).flatMap { ["*** Add File: \($0).txt", "+x"] })
        #expect(added.diffs.count == count && text(added.diffs) <= CardFiles.limit + count * 2)
        #expect(added.diffs.first?.oldText?.utf8.count == size && added.diffs.allSatisfy { !$0.isNew })
        #expect(added.diffs.last?.unshown == "Replaces an existing file. Its current content isn't shown, because the request names too many large files.")
        let deleted = patch((0..<count).map { "*** Delete File: \($0).txt" })
        #expect(deleted.diffs.count == count && text(deleted.diffs) <= CardFiles.limit)
        #expect(deleted.detail.contains("Deletes 39.txt. Its content can't be shown, because the request names too many large files."))
        let session = try await OpenInterpreterTests().session(root)
        for type in ["add", "delete", "update"] {
            let changes = (0..<count).map { _ in ["path": "0.txt", "kind": ["type": .string(type)], "diff": "@@ -1 +1 @@\n-b\n+c\n"] as JSONValue }
            let ask = await session.fileAsk(requestID: "1", changes: .array(changes), reason: nil)
            #expect(ask.diffs.count == count && text(ask.diffs) <= CardFiles.limit + count * 100, "\(type)")
        }
        await session.close()
        // Replacing every "a" of a large file by a long text.
        let every: JSONValue = ["file_path": "0.txt", "old_string": "a", "new_string": .string(String(repeating: "b", count: 1_000)), "replace_all": true]
        let grown = RawInputPreview.diffs(every, names: .grokBuild, workspace: scope)
        #expect(grown.unreadable && grown.diffs.isEmpty)
        let small: JSONValue = ["file_path": "0.txt", "old_string": "a", "new_string": "bb", "replace_all": true]
        #expect(RawInputPreview.diffs(small, names: .grokBuild, workspace: scope).diffs.first?.newText.utf8.count == size * 2)
        try FileManager.default.removeItem(at: root)
    }

    @Test func aReplacedFileIsNotListedAsCreated() {
        func created(_ unshown: String?) -> Bool? {
            let diff = FileDiff(path: "/p/photo.png", oldText: nil, newText: "new", insideWorkspace: true, unshown: unshown)
            let approval = ApprovalRequest(id: "1", taskID: "t", agentID: "a", roomID: "r", kind: .edit, title: "Write", detail: "",
                                           diffs: [diff], options: [], state: .approved, createdAt: .now)
            return ChangedFiles.summarize([approval]).first?.latest.created
        }
        #expect(created("Replaces an existing file.") == false && created(nil) == true)
    }

    /// Requests stored by older versions have no such field.
    @Test func anOlderStoredChangeStillReads() throws {
        let old = Data(#"{"path":"/p/a.txt","newText":"x","insideWorkspace":true}"#.utf8)
        #expect(try JSONDecoder().decode(FileDiff.self, from: old) == FileDiff(path: "/p/a.txt", oldText: nil, newText: "x", insideWorkspace: true))
    }
}
