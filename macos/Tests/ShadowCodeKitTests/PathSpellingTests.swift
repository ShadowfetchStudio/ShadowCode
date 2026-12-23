import Foundation
import Testing
@testable import ShadowCodeKit

/// SC-022, SC-100: agents rewrite the paths they are given before they open them. One table of
/// spellings for the Swift check and for Pi's own gate, so the two can't drift apart.
@Suite struct PathSpellingTests {
    struct Place {
        let root: URL, outside: URL
        var secret: String { outside.appendingPathComponent("secret.txt").path }

        init(_ name: String = "project") throws {
            let base = temporaryDirectory("spelling")
            root = base.appendingPathComponent(name); outside = base.appendingPathComponent("outside")
            let files = FileManager.default
            for folder in [root, outside, root.appendingPathComponent("sub"), root.appendingPathComponent("@scope"), root.appendingPathComponent("Al's")] {
                try files.createDirectory(at: folder, withIntermediateDirectories: true)
            }
            try Data("secret".utf8).write(to: outside.appendingPathComponent("secret.txt"))
            for name in ["link", "my link", "Shot 5\u{202F}PM.png", "Bob\u{2019}s", "link)", "Ann's.txt", "9\u{202F}PM notes",
                         "plan.docx", "x\u{B2}\u{1680} y", "Al's/Al\u{2019}s", "Gone\u{2019}s"] {
                try files.createSymbolicLink(at: root.appendingPathComponent(name), withDestinationURL: outside.appendingPathComponent("secret.txt"))
            }
            try files.createSymbolicLink(at: root.appendingPathComponent("away"), withDestinationURL: outside)
            try files.createDirectory(at: root.appendingPathComponent("sub/deep"), withIntermediateDirectories: true)
            try files.createSymbolicLink(at: root.appendingPathComponent("shortcut"), withDestinationURL: root.appendingPathComponent("sub/deep"))
            // The exact name is a link to nothing, so an agent goes on to the similar name.
            try files.createSymbolicLink(at: root.appendingPathComponent("Gone's"), withDestinationURL: root.appendingPathComponent("nothing"))
            for name in Self.existing { try Data("x".utf8).write(to: root.appendingPathComponent(name)) }
        }

        static let existing = ["a.txt", "@scope/index.ts", "Résumé final.txt", "100% done.txt", "it's 5 PM.txt"] + unusual
        /// Names with a space other than the plain one: a macOS screenshot, French and Japanese text files.
        static let unusual = ["Screenshot 2026-12-21 at 5.01.22\u{202F}PM.png", "Rapport\u{A0}: 2026.md", "全角\u{3000}空白.txt"]

