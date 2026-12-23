import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct OpenClawInstallTests {
    @Test func nodeVersionsFollowOpenClawsEngines() {
        #expect(OpenClawInstall.supportsNode("v24.24.0"))
        #expect(OpenClawInstall.supportsNode("v24.16.0"))
        #expect(!OpenClawInstall.supportsNode("v24.15.9"))
        #expect(!OpenClawInstall.supportsNode("v25.2.0"))
        #expect(!OpenClawInstall.supportsNode("v26.0.0"))
        #expect(OpenClawInstall.supportsNode("v26.1.0"))
        #expect(!OpenClawInstall.supportsNode("v22.11.0"))
        #expect(!OpenClawInstall.supportsNode("garbage"))
    }

    @Test func checksumListIsParsed() throws {
        let folder = temporaryDirectory()
        let list = folder.appendingPathComponent("SHA256SUMS.txt")
        try Data("\(String(repeating: "a", count: 64))  openclaw-x.tar.gz\n\(String(repeating: "B", count: 64)) *other.tgz\nnot a line\n".utf8).write(to: list)
        let parsed = try OpenClawInstall.listedChecksums(list)
        #expect(parsed["openclaw-x.tar.gz"] == String(repeating: "a", count: 64))
        #expect(parsed["other.tgz"] == String(repeating: "b", count: 64))
        #expect(parsed.count == 2)
    }

    /// A folder laid out like the archive but with other bytes: refused at the checksum, and
    /// nothing is installed.
    @Test func anArchiveWhoseFilesDontMatchIsRefused() async throws {
        let archive = temporaryDirectory()
        let runtimes = temporaryDirectory().appendingPathComponent("Runtimes")
        for file in OpenClawInstall.pinned {
            let url = archive.appendingPathComponent(file.relativePath)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("not the real file".utf8).write(to: url)
        }
        let sums = OpenClawInstall.pinned.map { "\($0.sha256)  \(($0.relativePath as NSString).lastPathComponent)" }.joined(separator: "\n")
        try Data(sums.utf8).write(to: archive.appendingPathComponent(OpenClawInstall.checksumList))
        do {
            _ = try await OpenClawInstall.setUp(from: archive, runtimes: runtimes) { _ in }
            Issue.record("a tampered archive was accepted")
        } catch {
            #expect(error.localizedDescription.contains("doesn't match its published checksum"))
        }
        #expect(!FileManager.default.fileExists(atPath: OpenClawInstall.managedRoot(runtimes).path))
        // A checksum list that disagrees with the pinned checksum is refused before hashing.
        try Data("\(String(repeating: "0", count: 64))  openclaw-2026.12.8-darwin-arm64.tar.gz".utf8)
            .write(to: archive.appendingPathComponent(OpenClawInstall.checksumList))
        await #expect(throws: ShadowError.self) { try await OpenClawInstall.setUp(from: archive, runtimes: runtimes) { _ in } }
        await #expect(throws: ShadowError.self) { try await OpenClawInstall.setUp(from: temporaryDirectory(), runtimes: runtimes) { _ in } }
    }

    @Test func nothingFoundMeansNotInstalledWithTheArchiveRouteOffered() async {
        let home = temporaryDirectory()
        // Without the folders every account shares, an OpenClaw on the developer's Mac is not seen.
        let detection = await OpenClawAdapter(runtimes: home.appendingPathComponent("Runtimes"), sharedFolders: []).detect(home: home)
        #expect(detection.state == .notInstalled)
        #expect(detection.installSteps.first?.contains("Set Up from Archive") == true)
    }

    /// CX-R3-1: a copy that the search can't find, chosen with Locate, laid out as npm installs it.
    @Test func aCopyInAnUnusualFolderCanBeLocated() async throws {
        let home = temporaryDirectory(), prefix = home.appendingPathComponent("Tools/node-24")
        let package = prefix.appendingPathComponent("lib/node_modules/openclaw"), bin = prefix.appendingPathComponent("bin")
        for folder in [package, bin] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let launcher = package.appendingPathComponent("openclaw.mjs"), node = bin.appendingPathComponent("node"), link = bin.appendingPathComponent("openclaw")
        func write(_ text: String, _ file: URL) throws {
            try Data(text.utf8).write(to: file)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
        }
        try write("#!/usr/bin/env node\n", launcher)
        try write("#!/bin/sh\necho v24.24.0\n", node)
        try write(#"{"name": "openclaw", "version": "2026.12.8"}"#, package.appendingPathComponent("package.json"))
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: launcher)
        let adapter = OpenClawAdapter(runtimes: home.appendingPathComponent("Runtimes"), sharedFolders: [])
        func found(_ program: URL) async throws -> OpenClawInstallation {
            try await adapter.installation(for: ConnectionConfig(agentID: "a", executable: program, modelID: nil, profileDirectory: home.appendingPathComponent("profile"),
                                                                 gatewayBaseURL: nil, gatewayToken: nil, contextLength: 4096, home: home))
        }
        for program in [launcher, link] {
            let installation = try await found(program)
            #expect(installation.launcher.lastPathComponent == "openclaw.mjs" && installation.version == "2026.12.8")
            #expect(installation.node.path.hasSuffix("node-24/bin/node"))
        }

        // Anything else is refused with what to choose, or what to install.
        let other = bin.appendingPathComponent("other")
        try write("#!/bin/sh\n", other)
        await #expect { _ = try await found(other) } throws: { $0.localizedDescription.contains("isn't OpenClaw. Choose openclaw.mjs") }
        try write("#!/bin/sh\necho v22.11.0\n", node)
        await #expect { _ = try await found(launcher) } throws: {
            $0.localizedDescription.contains("(found v22.11.0)") && $0.localizedDescription.contains("Install one, then choose Check Again.")
        }
    }
}

