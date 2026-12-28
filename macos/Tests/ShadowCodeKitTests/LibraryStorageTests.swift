import Foundation
import Synchronization
import Testing
@testable import ShadowCodeKit

/// The library keeps the version older builds accept, opens on a full disk, and looks requests up by index.
@Suite struct LibraryStorageTests {
    let folder = temporaryDirectory()
    var url: URL { folder.appendingPathComponent("db.sqlite") }

    /// A room with one running task, ready for requests.
    func seed(_ store: Store) async throws -> (Room, TaskRecord) {
        let workspace = Workspace(name: "W", rootPath: folder.path)
        let agent = AgentRecord(kind: .hermes, name: "Hermes", executablePath: "/bin/true", modelID: nil, state: .connected,
                                lastCheckAt: nil, lastCheckSummary: "")
        try await store.insert(workspace)
        try await store.save(agent)
        let room = Room(workspaceID: workspace.id, title: "R", agentIDs: [agent.id])
        try await store.save(room)
        let task = TaskRecord(workspaceID: workspace.id, roomID: room.id, ownerAgentID: agent.id, correlationID: "c", objective: "x")
        try await store.createTask(task, message: nil)
        try await store.transition(task.id, to: .running, reason: "go", dispatch: true)
        return (room, task)
    }

    func request(_ id: String, _ task: TaskRecord, title: String = "write", detail: String = "") -> ApprovalRequest {
        ApprovalRequest(id: id, taskID: task.id, agentID: task.ownerAgentID, roomID: task.roomID, kind: .edit, title: title, detail: detail,
                        diffs: [FileDiff(path: "a.txt", oldText: nil, newText: "x", insideWorkspace: true)],
                        options: [ApprovalOption(id: "allow", kind: "allow_once", name: "Allow")], state: .pending, createdAt: .now)
    }

    @Test func requestLookupsUseAnIndexWithoutANewLibraryVersion() async throws {
        let store = try Store(url: url)
        #expect(try await store.schemaVersion() == 8)
        let db = try SQLiteConnection(path: url.path)
        func plan(_ sql: String) throws -> String {
            try db.query("EXPLAIN QUERY PLAN " + sql).compactMap { $0.string("detail") }.joined(separator: "; ")
        }
        #expect(try plan("SELECT rowid AS seq, * FROM approvals WHERE task_id = 'a'").contains("USING INDEX approvals_by_task"))
        #expect(try plan("SELECT rowid AS seq, * FROM approvals WHERE state = 'pending'").contains("USING INDEX approvals_by_state"))
        #expect(try plan("SELECT rowid AS seq, * FROM approvals WHERE room_id = 'r' AND state = 'pending'").contains("USING INDEX"))
        #expect(!(try plan("UPDATE approvals SET state = 'expired' WHERE task_id = 'a' AND state = 'pending'").contains("SCAN")))
    }

    @Test func aFullLibraryStillOpensWithoutTheAdditions() async throws {
        let first = try Store(url: url)
        let (_, task) = try await seed(first)
        try await first.openApproval(request("a", task))
        // An older library: none of the later additions, and no free page to add one.
        let old = try SQLiteConnection(path: url.path)
        for name in ["approvals_by_task", "approvals_by_state", "transitions_by_task"] { try old.execute("DROP INDEX \(name)") }
        try old.execute("DROP TABLE completed_approvals")
        try old.execute("VACUUM")

        let full = try Store(url: url) { db in
            let pages = try #require(try db.query("PRAGMA page_count").first?.int("page_count"))
            try db.execute("PRAGMA max_page_count = \(pages)")
        }
        #expect(try await full.approvals(pendingOnly: true).map(\.id) == ["a"])
        #expect(try await full.completedApprovals(taskID: task.id).isEmpty)
        await #expect(throws: ShadowError.self) { try await full.recordCompletedApprovals(["a"]) }
        #expect(try old.query("SELECT 1 FROM sqlite_master WHERE name IN ('approvals_by_task','completed_approvals')").isEmpty)

        // With room again, the next launch adds them.
        let later = try Store(url: url)
        #expect(try await later.schemaVersion() == 8)
        #expect(try old.query("SELECT 1 FROM sqlite_master WHERE name IN ('approvals_by_task','approvals_by_state','completed_approvals')").count == 3)
    }

