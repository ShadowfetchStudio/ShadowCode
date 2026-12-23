import Foundation
import Testing
@testable import ShadowCodeKit

/// OpenCode's private profile: only the local gateway, approvals that a project can't relax,
/// no fetches, and the token only in the environment.
struct OpenCodeProfileTests {
    func config(allowCommands: Bool) -> ConnectionConfig {
        let root = temporaryDirectory("opencode-profile")
        return ConnectionConfig(agentID: "oc1", executable: URL(fileURLWithPath: "/usr/bin/true"), modelID: "qwen3-4b-instruct-2507",
                                profileDirectory: root.appendingPathComponent("profile"), gatewayBaseURL: URL(string: "http://127.0.0.1:4100/v1"),
                                gatewayToken: "sc-local-test-value", contextLength: 32_768, allowCommands: allowCommands, home: root)
    }

    @Test func profileUsesOnlyTheGatewayAndAsksBeforeChanges() throws {
        let c = config(allowCommands: false)
        let environment = try OpenCodeAdapter().prepareProfile(c)
        let file = c.profileDirectory.appendingPathComponent("opencode.json")
        let data = try Data(contentsOf: file)
        #expect(String(decoding: data, as: UTF8.self).contains("sc-local-test-value") == false, "the token stays out of the file")
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        #expect((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o600)
        let json = try JSONDecoder().decode(JSONValue.self, from: data)
        #expect(json["model"].string == "shadowcode/qwen3-4b-instruct-2507")
        #expect(json["update"].string == "disable")
        let provider = json["providers"]["shadowcode"]
        #expect(provider["settings"]["baseURL"].string == "http://127.0.0.1:4100/v1")
        #expect(provider["models"]["qwen3-4b-instruct-2507"]["limit"]["context"].int == 32_768)
        // Every other provider is denied by policy.
        let policies = json["policies"].array ?? []
        #expect(policies.first?["resource"].string == "*" && policies.first?["effect"].string == "deny")
        #expect(policies.last?["resource"].string == "shadowcode" && policies.last?["effect"].string == "allow")
        // Last match wins: edits ask, shell denied without permission, web denied.
        func effect(_ action: String) -> String? { (json["permissions"].array ?? []).last { $0["action"].string == action }?["effect"].string }
        #expect(effect("edit") == "ask")
        #expect(effect("shell") == "deny")
        #expect(effect("webfetch") == "deny")
        #expect(effect("read") == "allow")
        #expect(effect("*") == "ask")

        #expect(environment["SHADOWCODE_GATEWAY_KEY"] == "sc-local-test-value")
        #expect(environment["OPENCODE_CONFIG"] == file.path)
        for flag in ["OPENCODE_DISABLE_PROJECT_CONFIG", "OPENCODE_DISABLE_MODELS_FETCH", "OPENCODE_DISABLE_FREE_MODELS",
                     "OPENCODE_DISABLE_AUTOUPDATE", "OPENCODE_DISABLE_CLAUDE_CODE"] {
            #expect(environment[flag] == "1", "\(flag)")
        }
        #expect(environment["XDG_CONFIG_HOME"]?.hasPrefix(c.profileDirectory.path) == true, "never the person's ~/.config/opencode")
        #expect(environment["XDG_DATA_HOME"]?.hasPrefix(c.profileDirectory.path) == true, "never the person's saved logins")
    }

    @Test func commandsAskWhenThePersonAllowsThem() throws {
        let c = config(allowCommands: true)
        _ = try OpenCodeAdapter().prepareProfile(c)
        let json = try JSONDecoder().decode(JSONValue.self, from: Data(contentsOf: c.profileDirectory.appendingPathComponent("opencode.json")))
        #expect((json["permissions"].array ?? []).last { $0["action"].string == "shell" }?["effect"].string == "ask")
    }

    @Test func detectionFindsShadowCodesOwnInstallWithoutRunningIt() async throws {
        let root = temporaryDirectory("opencode-detect")
        let runtimes = root.appendingPathComponent("Runtimes")
        #expect(await OpenCodeAdapter(runtimes: runtimes, sharedFolders: []).detect(home: root).state == .notInstalled)
        let bin = runtimes.appendingPathComponent("opencode/bin")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        let program = bin.appendingPathComponent("opencode")
        try Data("#!/bin/sh\nexit 1\n".utf8).write(to: program)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: program.path)
        let found = await OpenCodeAdapter(runtimes: runtimes, sharedFolders: []).detect(home: root)
        #expect(found.state == .ready)
        #expect(found.executable == program)
    }
}