@Suite struct OpenClawProfileTests {
    @Test func theConfigurationKeepsOpenClawLocalAndClosed() throws {
        let layout = OpenClawProfile.Layout(root: temporaryDirectory())
        let config = OpenClawProfile.configuration(layout: layout, port: 40123, modelBaseURL: URL(string: "http://127.0.0.1:5000/v1")!,
                                                   modelID: "muse-glimmer", modelName: "Muse Glimmer", contextWindow: 32_768, allowCommands: false)
        #expect(config["gateway"]["bind"].string == "loopback")
        #expect(config["gateway"]["mode"].string == "local")
        #expect(config["gateway"]["auth"]["mode"].string == "token")
        #expect(config["gateway"]["auth"]["token"].isNull, "the token is only in the environment")
        #expect(config["gateway"]["tailscale"]["mode"].string == "off")
        #expect(config["gateway"]["controlUi"]["enabled"].bool == false)
        #expect(config["discovery"]["mdns"]["mode"].string == "off")
        #expect(config["update"]["checkOnStart"].bool == false)
        #expect(config["telemetry"]["enabled"].bool == false)
        #expect(config["models"]["mode"].string == "replace")
        #expect(config["models"]["providers"].object?.keys.sorted() == ["shadowcode"])
        #expect(config["models"]["providers"]["shadowcode"]["apiKey"].string == "${SC_MODEL_KEY}")
        #expect(config["agents"]["defaults"]["model"]["primary"].string == "shadowcode/muse-glimmer")
        #expect(config["agents"]["defaults"]["model"]["fallbacks"].array?.isEmpty == true)
        #expect(config["plugins"]["allow"].array == ["shadowcode-guard"])
        #expect(config["plugins"]["slots"]["memory"].string == "none")
        #expect(config["plugins"]["entries"]["shadowcode-guard"]["hooks"]["allowModelRequest"].bool == true)
        let deny = config["tools"]["deny"].array?.compactMap(\.string) ?? []
        #expect(deny.contains("group:runtime") && deny.contains("group:web") && deny.contains("group:messaging") && deny.contains("gateway"))
        #expect(config["tools"]["exec"].isNull)
        let commands = OpenClawProfile.configuration(layout: layout, port: 1, modelBaseURL: URL(string: "http://127.0.0.1:5000/v1")!,
                                                     modelID: nil, modelName: "x", contextWindow: 8_192, allowCommands: true)
        let commandDeny = commands["tools"]["deny"].array?.compactMap(\.string) ?? []
        #expect(!commandDeny.contains("group:runtime"))
        #expect(commands["tools"]["exec"]["mode"].string == "ask")
        #expect(commands["agents"]["defaults"]["model"]["primary"].string == "shadowcode/\(InferenceGateway.selectedModelAlias)")
    }

