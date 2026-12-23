import Foundation
import Testing
@testable import ShadowCodeKit

/// Node.js for the tests that run a script of ours in it. It is whichever Node the run's
/// PATH names, so it is given nothing of the shell that started the tests: its environment
/// is that PATH and a home folder made for the test (review finding SC-090).
enum TestNode {
    static var searchPath: String { ProcessInfo.processInfo.environment["PATH"] ?? "" }

    /// What Node printed, or nil when there is none or it did not end well.
    static func output(_ arguments: [String], path: String = searchPath, home: URL) async -> String? {
        guard let node = path.split(separator: ":").map({ URL(fileURLWithPath: String($0)).appendingPathComponent("node") })
            .first(where: isProgram) else { return nil }
        return await ExecutableSearch.output(node, arguments, environment: ["PATH": path, "HOME": home.path], timeout: .seconds(120))
    }

    private static func isProgram(_ file: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: file.path, isDirectory: &isDirectory) && !isDirectory.boolValue
            && FileManager.default.isExecutableFile(atPath: file.path)
    }

    /// Whether a Node on the PATH starts that way. A test that needs one is skipped without it.
    static func isUsable(path: String = searchPath) async -> Bool {
        await output(["--version"], path: path, home: temporaryDirectory("node-home")) != nil
    }
}

@Suite struct TestNodeTests {
    /// A stand-in for Node in a folder of its own.
    private func standIn(_ script: String) throws -> URL {
        let node = temporaryDirectory("node-stand-in").appendingPathComponent("node")
        try Data("#!/bin/sh\n\(script)\n".utf8).write(to: node)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: node.path)
        return node
    }

    @Test func nodeIsStartedWithOnlyPathAndATemporaryHome() async throws {
        // It writes the environment it was started with to a file beside itself.
        let node = try standIn("/usr/bin/env > \"$0.environment\"\necho \"ran $1\"")
        let path = node.deletingLastPathComponent().path + ":/usr/bin:/bin"
        let home = temporaryDirectory("node-test-home")
        #expect(await TestNode.output(["script.mjs"], path: path, home: home) == "ran script.mjs")

        var seen: [String: String] = [:]
        for line in try String(contentsOfFile: node.path + ".environment", encoding: .utf8).split(separator: "\n") {
            guard let cut = line.firstIndex(of: "=") else { continue }
            seen[String(line[..<cut])] = String(line[line.index(after: cut)...])
        }
        #expect(seen["HOME"] == home.path)
        #expect(seen["PATH"] == path)
        // The shell that runs the stand-in adds the first four itself. macOS adds the last one, a
        // number for the account and its text encoding, in the watchdog that starts every child.
        // They say nothing about the caller's shell.
        let addedOnTheWay: Set = ["PWD", "OLDPWD", "SHLVL", "_", "__CF_USER_TEXT_ENCODING"]
        let others = Set(seen.keys).subtracting(["HOME", "PATH"]).subtracting(addedOnTheWay)
        #expect(others.isEmpty, "Node was given more than PATH and HOME: \(others.sorted())")
        // The run that started this test has more than that, so the check above means something.
        #expect(ProcessInfo.processInfo.environment.keys.contains { !addedOnTheWay.union(["HOME", "PATH"]).contains($0) })
    }

    @Test func aRunWithoutNodeIsNoticedBeforeTheTestStarts() async throws {
        let empty = temporaryDirectory("no-node")
        #expect(await TestNode.isUsable(path: empty.path) == false)
        // A folder called `node`, a file nobody may run and a Node that does not start are none either.
        try FileManager.default.createDirectory(at: empty.appendingPathComponent("node"), withIntermediateDirectories: true)
        let unusable = try standIn("echo v0.0.0")
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: unusable.path)
        let broken = try standIn("exit 1")
        for folders in [[empty, unusable.deletingLastPathComponent()], [broken.deletingLastPathComponent()]] {
            #expect(await TestNode.isUsable(path: folders.map(\.path).joined(separator: ":")) == false)
        }
        // One that starts and answers is.
        #expect(await TestNode.isUsable(path: try standIn("echo v0.0.0").deletingLastPathComponent().path))
    }
}