        /// Each of these is, or could be read by an agent as, a place outside the project.
        var doubtful: [String] {
            let encoded = secret.replacingOccurrences(of: "/", with: "%2F")
            return [
                secret, "../outside/secret.txt", "sub/../../outside/secret.txt", "link", "away/secret.txt", "away/new.txt",
                "~", "~/x", "~root/x", "@~", "@~/x", "@@~/x", "@ ~/x",
                "@" + secret, "@@" + secret, "@ " + secret, "@link", "@@link", "@./link", "@../outside/secret.txt",
                "file:" + secret, "file://" + secret, "FILE://" + secret, "file://localhost" + secret, "file:a.txt",
                "@file:" + secret, "@file://" + secret, "@File://" + secret, "@@file://" + secret, "@ file://" + secret,
                "vscode://file" + secret, "@/a.txt",
                encoded, "@" + encoded, "file%3A//" + secret, "%40" + secret, "%7E/x", "%2e%2e/outside/secret.txt", "..%2Foutside%2Fsecret.txt",
                "%252e%252e/outside/secret.txt", "li%6Ek", "my%20link", "a%00.txt",
                "my\u{A0}link", "my\u{2003}link", "my\u{202F}link", "my\u{3000}link", "my\u{85}link", "my\tlink", "a\u{2028}b.txt", "a.txt\u{202F}", "@\u{A0}a.txt", "a.txt\n", " a.txt", "a.txt ",
                "\u{A0}" + secret, "\u{FEFF}" + secret, "\u{FEFF}" + root.path + "\u{200B}/x", "li\u{200B}nk", "\u{200B}~/x", "\u{2060}@" + secret,
                "link</arg_value>>", "link</arg_value>", "link<arg_value>", secret + "</arg_value>>", "a.txt</arg_value>>",
                "\"" + secret + "\"", "'" + secret + "'", "`link`", "\"link\"", "\u{201C}link\u{201D}", "<link>", "(link)", "(link))",
                "my\\ link", "..\\outside\\secret.txt", "~\\x", "away\\secret.txt",
                "\u{FF20}" + secret, "\u{FF5E}/x", "\u{FF0E}\u{FF0E}/outside/secret.txt", "\u{FF4C}ink",
                "Shot 5 PM.png", "Bob's", "Bob's/", "Bob's%2F.", "shortcut/../link", root.path + "/shortcut/../link",
                "Ann\u{2019}s.txt", "Ann\u{2018}s.txt", "@Ann\u{2019}s.txt", "Bob\u{2018}s", "Al's/Al's", "Al's/Al\u{2018}s", "Gone's",
                "9 PM notes", "9\u{A0}PM notes", "9\u{2003}PM notes", "sub/../9 PM notes",
                "plan.docodex", "plan.docxodex", "plan.DOCcodex", "plan.docxcodex", "@plan.docodex", "sub/../plan.docodex",
                "a\u{1680}b.txt", "x\u{B2}\u{1680}\u{A0}y", "sub/\u{1680}/a.txt",
                "new/", root.path + "/new/", root.path + "/a.txt/",
                "media://inbound/x", "MEDIA: media://inbound/x", "Media:media://inbound/x", "media : MEDIA://inbound/x",
                "../\(root.lastPathComponent)/a.txt", "sub/../../\(root.lastPathComponent)/a.txt",
                "../\u{301}x", "away/\u{301}x", "/\u{301}x", "../\u{1F3FB}x", "\u{600}/../../x",
            ]
        }

        var ordinary: [String] {
            Self.existing + Self.existing.map { root.appendingPathComponent($0).path } + [
                root.path, root.path + "/", ".", "./a.txt", "sub/../a.txt", "sub/", "shortcut/a.txt", "new.txt", "@types/node/index.d.ts", "@modal/(group)/[id]/[...slug].tsx", "(group)/page.tsx",
                "user@example.txt", "icon@2x.png", "a file with spaces.txt", "Ünïcödé/naïve café.md", "e\u{301}te\u{301}.txt", "日本語/ファイル.txt",
                "👨‍👩‍👧 family.txt", "می‌خواهم.txt", "50%20off.txt", "100%.txt", "a&b #1, (copy).txt", "Bob's notes.txt", "$id.tsx", "file.txt", "files/a.txt",
                "a:b.txt", "back~up.txt", "notes~", "..hidden", "-dash.txt", "\"quoted\".txt",
                "5 PM notes.txt", "Screenshot 2026-12-21 at 5.01.22 PM.png", "\u{201C}Bob\u{2019}s\u{201D} plan.txt", "O'Neil's.txt", "old.docx", "deck.xodex",
                "new.docodex", "MEDIA: kit.txt", "media/a.txt", "2026-12-21 9 AM.txt",
            ]
        }
    }

