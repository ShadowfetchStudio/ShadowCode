import Foundation
import Synchronization
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct FileExportTests {
    private func file() throws -> URL {
        try appTestScratch.get().appendingPathComponent("export-\(UUID().uuidString)")
    }

    /// Only the file writer can block here. The main actor must remain free to
    /// process a second Save, show progress and begin Quit before it finishes.
    @Test func slowSaveKeepsMainActorAvailableAndFinishesInOrder() async throws {
        let destination = try file()
        let started = Mutex(false)
        let secondStarted = Mutex(false)
        let gate = DispatchSemaphore(value: 0)
        defer { gate.signal() }
        let first = Data("First 🦉".utf8), second = Data("Second 🌲".utf8)
        let exports = FileExports { data, url in
            #expect(!Thread.isMainThread)
            if data == first {
                started.withLock { $0 = true }
                guard gate.wait(timeout: .now() + 10) == .success else { throw CocoaError(.fileWriteUnknown) }
            }
            try data.write(to: url, options: .atomic)
        }
        let save = exports.save(to: destination) { first } onFailure: { Issue.record("\($0.message)") }
        let queued = exports.save(to: destination) {
            secondStarted.withLock { $0 = true }
            return second
        } onFailure: { Issue.record("\($0.message)") }
        let quit = Task { await exports.settle() }
        let deadline = ContinuousClock.now + .seconds(5)
        while (!started.withLock { $0 } || !exports.showingProgress) && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(started.withLock { $0 })
        #expect(exports.showingProgress)
        #expect(!secondStarted.withLock { $0 })
        #expect(!FileManager.default.fileExists(atPath: destination.path))
        gate.signal()
        #expect(await quit.value)
        #expect(!exports.showingProgress)
        #expect(await save.value)
        #expect(await queued.value)
        #expect(try Data(contentsOf: destination) == second)
    }

    @Test func writeFailureCancelsQuitAndAllowsRetry() async throws {
        let destination = try file()
        let old = Data("Original".utf8)
        try old.write(to: destination, options: .atomic)
        // A regular file cannot be used as the parent directory.
        let bad = destination.appendingPathComponent("report.txt")
        let revised = Data("Revised".utf8)
        let exports = FileExports()
        var failure: UserFacingError?
        let save = exports.save(to: bad) { revised } onFailure: { failure = $0 }
        #expect(await exports.settle() == false)
        #expect(await save.value == false)
        #expect(failure?.message.contains("report.txt") == true)
        #expect(failure?.nextStep?.isEmpty == false)
        #expect(!exports.showingProgress)
        #expect(try Data(contentsOf: destination) == old)
        let retry = exports.save(to: destination) { revised } onFailure: { Issue.record("\($0.message)") }
        #expect(await exports.settle())
        #expect(await retry.value)
        #expect(try Data(contentsOf: destination) == revised)
    }

    @Test func missingRoomDoesNotOverwritePreviousFile() async throws {
        let destination = try file()
        let old = Data("Keep this copy".utf8)
        try old.write(to: destination, options: .atomic)
        let home = try file()
        let c = try Coordinator(paths: AppPaths(root: home.appendingPathComponent("data")),
                                secrets: MemorySecretStore(), home: home, llamaServer: nil, adapters: [:])
        let exports = FileExports()
        var failure: UserFacingError?
        let save = exports.save(to: destination) {
            try await c.exportRoom("removed", format: .json)
        } onFailure: { failure = $0 }
        #expect(await exports.settle() == false)
        #expect(await save.value == false)
        #expect(failure?.nextStep?.contains("room no longer exists") == true)
        #expect(try Data(contentsOf: destination) == old)
        await c.shutdown()
    }
}
