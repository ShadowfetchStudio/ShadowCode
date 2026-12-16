import Foundation
import Testing
@testable import ShadowCodeKit

/// The Hermes profile ShadowCode writes must keep Hermes isolated from the user's own Hermes
/// and off the network when it uses the local model, and anything Hermes leaves running in
/// the background must be stopped (found in the UI run, see TEST_HISTORY).
@Suite(.serialized) struct HermesProfileTests {
    func config(_ root: URL) -> ConnectionConfig {
        ConnectionConfig(agentID: "a1", executable: URL(fileURLWithPath: "/usr/bin/true"), modelID: "qwen3-4b",
                         profileDirectory: root.appendingPathComponent("profile"),
                         gatewayBaseURL: URL(string: "http://127.0.0.1:5555/v1"), gatewayToken: "sc-local-test",
                         contextLength: 65_536, home: root.appendingPathComponent("home"))
    }

    @Test func profileIsIsolatedAndOffline() throws {
        let root = temporaryDirectory()
        let configuration = config(root)
        let environment = try HermesAdapter().prepareProfile(configuration)
        let profile = configuration.profileDirectory.path
        #expect(environment["HERMES_HOME"] == profile)
        #expect(environment["HOME"] == configuration.home.path)
        for key in ["XDG_STATE_HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"] {
            #expect(environment[key]?.hasPrefix(profile + "/") == true, "\(key) must stay inside the profile")
        }
        #expect(environment["OPENAI_API_KEY"] == "sc-local-test")
        let yaml = try String(contentsOf: configuration.profileDirectory.appendingPathComponent("config.yaml"), encoding: .utf8)
        #expect(!yaml.contains("sc-local-test"), "the key must not be written to disk")
        #expect(yaml.contains("url: \(HermesAdapter.offlineModelsDevURL)"))
        #expect(yaml.contains("auto_update_check_hours: 0"))
        #expect(yaml.contains("check: false"))
        #expect(yaml.contains("unmanaged_idle_exit_seconds: 30"))
        #expect(yaml.contains("acp: [file, todo, no_mcp]"))
        #expect(yaml.contains("tool_search:\n    enabled: \"off\""), "ShadowCode's tools must not hide behind a search step")
        let mode = try FileManager.default.attributesOfItem(atPath: configuration.profileDirectory.appendingPathComponent("config.yaml").path)[.posixPermissions] as? Int
        #expect(mode == 0o600)
    }

    @Test func processArgumentsAreRead() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sleep")
        process.arguments = ["30"]
        try process.run()
        defer { process.terminate() }
        #expect(ProcessArguments.of(process.processIdentifier) == ["/bin/sleep", "30"])
    }

    /// Starts a stand-in for Hermes's background gateway: a process whose arguments look like it.
    func fakeGateway() throws -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        // Block in a shell builtin. A final external sleep can replace the shell
        // and discard the gateway arguments before cleanup checks them.
        process.standardInput = Pipe()
        process.arguments = ["-c", "read -r line", "/x/hermes_cli/main.py", "gateway", "run", "--idle-exit"]
        try process.run()
        return process
    }

    func writePidFile(_ profile: URL, pid: pid_t, home: String, kind: String = "hermes-gateway") throws {
        try FileManager.default.createDirectory(at: profile, withIntermediateDirectories: true)
        let json = #"{"pid": \#(pid), "kind": "\#(kind)", "hermes_home": "\#(home)"}"#
        try Data(json.utf8).write(to: profile.appendingPathComponent("gateway.pid"))
    }

    @Test func cleanUpStopsThisProfilesGateway() async throws {
        let profile = temporaryDirectory().appendingPathComponent("profile")
        let gateway = try fakeGateway()
        defer { if gateway.isRunning { gateway.terminate() } }
        try writePidFile(profile, pid: gateway.processIdentifier, home: profile.path)
        await HermesAdapter().cleanUp(profileDirectory: profile)
        for _ in 0..<50 where gateway.isRunning {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(!gateway.isRunning)
        #expect(gateway.terminationReason == .uncaughtSignal)
        #expect(gateway.terminationStatus == SIGTERM)
    }

    @Test func cleanUpLeavesOtherProcessesAlone() async throws {
        let profile = temporaryDirectory().appendingPathComponent("profile")
        // Another profile's gateway.
        let other = try fakeGateway()
        defer { other.terminate() }
        try writePidFile(profile, pid: other.processIdentifier, home: "/somewhere/else")
        await HermesAdapter().cleanUp(profileDirectory: profile)
        #expect(other.isRunning)
        // A recycled PID that isn't a Hermes gateway at all.
        let unrelated = Process()
        unrelated.executableURL = URL(fileURLWithPath: "/bin/sleep")
        unrelated.arguments = ["30"]
        try unrelated.run()
        defer { unrelated.terminate() }
        try writePidFile(profile, pid: unrelated.processIdentifier, home: profile.path)
        await HermesAdapter().cleanUp(profileDirectory: profile)
        #expect(unrelated.isRunning)
    }
}