    @Test func filesArePrivateAndHoldNoSecrets() throws {
        let layout = OpenClawProfile.Layout(root: temporaryDirectory())
        let config = OpenClawProfile.configuration(layout: layout, port: 40123, modelBaseURL: URL(string: "http://127.0.0.1:5000/v1")!,
                                                   modelID: "m", modelName: "m", contextWindow: 4096, allowCommands: false)
        try OpenClawProfile.write(layout: layout, configuration: config)
        for file in [layout.config, layout.plugin] {
            let mode = try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? NSNumber
            #expect(mode?.intValue == 0o600)
        }
        let environment = OpenClawProfile.environment(layout: layout, node: URL(fileURLWithPath: "/opt/node/bin/node"),
                                                      gatewayToken: "gateway-test-value", modelKey: "model-test-value",
                                                      approvalURL: URL(string: "http://127.0.0.1:5000/shadowcode/v1/tool-approval")!)
        let written = try String(contentsOf: layout.config, encoding: .utf8) + String(contentsOf: layout.plugin, encoding: .utf8)
        #expect(!written.contains("gateway-test-value") && !written.contains("model-test-value"))
        #expect(environment["HOME"] == layout.home.path, "OpenClaw never sees the user's home")
        #expect(environment["OPENCLAW_SKIP_CHANNELS"] == "1" && environment["OPENCLAW_DISABLE_BONJOUR"] == "1")
        #expect(environment["DO_NOT_TRACK"] == "1" && environment["OPENCLAW_NO_AUTO_UPDATE"] == "1")
        #expect(environment["PATH"]?.hasPrefix("/opt/node/bin:") == true)
        #expect(OpenClawProfile.guardPlugin.contains("event.provider !== \"shadowcode\""))
    }
}

@Suite struct OpenClawPreviewTests {
    let workspace: PathGuard
    let root: URL

    init() throws {
        root = temporaryDirectory()
        workspace = PathGuard(root: root)
        try Data("def add(a, b):\n    return a - b\n".utf8).write(to: root.appendingPathComponent("calc.py"))
    }

    @Test func writeShowsTheWholeNewFile() {
        let ask = OpenClawToolPreview.ask(requestID: "r", tool: "write", params: ["path": "new.txt", "content": "hello\n"], workspace: workspace)
        #expect(ask.diffs == [FileDiff(path: workspace.root.appendingPathComponent("new.txt").path, oldText: nil, newText: "hello\n", insideWorkspace: true)])
        #expect(ask.title == "Create new.txt")
        #expect(ask.options.map(\.id) == ["allow_once", "reject_once"])
    }

    @Test func editIsAppliedToTheCurrentFile() {
        let ask = OpenClawToolPreview.ask(requestID: "r", tool: "edit",
                                          params: ["path": "calc.py", "edits": [["oldText": "a - b", "newText": "a + b"]]], workspace: workspace)
        #expect(ask.diffs.first?.oldText == "def add(a, b):\n    return a - b\n")
        #expect(ask.diffs.first?.newText == "def add(a, b):\n    return a + b\n")
        let missing = OpenClawToolPreview.ask(requestID: "r", tool: "edit",
                                              params: ["path": "calc.py", "oldText": "nope", "newText": "x"], workspace: workspace)
        #expect(missing.diffs.first?.oldText == "nope")
        #expect(missing.detail.contains("wasn't found"))
    }

