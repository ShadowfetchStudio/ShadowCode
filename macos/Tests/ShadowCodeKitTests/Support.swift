import Foundation
import os
@testable import ShadowCodeKit

enum Fixtures {
    static let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Fixtures")
    static let fakeAgent = directory.appendingPathComponent("fake_acp_agent.py")
    static let fakeLlama = directory.appendingPathComponent("fake_llama_server.py")
}

/// Folders made by `temporaryDirectory()`, removed when the test process exits normally (set
/// SHADOWCODE_KEEP_TEST_FOLDERS to keep them). Without this every run left about 300 folders
/// in the user's temporary folder: 15,439 of them, 2.9 GB, by 2026-12-16.
private let madeFolders = OSAllocatedUnfairLock<[URL]>(initialState: [])
private let removeFoldersAtExit: Void = {
    guard ProcessInfo.processInfo.environment["SHADOWCODE_KEEP_TEST_FOLDERS"] == nil else { return }
    atexit { for folder in madeFolders.withLock({ $0 }) { try? FileManager.default.removeItem(at: folder) } }
}()

// A killed exit-test child cannot run its own atexit handlers.
func registerTestFolder(_ url: URL) {
    _ = removeFoldersAtExit
    madeFolders.withLock { $0.append(url) }
}

// Foundation ignores TMPDIR here; honour it so test data can stay on a chosen volume.
let kitTestScratch = ProcessInfo.processInfo.environment["TMPDIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    ?? FileManager.default.temporaryDirectory

func temporaryDirectory(_ name: String = #function) -> URL {
    let safe = name.filter { $0.isLetter || $0.isNumber }
    let url = kitTestScratch.appendingPathComponent("sc-tests-\(safe)-\(UUID().uuidString.prefix(8))")
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    registerTestFolder(url)
    guard let real = realpath(url.path, nil) else { return url }
    defer { free(real) }
    return URL(fileURLWithPath: String(cString: real), isDirectory: true)
}

/// Test-only adapter that runs the scripted ACP agent fixture.
struct FakeACPAdapter: AgentAdapter {
    var program = Fixtures.fakeAgent
    let kind = AgentKind.hermes
    let role = ConnectionRole.agent
    let capabilities: AdapterCapabilities = [.streaming, .approvals, .cancellation, .plans, .usage]
    let profile = AdapterProfile(transport: .acpStdio, cancellation: .acpCancelNotification, auth: .none, locality: .local)

    func detect(home: URL) async -> Detection { Detection(state: .ready, executable: Fixtures.fakeAgent) }
    func explanation() -> AdapterExplanation {
        AdapterExplanation(whatItIs: "fixture", whatShadowCodeDoes: [], whatItCanDo: [], whatItCannotDo: [], costNote: "")
    }
    func check(_ config: ConnectionConfig) async -> HealthCheck { await ConnectionCheck.run(adapter: self, config: config) }
    func openSession(_ config: ConnectionConfig, workingDirectory: URL) async throws -> any AgentSession {
        let spec = LaunchSpec(executable: program, environment: LaunchSpec.baseEnvironment(home: NSHomeDirectory()),
                              workingDirectory: workingDirectory, grace: 1)
        return try await ACPSession.start(spec: spec, workingDirectory: workingDirectory, stderrLog: nil, knownSecrets: [])
    }
}

extension AgentSession {
    /// An answer in a turn nobody stops.
    @discardableResult
    func answer(permission requestID: String, optionID: String?) async -> Bool {
        await answer(permission: requestID, optionID: optionID, gate: AnswerGate())
    }
}

/// Waits until `condition` is true, polling every 20 ms, up to `timeout`.
func eventually(_ timeout: Duration = .seconds(10), _ condition: () async throws -> Bool) async throws -> Bool {
    let deadline = ContinuousClock.now + timeout
    while ContinuousClock.now < deadline {
        if try await condition() { return true }
        try await Task.sleep(for: .milliseconds(20))
    }
    return try await condition()
}

func processExists(_ pid: Int32) -> Bool { kill(pid, 0) == 0 || errno == EPERM }

func childPIDs(of parent: Int32) -> [Int32] {
    let pipe = Pipe()
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
    process.arguments = ["-P", String(parent)]
    process.standardOutput = pipe
    try? process.run()
    process.waitUntilExit()
    return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        .split(separator: "\n").compactMap { Int32($0) }
}
