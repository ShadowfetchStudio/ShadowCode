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

        // An inaccessible descriptor or an I/O error cannot stand in for a lock.
        let folder = first.paths.root
        #expect(throws: ShadowError.self) {
            try LibraryLock.take(folder, openFolder: { _ in errno = EMFILE; return -1 })
        }
        for problem in [EIO, ENOLCK, EINVAL, EACCES] {
            #expect { try LibraryLock.take(folder, lock: { _ in errno = problem; return -1 }) } throws: {
                $0.localizedDescription.contains("couldn’t lock") && ($0 as? ShadowError)?.nextStep?.contains("reopen") == true
            }
        }
        #expect(try await first.store.setting(Coordinator.runningKey) == "1")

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

    @Test func aDriveThatCannotLockMustNotStartAnUnprotectedWriter() throws {
        let folder = temporaryDirectory()
        for refusal in [ENOTSUP, EOPNOTSUPP, ENOSYS] {
            func unsupported(_ directory: URL) throws -> LibraryLock? {
                try LibraryLock.take(directory, lock: { _ in errno = refusal; return -1 })
            }
            #expect(try unsupported(folder) == nil)
            #expect { try LibraryLock.forWriting(folder, acquire: unsupported) } throws: {
                $0.localizedDescription.contains("cannot lock") && ($0 as? ShadowError)?.nextStep?.contains("whole folder") == true
            }
        }
        #expect(throws: ShadowError.self) { try LibraryLock.take(folder, lock: { _ in errno = EWOULDBLOCK; return -1 }) }
        // An interrupted attempt is tried again.
        var attempts = 0
        let lock = try LibraryLock.take(folder, lock: { _ in
            attempts += 1
            errno = EINTR
            return attempts < 3 ? -1 : 0
        })
        #expect(lock != nil && attempts == 3)
    }

    @Test func interruptedDirectoryOpenRetriesAndARepairMustWaitForOwnership() throws {
        let folder = temporaryDirectory()
        let url = folder.appendingPathComponent("library.sqlite")
        let db = try SQLiteConnection(path: ":memory:")
        try Store.migrate(db)
        try db.copy(to: url.path + ".backup-v8-20261210-100000-000")
        let candidate = try #require(Store.backups(of: url).first)
        try Data(repeating: 0x41, count: 8192).write(to: url)
        try Data("log".utf8).write(to: URL(fileURLWithPath: url.path + "-wal"))
        let original = try LibraryRepair.files(url)
        let bytes = try LibraryRepair.fingerprints(url)
        func unsupported(_ directory: URL) throws -> LibraryLock? {
            try LibraryLock.take(directory, lock: { _ in errno = ENOTSUP; return -1 })
        }
        #expect(throws: ShadowError.self) { try Store.quarantineDatabase(at: url, acquire: unsupported) }
        #expect(throws: ShadowError.self) {
            try Store.restoreBackup(candidate, to: url, acquire: unsupported) { _, _ in Issue.record("Unexpected repair") }
        }
        #expect(try LibraryRepair.files(url) == original)
        #expect(try LibraryRepair.fingerprints(url) == bytes)
        do {
            var attempts = 0
            let owner = try #require(try LibraryLock.take(folder, openFolder: { path in
                attempts += 1
                if attempts == 1 { errno = EINTR; return -1 }
                return open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
            }))
            defer { withExtendedLifetime(owner) {} }
            #expect(attempts == 2)
            #expect { try Store.quarantineDatabase(at: url) } throws: { $0.localizedDescription == Self.inUse }
            #expect { try Store.restoreBackup(candidate, to: url) } throws: { $0.localizedDescription == Self.inUse }
            #expect(try LibraryRepair.files(url) == original)
            #expect(try LibraryRepair.fingerprints(url) == bytes)
            #expect(Store.backups(of: url) == [candidate])
        }
        let kept = try Store.restoreBackup(candidate, to: url)
        #expect(try Data(contentsOf: kept) == Data(repeating: 0x41, count: 8192))
        #expect(try Data(contentsOf: URL(fileURLWithPath: kept.path + "-wal")) == Data("log".utf8))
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

    @Test func retiredConnectionCannotCreateOrModifyALibrary() throws {
        let url = temporaryDirectory().appendingPathComponent("retired.sqlite")
        #expect(throws: ShadowError.self) { _ = try SQLiteConnection.retiredReader(path: url.path) }
        #expect(!FileManager.default.fileExists(atPath: url.path))
        let writer = try SQLiteConnection(path: url.path)
        try writer.execute("CREATE TABLE entries (id INTEGER)")
        let reader = try SQLiteConnection.retiredReader(path: url.path)
        #expect(try reader.userVersion() == 0)
        #expect(try reader.byteCount() > 0)
        #expect(try reader.query("PRAGMA data_version").first?.int("data_version") != nil)
        #expect(throws: ShadowError.self) { try reader.execute("PRAGMA user_version = 9") }
        #expect(throws: ShadowError.self) { try reader.execute("PRAGMA query_only = OFF") }
        #expect(throws: ShadowError.self) { try reader.execute("INSERT INTO entries VALUES (1)") }
        #expect(throws: ShadowError.self) { try reader.execute("DROP TABLE entries") }
        #expect(try reader.query("SELECT * FROM entries").isEmpty)
    }

    @Test func lateTurnWritesStopBeforeTouchingTheRetiredReader() async throws {
        let paths = AppPaths(root: temporaryDirectory().appendingPathComponent("library"))
        let first = try openLibrary(paths)
        try await first.store.setSetting("handoff", "saved")
        await first.shutdown()
        let store = first.store
        await #expect(throws: ShadowError.cancelled) { try await store.updateMessage(id: "late", body: "reply", complete: true) }
        await #expect(throws: ShadowError.cancelled) { try await store.recordUsage(taskID: "late", turns: 1, tokens: 2) }
        await #expect(throws: ShadowError.cancelled) { _ = try await store.expireUnsentApproval("late") }
        let next = try openLibrary(paths)
        #expect(try await next.store.setting("handoff") == "saved")
        await next.shutdown()
    }

    @Test func shutdownClosesTheLastWriterBeforeUnlocking() async throws {
        let paths = AppPaths(root: temporaryDirectory().appendingPathComponent("library"))
        let first = try openLibrary(paths)
        let url = first.store.url
        try await first.store.setSetting("handoff", "recorded")
        await first.shutdown()
        // No other reader is present. The last writer should have checkpointed
        // before shutdown returned, even while a cancelled turn retains it.
        try withExtendedLifetime(first) {
            let files = try LibraryRepair.files(url)
            #expect(Set(files.keys) == Set([""]))
        }
        let next = try openLibrary(paths)
        #expect(try await next.store.setting("handoff") == "recorded")
        await next.shutdown()
    }

    @Test func shutdownKeepsAPinnedReadersSnapshotAndAllLaterWrites() async throws {
        let paths = AppPaths(root: temporaryDirectory().appendingPathComponent("library"))
        let first = try openLibrary(paths)
        try await first.store.setSetting("handoff", "old")
        let url = first.store.url
        var reader: SQLiteConnection? = try SQLiteConnection(path: url.path, readOnly: true)
        let query = "SELECT value FROM settings WHERE key = 'handoff'"
        try reader?.execute("BEGIN")
        let before = try reader?.query(query).first?.string("value")
        #expect(before == "old")
        try await first.store.setSetting("handoff", "committed")
        await first.shutdown()
        let after = try reader?.query(query).first?.string("value")
        #expect(after == "old")
        try reader?.execute("COMMIT")
        reader = nil
        let next = try openLibrary(paths)
        #expect(try await next.store.setting("handoff") == "committed")
        await next.shutdown()
    }

    private func assertHeldUntilOpenReturns(_ room: ScriptedRoom, _ adapter: ScriptedAdapter,
                                             _ quit: Task<Void, Never>) async {
        let reached = try? await eventually {
            if await room.coordinator.isDrainingSessions { return true }
            return await adapter.agent.cleanedWhileOpening
        }
        #expect(reached == true)
        #expect(await room.coordinator.isDrainingSessions)
        #expect(throws: ShadowError.self) { _ = try openLibrary(room.coordinator.paths) }
        await adapter.agent.resumeOpening()
        await quit.value
        #expect(await adapter.agent.cleanups == 1)
        #expect(await !adapter.agent.cleanedWhileOpening)
    }

    @Test(arguments: [false, true])
    func quitDrainsAnUnsavedConnectionCheck(probe: Bool) async throws {
        let adapter = ScriptedAdapter { session, _ in
            Issue.record("Sent a check prompt after quit")
            await session.finish()
        }
        let room = try await ScriptedRoom([adapter], locksLibrary: true)
        let coordinator = room.coordinator
        @Sendable func check() async -> HealthCheck {
            if probe {
                return await coordinator.probeConnection(kind: .hermes, executable: Fixtures.fakeAgent, agentID: "unsaved")
            }
            return await coordinator.checkConnection(kind: .hermes, executable: Fixtures.fakeAgent, modelID: nil, agentID: "unsaved")
        }
        await adapter.agent.pauseNextOpen()
        let pending = Task { await check() }
        try #require(try await eventually { await !adapter.agent.sessions.isEmpty })
        let session = try #require(await adapter.agent.sessions.first)
        let quit = Task { await coordinator.shutdown() }
        await assertHeldUntilOpenReturns(room, adapter, quit)
        #expect(await pending.value.outcome == .failed)
        #expect(await session.closed)
        #expect(await check().outcome == .failed)
        #expect(await adapter.agent.sessions.count == 1)
        #expect(await adapter.agent.prompts.isEmpty)
        await (try openLibrary(coordinator.paths)).shutdown()
    }

    @Test func quitDrainsAnOpeningAgentBeforeCleaningItsProfile() async throws {
        let adapter = ScriptedAdapter { _, _ in Issue.record("A prompt escaped after quit") }
        let room = try await ScriptedRoom([adapter], locksLibrary: true)
        await adapter.agent.pauseNextOpen()
        let task = try await room.send("Wait")
        try #require(try await eventually { await !adapter.agent.sessions.isEmpty })
        let session = try #require(await adapter.agent.sessions.first)
        let quit = Task { await room.coordinator.shutdown() }
        await assertHeldUntilOpenReturns(room, adapter, quit)
        #expect(await session.closed)
        #expect(await !adapter.agent.cleanedWhileOpening)
        #expect(await adapter.agent.prompts.isEmpty)
        let next = try openLibrary(room.coordinator.paths)
        #expect(try await next.store.task(task.id)?.state == .failed)
        await next.shutdown()
    }

    @Test(arguments: [false, true])
    func quitStopsASilentHandshakeBeforeReopening(probe: Bool) async throws {
        let root = temporaryDirectory()
        let helper = root.appendingPathComponent("silent-agent")
        let marker = root.appendingPathComponent("ready")
        // Read the first request and then ignore both EOF and polite termination.
        // The finite sleep is a backstop if shutdown fails to stop the child.
        let script = """
        #!/bin/sh
        trap '' TERM
        read -r request || exit 1
        echo $$ > "$0.pid"
        mv "$0.pid" "$(dirname "$0")/ready"
        exec /bin/sleep 20
        """
        try script.write(to: helper, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: helper.path)
        let room = try await ScriptedRoom([FakeACPAdapter(program: helper)], root: root, locksLibrary: true)
        let c = room.coordinator
        let check = probe ? Task { await c.probeConnection(kind: .hermes, executable: helper, agentID: "unsaved") } : nil
        let turn = probe ? nil : try await room.send("Wait for the handshake")
        let ready = try await eventually { FileManager.default.fileExists(atPath: marker.path) }
        let pid = try #require(Int32(try String(contentsOf: marker, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)))
        #expect(ready && pid > 0 && processExists(pid))
        let start = ContinuousClock.now
        await c.shutdown()
        #expect(ContinuousClock.now - start < .seconds(6))
        #expect(!processExists(pid))
        if let check { #expect(await check.value.outcome == .failed) }
        let next = try openLibrary(c.paths)
        if let turn { #expect(try await next.store.task(turn.id)?.state == .failed) }
        await next.shutdown()
    }

    @Test func quitCancelsExecutableDiscoveryDuringCheckAgain() async throws {
        try await interruptDiscovery(quit: true)
    }

    @Test func cancellingDiscoveryKeepsTheConnectedAgentAndLibraryOpen() async throws {
        try await interruptDiscovery(quit: false)
    }

    private func interruptDiscovery(quit: Bool) async throws {
        let root = temporaryDirectory()
        let bin = root.appendingPathComponent(".local/bin")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        let script = """
        #!/bin/sh
        echo $$ >> "$0.pids"
        exec /bin/sleep 7
        """
        for name in ["openclaw", "node"] {
            let program = bin.appendingPathComponent(name)
            try script.write(to: program, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: program.path)
        }
        let room = try await ScriptedRoom([OpenClawAdapter(runtimes: nil, sharedFolders: [])], root: root, locksLibrary: true)
        let c = room.coordinator
        var agent = room.agents[0]
        agent.executablePath = root.appendingPathComponent("missing").path
        try await c.store.save(agent)
        let id = agent.id
        let checking = Task { try await c.checkAgent(id) }
        let marker = bin.appendingPathComponent("node.pids")
        let started = try await eventually { FileManager.default.fileExists(atPath: marker.path) }
        let start = ContinuousClock.now
        if quit { await c.shutdown() } else { checking.cancel() }
        let result = try await checking.value
        #expect(started)
        #expect(ContinuousClock.now - start < .seconds(5))
        #expect(result.outcome == .failed)
        #expect(result.summary == "Connection check cancelled.")
        let pids = try String(contentsOf: marker, encoding: .utf8).split(separator: "\n").compactMap { Int32($0) }
        #expect(pids.count == 1)
        #expect(pids.allSatisfy { $0 > 0 && !processExists($0) })
        if !quit {
            let current = try #require(try await c.store.agent(id))
            #expect(current.state == .connected)
            #expect(current.executablePath == agent.executablePath)
            #expect(current.lastCheckSummary == agent.lastCheckSummary)
            #expect(throws: ShadowError.self) { _ = try openLibrary(c.paths) }
            try await c.store.setSetting("stillOpen", "yes")
            await c.shutdown()
        }
        let next = try openLibrary(c.paths)
        #expect(try await next.store.agent(id)?.lastCheckSummary == agent.lastCheckSummary)
        if !quit { #expect(try await next.store.setting("stillOpen") == "yes") }
        await next.shutdown()
    }

    @Test(arguments: [false, true])
    func newRoomWaitsForThePreviousProfilesCleanup(remove: Bool) async throws {
        try await openDuringCleanup(remove ? .removeAgent : .unchanged)
    }

    @Test func leavingDuringCleanupDoesNotLaunchAnAgentInTheOldRoom() async throws {
        try await openDuringCleanup(.leaveRoom)
    }

    @Test func permissionChangeDuringCleanupPreventsAStaleLaunch() async throws {
        try await openDuringCleanup(.readOnly)
    }

    @Test func changedProgramDuringCleanupDoesNotLaunchThePreviousProgram() async throws {
        try await openDuringCleanup(.program)
    }

    @Test func revokedCommandGrantDuringCleanupRequiresReview() async throws {
        try await openDuringCleanup(.commands)
    }

    @Test func editingFutureInstructionsDuringCleanupKeepsTheCurrentRequest() async throws {
        try await openDuringCleanup(.instructions)
    }

    private enum DuringCleanup { case unchanged, removeAgent, leaveRoom, readOnly, program, commands, instructions }

    private func openDuringCleanup(_ action: DuringCleanup) async throws {
        let adapter = ScriptedAdapter { session, _ in await session.finish() }
        let room = try await ScriptedRoom([adapter], locksLibrary: true)
        let c = room.coordinator
        let agent = room.agents[0].id
        if action == .commands { try await c.setSetting("agents.allow_commands", "1") }
        let first = try await room.send("First")
        try #require(try await c.ended(first.id)?.state == .succeeded)
        let next = try await c.createRoom(workspaceID: room.workspace.id, title: "Second", agentIDs: [agent])
        await adapter.agent.pauseNextCleanup()
        let close = Task { try await c.setParticipant(false, agentID: agent, roomID: room.room.id) }
        do {
            try #require(try await eventually { await adapter.agent.cleanupPaused })
            let second = try #require(try await c.send("Second", roomID: next.id).first)
            #expect(try await eventually(.seconds(3)) { await c.waitingForProfileCleanup(agent) })
            #expect(await adapter.agent.sessions.count == 1)
            switch action {
            case .unchanged: break
            case .leaveRoom:
                try await c.setParticipant(false, agentID: agent, roomID: next.id)
            case .commands:
                try await c.setSetting("agents.allow_commands", "0")
            case .program:
                var changed = room.agents[0]
                changed.executablePath += ".replacement"
                try await c.store.save(changed)
            case .instructions:
                var changed = room.agents[0]
                changed.instructions = "Only for future requests"
                try await c.updateAgent(changed)
            case .readOnly:
                var changed = room.agents[0]
                changed.autonomy = .readOnly
                try await c.updateAgent(changed)
            case .removeAgent:
                await #expect(throws: ShadowError.self) { try await c.removeAgent(agent) }
                #expect(try await c.store.agent(agent) != nil)
            }
            await adapter.agent.resumeCleanup()
            try await close.value
            switch action {
            case .leaveRoom, .readOnly, .commands, .program:
                #expect(try await c.ended(second.id)?.state == .failed)
                #expect(await adapter.agent.sessions.count == 1)
                #expect(await adapter.agent.prompts.count == 1)
                #expect(try await c.store.agent(agent)?.state == .connected)
            case .unchanged, .removeAgent, .instructions:
                #expect(try await c.ended(second.id)?.state == .succeeded)
                #expect(await adapter.agent.prompts.count == 2)
                if action == .instructions {
                    #expect(await adapter.agent.prompts.last?.contains("Only for future requests") == false)
                }
                #expect(await adapter.agent.sessions.count == 2)
            }
            #expect(await adapter.agent.cleanups == 1)
        } catch {
            await adapter.agent.resumeCleanup()
            _ = await close.result
            await c.shutdown()
            throw error
        }
        await c.shutdown()
    }

    @Test(arguments: [true, false])
    func oldLaunchCannotRepairAReplacementProgram(replace: Bool) async throws {
        let adapter = ScriptedAdapter { session, _ in await session.finish() }
        let room = try await ScriptedRoom([adapter], locksLibrary: true)
        let c = room.coordinator
        var agent = room.agents[0]
        agent.state = .needsAttention
        try await c.store.save(agent)
        await adapter.agent.pauseNextOpen()
        let task = try #require(try await c.send("Start", roomID: room.room.id).first)
        do {
            try #require(try await eventually { await adapter.agent.sessions.count == 1 })
            if replace { agent.executablePath += ".replacement" }
            agent.lastCheckSummary = replace ? "Check the replacement" : agent.lastCheckSummary
            agent.role = "Updated during launch"
            try await c.store.save(agent)
        } catch {
            await adapter.agent.resumeOpening()
            await c.shutdown()
            throw error
        }
        await adapter.agent.resumeOpening()
        let ended = try await c.ended(task.id)
        let after = try #require(try await c.store.agent(agent.id))
        #expect(after.executablePath == agent.executablePath)
        #expect(after.role == agent.role)
        if replace {
            #expect(ended?.state == .failed)
            #expect(await adapter.agent.prompts.isEmpty)
            #expect(after.state == .needsAttention)
            #expect(after.lastCheckSummary == "Check the replacement")
        } else {
            #expect(ended?.state == .succeeded)
            #expect(await adapter.agent.prompts.count == 1)
            #expect(after.state == .connected)
            #expect(after.lastCheckSummary == "Started again.")
        }
        await c.shutdown()
    }

    @Test func oldCheckCannotDegradeAReplacementProgram() async throws {
        let adapter = ScriptedAdapter { session, _ in await session.finish() }
        let room = try await ScriptedRoom([adapter], locksLibrary: true)
        let c = room.coordinator
        var agent = room.agents[0]
        let id = agent.id
        await adapter.agent.pauseNextOpen()
        let checking = Task { try await c.checkAgent(id) }
        do {
            try #require(try await eventually { await adapter.agent.sessions.count == 1 })
            agent.executablePath += ".replacement"
            agent.lastCheckSummary = "Replacement responded"
            try await c.store.save(agent)
        } catch {
            await adapter.agent.resumeOpening()
            _ = await checking.result
            await c.shutdown()
            throw error
        }
        await adapter.agent.resumeOpening()
        await #expect(throws: ShadowError.self) { _ = try await checking.value }
        let after = try #require(try await c.store.agent(id))
        #expect(after.executablePath == agent.executablePath)
        #expect(after.state == .connected)
        #expect(after.lastCheckSummary == "Replacement responded")
        await c.shutdown()
    }

    @Test func closingOneRoomDoesNotCleanTheProfileOpeningInAnother() async throws {
        let adapter = ScriptedAdapter { session, _ in await session.finish() }
        let room = try await ScriptedRoom([adapter], locksLibrary: true)
        let c = room.coordinator
        let agent = room.agents[0].id
        let firstTask = try await room.send("First")
        try #require(try await c.ended(firstTask.id)?.state == .succeeded)
        let first = try #require(await adapter.agent.sessions.first)
        let next = try await c.createRoom(workspaceID: room.workspace.id, title: "Second", agentIDs: [agent])
        await adapter.agent.pauseNextOpen()
        let second = try #require(try await c.send("Second", roomID: next.id).first)
        try #require(try await eventually { await adapter.agent.sessions.count == 2 })
        do {
            try await c.setParticipant(false, agentID: agent, roomID: room.room.id)
        } catch {
            await adapter.agent.resumeOpening()
            await c.shutdown()
            throw error
        }
        #expect(await first.closed)
        #expect(await !adapter.agent.cleanedWhileOpening)
        #expect(await adapter.agent.cleanups == 0)
        await adapter.agent.resumeOpening()
        #expect(try await c.ended(second.id)?.state == .succeeded)
        try await c.setParticipant(false, agentID: agent, roomID: next.id)
        #expect(await adapter.agent.cleanups == 1)
        await c.shutdown()
    }

    @Test func reopeningWithAPinnedReaderPreservesBothGenerations() async throws {
        let paths = AppPaths(root: temporaryDirectory().appendingPathComponent("library"))
        let first = try openLibrary(paths)
        try await first.store.setSetting("handoff", "initial")
        let reader = try SQLiteConnection(path: first.store.url.path, readOnly: true)
        let query = "SELECT value FROM settings WHERE key = 'handoff'"
        try reader.execute("BEGIN")
        try #require(try reader.query(query).first?.string("value") == "initial")
        try await first.store.setSetting("handoff", "saved")
        await first.shutdown()
        let second = try openLibrary(paths)
        #expect(try await second.store.setting("handoff") == "saved")
        try await second.store.setSetting("handoff", "new")
        #expect(try reader.query(query).first?.string("value") == "initial")
        try reader.execute("COMMIT")
        #expect(try reader.query(query).first?.string("value") == "new")
        await second.shutdown()
        let third = try openLibrary(paths)
        #expect(try await third.store.setting("handoff") == "new")
        await third.shutdown()
    }

    @Test func cleanupDeferredByACheckRunsWhenTheCheckEnds() async throws {
        let adapter = ScriptedAdapter { session, _ in await session.finish() }
        let room = try await ScriptedRoom([adapter], locksLibrary: true)
        let c = room.coordinator
        let agent = room.agents[0].id
        let task = try await room.send("First")
        try #require(try await c.ended(task.id)?.state == .succeeded)
        await adapter.agent.pauseNextOpen()
        let checking = Task { try await c.checkAgent(agent) }
        try #require(try await eventually { await adapter.agent.sessions.count == 2 })
        try await c.setParticipant(false, agentID: agent, roomID: room.room.id)
        #expect(await adapter.agent.cleanups == 0)
        await adapter.agent.resumeOpening()
        #expect(try await checking.value.outcome == .failed)
        #expect(try await eventually(.seconds(2)) { await adapter.agent.cleanups == 1 })
        #expect(await !adapter.agent.cleanedWhileOpening)
        await c.shutdown()
    }

    @Test func deletionWaitsForAnActiveProfileCheck() async throws {
        let adapter = ScriptedAdapter { session, _ in await session.finish() }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let agent = room.agents[0].id
        let marker = c.paths.agentProfile(agent).appendingPathComponent("private.txt")
        try FileManager.default.createDirectory(at: marker.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("original".utf8).write(to: marker)
        await adapter.agent.pauseNextOpen()
        let checking = Task { try await c.checkAgent(agent) }
        try #require(try await eventually { await !adapter.agent.sessions.isEmpty })
        await #expect(throws: ShadowError.self) { try await c.removeAgent(agent, deletingFolder: true) }
        #expect((try? Data(contentsOf: marker)) == Data("original".utf8))
        await adapter.agent.resumeOpening()
        _ = try await checking.value
        try #require(try await c.agents().contains { $0.id == agent })
        try await c.removeAgent(agent, deletingFolder: true)
        #expect(!FileManager.default.fileExists(atPath: marker.path))
        await c.shutdown()
    }

    @Test func cancellingCheckAgainPreservesLastKnownConnection() async throws {
        let adapter = ScriptedAdapter { session, _ in await session.finish() }
        let room = try await ScriptedRoom([adapter])
        let c = room.coordinator
        let before = try #require(try await c.agents().first)
        await adapter.agent.pauseNextOpen()
        let checking = Task { try await c.checkAgent(before.id) }
        try #require(try await eventually { await !adapter.agent.sessions.isEmpty })
        checking.cancel()
        await adapter.agent.resumeOpening()
        #expect(try await checking.value.outcome == .failed)
        let after = try #require(try await c.agents().first)
        #expect(after.state == .connected)
        #expect(after.lastCheckAt == before.lastCheckAt)
        #expect(after.lastCheckSummary == before.lastCheckSummary)
        await c.shutdown()
    }

    @Test func quittingDuringRemovalKeepsAnUnsettledProfileForCleanup() async throws {
        let adapter = ScriptedAdapter { session, _ in await session.finish() }
        let room = try await ScriptedRoom([adapter], locksLibrary: true)
        let c = room.coordinator
        let agent = room.agents[0].id
        let task = try await room.send("Use this profile")
        try #require(try await c.ended(task.id)?.state == .succeeded)
        let marker = c.paths.agentProfile(agent).appendingPathComponent("private.txt")
        try FileManager.default.createDirectory(at: marker.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("preserve".utf8).write(to: marker)
        let session = try #require(await adapter.agent.sessions.first)
        await session.pauseClose()
        let deletion = Task { try await c.removeAgent(agent, deletingFolder: true) }
        let closing = try await eventually { await session.closePaused }
        let quit = Task { await c.shutdown() }
        let draining = try await eventually { await c.isDrainingSessions }
        await session.resumeClose()
        let result = await deletion.result
        await quit.value
        #expect(closing && draining)
        if case .success = result { Issue.record("Quit overtook profile cleanup but deletion proceeded") }
        #expect(await adapter.agent.cleanups == 1)
        #expect((try? Data(contentsOf: marker)) == Data("preserve".utf8))
        let next = try openLibrary(c.paths)
        #expect(try await next.agents().contains { $0.id == agent })
        await next.shutdown()
    }

    @Test func repeatedQuitCannotCleanUpTheNextSession() async throws {
        let adapter = ScriptedAdapter { _, _ in }
        let room = try await ScriptedRoom([adapter], locksLibrary: true)
        let baseline = await adapter.agent.cleanups
        async let other: Void = room.coordinator.shutdown()
        await room.coordinator.shutdown()
        await other
        let next = try openLibrary(room.coordinator.paths)
        await room.coordinator.shutdown()
        #expect(await adapter.agent.cleanups == baseline + 1)
        await next.shutdown()
    }

    @Test func quitPreservesTheLastStreamedWordsWhileApprovalWaits() async throws {
        let room = try await ScriptedRoom([ScriptedAdapter { session, _ in
            await session.say("First")
            await session.say(" and last")
            try await session.edit("a.txt", to: "never")
        }], locksLibrary: true)
        let task = try await room.send("Work")
        _ = try #require(try await room.coordinator.card(for: task.id))
        await room.coordinator.shutdown()
        let next = try openLibrary(room.coordinator.paths)
        let replies = try await next.store.allMessages(roomID: room.room.id).filter {
            $0.taskID == task.id && $0.sender == .agent(room.agents[0].id)
        }
        #expect(replies.map(\.body) == ["First and last"])
        #expect(replies.first?.complete == true)
        #expect(try await next.store.task(task.id)?.state == .failed)
        #expect(room.text("a.txt") == nil)
        await next.shutdown()
    }

    @Test func failedReaderOpenStillDisablesAndLocksTheOldWriter() async throws {
        let paths = AppPaths(root: temporaryDirectory().appendingPathComponent("library"))
        func retire() async throws -> Store {
            let first = try openLibrary(paths)
            let retained = first.store
            try await retained.setSetting("handoff", "before")
            await #expect(throws: ShadowError.self) {
                try await retained.retireWriter { _ in throw ShadowError.storage("Cannot open a reader.") }
            }
            return retained
        }
        func check() async throws {
            let retained = try await retire()
            await #expect(throws: ShadowError.self) {
                try await retained.setSetting("handoff", "late")
            }
            withExtendedLifetime(retained) {
                _ = #expect(throws: ShadowError.self) { _ = try openLibrary(paths) }
            }
        }
        try await check()
        let next = try openLibrary(paths)
        #expect(try await next.store.setting("handoff") == "before")
        await next.shutdown()
    }

    private func openLibrary(_ paths: AppPaths) throws -> Coordinator {
        try Coordinator(paths: paths, secrets: MemorySecretStore(), home: paths.root, llamaServer: nil, adapters: [:], locksLibrary: true)
    }
}
