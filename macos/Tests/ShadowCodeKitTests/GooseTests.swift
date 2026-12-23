import Foundation
import Testing
@testable import ShadowCodeKit

/// goose's private, local, ask-first environment, and the approval card for its tool inputs.
struct GooseTests {
    @Test func environmentIsPrivateLocalAndAsksFirst() throws {
        let root = temporaryDirectory("goose-profile")
        let config = ConnectionConfig(agentID: "g1", executable: URL(fileURLWithPath: "/opt/goose/goose-acp"), modelID: "qwen3-4b-instruct-2507",
                                      profileDirectory: root.appendingPathComponent("profile"), gatewayBaseURL: URL(string: "http://127.0.0.1:4100/v1"),
                                      gatewayToken: "sc-local-test-value", contextLength: 32_768, home: root)
        let environment = try GooseAdapter().environment(config)
        #expect(environment["GOOSE_MODE"] == "approve", "goose's default is Autonomous")
        #expect(environment["GOOSE_PATH_ROOT"] == config.profileDirectory.appendingPathComponent("goose").path)
        #expect(environment["GOOSE_DISABLE_KEYRING"] != nil, "never the Keychain")
        #expect(environment["GOOSE_PROVIDER"] == "openai")
        #expect(environment["OPENAI_HOST"] == "http://127.0.0.1:4100")
        #expect(environment["OPENAI_BASE_PATH"] == "v1/chat/completions")
        #expect(environment["OPENAI_API_KEY"] == "sc-local-test-value")
        #expect(environment["GOOSE_TELEMETRY_ENABLED"] == "false")
        for name in ["HTTPS_PROXY", "https_proxy", "HTTP_PROXY", "http_proxy", "ALL_PROXY", "all_proxy"] {
            #expect(environment[name] == "http://127.0.0.1:9", "nothing out of the Mac (goose's models.dev catalog fetch, read_image)")
        }
        #expect(environment["NO_PROXY"]?.contains("127.0.0.1") == true, "the gateway stays reachable")
        #expect(environment.keys.filter { $0.hasSuffix("_API_KEY") } == ["OPENAI_API_KEY"], "no other provider's key")
    }

    @Test func gooseEditInputsBecomeADiff() throws {
        let project = temporaryDirectory("goose-project")
        try Data("def add(a, b):\n    return a - b\n".utf8).write(to: project.appendingPathComponent("calc.py"))
        let guardian = PathGuard(root: project)
        let edit = RawInputPreview.diffs(["path": .string(project.appendingPathComponent("calc.py").path), "before": "a - b", "after": "a + b"],
                                         workspace: guardian)
        #expect(edit.diffs.first?.newText == "def add(a, b):\n    return a + b\n")
        let write = RawInputPreview.diffs(["path": "new.txt", "content": "hello"], workspace: guardian)
        #expect(write.diffs.first?.newText == "hello" && write.diffs.first?.oldText == nil)
    }

    @Test func detectionLooksForTheACPServer() async throws {
        let home = temporaryDirectory("goose-home")
        let runtimes = temporaryDirectory("goose-runtimes")
        #expect(await GooseAdapter(runtimes: runtimes, sharedFolders: []).detect(home: home).state == .notInstalled)
        let bin = runtimes.appendingPathComponent("goose/bin")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        let program = bin.appendingPathComponent("goose-acp")
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: program)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
        let found = await GooseAdapter(runtimes: runtimes, sharedFolders: []).detect(home: home)
        #expect(found.state == .ready && found.executable == program)
    }
}