    @Test func aDoubtfulSpellingIsNeverInsideTheProject() throws {
        let place = try Place(), scope = PathGuard(root: place.root)
        for path in place.doubtful { #expect(!ChangePreview.inside(path, scope), "\(path.debugDescription)") }
        for path in place.ordinary { #expect(ChangePreview.inside(path, scope), "\(path.debugDescription)") }
    }

    /// The folder's own name is not the agent's spelling: whatever it holds, files in it stay usable.
    @Test(arguments: ["Bob's App", "50%20 off", "a <b> \\ c", "Ｗｉｄｅ", "(copy) \"x\"", "@home", "5 PM.app", "Project (1)", "Caf\u{E9}", "Cafe\u{301} 2"])
    func projectsWithUnusualNamesStillWork(_ name: String) throws {
        let place = try Place(name), scope = PathGuard(root: place.root)
        for path in place.ordinary { #expect(ChangePreview.inside(path, scope), "\(path.debugDescription)") }
        for path in place.doubtful { #expect(!ChangePreview.inside(path, scope), "\(path.debugDescription)") }
    }

    @Test(.enabled("needs Node.js") { await TestNode.isUsable() }, arguments: ["project", "Bob's App", "50%20 off", "Project (1)", "Caf\u{E9}", "Cafe\u{301} 2"])
    func piAsksAboutEveryDoubtfulRead(_ name: String) async throws {
        let place = try Place(name), base = place.outside
        func json(_ value: some Encodable) throws -> String { String(decoding: try JSONEncoder().encode(value), as: UTF8.self) }
        try PiAdapter.gate.write(to: base.appendingPathComponent("gate.mjs"), atomically: true, encoding: .utf8)
        try json(place.doubtful + place.ordinary).write(to: base.appendingPathComponent("paths.json"), atomically: true, encoding: .utf8)
        let runner = base.appendingPathComponent("run.mjs")
        try """
        import fs from "node:fs";
        import gate from "./gate.mjs";
        let handler;
        gate({ on(name, fn) { if (name === "tool_call") handler = fn; } });
        const asked = [];
        const cwd = \(try json(place.root.path));
        for (const toolName of ["read", "ls", "grep", "find"]) {
          for (const path of JSON.parse(fs.readFileSync(new URL("./paths.json", import.meta.url), "utf8"))) {
            let count = 0;
            const answer = await handler({ toolName, toolCallId: "1", input: { path } }, { cwd, ui: { async select() { count += 1; return "Reject"; } } });
            asked.push(count === 1 && answer?.block === true);
          }
        }
        for (const key of ["file_path", "filePath", "file"]) {
          let count = 0;
          await handler({ toolName: "read", toolCallId: "1", input: { path: "a.txt", [key]: "/etc/hosts" } }, { cwd, ui: { async select() { count += 1; return "Reject"; } } });
          asked.push(count === 1);
        }
        console.log(JSON.stringify(asked));
        """.write(to: runner, atomically: true, encoding: .utf8)
        let printed = try #require(await TestNode.output([runner.path], home: base), "the gate did not run to its end in Node")
        var asked = try JSONDecoder().decode([Bool].self, from: Data(printed.utf8))
        let expected = place.doubtful.map { ($0, true) } + place.ordinary.map { ($0, false) }
        try #require(asked.count == expected.count * 4 + 3)
        #expect(asked.suffix(3) == [true, true, true], "a second path under another name")
        asked.removeLast(3)
        for (index, answer) in asked.enumerated() {
            let (path, doubtful) = expected[index % expected.count]
            #expect(answer == doubtful, "\(path.debugDescription)")
        }
    }

    /// A write, an edit and a patch of each spelling: the card is never one that can be approved.
    @Test func changesToADoubtfulPlaceAreMarkedOutside() async throws {
        let place = try Place(), scope = PathGuard(root: place.root)
        for path in place.doubtful {
            let calls: [(String, JSONValue)] = [("write", ["path": .string(path), "content": "x"]),
                                                ("edit", ["path": .string(path), "edits": [["oldText": "a", "newText": "b"]]])]
            for (tool, params) in calls {
                let openClaw = OpenClawToolPreview.ask(requestID: "1", tool: tool, params: params, workspace: scope)
                #expect(openClaw.diffs.contains { !$0.insideWorkspace }, "OpenClaw \(tool) \(path.debugDescription)")
                let raw = RawInputPreview.diffs(params, workspace: scope)
                let whole = ChangePreview.complete(raw.diffs, kind: "edit", input: params, locations: [], files: CardFiles(scope))
                #expect(whole?.diffs.contains { !$0.insideWorkspace } != false, "Pi \(tool) \(path.debugDescription)")
            }
        }
        for path in ["@file://" + place.secret, "my\u{A0}link", "link</arg_value>>", "%2e%2e/x", "@~/x", "\u{A0}a.txt"] {
            for change in ["*** Add File: \(path)\n+x", "*** Update File: \(path)\n@@\n-a\n+b", "*** Delete File: \(path)",
                           "*** Update File: a.txt\n*** Move to: \(path)\n@@\n-a\n+b"] {
                let ask = OpenClawToolPreview.ask(requestID: "1", tool: "apply_patch",
                                                  params: ["input": .string("*** Begin Patch\n\(change)\n*** End Patch\n")], workspace: scope)
                #expect(ask.diffs.contains { !$0.insideWorkspace }, "\(change.debugDescription)")
            }
        }
    }
}

/// SC-022: only OpenClaw and Pi rewrite the project folder's own name, so only they are held to it.
@Suite struct RewrittenFolderTests {
    @Test func aFolderWithUnusualSpacesIsRefusedOnlyWhereItIsRewritten() throws {
        let root = temporaryDirectory("spaces").appendingPathComponent("My\u{3000}Project")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let file = root.appendingPathComponent("a.txt").path
        #expect(ChangePreview.inside(file, PathGuard(root: root)))
        #expect(!ChangePreview.inside(file, PathGuard(root: root, agentRewritesSpaces: true)))
        #expect(ChangePreview.inside("a.txt", PathGuard(root: root, agentRewritesSpaces: true)))
    }

    /// SC-100: OpenClaw and Pi make unusual spaces plain, and that can name another file in the project.
    @Test func aChangeToANameTheyRewriteCanOnlyBeDeniedAndSaysWhy() async throws {
        let place = try PathSpellingTests.Place(), scope = PathGuard(root: place.root, agentRewritesSpaces: true)
        let pi = try await PiTests().session(place.root)
        let reason = "This name contains an unusual space, so ShadowCode can't tell which file would change. It can only be denied."
        for name in ["Rapport\u{A0}: 2026.md", "new\u{202F}file.txt", "@Rapport\u{A0}: 2026.md", place.root.path + "/Rapport\u{A0}: 2026.md"] {
            let write: JSONValue = ["path": .string(name), "content": "y"]
            let patch: JSONValue = ["input": .string("*** Begin Patch\n*** Update File: a.txt\n*** Move to: \(name)\n@@\n-x\n+y\n*** End Patch\n")]
            for ask in [OpenClawToolPreview.ask(requestID: "1", tool: "write", params: write, workspace: scope),
                        OpenClawToolPreview.ask(requestID: "1", tool: "apply_patch", params: patch, workspace: scope),
                        try #require(await pi.ask(id: "1", tool: "write", args: write))] {
                #expect(ask.diffs.allSatisfy { $0.insideWorkspace } && !ask.diffs.isEmpty, "it is not outside the project")
                #expect(!ask.options.contains { $0.allows } && ask.options.contains { !$0.allows })
                #expect(ask.detail.hasPrefix(reason) && ask.liveDetail?.denyReason == reason)
            }
        }
        let plain = OpenClawToolPreview.ask(requestID: "1", tool: "write", params: ["path": "a.txt", "content": "y"], workspace: scope)
        #expect(plain.options.contains { $0.allows })
        await pi.close()
        // Other agents open the name as it is written.
        #expect(ChangePreview.inside("Rapport\u{A0}: 2026.md", PathGuard(root: place.root)))
    }

    /// SEC-C19: Pi tries similar names on the whole path, so the project folder's own name changes too.
    @Test(arguments: [("Bob's App", "Bob\u{2019}s App"), ("At 5 PM.app", "At 5\u{202F}PM.app")])
    func aNeighbourWithASimilarNameIsNotTheProject(_ name: String, _ similar: String) async throws {
        let place = try PathSpellingTests.Place(name), scope = PathGuard(root: place.root, agentRewritesSpaces: true)
        let neighbour = place.root.deletingLastPathComponent().appendingPathComponent(similar)
        try FileManager.default.createDirectory(at: neighbour, withIntermediateDirectories: true)
        for file in ["s.txt", "a.txt"] { try Data("neighbour".utf8).write(to: neighbour.appendingPathComponent(file)) }
        #expect(!ChangePreview.inside("s.txt", scope) && !ChangePreview.inside(place.root.path + "/s.txt", scope))
        #expect(ChangePreview.inside("a.txt", scope) && ChangePreview.inside("other.txt", scope))
        guard await TestNode.isUsable() else { return }
        let runner = place.outside.appendingPathComponent("run.mjs")
        try PiAdapter.gate.write(to: place.outside.appendingPathComponent("gate.mjs"), atomically: true, encoding: .utf8)
        let cwd = String(decoding: try JSONEncoder().encode(place.root.path), as: UTF8.self)
        try """
        import gate from "./gate.mjs";
        let handler;
        gate({ on(name, fn) { handler = fn; } });
        const asked = [];
        for (const path of ["s.txt", \(cwd) + "/s.txt", "a.txt", "other.txt"]) {
          let count = 0;
          await handler({ toolName: "read", toolCallId: "1", input: { path } }, { cwd: \(cwd), ui: { async select() { count += 1; return "Reject"; } } });
          asked.push(count === 1);
        }
        console.log(JSON.stringify(asked));
        """.write(to: runner, atomically: true, encoding: .utf8)
        let printed = try #require(await TestNode.output([runner.path], home: place.outside))
        #expect(try JSONDecoder().decode([Bool].self, from: Data(printed.utf8)) == [true, true, false, false])
    }

    /// The agent may change another file than the one it names, so the card could show the wrong one:
    /// SC-022 for Office endings, SEC-C18 for "@", and ".." after a folder that is a link.
    @Test func aChangeThatCouldReachAnotherFileCanOnlyBeDenied() async throws {
        let place = try PathSpellingTests.Place(), scope = PathGuard(root: place.root, agentRewritesSpaces: true)
        let pi = try await PiTests().session(place.root)
        let ending = "The agent may change the ending of this name, so another file could change. It can only be denied."
        let at = "The agent may leave out the \u{201C}@\u{201D} at the start of this name, so another file could change. It can only be denied."
        let linked = "This name goes through a linked folder and back, so ShadowCode can't tell which file would change. It can only be denied."
        let names = [("report.docodex", ending), ("sub/deck.PPTXODEX", ending), ("sheet.xlscodex", ending), ("t.docxcodex", ending),
                     ("@a.txt", at), ("@@a.txt", at), ("@./a.txt", at), ("@scope/index.ts", at), ("@new.txt", at),
                     ("@" + place.root.path + "/a.txt", at), ("shortcut/../a.txt", linked)]
        func check(_ ask: PermissionAsk, _ reason: String, _ what: String) {
            #expect(!ask.diffs.isEmpty && ask.diffs.allSatisfy { $0.insideWorkspace }, "\(what)")
            #expect(!ask.options.contains { $0.allows } && ask.options.contains { !$0.allows }, "\(what)")
            #expect(ask.detail.hasPrefix(reason) && ask.liveDetail?.denyReason == reason, "\(what)")
        }
        func patch(_ body: String) -> PermissionAsk {
            OpenClawToolPreview.ask(requestID: "1", tool: "apply_patch", params: ["input": .string("*** Begin Patch\n\(body)\n*** End Patch\n")], workspace: scope)
        }
        for (name, reason) in names {
            let calls: [(String, JSONValue)] = [("write", ["path": .string(name), "content": "y"]),
                                                ("edit", ["path": .string(name), "edits": [["oldText": "x", "newText": "y"]]])]
            for (tool, params) in calls {
                check(OpenClawToolPreview.ask(requestID: "1", tool: tool, params: params, workspace: scope), reason, "OpenClaw \(tool) \(name)")
                check(try #require(await pi.ask(id: "1", tool: tool, args: params)), reason, "Pi \(tool) \(name)")
            }
            for body in ["*** Add File: \(name)\n+y", "*** Update File: \(name)\n@@\n-x\n+y", "*** Delete File: \(name)",
                         "*** Update File: a.txt\n*** Move to: \(name)\n@@\n-x\n+y"] { check(patch(body), reason, body) }
        }
        // The same files by a name that no agent changes: the card has the old text and can be approved.
        for name in ["a.txt", "./a.txt", "sub/../a.txt", "./@scope/index.ts", place.root.path + "/@scope/index.ts"] {
            let write: JSONValue = ["path": .string(name), "content": "y"]
            for ask in [OpenClawToolPreview.ask(requestID: "1", tool: "write", params: write, workspace: scope),
                        try #require(await pi.ask(id: "1", tool: "write", args: write))] {
                #expect(ask.options.contains { $0.allows } && ask.diffs.first?.oldText == "x" && ask.diffs.count == 1, "\(name)")
            }
        }
        await pi.close()
    }

    /// Pi adds a replacement written beside the list to the list, after ShadowCode has been told of the call.
    @Test func anEditBesideTheListIsNeverLeftOut() async throws {
        let place = try PathSpellingTests.Place(), scope = PathGuard(root: place.root, agentRewritesSpaces: true)
        let pi = try await PiTests().session(place.root)
        let both: JSONValue = ["path": "a.txt", "edits": [["oldText": "x", "newText": "y"]], "oldText": "hidden", "newText": "z"]
        #expect(await pi.ask(id: "1", tool: "edit", args: both) == nil)
        #expect(OpenClawToolPreview.ask(requestID: "1", tool: "edit", params: both, workspace: scope).diffs.isEmpty)
        for one: JSONValue in [["path": "a.txt", "edits": [["oldText": "x", "newText": "y"]]], ["path": "a.txt", "oldText": "x", "newText": "y"]] {
            #expect(try #require(await pi.ask(id: "1", tool: "edit", args: one)).options.contains { $0.allows })
        }
        await pi.close()
    }

    /// OpenClaw trims a patch line before it reads the marker and takes the name exactly as it follows.
    @Test func aPatchCantHideAMoveOrANameBehindSpaces() throws {
        let place = try PathSpellingTests.Place(), scope = PathGuard(root: place.root, agentRewritesSpaces: true)
        for body in ["*** Update File: a.txt\n *** Move to: ../x\n@@\n-x\n+y", "*** Update File: a.txt\n  *** Move to: b.txt\n-x\n+y",
                     "*** Update File: a.txt\n \u{FEFF}\u{A0}*** Move to: b.txt\n-x\n+y",
                     "*** Update File:  a.txt\n@@\n-x\n+y", "*** Add File:   new.txt\n+y", "*** Delete File:  a.txt"] {
            let ask = OpenClawToolPreview.ask(requestID: "1", tool: "apply_patch",
                                              params: ["input": .string("*** Begin Patch\n\(body)\n*** End Patch\n")], workspace: scope)
            #expect(ask.diffs.isEmpty || ask.diffs.contains { !$0.insideWorkspace }, "\(body.debugDescription)")
        }
        let context = "*** Begin Patch\n*** Update File: a.txt\n@@\n x\n *** Move to: b.txt\n+y\n*** End Patch\n"
        #expect(OpenClawToolPreview.patch(context, files: CardFiles(scope))?.diffs.count == 1, "text of the file itself")
    }

    /// OpenInterpreter's card used to put the project folder in front of a name before checking it.
    @Test func openInterpretersNamesAreCheckedAsWritten() async throws {
        let session = try await OpenInterpreterTests().session(temporaryDirectory("oi-names"))
        for path in ["~/x", "@~/x", "file:///etc/hosts", "%2e%2e/x"] {
            let source: JSONValue = [["path": .string(path), "kind": ["type": "add"], "diff": "x"]]
            let target: JSONValue = [["path": "a.txt", "kind": ["type": "update", "move_path": .string(path)], "diff": ""]]
            for changes in [source, target] {
                let ask = await session.fileAsk(requestID: "1", changes: changes, reason: nil)
                #expect(ask.diffs.first?.insideWorkspace == false, "\(path)")
            }
        }
        await session.close()
    }
}