    @Test func onlyAnApprovedRequestCanBeRecordedAsCompleted() async throws {
        let store = try Store(url: url)
        let (room, task) = try await seed(store)
        try await store.openApproval(request("yes", task))
        try await store.decide(approvalID: "yes", optionID: "allow", approved: true)
        #expect(try await store.completedApprovals(taskID: task.id).isEmpty, "Approval alone is not completion")
        try await store.openApproval(request("no", task))
        try await store.decide(approvalID: "no", optionID: "deny", approved: false)
        try await store.openApproval(request("open", task))
        try await store.recordCompletedApprovals(["yes", "no", "open", "missing"])
        try await store.recordCompletedApprovals(["yes"])
        #expect(try await store.completedApprovals(taskID: task.id) == ["yes"])
        #expect(try await Store(url: url).completedApprovals(taskID: task.id) == ["yes"])
        try await store.deleteRoom(room.id)
        #expect(try SQLiteConnection(path: url.path).query("SELECT 1 FROM completed_approvals").isEmpty)
    }

    /// Every text column of every table, so a value can't hide in one the test forgot.
    func columns(holding marker: String) throws -> [String] {
        let db = try SQLiteConnection(path: url.path)
        var found: [String] = []
        for table in try db.query("SELECT name FROM sqlite_master WHERE type = 'table'").compactMap({ $0.string("name") }) {
            for column in try db.query("PRAGMA table_info(\(table))").compactMap({ $0.string("name") })
            where try !db.query("SELECT 1 FROM \(table) WHERE instr(CAST(\(column) AS TEXT), ?) > 0", [marker]).isEmpty { found.append("\(table).\(column)") }
        }
        return found
    }

    // MARK: SC-071

    @Test func aCredentialInARequestTitleIsNotStored() async throws {
        let store = try Store(url: url)
        let (_, task) = try await seed(store)
        let value = "fixture-value-not-real"
        for (id, approved) in [("a", true), ("b", false)] {
            try await store.openApproval(request(id, task, title: "Run DEMO_TOKEN=\(value) make", detail: "$ DEMO_TOKEN=\(value) make"))
            let decided = try await store.decide(approvalID: id, optionID: "allow", approved: approved)
            #expect(decided.title == "Run DEMO_TOKEN=[redacted] make")
        }
        try await store.openApproval(request("c", task, title: "Run DEMO_TOKEN=\(value) make"))
        _ = try await store.expireApproval("c")
        #expect(try columns(holding: value) == [])
        #expect(try await store.transitions(taskID: task.id).contains { $0.reason == "Asked to: Run DEMO_TOKEN=[redacted] make" })
    }

    /// Titles stored before SC-071 are still in the library as they were.
    @Test func anOlderRequestTitleIsRedactedWhenItIsRead() async throws {
        let store = try Store(url: url)
        let (_, task) = try await seed(store)
        try await store.openApproval(request("a", task, title: "Run make"))
        try SQLiteConnection(path: url.path).run("UPDATE approvals SET title = ? WHERE id = 'a'", ["Run DEMO_TOKEN=fixture-value-not-real make"])
        #expect(try await store.approvals().map(\.title) == ["Run DEMO_TOKEN=[redacted] make"])
        #expect(try await store.decide(approvalID: "a", optionID: "allow", approved: true).title == "Run DEMO_TOKEN=[redacted] make")
    }

