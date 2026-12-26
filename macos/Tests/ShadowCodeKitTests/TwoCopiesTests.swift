import Foundation
import Testing
@testable import ShadowCodeKit

/// Two open copies of ShadowCode and one library (SC-092). A copy that starts takes any work
/// it finds in progress for the leftovers of a crash.
@Suite(.serialized) struct TwoCopiesTests {
    static let inUse = "ShadowCode is already open with this library."

    @Test func aSecondCopyLeavesTheFirstCopysWorkAlone() async throws {
        // The first copy: one agent is at work, another waits for an answer to its request.
        let working = ScriptedAdapter { session, _ in
            await session.say("Working")
            await session.untilCancelled()
        }
        let asking = ScriptedAdapter(kind: .opencode) { session, _ in
            if try await session.edit("notes.md", to: "new\n") { await session.say("Saved") }
            await session.finish()
        }
        let room = try await ScriptedRoom([working, asking], locksLibrary: true)
        let first = room.coordinator
        let running = try await first.send("Keep going", roomID: room.room.id, mentions: [room.agents[0].id])[0]
        let waiting = try await first.send("Write notes.md", roomID: room.room.id, mentions: [room.agents[1].id])[0]
        let card = try #require(try await first.card(for: waiting.id))
        #expect(try await eventually { try await first.store.task(running.id)?.state == .running })
        #expect(try await first.store.task(waiting.id)?.state == .awaitingApproval)

        // A second copy is opened on the same library and starts, as the app does at launch.
        var second: Coordinator?
        do {
            second = try Coordinator(paths: first.paths, secrets: MemorySecretStore(), home: room.root, llamaServer: nil,
                                     adapters: room.adapters, locksLibrary: true)
            Issue.record("A second copy opened the library that the first copy has open")
            _ = try await second?.bootstrap()
        } catch {
            #expect(error.localizedDescription == Self.inUse)
        }

        // The first copy's work is as it was, and its person can still answer the request.
        #expect(try await first.store.task(running.id)?.state == .running)
        #expect(try await first.store.task(waiting.id)?.state == .awaitingApproval)
        #expect(try await first.store.approvals(taskID: waiting.id).map(\.state) == [.pending])
        await #expect(throws: Never.self) { try await first.decide(approvalID: card.id, optionID: "allow") }
        #expect(try await first.ended(waiting.id)?.state == .succeeded)
        #expect(room.text("notes.md") == "new\n")
        #expect(try await first.store.task(running.id)?.state == .running)

        await second?.shutdown()
        await first.shutdown()
    }

    /// Another process holds the library, as another copy of the app would, and is then killed.
    @Test func aLibraryOpensAgainAfterTheCopyThatHadItWasKilled() async throws {
        let paths = AppPaths(root: temporaryDirectory().appendingPathComponent("library"))
        try paths.prepare()
        let other = Process(), said = Pipe()
        other.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        other.arguments = ["python3", "-c", """
        import fcntl, os, sys, time
        folder = os.open(sys.argv[1], os.O_RDONLY)
        fcntl.flock(folder, fcntl.LOCK_EX | fcntl.LOCK_NB)
        print("held", flush=True)
        time.sleep(120)
        """, paths.root.path]
        other.standardOutput = said
        try other.run()
        defer { if other.isRunning { kill(other.processIdentifier, SIGKILL) } }
        try #require(String(decoding: said.fileHandleForReading.availableData, as: UTF8.self).contains("held"))

        #expect(throws: ShadowError.self) { try openLibrary(paths) }
        #expect(!FileManager.default.fileExists(atPath: paths.database.path), "a copy that is refused must not touch the library")

        // As room-quit.py does: kill the app, wait for it, start it again on the same library.
        kill(other.processIdentifier, SIGKILL)
        other.waitUntilExit()
        let next = try openLibrary(paths)
        _ = try await next.bootstrap()
        await next.shutdown()
    }

    /// Agents and other helpers can live longer than the app. None may keep its library locked.
    @Test func aProgramTheAppStartedDoesNotKeepTheLibraryLocked() async throws {
        let paths = AppPaths(root: temporaryDirectory().appendingPathComponent("library"))
        let first = try openLibrary(paths)
        _ = try await first.bootstrap()
        // Started without any of the care that Foundation and ManagedProcess take.
        var child = pid_t()
        var arguments: [UnsafeMutablePointer<CChar>?] = [strdup("/bin/sleep"), strdup("120"), nil]
        defer { for argument in arguments { free(argument) } }
        try #require(posix_spawn(&child, "/bin/sleep", nil, nil, &arguments, environ) == 0)
        defer { kill(child, SIGKILL); var status: Int32 = 0; waitpid(child, &status, 0) }

        #expect(throws: ShadowError.self) { try openLibrary(paths) }
        await first.shutdown()
        #expect(processExists(child))
        await #expect(throws: Never.self) { await (try openLibrary(paths)).shutdown() }
    }

    /// Some network and third-party drives can't lock. A library there opens as it always did.
    @Test func aDriveThatCannotLockStillOpensItsLibrary() throws {
        let folder = temporaryDirectory()
        for refusal in [ENOTSUP, EOPNOTSUPP, EINVAL, ENOLCK, ENOSYS] {
            #expect(try LibraryLock.take(folder, lock: { _ in errno = refusal; return -1 }) == nil)
        }
        #expect(throws: ShadowError.self) { try LibraryLock.take(folder, lock: { _ in errno = EWOULDBLOCK; return -1 }) }
        // An interrupted attempt is tried again.
        var attempts = 0
        let lock = try LibraryLock.take(folder) { _ in
            attempts += 1
            errno = EINTR
            return attempts < 3 ? -1 : 0
        }
        #expect(lock != nil && attempts == 3)
    }

    /// A start that fails for another reason lets go of the library.
    @Test func aStartThatFailsDoesNotKeepTheLibraryLocked() async throws {
        let paths = AppPaths(root: temporaryDirectory().appendingPathComponent("library"))
        try paths.prepare()
        try Data(repeating: 0x41, count: 8192).write(to: paths.database)
        for _ in 0..<2 {
            #expect { try openLibrary(paths) } throws: { if case .databaseDamaged? = $0 as? ShadowError { true } else { false } }
        }
        try FileManager.default.removeItem(at: paths.database)
        await (try openLibrary(paths)).shutdown()
    }

    /// A cancelled turn can keep the previous store alive after quit returns.
    @Test func priorWriterCannotCommitAfterReleasingTheLibrary() async throws {
        let paths = AppPaths(root: temporaryDirectory().appendingPathComponent("library"))
        let first = try openLibrary(paths)
        try await first.store.setSetting("handoff", "before")
        await first.shutdown()
        #expect(try await first.store.setting("handoff") == "before")
        let next = try openLibrary(paths)
        try await next.store.setSetting("handoff", "current")
        await #expect(throws: ShadowError.self) {
            try await first.store.setSetting("handoff", "late")
        }
        #expect(try await next.store.setting("handoff") == "current")
        await next.shutdown()
    }

    private func openLibrary(_ paths: AppPaths) throws -> Coordinator {
        try Coordinator(paths: paths, secrets: MemorySecretStore(), home: paths.root, llamaServer: nil, adapters: [:], locksLibrary: true)
    }
}
