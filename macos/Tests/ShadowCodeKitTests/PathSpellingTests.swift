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
            for folder in [root, outside, root.appendingPathComponent("sub"), root.appendingPathComponent("@scope")] {
                try files.createDirectory(at: folder, withIntermediateDirectories: true)
            }
            try Data("secret".utf8).write(to: outside.appendingPathComponent("secret.txt"))
            for name in ["link", "my link", "Shot 5\u{202F}PM.png", "Bob\u{2019}s", "link)"] {
                try files.createSymbolicLink(at: root.appendingPathComponent(name), withDestinationURL: outside.appendingPathComponent("secret.txt"))
            }
            try files.createSymbolicLink(at: root.appendingPathComponent("away"), withDestinationURL: outside)
            try files.createDirectory(at: root.appendingPathComponent("sub/deep"), withIntermediateDirectories: true)
            try files.createSymbolicLink(at: root.appendingPathComponent("shortcut"), withDestinationURL: root.appendingPathComponent("sub/deep"))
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
                "../\u{301}x", "away/\u{301}x", "/\u{301}x", "../\u{1F3FB}x", "\u{600}/../../x",
            ]
        }

        var ordinary: [String] {
            Self.existing + Self.existing.map { root.appendingPathComponent($0).path } + [
                root.path, root.path + "/", ".", "./a.txt", "sub/../a.txt", "sub/", "shortcut/a.txt", "new.txt", "@types/node/index.d.ts", "@modal/(group)/[id]/[...slug].tsx", "(group)/page.tsx",
                "user@example.txt", "icon@2x.png", "a file with spaces.txt", "Ünïcödé/naïve café.md", "e\u{301}te\u{301}.txt", "日本語/ファイル.txt",
                "👨‍👩‍👧 family.txt", "می‌خواهم.txt", "50%20off.txt", "100%.txt", "a&b #1, (copy).txt", "Bob's notes.txt", "$id.tsx", "file.txt", "files/a.txt",
                "a:b.txt", "back~up.txt", "notes~", "..hidden", "-dash.txt", "\"quoted\".txt",
            ]
        }
    }

    @Test func aDoubtfulSpellingIsNeverInsideTheProject() throws {
        let place = try Place(), scope = PathGuard(root: place.root)
        for path in place.doubtful { #expect(!ChangePreview.inside(path, scope), "\(path.debugDescription)") }
        for path in place.ordinary { #expect(ChangePreview.inside(path, scope), "\(path.debugDescription)") }
    }

    /// The folder's own name is not the agent's spelling: whatever it holds, files in it stay usable.
    @Test(arguments: ["Bob's App", "50%20 off", "a <b> \\ c", "Ｗｉｄｅ", "(copy) \"x\"", "@home", "5 PM.app", "Project (1)"])
    func projectsWithUnusualNamesStillWork(_ name: String) throws {
        let place = try Place(name), scope = PathGuard(root: place.root)
        for path in place.ordinary { #expect(ChangePreview.inside(path, scope), "\(path.debugDescription)") }
        for path in place.doubtful { #expect(!ChangePreview.inside(path, scope), "\(path.debugDescription)") }
    }

    @Test(.enabled("needs Node.js") { await TestNode.isUsable() }, arguments: ["project", "Bob's App", "50%20 off", "Project (1)"])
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
                let whole = ChangePreview.complete(raw.diffs, kind: "edit", input: params, locations: [], workspace: scope)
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
