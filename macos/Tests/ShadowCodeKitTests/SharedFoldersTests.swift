import Foundation
import Testing
@testable import ShadowCodeKit

/// After the person's own folders the finders look in two folders every account on the Mac
/// shares, Homebrew's and `/usr/local/bin`. They are a parameter, so a test can leave them
/// out and its result does not depend on what is installed on the Mac that runs it
/// (review finding SC-090). A temporary folder stands in for them here.
@Suite struct SharedFoldersTests {
    @discardableResult
    private func program(_ name: String, in folder: URL, _ text: String = "#!/bin/sh\nexit 0\n") throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent(name)
        try Data(text.utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        return file
    }

    /// What the app itself uses has not changed.
    @Test func theAppStillLooksInTheTwoSharedFolders() {
        #expect(ExecutableSearch.sharedFolders == ["/opt/homebrew/bin", "/usr/local/bin"])
        let home = temporaryDirectory("default-home")
        let entry = AgentDirectory.entry("goose")!
        #expect(Array(AgentLocator(home: home, path: "").folders(for: entry).suffix(2)) == ExecutableSearch.sharedFolders)
    }

    @Test func theSearchLooksInSharedFoldersOnlyWhenTheyAreGiven() throws {
        let home = temporaryDirectory("search-home"), shared = temporaryDirectory("search-shared")
        let stub = try program("fixture-agent", in: shared)
        #expect(ExecutableSearch.find("fixture-agent", home: home, sharedFolders: []) == nil)
        #expect(ExecutableSearch.find("fixture-agent", home: home, sharedFolders: [shared.path]) == stub)
        // The order is as before: `~/.local/bin`, the shared folders, then `~/bin`.
        let last = try program("fixture-agent", in: home.appendingPathComponent("bin"))
        #expect(ExecutableSearch.find("fixture-agent", home: home, sharedFolders: [shared.path]) == stub)
        #expect(ExecutableSearch.find("fixture-agent", home: home, sharedFolders: []) == last)
        let first = try program("fixture-agent", in: home.appendingPathComponent(".local/bin"))
        #expect(ExecutableSearch.find("fixture-agent", home: home, sharedFolders: [shared.path]) == first)
    }

    @Test func theLocatorLooksInSharedFoldersOnlyWhenTheyAreGiven() throws {
        let home = temporaryDirectory("locator-home"), shared = temporaryDirectory("locator-shared")
        let entry = try #require(AgentDirectory.entry("goose"))
        let stub = try program(try #require(entry.commands.first), in: shared)
        let without = AgentLocator(home: home, path: "", sharedFolders: [])
        #expect(without.locate(entry) == nil)
        #expect(without.folders(for: entry).allSatisfy { $0.hasPrefix(home.path + "/") }, "only the given home is searched")
        let with = AgentLocator(home: home, path: "", sharedFolders: [shared.path])
        #expect(with.locate(entry) == stub)
        #expect(with.folders(for: entry).last == shared.path)
    }

    /// Each adapter hands its shared folders to the search: found there when given, not
    /// installed when left out.
    @Test func adaptersFindTheirProgramInAGivenSharedFolderAndNowhereElse() async throws {
        let home = temporaryDirectory("adapter-home"), shared = temporaryDirectory("adapter-shared")

        let goose = try program("goose-acp", in: shared)
        #expect(await GooseAdapter(sharedFolders: []).detect(home: home).state == .notInstalled)
        #expect(await GooseAdapter(sharedFolders: [shared.path]).detect(home: home).executable == goose)

        let opencode = try program("opencode", in: shared)
        #expect(await OpenCodeAdapter(sharedFolders: []).detect(home: home).state == .notInstalled)
        #expect(await OpenCodeAdapter(sharedFolders: [shared.path]).detect(home: home).executable == opencode)

        let interpreter = try program("interpreter", in: shared)
        #expect(await OpenInterpreterAdapter(sharedFolders: []).detect(home: home).state == .notInstalled)
        #expect(await OpenInterpreterAdapter(sharedFolders: [shared.path]).detect(home: home).executable == interpreter)

        // Pi counts only with its own package.json beside the program.
        let pi = try program("pi", in: shared)
        try Data(#"{"name":"\#(PiAdapter.packageName)","version":"0.0.1"}"#.utf8).write(to: shared.appendingPathComponent("package.json"))
        #expect(await PiAdapter(sharedFolders: []).detect(home: home).state == .notInstalled)
        let foundPi = await PiAdapter(sharedFolders: [shared.path]).detect(home: home)
        #expect(foundPi.executable == pi && foundPi.version == "0.0.1")

        // nanobot is a launcher whose first line names the Python that runs it.
        let python = try program("python3.15", in: temporaryDirectory("adapter-python"))
        try program("nanobot", in: shared, "#!\(python.path)\nimport sys\n")
        #expect(await NanobotAdapter(sharedFolders: []).detect(home: home).state == .notInstalled)
        #expect(await NanobotAdapter(sharedFolders: [shared.path]).detect(home: home).executable == python)
    }

    /// OpenClaw needs two programs: its launcher and a Node.js it supports. Both searches
    /// follow the given folders. The stand-in for Node only answers `--version`.
    @Test func openClawAndItsNodeAreFoundInAGivenSharedFolderAndNowhereElse() async throws {
        let home = temporaryDirectory("openclaw-home"), shared = temporaryDirectory("openclaw-shared")
        let runtimes = home.appendingPathComponent("Runtimes")
        let launcher = try program("openclaw", in: home.appendingPathComponent(".npm-global/bin"))
        // The launcher is in the person's own folder, so only Node is missing.
        #expect(await OpenClawInstall.find(home: home, runtimes: runtimes, sharedFolders: []) == .failure(.nodeUnsupported(found: nil)))
        let node = try program("node", in: shared, "#!/bin/sh\necho v24.24.0\n")
        #expect(await OpenClawInstall.find(home: home, runtimes: runtimes, sharedFolders: []) == .failure(.nodeUnsupported(found: nil)))
        let found = try await OpenClawInstall.find(home: home, runtimes: runtimes, sharedFolders: [shared.path]).get()
        #expect(found.launcher == launcher.resolvingSymlinksInPath() && found.node == node && found.nodeVersion == "v24.24.0")

        // The adapter passes its folders on, for the launcher as well.
        try FileManager.default.removeItem(at: launcher)
        let shared2 = try program("openclaw", in: shared)
        #expect(await OpenClawAdapter(runtimes: runtimes, sharedFolders: []).detect(home: home).state == .notInstalled)
        let detection = await OpenClawAdapter(runtimes: runtimes, sharedFolders: [shared.path]).detect(home: home)
        #expect(detection.state == .ready && detection.executable == shared2.resolvingSymlinksInPath())
    }
}
