import Foundation
import Testing
@testable import ShadowCodeKit

/// The helper reports its own PID but never opens a socket or reads any user profile.
@Suite(.serialized, .timeLimit(.minutes(1))) struct PendingGatewayTests {
    @Test(arguments: [false, true])
    func stoppingWhileTheGatewayStartsDrainsTheHelper(all: Bool) async throws {
        let layout = OpenClawProfile.Layout(root: temporaryDirectory())
        let launcher = layout.root.appendingPathComponent("starting.sh")
        let pidFile = layout.workspace.appendingPathComponent("started")
        // A red run must also terminate without waiting out the 120 s startup deadline.
        try Data("""
            printf '%s' "$$" > pid.tmp
            /bin/mv pid.tmp started
            exec /bin/sleep 20
            """.utf8).write(to: launcher)
        let installation = OpenClawInstallation(launcher: launcher, node: URL(fileURLWithPath: "/bin/sh"),
                                                 nodeVersion: "fixture", version: nil, managed: false)
        let runtime = OpenClawRuntime(reservePort: { 1 }, isReady: { _ in false })
        let task = Task {
            try await runtime.acquire(layout: layout, installation: installation, signature: "fixture",
                                      configuration: { _ in .object([:]) },
                                      environment: { _ in ["HOME": layout.home.path, "PATH": "/usr/bin:/bin"] })
        }
        let started = try await eventually(.seconds(15)) { FileManager.default.fileExists(atPath: pidFile.path) }
        guard started else {
            await runtime.stopAll()
            _ = await task.result
            Issue.record("The isolated gateway did not reach the startup barrier.")
            return
        }
        let text = try String(contentsOf: pidFile, encoding: .utf8)
        let pid = try #require(Int32(text))
        #expect(pid > 1 && processExists(pid))
        #expect(await runtime.endpoint(layout.root) == nil)
        if all {
            await runtime.stopAll()
        } else {
            await runtime.stop(layout.root)
        }
        #expect(!processExists(pid), "Stop returned before the starting process finished.")
        switch await task.result {
        case .success: Issue.record("The stopped launch returned an endpoint.")
        case .failure(let error): #expect(error is CancellationError)
        }
        #expect(await runtime.endpoint(layout.root) == nil)
        #expect(await runtime.isRunning(layout.root) == false)
    }

    @Test func lateCloseCannotMakeAReplacementGatewayIdle() async throws {
        let layout = OpenClawProfile.Layout(root: temporaryDirectory())
        let launcher = layout.root.appendingPathComponent("lease.sh")
        let ready = layout.workspace.appendingPathComponent("ready")
        try Data(": > ready\nexec /bin/sleep 30\n".utf8).write(to: launcher)
        let installation = OpenClawInstallation(launcher: launcher, node: URL(fileURLWithPath: "/bin/sh"),
                                                 nodeVersion: "fixture", version: nil, managed: false)
        let runtime = OpenClawRuntime(reservePort: { 1 }, isReady: { _ in FileManager.default.fileExists(atPath: ready.path) })
        func acquire(_ signature: String) async throws -> OpenClawRuntime.Endpoint {
            try await runtime.acquire(layout: layout, installation: installation, signature: signature,
                                      configuration: { _ in .object([:]) },
                                      environment: { _ in ["HOME": layout.home.path, "PATH": "/usr/bin:/bin"] })
        }
        do {
            let old = try await acquire("first")
            await runtime.stop(layout.root)
            try FileManager.default.moveItem(at: ready, to: layout.workspace.appendingPathComponent("first-ready"))
            let replacement = try await acquire("second")
            let distinct = old != replacement
            #expect(distinct)
            await runtime.release(layout.root, endpoint: old)
            // A changed signature replaces an idle gateway immediately. A
            // gateway in use must stay put, without waiting on the idle timer.
            let joined = try await acquire("changed")
            let reused = joined == replacement
            #expect(reused, "A late release made the active replacement look idle.")
        } catch {
            await runtime.stopAll()
            throw error
        }
        await runtime.stopAll()
    }
}