    @Test func redactingTwiceChangesNothing() {
        for text in ["DEMO_TOKEN=fixture-value-not-real make", "{\"api_key\": \"fixture-value-not-real\"}", "PASSWORD: fixture-value-not-real"] {
            let once = Redactor.redact(text)
            #expect(once.contains("[redacted]") && Redactor.redact(once) == once)
        }
        #expect(!Redactor.redact("DEMO_TOKEN=[redacted]fixture-value-not-real").contains("fixture-value"))
    }

    // MARK: SC-021

    @Test(arguments: ["purge", "room", "project"]) func deletingARoomRemovesItsActivityButKeepsSavedCopies(route: String) async throws {
        let store = try Store(url: url)
        let (room, task) = try await seed(store)
        var other = Room(workspaceID: room.workspaceID, title: "Other", agentIDs: room.agentIDs)
        if route == "project" {
            let elsewhere = Workspace(name: "W2", rootPath: folder.path)
            try await store.insert(elsewhere)
            other.workspaceID = elsewhere.id
        }
        try await store.save(other)
        let marker = "marker-excerpt-7731"
        try await store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .user, correlationID: "c", body: marker))
        try await store.log("task", "Hermes started: \(marker)", workspaceID: room.workspaceID, roomID: room.id, taskID: task.id)
        try await store.log("recovery", "A late save needs attention.", workspaceID: room.workspaceID, roomID: room.id)
        try await store.log("task", "Other room", workspaceID: other.workspaceID, roomID: other.id)
        try await store.log("agent", "No room")
        let original = folder.appendingPathComponent("notes.txt")
        let copy = folder.appendingPathComponent(".notes.txt.shadowcode-saved")
        for file in [original, copy] { try Data("text\n".utf8).write(to: file) }
        let saved = try await store.recordRecovery(copy, original: original, roomID: room.id)

        switch route {
        case "purge":
            try await store.markDeleted(room.id)
            #expect(try await store.activity().contains { $0.text.contains(marker) }, "Undo must bring the whole room back")
            #expect(try await store.purgeDeletedRooms(before: .now) == [room.id])
        case "room": try await store.deleteRoom(room.id)
        default: try await store.deleteWorkspace(room.workspaceID)
        }
        #expect(try columns(holding: marker) == [])
        #expect(Set(try await store.activity().map(\.kind)) == ["recovery", "saved copy", "task", "agent"])
        #expect(try await store.activity().count == 4)
        if route != "project" {
            let found = try await store.recoveryURL(saved)
            #expect(found.lastPathComponent == copy.lastPathComponent, "The kept entry must still lead to the file")
        }
    }

    @Test func activityLeftByEarlierDeletionsIsRemovedOnce() async throws {
        let store = try Store(url: url)
        let (room, _) = try await seed(store)
        try await store.log("task", "kept", roomID: room.id)
        try await store.log("task", "left behind", roomID: "gone")
        try await store.log("saved copy", "still useful", roomID: "gone")
        try await store.log("agent", "no room")
        // A library last used by a build that had no such step.
        try await store.setSetting("activity.orphans_removed", nil)
        #expect(try await Store(url: url).activity().map(\.text) == ["no room", "still useful", "kept"])
    }

    @Test func deletingAProjectRemovesItsConflictRecords() async throws {
        let store = try Store(url: url)
        let (room, _) = try await seed(store)
        let db = try SQLiteConnection(path: url.path)
        for (id, roomID) in [("mine", room.id), ("other", "elsewhere")] {
            try db.run("""
                INSERT INTO conflict_resolutions(id, conflict_id, room_id, path, first_agent, second_agent, choice, before_text, after_text,
                  approval_ids, state, resolved_at) VALUES(?,?,?,'a','x','y','first','b','c','[]','applied',0)
                """, [id, id, roomID])
        }
        try await store.deleteWorkspace(room.workspaceID)
        #expect(try db.query("SELECT id FROM conflict_resolutions").compactMap { $0.string("id") } == ["other"])
    }

    // MARK: SC-059

    @Test func messageSearchIgnoresCaseInEveryAlphabet() async throws {
        let store = try Store(url: url)
        let (room, _) = try await seed(store)
        func add(_ body: String) async throws {
            try await store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .user, correlationID: "c", body: body))
        }
        try await add("ÜBERSICHT der Änderungen")
        try await add("Привет, МИР. Ελλάδα 100%_x")
        for query in ["ÜBERSICHT", "übersicht", "änderungen", "Der ä", "u\u{308}bersicht"] {
            #expect(try await store.searchMessages(query).map(\.body) == ["ÜBERSICHT der Änderungen"], "\(query)")
        }
        for query in ["привет", "мир", "ΕΛΛΆΔΑ", "ελλάδα 100%_X"] { #expect(try await store.searchMessages(query).count == 1, "\(query)") }
        for query in ["ubersicht", "é%", "übersicht_", "100%_y"] { #expect(try await store.searchMessages(query).isEmpty, "\(query)") }
        #expect(try await store.searchMessages("DER").count == 1)
    }

    // MARK: SRE-C8

    /// One project's drive answers after two seconds. Meanwhile everything else is still saved, and a folder that is
    /// already known by its path isn't looked for on any drive.
    @Test func savesDoNotWaitForASlowProjectDrive() async throws {
        let home = temporaryDirectory(), slow = home.appendingPathComponent("slow"), new = home.appendingPathComponent("new")
        for folder in [slow, new] { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }
        let c = try Coordinator(paths: AppPaths(root: home.appendingPathComponent("data")), secrets: MemorySecretStore(), home: home, llamaServer: nil, adapters: [:])
        let first = try await c.addWorkspace(name: "Slow", folder: slow)
        let started = AsyncStream<Void>.makeStream()
        async let added = c.addWorkspace(name: "New", folder: new) { project, folder in
            started.continuation.yield()
            Thread.sleep(forTimeInterval: 2)
            return project.isAt(folder)
        }
        for await _ in started.stream { break }
        let start = ContinuousClock.now
        try await c.saveMemory(MemoryRecord(workspaceID: first.id, kind: .observation, title: "Saved", body: "Body", source: "You"))
        #expect(start.duration(to: .now) < .seconds(1))
        let known = try await c.addWorkspace(name: "Slow", folder: slow) { _, _ in Issue.record("The drive was asked about a known path"); return false }
        #expect(known.id == first.id)
        #expect(try await added.id != first.id)
        #expect(try await c.workspaces().count == 2)
        await c.shutdown()
    }

    // MARK: SC-105

    @Test func messageSearchFindsAlphabetsOutsideTheFirstPlane() async throws {
        let store = try Store(url: url)
        let (room, _) = try await seed(store)
        for body in ["\u{1E900}\u{1E901} Adlam", "Vérifié 👩‍💻"] {
            try await store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .user, correlationID: "c", body: body))
        }
        #expect(try await store.searchMessages("\u{1E922}\u{1E923}").count == 1)
        #expect(try await store.searchMessages("VÉRIFIÉ 👩‍💻").count == 1)
    }

    /// These alphabets join letters into one sign, and a word goes on without a space.
    @Test(arguments: [("ရန်ကုန်မြို့", "ရန်ကုန်"), ("ಫೈಲ್ಗಳು", "ಫೈಲ್")])
    func messageSearchFindsTheStartOfAJoinedWord(body: String, word: String) async throws {
        let store = try Store(url: url)
        let (room, _) = try await seed(store)
        try await store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .user, correlationID: "c", body: body))
        #expect(try await store.searchMessages(word).count == 1)
    }

    /// A word that is in no message makes the search read every one. The limit is what Swift's own
    /// comparison takes for the same texts at that moment, so a busy Mac slows both sides.
    @Test(arguments: [("Le système naïf vérifie chaque fichier avant de démarrer. ", "introuvablé"),
                      ("Система проверяет каждый файл перед запуском. ", "небывалое"),
                      ("システムは起動前に各ファイルを確認します。", "見つからない")])
    func messageSearchIsFastInEveryAlphabet(sentence: String, word: String) async throws {
        let store = try Store(url: url)
        let (room, _) = try await seed(store)
        let body = String(String(repeating: sentence, count: 1_000 / sentence.count + 1).prefix(1_000))
        for index in 0..<1_000 {
            try await store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .user,
                                           correlationID: "c", body: body + "\(index)"))
        }
        var search: [Duration] = [], comparison: [Duration] = []
        for _ in 0..<3 {
            let start = ContinuousClock.now
            let found = try await store.searchMessages(word).count
            let middle = ContinuousClock.now
            let expected = (0..<1_000).filter { (body + "\($0)").range(of: word, options: .caseInsensitive) != nil }.count
            search.append(start.duration(to: middle))
            comparison.append(middle.duration(to: .now))
            #expect(found == 0 && expected == 0)
        }
        print("SEARCH \(word): \(search.min()!) against \(comparison.min()!)")
        #expect(search.min()! * 2 < comparison.min()!)
    }

    // MARK: SC-106

    @Test func aChecksumDoesNotKeepTheFileInMemory() async throws {
        let file = folder.appendingPathComponent("large")
        #expect(FileManager.default.createFile(atPath: file.path, contents: Data("start".utf8)))
        let handle = try FileHandle(forWritingTo: file)
        try handle.truncate(atOffset: 512 << 20) // sparse: takes no space on the disk
        try handle.close()
        let peak = Mutex(UInt64(0)), before = UInt64(SystemMemory.ownFootprint)
        let hash = try await Task.detached {
            try FileHash.sha256(file) { _ in peak.withLock { $0 = max($0, UInt64(SystemMemory.ownFootprint)) } }
        }.value
        let grown = (Int64(peak.withLock { $0 }) - Int64(before)) >> 20
        print("CHECKSUM memory: \(grown) MB more for a 512 MB file")
        #expect(hash == "dbe8198098ee5e824098c3adcdad994a938d2a473589899591d490fb7edfc28a")
        #expect(grown < 128)
    }

    // MARK: SC-069

    @Test func theStorageTotalCountsEveryFolder() throws {
        let home = folder.appendingPathComponent("home"), paths = AppPaths(root: home.appendingPathComponent("data"))
        try paths.prepare()
        let files = [paths.database, paths.models.appendingPathComponent("m.gguf"), paths.agents.appendingPathComponent("a/x"),
                     paths.logs.appendingPathComponent("l.log"), paths.root.appendingPathComponent("Avatars/p.png"),
                     paths.runtimes.appendingPathComponent("grok/bin"), paths.documents.appendingPathComponent("r/d.pdf"),
                     URL(fileURLWithPath: paths.database.path + ".damaged-1"), URL(fileURLWithPath: paths.database.path + ".backup-v7-1"),
                     paths.root.appendingPathComponent("Later/new.bin"), GrokBotAdapter.dropRoot(home: home).appendingPathComponent("t/result.md")]
        var expected: Int64 = 0
        for file in files {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(repeating: 1, count: 100_000).write(to: file)
            expected += Int64(try file.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize ?? 0)
        }
        let report = StorageReport.measure(paths, home: home)
        #expect(report.total == expected)
        #expect(report.items.allSatisfy { $0.bytes > 0 } && Set(report.items.map(\.name)).count == report.items.count)
    }

    // MARK: SC-018

    /// A library as version 7 left it, with one room.
    func olderLibrary() async throws -> Room {
        let store = try Store(url: url)
        let (room, _) = try await seed(store)
        let db = try SQLiteConnection(path: url.path)
        try db.execute("DROP TABLE conflict_resolutions; PRAGMA user_version = 7")
        return room
    }

    func leftovers() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.contains(".partial-") }
    }

    @Test func aCopyIsMadeBeforeTheFormatChangesAndCanBeRestored() async throws {
        let room = try await olderLibrary()
        #expect(Store.backups(of: url).isEmpty)
        do {
            let store = try Store(url: url)
            #expect(try await store.schemaVersion() == 8)
        }
        let backup = try #require(Store.backups(of: url).first)
        #expect(Store.backups(of: url).count == 1 && backup.schema == 7)
        #expect(abs(backup.madeAt.timeIntervalSinceNow) < 60)
        #expect(try FileManager.default.attributesOfItem(atPath: backup.url.path)[.posixPermissions] as? Int == 0o600)
        let kept = try Data(contentsOf: backup.url)

        // An ordinary launch makes no copy.
        do { _ = try Store(url: url) }
        #expect(Store.backups(of: url) == [backup])

        for suffix in ["-wal", "-shm"] { try? FileManager.default.removeItem(atPath: url.path + suffix) }
        let junk = Data(repeating: 0x41, count: 40_000)
        try junk.write(to: url)
        #expect(throws: ShadowError.self) { try Store(url: url) }
        let damaged = try Store.restoreBackup(backup, to: url)
        #expect(try Data(contentsOf: damaged) == junk, "The unreadable library is kept")
        #expect(try Data(contentsOf: backup.url) == kept, "So is the copy")
        let restored = try Store(url: url)
        #expect(try await restored.rooms().map(\.id) == [room.id])
        #expect(try await restored.schemaVersion() == 8)
        #expect(try leftovers() == [])
    }

    /// SC-092: only a library that a start still refuses as damaged is moved or replaced.
    @Test func onlyALibraryThatIsStillDamagedIsRepaired() async throws {
        _ = try await olderLibrary()
        do { _ = try Store(url: url) }
        let backup = try #require(Store.backups(of: url).first)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasSuffix("-wal") && !$0.hasSuffix("-shm") }
        #expect(throws: ShadowError.self) { try Store.restoreBackup(backup, to: url) }
        #expect(throws: ShadowError.self) { try Store.quarantineDatabase(at: url) }
        let after = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasSuffix("-wal") && !$0.hasSuffix("-shm") }
        #expect(Set(after) == Set(names), "nothing was moved, copied or left behind")
        #expect(Store.isUsable(backup))
        // Its pages are in order, but a start that finds it damaged offers the repair. So the repair goes on.
        try Store.checkStillDamaged(url) { _ in throw ShadowError.databaseDamaged("made up") }
        // Another reason, such as a full disk or a newer format, is no reason to move it.
        #expect(throws: ShadowError.self) { try Store.checkStillDamaged(url) { _ in throw ShadowError.storage("made up") } }
        do {
            let db = try SQLiteConnection(path: url.path)
            try db.execute("PRAGMA user_version = 1000000")
        }
        #expect { try Store.quarantineDatabase(at: url) } throws: { $0.localizedDescription.contains("newer ShadowCode") }
    }

    @Test func aDamagedCopyIsNeverRestored() async throws {
        _ = try await olderLibrary()
        do { _ = try Store(url: url) }
        let backup = try #require(Store.backups(of: url).first)
        try Data(repeating: 0x41, count: 40_000).write(to: backup.url)
        let library = try Data(contentsOf: url)
        #expect(throws: ShadowError.self) { try Store.restoreBackup(backup, to: url) }
        #expect(try Data(contentsOf: url) == library)
        #expect(try leftovers() == [])
    }

    @Test func aFullDiskNeverBlocksTheLaunch() async throws {
        let room = try await olderLibrary()
        let store = try Store(url: url, freeSpace: { _ in 1_000 }) { _ in }
        #expect(try await store.rooms().map(\.id) == [room.id])
        #expect(try await store.schemaVersion() == 8)
        #expect(try Store.backups(of: url).isEmpty && leftovers().isEmpty)
    }

    @Test func onlyThreeCopiesAreKeptAndAFailedOneRemovesNothing() async throws {
        _ = try await olderLibrary()
        let db = try SQLiteConnection(path: url.path)
        var made: [URL] = []
        for _ in 0..<4 {
            made.append(try Store.backUp(db, at: url))
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(Store.backups(of: url).map(\.url.lastPathComponent) == made.dropFirst().reversed().map(\.lastPathComponent))
        let before = Store.backups(of: url)
        let abandoned = url.path + ".partial-" + UUID().uuidString
        try db.copy(to: abandoned, onCreate: Store.markPartial)
        #expect(FileManager.default.fileExists(atPath: abandoned))
        #expect(throws: ShadowError.self) { try Store.backUp(db, at: url, freeSpace: { _ in 0 }) }
        #expect(Store.backups(of: url) == before)
        #expect(try leftovers() == [])
    }

    @Test func backupNeverSweepsUnownedSiblings() async throws {
        _ = try await olderLibrary()
        let db = try SQLiteConnection(path: url.path)
        let manager = FileManager.default
        let sentinel = Data("keep".utf8)
        for suffix in [".partial-notes", ".partial-" + UUID().uuidString, ".backup-v7-20000101-000000-000"] {
            let directory = URL(fileURLWithPath: url.path + suffix)
            try manager.createDirectory(at: directory, withIntermediateDirectories: false)
            let child = directory.appendingPathComponent("notes")
            try sentinel.write(to: child)
            _ = try Store.backUp(db, at: url)
            #expect(try Data(contentsOf: child) == sentinel)
            try await Task.sleep(for: .milliseconds(5))
        }
        for suffix in [".partial-1", ".partial-" + UUID().uuidString] {
            let unmarked = URL(fileURLWithPath: url.path + suffix)
            try sentinel.write(to: unmarked)
            #expect(throws: ShadowError.self) { try Store.backUp(db, at: url, freeSpace: { _ in 0 }) }
            #expect(try Data(contentsOf: unmarked) == sentinel)
        }
    }

    @Test func partialRollbackIdentifiesTheRemainingFiles() throws {
        let damaged = folder.appendingPathComponent("damaged-K1")
        let copy = folder.appendingPathComponent("candidate")
        let wal = URL(fileURLWithPath: damaged.path + "-wal")
        try Data("db".utf8).write(to: damaged)
        try Data("wal".utf8).write(to: wal)
        do {
            try Store.publishRestoredCopy(copy, at: url, damaged: damaged) { source, destination in
                if source == copy || source == wal { throw CocoaError(.fileWriteUnknown) }
                try FileManager.default.moveItem(at: source, to: destination)
            }
            Issue.record("Expected an incomplete rollback")
        } catch ShadowError.storage(let message) {
            #expect(message.contains(damaged.lastPathComponent))
        }
        #expect(try Data(contentsOf: url) == Data("db".utf8))
        #expect(try Data(contentsOf: wal) == Data("wal".utf8))
    }

    /// Launches that keep failing must not push out the copies that matter.
    @Test func aFormatChangeThatFailsLeavesNoCopy() async throws {
        _ = try await olderLibrary()
        let db = try SQLiteConnection(path: url.path)
        for _ in 0..<Store.backupsKept {
            _ = try Store.backUp(db, at: url)
            try await Task.sleep(for: .milliseconds(5))
        }
        let earlier = Store.backups(of: url)
        #expect(earlier.count == Store.backupsKept)
        try db.execute("CREATE TABLE conflict_resolutions(x)") // The step from 7 to 8 now fails.
        for _ in 0..<4 { #expect(throws: ShadowError.self) { try Store(url: url) } }
        #expect(Store.backups(of: url) == earlier)
        #expect(try db.userVersion() == 7)
    }
}