    @Test func applyPatchIsReadFileByFile() {
        let patch = """
        *** Begin Patch
        *** Update File: calc.py
        @@
         def add(a, b):
        -    return a - b
        +    return a + b
        *** Add File: notes/readme.md
        +# Notes
        *** Delete File: calc.py
        *** End Patch
        """
        let ask = OpenClawToolPreview.ask(requestID: "r", tool: "apply_patch", params: ["input": .string(patch)], workspace: workspace)
        #expect(ask.diffs.count == 3)
        #expect(ask.diffs[0].oldText == "def add(a, b):\n    return a - b" && ask.diffs[0].newText == "def add(a, b):\n    return a + b")
        #expect(ask.diffs[1].oldText == nil && ask.diffs[1].newText == "# Notes")
        #expect(ask.diffs[2].newText == "" && ask.detail.contains("Deletes calc.py"))
    }

    @Test func pathsOutsideTheProjectAreFlagged() {
        let ask = OpenClawToolPreview.ask(requestID: "r", tool: "write", params: ["path": "/etc/hosts", "content": "x"], workspace: workspace)
        #expect(ask.diffs.first?.insideWorkspace == false)
        #expect(ask.detail.contains("won't approve"))
        let escape = OpenClawToolPreview.ask(requestID: "r", tool: "write", params: ["path": "../escape.txt", "content": "x"], workspace: workspace)
        #expect(escape.diffs.first?.insideWorkspace == false)
    }
}

/// The guard's approval questions travel broker → session → the turn's events → answer,
/// using the scripted ACP agent in place of OpenClaw's bridge.
@Suite(.serialized) struct OpenClawSessionTests {
    func makeSession(broker: OpenClawGuardBroker, root: URL) async throws -> OpenClawSession {
        let spec = LaunchSpec(executable: Fixtures.fakeAgent, environment: LaunchSpec.baseEnvironment(home: NSHomeDirectory()),
                              workingDirectory: root, grace: 1)
        let inner = try await ACPSession.start(spec: spec, workingDirectory: root, stderrLog: nil, knownSecrets: [])
        let session = OpenClawSession(inner: inner, agentID: "agent-1", sessionKey: "agent:main:acp-bridge:test",
                                      workspace: PathGuard(root: root), runtime: OpenClawRuntime(), root: root, broker: broker)
        await broker.register(session, key: "agent:main:acp-bridge:test", agentID: "agent-1")
        return session
    }

    static let edit: JSONValue = ["sessionKey": "agent:main:acp-bridge:test", "tool": "edit",
                                  "params": ["path": "calc.py", "edits": [["oldText": "1", "newText": "2"]]]]

