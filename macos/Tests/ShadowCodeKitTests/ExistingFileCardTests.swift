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