@Suite struct AdapterProfileTests {
    func record(_ state: AgentConnectionState, checked: Date?) -> AgentRecord {
        AgentRecord(kind: .hermes, name: "Hermes", executablePath: "/x", modelID: nil, state: state,
                    lastCheckAt: checked, lastCheckSummary: "Hermes didn't answer.")
    }

    @Test func profilesAreDataAndNoStopMethodIsAssumed() {
        for kind in AgentKind.allCases {
            let profile = AdapterRegistry.adapter(for: kind).profile
            // Cancellation is a notification plus process supervision, never a stop request.
            #expect([.acpCancelNotification, .processSignal, .httpRequest, .none].contains(profile.cancellation))
        }
        #expect(HermesAdapter().profile.transport == .acpStdio)
        #expect(HermesAdapter().profile.sessionFeatures.contains(.setModel))
        #expect(AdapterRegistry.adapter(for: .dot).profile.transport == .unknown)
    }

    @Test func supportLevelsFollowTheDirective() {
        let ready = Detection(state: .ready)
        let hermes = HermesAdapter().profile
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(SupportLevel.of(detection: ready, record: nil, profile: hermes) == .available)
        #expect(SupportLevel.of(detection: Detection(state: .notInstalled), record: nil, profile: hermes) == .available)
        #expect(SupportLevel.of(detection: ready, record: record(.connected, checked: date), profile: hermes) == .verified(date))
        // Never "verified" without a dated passing check.
        #expect(SupportLevel.of(detection: ready, record: record(.connected, checked: nil), profile: hermes) == .configured)
        #expect(SupportLevel.of(detection: ready, record: record(.needsAttention, checked: date), profile: hermes)
                == .degraded("Hermes didn't answer."))
        let dot = AdapterRegistry.adapter(for: .dot)
        #expect(SupportLevel.of(detection: Detection(state: .notInstalled), record: nil, profile: dot.profile) == .researchRequired)
        let muse = AdapterRegistry.adapter(for: .muse).profile
        if case .unsupported = SupportLevel.of(detection: Detection(state: .notInstalled), record: nil, profile: muse) {} else {
            Issue.record("Muse Code must be unsupported in this release")
        }
    }
}

@Suite struct ACPAuthTests {
    /// Grok Build answers `session/new` with auth_required when its CLI isn't signed in (seen
    /// live, 2026-12-15). ShadowCode must say so with a next step, not report a crash.
    @Test func authRequiredBecomesASignInNextStep() async throws {
        var environment = LaunchSpec.baseEnvironment(home: NSHomeDirectory())
        environment["FAKE_ACP_AUTH_REQUIRED"] = "1"
        let folder = temporaryDirectory()
        let spec = LaunchSpec(executable: Fixtures.fakeAgent, environment: environment, workingDirectory: folder, grace: 1)
        do {
            _ = try await ACPSession.start(spec: spec, workingDirectory: folder, stderrLog: nil, knownSecrets: [], timeout: .seconds(20))
            Issue.record("A session started without a sign-in")
        } catch let error as ShadowError {
            guard case .unavailable(let reason, let next) = error else { Issue.record("Unexpected \(error)"); return }
            #expect(reason.contains("isn't signed in"))
            #expect(next?.contains("Sign in") == true)
        }
    }
}