    @Test func anApprovedChangeIsAllowedAndADeniedOneIsBlocked() async throws {
        let root = temporaryDirectory()
        try Data("x = 1\n".utf8).write(to: root.appendingPathComponent("calc.py"))
        let broker = OpenClawGuardBroker()
        let session = try await makeSession(broker: broker, root: root)
        let events = await session.prompt("HANG")
        var permissions: [PermissionAsk] = []
        let reader = Task {
            var seen: [PermissionAsk] = []
            for try await event in events { if case .permission(let ask) = event { seen.append(ask); if seen.count == 2 { break } } }
            return seen
        }
        let first = Task { await broker.decide(agentID: "agent-1", body: Self.edit) }
        try await Task.sleep(for: .milliseconds(300))
        // Waiting for the user: the guard's request stays open.
        let pendingAsk = try #require(await firstAsk(session))
        await session.answer(permission: pendingAsk, optionID: "allow_once")
        #expect(await first.value == .allow)
        let second = Task { await broker.decide(agentID: "agent-1", body: Self.edit) }
        try await Task.sleep(for: .milliseconds(300))
        await session.answer(permission: try #require(await firstAsk(session)), optionID: "reject_once")
        #expect(await second.value == .deny(OpenClawSession.deniedReason))
        permissions = try await reader.value
        #expect(permissions.count == 2)
        #expect(permissions[0].diffs.first?.newText == "x = 2\n")
        #expect(permissions[0].kind == .edit)
        await session.cancel()
        await session.close()
    }

    @Test func questionsThatCantBePlacedAreDenied() async throws {
        let root = temporaryDirectory()
        let broker = OpenClawGuardBroker()
        let session = try await makeSession(broker: broker, root: root)
        // No turn running.
        if case .allow = await broker.decide(agentID: "agent-1", body: Self.edit) { Issue.record("allowed without a turn") }
        let events = await session.prompt("HANG")
        let drain = Task { for try await _ in events {} }
        // Another agent's key, an unknown session, and a change that can't be previewed.
        if case .allow = await broker.decide(agentID: "agent-2", body: Self.edit) { Issue.record("allowed for another agent") }
        let unknown: JSONValue = ["sessionKey": "agent:main:acp-bridge:other", "tool": "edit", "params": Self.edit["params"]]
        if case .allow = await broker.decide(agentID: "agent-1", body: unknown) { Issue.record("allowed for an unknown session") }
        let opaque: JSONValue = ["sessionKey": "agent:main:acp-bridge:test", "tool": "apply_patch", "params": ["input": "garbage"]]
        if case .allow = await broker.decide(agentID: "agent-1", body: opaque) { Issue.record("allowed without a preview") }
        // Stopping the turn denies a question that's still open.
        let pending = Task { await broker.decide(agentID: "agent-1", body: Self.edit) }
        try await Task.sleep(for: .milliseconds(300))
        await session.cancel()
        #expect(await pending.value == .deny("Stopped by the user. Don't continue this task."))
        _ = try? await drain.value
        await session.close()
        #expect(await broker.registeredKeys.isEmpty)
    }

    /// SC-022: the guard asks about every read. Reads inside the project need no card, and no others are allowed.
    @Test func readsStayInsideTheProjectWithoutACard() async throws {
        #expect(OpenClawProfile.guardPlugin.contains(#"const ASK = new Set(["read", "write", "edit", "apply_patch"]);"#))
        #expect(OpenClawProfile.guardPlugin.contains(#"const PASS = new Set(["session_status", "exec", "process"]);"#))
        let root = temporaryDirectory(), outside = temporaryDirectory().appendingPathComponent("private.txt")
        try Data("private".utf8).write(to: outside)
        try Data("text".utf8).write(to: root.appendingPathComponent("a.txt"))
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("link.txt"), withDestinationURL: outside)
        let broker = OpenClawGuardBroker()
        let session = try await makeSession(broker: broker, root: root)
        func read(_ params: JSONValue) async -> ToolApprovalDecision {
            // Answers anything that still opens a card, so a failure can't hang the test.
            let answer = Task {
                while !Task.isCancelled {
                    for ask in await session.pendingAskIDs { await session.answer(permission: ask, optionID: nil) }
                    try? await Task.sleep(for: .milliseconds(10))
                }
            }
            defer { answer.cancel() }
            return await broker.decide(agentID: "agent-1", body: ["sessionKey": "agent:main:acp-bridge:test", "tool": "read", "params": params])
        }
        #expect(await read(["path": "a.txt"]) != .allow, "No turn is running")
        let events = await session.prompt("HANG")
        let cards = Task {
            var count = 0
            do { for try await event in events { if case .permission = event { count += 1 } } } catch {}
            return count
        }
        for path in ["a.txt", root.appendingPathComponent("a.txt").path, "./sub/../a.txt", "new.txt"] {
            #expect(await read(["path": .string(path)]) == .allow, "\(path)")
        }
        let refused = ["../x", outside.path, "link.txt", "~/x", "@" + outside.path, "file://" + outside.path, " " + outside.path, "FILE:a.txt", ""]
        for path in refused { #expect(await read(["path": .string(path)]) == .deny(OpenClawSession.outsideReadReason), "\(path)") }
        #expect(await read([:]) == .deny(OpenClawSession.outsideReadReason))
        #expect(await read(["path": "a.txt", "file_path": .string(outside.path)]) == .deny(OpenClawSession.outsideReadReason))
        await session.cancel()
        await session.close()
        #expect(await cards.value == 0)
    }

    private func firstAsk(_ session: OpenClawSession) async -> String? { await session.pendingAskIDs.first }
}
