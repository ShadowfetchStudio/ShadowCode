import Foundation
import Synchronization

/// Each Store serializes access to one connection. Only the primary Store
/// writes. It commits state before any side effect. Display reads can use
/// an independent, read-only WAL snapshot without blocking admission.
public actor Store {
    // One writer, multiple snapshot readers. Appends have increasing SQLite rowids.
    // Publish in-place changes after writing, and bound the journal even if no room is open.
    private final class Changes: Sendable {
        struct State: Sendable {
            var generation = 0
            var ids: [String] = []
        }
        let state = Mutex(State())
        func mark(_ id: String? = nil) {
            state.withLock { value in
                if let id, value.ids.count < 128 { value.ids.append(id) }
                else { value.generation &+= 1; value.ids = [] }
            }
        }
    }
    private nonisolated let changes: Changes
    private var history: (room: String, generation: Int, offset: Int, last: Int, rows: [Message])?
    private var historyDataVersion: Int?
    private(set) var decodedHistoryRows = 0

    // Reuse one short global snapshot during a burst of paused submissions.
    // Only commitTurn can extend it. Other task changes force a fresh read.
    private struct TaskSnapshot {
        let base: [TaskRecord]
        let dataVersion: Int
        var changes: Int64
        var addedIDs: [String] = []

        func matches(_ added: [TaskRecord]) -> Bool {
            guard added.count == addedIDs.count else { return false }
            // The newest submission comes first, with descending rowid
            // breaking timestamp ties. An older insert needs a full sort.
            var newest = base.first?.createdAt ?? .distantPast
            for (task, id) in zip(added.reversed(), addedIDs) {
                guard task.id == id, task.state == .paused, task.createdAt >= newest else { return false }
                newest = task.createdAt
            }
            return true
        }
    }
    private var taskSnapshot: TaskSnapshot?
    private enum UndoState {
        case closing
        case available(until: ContinuousClock.Instant)
    }
    private var undoStates: [String: UndoState] = [:]
    private(set) var db: SQLiteConnection
    public nonisolated let url: URL

    /// Additive migrations. Never edit a shipped step; append a new one.
    static let migrations: [String] = [
        // 1: first vertical slice
        """
        CREATE TABLE workspaces (
            id TEXT PRIMARY KEY, name TEXT NOT NULL, root_path TEXT NOT NULL, created_at REAL NOT NULL);
        CREATE TABLE agents (
            id TEXT PRIMARY KEY, kind TEXT NOT NULL, name TEXT NOT NULL, executable_path TEXT NOT NULL,
            model_id TEXT, state TEXT NOT NULL, last_check_at REAL, last_check_summary TEXT NOT NULL DEFAULT '',
            created_at REAL NOT NULL);
        CREATE TABLE rooms (
            id TEXT PRIMARY KEY, workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
            title TEXT NOT NULL, paused INTEGER NOT NULL DEFAULT 0, created_at REAL NOT NULL);
        CREATE TABLE room_agents (
            room_id TEXT NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
            agent_id TEXT NOT NULL REFERENCES agents(id) ON DELETE CASCADE,
            position INTEGER NOT NULL, PRIMARY KEY (room_id, agent_id));
        CREATE TABLE messages (
            id TEXT PRIMARY KEY, workspace_id TEXT NOT NULL, room_id TEXT NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
            sender TEXT NOT NULL, recipient TEXT NOT NULL, correlation_id TEXT NOT NULL, created_at REAL NOT NULL,
            content_type TEXT NOT NULL, body TEXT NOT NULL, artifact_links TEXT NOT NULL DEFAULT '[]',
            task_id TEXT, complete INTEGER NOT NULL DEFAULT 1);
        CREATE INDEX messages_room ON messages(room_id, created_at);
        CREATE TABLE tasks (
            id TEXT PRIMARY KEY, workspace_id TEXT NOT NULL, room_id TEXT NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
            owner_agent_id TEXT NOT NULL, correlation_id TEXT NOT NULL, objective TEXT NOT NULL,
            constraints TEXT NOT NULL, expected_output TEXT NOT NULL, dependencies TEXT NOT NULL,
            budget TEXT NOT NULL, completion_condition TEXT NOT NULL, state TEXT NOT NULL,
            created_at REAL NOT NULL, updated_at REAL NOT NULL, dispatched_at REAL, finished_at REAL,
            turns_used INTEGER NOT NULL DEFAULT 0, tokens_used INTEGER NOT NULL DEFAULT 0,
            result_summary TEXT, failure_reason TEXT);
        CREATE INDEX tasks_room ON tasks(room_id, created_at);
        CREATE INDEX tasks_state ON tasks(state);
        CREATE TABLE task_transitions (
            id INTEGER PRIMARY KEY AUTOINCREMENT, task_id TEXT NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
            from_state TEXT, to_state TEXT NOT NULL, at REAL NOT NULL, reason TEXT NOT NULL);
        CREATE TABLE approvals (
            id TEXT PRIMARY KEY, task_id TEXT NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
            agent_id TEXT NOT NULL, room_id TEXT NOT NULL, kind TEXT NOT NULL, title TEXT NOT NULL,
            detail TEXT NOT NULL, diffs TEXT NOT NULL, options TEXT NOT NULL, state TEXT NOT NULL,
            created_at REAL NOT NULL, decided_at REAL, decision TEXT);
        CREATE TABLE memory_records (
            id TEXT PRIMARY KEY, workspace_id TEXT NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
            scope TEXT NOT NULL, agent_id TEXT, kind TEXT NOT NULL, title TEXT NOT NULL, body TEXT NOT NULL,
            source TEXT NOT NULL, confidence TEXT NOT NULL, review_state TEXT NOT NULL,
            created_at REAL NOT NULL, updated_at REAL NOT NULL, expires_at REAL);
        CREATE TABLE activity (
            id INTEGER PRIMARY KEY AUTOINCREMENT, workspace_id TEXT, room_id TEXT, task_id TEXT, agent_id TEXT,
            kind TEXT NOT NULL, text TEXT NOT NULL, at REAL NOT NULL);
        CREATE TABLE local_models (
            id TEXT PRIMARY KEY, name TEXT NOT NULL, file_name TEXT NOT NULL, size_bytes INTEGER NOT NULL,
            sha256 TEXT NOT NULL, license TEXT NOT NULL, source_url TEXT NOT NULL, context_length INTEGER NOT NULL,
            installed_at REAL NOT NULL);
        CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
        """,
        // 2: removed agents stay as tombstones so history keeps their name and picture
        """
        ALTER TABLE agents ADD COLUMN removed_at REAL;
        ALTER TABLE agents ADD COLUMN avatar_ref TEXT;
        """,
        // 3: room lifecycle (purpose, instructions, limits, pin, archive, undoable delete),
        //    templates and per-room drafts
        """
        ALTER TABLE rooms ADD COLUMN objective TEXT NOT NULL DEFAULT '';
        ALTER TABLE rooms ADD COLUMN instructions TEXT NOT NULL DEFAULT '';
        ALTER TABLE rooms ADD COLUMN budget TEXT;
        ALTER TABLE rooms ADD COLUMN pin_order INTEGER;
        ALTER TABLE rooms ADD COLUMN archived_at REAL;
        ALTER TABLE rooms ADD COLUMN deleted_at REAL;
        ALTER TABLE rooms ADD COLUMN last_activity_at REAL;
        ALTER TABLE rooms ADD COLUMN revision INTEGER NOT NULL DEFAULT 0;
        UPDATE rooms SET last_activity_at = COALESCE((SELECT MAX(created_at) FROM messages WHERE room_id = rooms.id), created_at);
        CREATE TABLE room_templates (
            id TEXT PRIMARY KEY, name TEXT NOT NULL, objective TEXT NOT NULL, instructions TEXT NOT NULL, budget TEXT,
            created_at REAL NOT NULL);
        CREATE TABLE drafts (
            room_id TEXT PRIMARY KEY REFERENCES rooms(id) ON DELETE CASCADE, body TEXT NOT NULL,
            mentions TEXT NOT NULL DEFAULT '[]', updated_at REAL NOT NULL);
        """,
        // 4: conversation revisions and branches, pinned messages, structured mentions,
        //    tool calls as agents report them
        """
        ALTER TABLE messages ADD COLUMN branch_id TEXT NOT NULL DEFAULT 'main';
        ALTER TABLE messages ADD COLUMN revision_of TEXT;
        ALTER TABLE messages ADD COLUMN pinned_at REAL;
        ALTER TABLE messages ADD COLUMN mentions TEXT NOT NULL DEFAULT '[]';
        CREATE INDEX messages_revision ON messages(revision_of);
        ALTER TABLE tasks ADD COLUMN branch_id TEXT NOT NULL DEFAULT 'main';
        ALTER TABLE tasks ADD COLUMN revision_of TEXT;
        ALTER TABLE rooms ADD COLUMN active_branch_id TEXT NOT NULL DEFAULT 'main';
        CREATE TABLE branches (
            id TEXT PRIMARY KEY, room_id TEXT NOT NULL REFERENCES rooms(id) ON DELETE CASCADE, parent_id TEXT NOT NULL,
            fork_after_message_id TEXT, created_at REAL NOT NULL, reason TEXT NOT NULL);
        CREATE TABLE tool_calls (
            id INTEGER PRIMARY KEY AUTOINCREMENT, task_id TEXT NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
            room_id TEXT NOT NULL, call_id TEXT NOT NULL, title TEXT NOT NULL, kind TEXT NOT NULL, status TEXT NOT NULL,
            started_at REAL NOT NULL, updated_at REAL NOT NULL, UNIQUE(task_id, call_id));
        CREATE INDEX tool_calls_room ON tool_calls(room_id);
        """,
        // 5: agent profiles, approval expiry, model benchmarks
        """
        ALTER TABLE agents ADD COLUMN role TEXT NOT NULL DEFAULT '';
        ALTER TABLE agents ADD COLUMN instructions TEXT NOT NULL DEFAULT '';
        ALTER TABLE agents ADD COLUMN accent TEXT;
        ALTER TABLE agents ADD COLUMN autonomy TEXT NOT NULL DEFAULT 'supervised';
        ALTER TABLE agents ADD COLUMN allow_commands INTEGER;
        ALTER TABLE approvals ADD COLUMN expires_at REAL;
        CREATE TABLE model_benchmarks (
            id INTEGER PRIMARY KEY AUTOINCREMENT, model_id TEXT NOT NULL, at REAL NOT NULL, load_seconds REAL,
            prompt_tokens INTEGER NOT NULL, prompt_tps REAL NOT NULL, generated_tokens INTEGER NOT NULL, generated_tps REAL NOT NULL,
            total_seconds REAL NOT NULL, memory_bytes INTEGER, timing_source TEXT NOT NULL, hardware TEXT NOT NULL,
            settings TEXT NOT NULL);
        """,
        // 6: activity center, inbox attention, memory provenance and versions
        """
        ALTER TABLE tasks ADD COLUMN plan TEXT NOT NULL DEFAULT '[]';
        ALTER TABLE tasks ADD COLUMN attention_cleared_at REAL;
        ALTER TABLE memory_records ADD COLUMN source_room_id TEXT;
        ALTER TABLE memory_records ADD COLUMN source_message_id TEXT;
        ALTER TABLE memory_records ADD COLUMN source_task_id TEXT;
        ALTER TABLE memory_records ADD COLUMN version INTEGER NOT NULL DEFAULT 1;
        ALTER TABLE memory_records ADD COLUMN reviewed_at REAL;
        CREATE TABLE memory_versions (
            memory_id TEXT NOT NULL REFERENCES memory_records(id) ON DELETE CASCADE, version INTEGER NOT NULL,
            title TEXT NOT NULL, body TEXT NOT NULL, kind TEXT NOT NULL, review_state TEXT NOT NULL, saved_at REAL NOT NULL,
            change TEXT NOT NULL, PRIMARY KEY (memory_id, version));
        INSERT INTO memory_versions(memory_id, version, title, body, kind, review_state, saved_at, change)
            SELECT id, 1, title, body, kind, review_state, updated_at, 'Saved before version history' FROM memory_records;
        """,
        // 7: ShadowBridge read model (T3 Code projects, threads by their T3 IDs, milestones)
        """
        CREATE TABLE bridge_projects (
            id TEXT PRIMARY KEY, title TEXT NOT NULL, workspace_root TEXT NOT NULL, archived INTEGER NOT NULL DEFAULT 0,
            last_seen_at REAL NOT NULL);
        CREATE TABLE bridge_threads (
            id TEXT PRIMARY KEY, project_id TEXT NOT NULL, data TEXT NOT NULL, phase TEXT NOT NULL,
            first_seen_at REAL NOT NULL, last_seen_at REAL NOT NULL, updated_at REAL);
        CREATE INDEX bridge_threads_project ON bridge_threads(project_id);
        CREATE TABLE bridge_events (
            milestone_id TEXT PRIMARY KEY, event_id TEXT NOT NULL, type TEXT NOT NULL, project_id TEXT, thread_id TEXT,
            occurred_at REAL NOT NULL, received_at REAL NOT NULL, data TEXT NOT NULL);
        CREATE INDEX bridge_events_thread ON bridge_events(thread_id, occurred_at);
        """,
        // 8: conflict resolution journal (written before the file, so Undo survives a relaunch)
        """
        CREATE TABLE conflict_resolutions (
            id TEXT PRIMARY KEY, conflict_id TEXT NOT NULL, room_id TEXT NOT NULL, path TEXT NOT NULL,
            first_agent TEXT NOT NULL, second_agent TEXT NOT NULL, choice TEXT NOT NULL,
            before_text TEXT NOT NULL, after_text TEXT NOT NULL, approval_ids TEXT NOT NULL,
            state TEXT NOT NULL, resolved_at REAL NOT NULL);
        CREATE INDEX conflict_resolutions_state ON conflict_resolutions(state, resolved_at);
        """,
    ]

    // A later launch can back up an intermediate format, but it cannot
    // replace the missing copy from before the first successful step.
    private static let originalBackupKey = "library.upgrade_original_backup"
    static let missingBackupKey = "library.upgrade_backup_missing"
    private var missedBackup = false

    func needsBackupWarning() throws -> Bool {
        if missedBackup { return true }
        return try setting(Self.missingBackupKey) == "1"
    }

    func acknowledgeBackupWarning() throws {
        try setSetting(Self.missingBackupKey, nil)
        missedBackup = false
    }

    public init(url: URL) throws { try self.init(url: url) { _ in } }

    /// `configure` runs on the open connection before anything is written. Tests use it to limit the library's size.
    init(url: URL, freeSpace: (URL) -> Int64 = Store.freeSpace, configure: (SQLiteConnection) throws -> Void) throws {
        self.url = url
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        try Self.checkBeforeOpening(url)
        let connection = try SQLiteConnection(path: url.path)
        // Normal checkpoints wait for a pause. The hard WAL limit still applies during a burst.
        let checkpointer = IdleCheckpointer()
        connection.onWalGrowth = { checkpointer.schedule() }
        changes = Changes()
        db = connection
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        try configure(db)
        let version = try db.userVersion()
        var backup: URL?
        if version > 0, version < Self.migrations.count {
            // Keep the library usable if there is room to migrate but not enough for a copy.
            do { backup = try Self.backUp(db, at: url, freeSpace: freeSpace, prune: false) } catch {
                missedBackup = true
                Log("store").error("library_backup_failed", error.localizedDescription)
            }
        }
        let created = backup.flatMap { try? LibraryFile.at($0) }
        var original: String?
        do {
            if version > 0, version < Self.migrations.count {
                original = try db.query("SELECT value FROM settings WHERE key = ?", [Self.originalBackupKey]).first?.string("value")
            }
            try Self.migrate(db, missedBackup: missedBackup, originalBackup: original ?? backup?.lastPathComponent)
        } catch {
            // Nothing changed, so this copy adds nothing. Repeated failures would push out older copies.
            if let backup, let created, (try? db.userVersion()) == version, Self.managed(backup, created) {
                unlink(backup.path)
            }
            if missedBackup {
                let warning = "ShadowCode couldn’t save a copy before the update. Keep any earlier backups. Quit, copy the whole data folder to another disk, then check free space and folder access before trying again."
                switch error {
                case ShadowError.storage(let reason): throw ShadowError.storage(reason + " " + warning)
                case ShadowError.unavailable(let reason, _): throw ShadowError.unavailable(reason: reason, nextStep: warning)
                default: break // Preserve damage and repair classifications.
                }
            }
            throw error
        }
        if let backup { Self.pruneBackups(at: url, keeping: backup, original: original, startingSchema: version) }
        // Additions that version 8 builds ignore. They stay outside the numbered
        // migrations, because a higher version would lock those builds out.
        try Self.addOptional(db, "completion_record_deferred", ["completed_approvals": Self.completionTable])
        try Self.addOptional(db, "draft_attachments_deferred", ["draft_attachments": Self.draftAttachmentsTable])
        // SQLite includes the integer primary key in each index.
        try Self.addOptional(db, "lookup_indexes_deferred", [
            "transitions_by_task": "CREATE INDEX IF NOT EXISTS transitions_by_task ON task_transitions(task_id)",
            "approvals_by_task": "CREATE INDEX IF NOT EXISTS approvals_by_task ON approvals(task_id)",
            "approvals_by_state": "CREATE INDEX IF NOT EXISTS approvals_by_state ON approvals(state, created_at)",
        ])
        try Self.updateRevisionIndex(db)
        try Self.removeOrphanedActivity(db)
        checkpointer.attach(self)
    }

    static let draftAttachmentsTable = """
        CREATE TABLE IF NOT EXISTS draft_attachments (
            room_id TEXT PRIMARY KEY REFERENCES rooms(id) ON DELETE CASCADE, paths TEXT NOT NULL, updated_at REAL NOT NULL)
        """

    /// Approved requests whose change was confirmed when the turn settled. Approval alone never adds a row.
    private static let completionTable = """
        CREATE TABLE IF NOT EXISTS completed_approvals (
            approval_id TEXT PRIMARY KEY REFERENCES approvals(id) ON DELETE CASCADE,
            completed_at REAL NOT NULL)
        """

    /// The library works without these. A failure, such as a full disk, is logged
    /// and tried again at the next launch, but never continues inside a transaction.
    private static func addOptional(_ db: SQLiteConnection, _ failure: StaticString, _ additions: KeyValuePairs<String, String>) throws {
        do {
            // An ordinary launch adds nothing, so it takes no write lock.
            let missing = try additions.filter { try db.query("SELECT 1 FROM sqlite_master WHERE name = ?", [$0.key]).isEmpty }
            guard !missing.isEmpty else { return }
            try db.transaction { for addition in missing { try db.execute(addition.value) } }
        } catch {
            guard !db.hasOpenTransaction else { throw error }
            Log("store").error(failure, error.localizedDescription)
        }
    }

    /// Room history goes with its room. These two kinds stay, because they lead to
    /// file copies in the project folder that are still there.
    private static let roomHistory = "room_id = ? AND kind NOT IN ('recovery', 'saved copy')"

    /// Earlier builds left a deleted room's activity behind, with excerpts of its messages. Runs once.
    private static func removeOrphanedActivity(_ db: SQLiteConnection) throws {
        do {
            guard try db.query("SELECT 1 FROM settings WHERE key = 'activity.orphans_removed'").isEmpty else { return }
            try db.transaction {
                try db.execute("""
                    DELETE FROM activity WHERE room_id IS NOT NULL AND room_id NOT IN (SELECT id FROM rooms)
                      AND kind NOT IN ('recovery', 'saved copy');
                    INSERT INTO settings(key, value) VALUES('activity.orphans_removed', '1');
                    """)
            }
        } catch {
            guard !db.hasOpenTransaction else { throw error }
            Log("store").error("activity_cleanup_deferred", error.localizedDescription)
        }
    }

    /// Call inside a transaction.
    private func removeRoom(_ id: String) throws {
        if case .closing = undoStates[id] {
            throw ShadowError.conflict("A room is still closing. Wait for Undo to appear, then try again.")
        }
        try setSetting("room.selection." + id, nil)
        guard try db.run("DELETE FROM rooms WHERE id = ?", [id]) == 1 else {
            throw ShadowError.conflict("The room could not be removed. Try again.")
        }
        try db.run("DELETE FROM conflict_resolutions WHERE room_id = ?", [id])
        try db.run("DELETE FROM activity WHERE \(Self.roomHistory)", [id])
    }

    private static func updateRevisionIndex(_ db: SQLiteConnection) throws {
        // Only edits can match a revision lookup. Indexing every NULL wrote
        // another WAL page per ordinary turn. Keep version 8 readable by older apps.
        let oldIndex = "SELECT 1 FROM sqlite_master WHERE type='index' AND tbl_name='messages' AND name='messages_revision'"
        if try !db.query(oldIndex).isEmpty {
            do {
                try db.transaction {
                    try db.execute("CREATE INDEX message_edits ON messages(revision_of) WHERE revision_of IS NOT NULL")
                    try db.execute("DROP INDEX messages_revision")
                }
            } catch {
                // This index is optional. On a failed upgrade keep the original
                // index and retry next launch, but never continue inside a transaction.
                guard !db.hasOpenTransaction else { throw error }
                Log("store").error("revision_index_deferred", error.localizedDescription)
            }
        }
    }

    /// Open only after the writer has completed migrations.
    init(reading writer: Store) throws {
        changes = writer.changes
        url = writer.url
        db = try SQLiteConnection(path: writer.url.path, readOnly: true)
    }

    /// Short reads reuse the writer's warm page cache. Probe only the first
    /// 513 index entries, even for a room with years of history.
    func needsSnapshot(historyIn roomID: String?) throws -> Bool {
        if db.hasOpenTransaction { return true }
        if let roomID {
            return try !db.query("SELECT 1 FROM messages WHERE room_id = ? LIMIT 1 OFFSET 512", [roomID]).isEmpty
        }
        return try !db.query("SELECT 1 FROM tasks LIMIT 1 OFFSET 512").isEmpty
    }

    static let checkpointDelay = Duration.milliseconds(500)
    var checkpointRunning: Bool { db.idleCheckpoint != nil }
    // Cancelled turns can resume during the next launch. Reject their writes
    // before even preparing SQL on the replacement reader.
    private var writerRetired = false

    /// A cancelled turn can retain this store after the next launch takes
    /// the library lock. Keep reads available, but end its authority to write.
    func retireWriter(openReader: @Sendable (String) throws -> SQLiteConnection = {
        try SQLiteConnection.retiredReader(path: $0)
    }) throws {
        guard !writerRetired else { return }
        try db.execute("PRAGMA query_only = ON")
        writerRetired = true
        db.onWalGrowth = nil
        if let request = db.idleCheckpoint {
            request.cancel()
            // A worker already copying pages must leave before the handoff.
            // It uses a separate connection and never waits for this actor.
            db.checkpointLock.withLock {}
            db.idleCheckpoint = nil
        }
        // Closing the last writer can checkpoint or delete its log. Acquire
        // the replacement only after draining work and disabling late writes.
        db.finishLogOnClose()
        taskSnapshot = nil
        db = try openReader(url.path)
    }

    enum CheckpointResult: Sendable {
        case done
        case busyWriting
        case blocked
    }

    /// Checkpoints when nothing has been committed for `checkpointDelay`.
    /// Returns `.blocked` when another reader pins the WAL so the checkpointer retries.
    func checkpointIfIdle() async -> CheckpointResult {
        guard !writerRetired else { return .done }
        guard !checkpointRunning else { return .busyWriting }
        guard db.walPages >= SQLiteConnection.walSoftLimit else {
            db.clearGrowthReported()
            return .done
        }
        let observed = db.lastCommit
        guard !db.hasOpenTransaction, observed.duration(to: .now) >= Self.checkpointDelay else { return .busyWriting }
        let request = SQLiteConnection.IdleCheckpoint()
        db.idleCheckpoint = request
        defer { if !writerRetired { db.idleCheckpoint = nil } }
        let result = await SQLiteConnection.checkpointIdleLog(
            path: url.path, gate: db.checkpointLock, request: request)
        guard !writerRetired else { return .done }
        // Another commit may have grown or restarted the log while the actor
        // was available. Never apply older page counts to a newer write.
        guard db.lastCommit == observed, !db.hasOpenTransaction else { return .busyWriting }
        // If the second connection was unavailable, retain the original retry path.
        guard let result else { return db.checkpoint() ? .done : .blocked }
        return db.recordCheckpoint(result) ? .done : .blocked
    }

    static func migrate(_ db: SQLiteConnection, validatingCopy: Bool = false, missedBackup: Bool = false,
                        originalBackup: String? = nil) throws {
        let current = try db.userVersion()
        guard current <= migrations.count else {
            throw ShadowError.storage("This database was made by a newer ShadowCode (schema \(current)). Update ShadowCode to open it.")
        }
        for (index, sql) in migrations.enumerated() where index + 1 > current {
            try db.transaction {
                try db.execute(sql, validatingCopy: validatingCopy)
                try db.execute("PRAGMA user_version = \(index + 1)")
                // A crash between steps must leave the original copy identifiable
                // on retry. Only compare this name with already managed siblings.
                if let originalBackup, index == current, index + 1 < migrations.count {
                    try db.run("INSERT OR IGNORE INTO settings(key, value) VALUES(?, ?)", [originalBackupKey, originalBackup])
                    guard try db.query("SELECT value FROM settings WHERE key = ?", [originalBackupKey])
                        .first?.string("value") == originalBackup else {
                        throw ShadowError.storage("Couldn’t record the original backup.")
                    }
                }
                if index + 1 == migrations.count, current > 0 {
                    try db.run("DELETE FROM settings WHERE key = ?", [originalBackupKey])
                }
                // Changing the old format without a copy must leave a durable warning.
                // If recording it fails, the old format must remain usable.
                if missedBackup, index == current {
                    try db.run("""
                        INSERT INTO settings(key, value) VALUES(?, '1')
                        ON CONFLICT(key) DO UPDATE SET value = excluded.value
                        """, [missingBackupKey])
                    guard try db.query("SELECT value FROM settings WHERE key = ?", [missingBackupKey])
                        .first?.string("value") == "1" else {
                        throw ShadowError.storage("Couldn’t record the missing backup.")
                    }
                }
            }
        }
    }

    public func schemaVersion() throws -> Int { try db.userVersion() }

    /// Moves a damaged database and its WAL/SHM sidecar files aside with a timestamped suffix
    /// (preserving all data, never deleting) so a fresh database can be opened at `url`.
    /// Refuses a library that another copy has open or that can be read again.
    @discardableResult
    public static func quarantineDatabase(at url: URL) throws -> URL {
        try quarantineDatabase(at: url, acquire: { try LibraryLock.take($0) })
    }

    static func quarantineDatabase(at url: URL, acquire: (URL) throws -> LibraryLock?) throws -> URL {
        // Another copy may have repaired and opened the library since this one failed to.
        let lock = try LibraryLock.forWriting(url.deletingLastPathComponent(), acquire: acquire)
        defer { withExtendedLifetime(lock) {} }
        let original = try checkStillDamaged(url)
        return try quarantineDatabase(at: url, inspected: original, move: FileManager.default.moveItem(at:to:))
    }

    static func quarantineDatabase(at url: URL, restoring copy: URL? = nil, inspected: [String: LibraryFile]? = nil,
                                   validated: LibraryFile? = nil, move: (URL, URL) throws -> Void) throws -> URL {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate, .withTime]
        let stamp = formatter.string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let backup = url.deletingLastPathComponent().appendingPathComponent("\(url.lastPathComponent).damaged-\(stamp)-\(UUID().uuidString.prefix(6))")
        let original = try LibraryRepair.check(url)
        guard original[""] != nil, inspected == nil || inspected == original else { throw LibraryRepair.changed }
        let held = try LibraryRepair.fingerprints(url)
        var replacement: [String: String] = [:]
        if let copy {
            guard let validated, try LibraryRepair.files(copy) == ["": validated] else { throw LibraryRepair.changed }
            replacement[""] = try validated.fingerprint(at: copy)
        }
        guard try LibraryRepair.files(url) == original, try LibraryRepair.files(backup).isEmpty else { throw LibraryRepair.changed }
        let pending = try LibraryRepair(url, damaged: backup)
        do {
            var moved: [(source: URL, backup: URL)] = []
            do {
                // Main file last, so a failed sidecar move leaves it in place.
                for suffix in LibraryRepair.suffixes {
                    let source = URL(fileURLWithPath: url.path + suffix)
                    guard try LibraryFile.at(source) == original[suffix] else { throw LibraryRepair.changed }
                    guard original[suffix] != nil else { continue }
                    let destination = URL(fileURLWithPath: backup.path + suffix)
                    try move(source, destination)
                    moved.append((source, destination))
                }
            } catch {
                for item in moved.reversed() { try? move(item.backup, item.source) }
                throw error
            }
            // No SQLite open here. A late WAL can be valid and change a row
            // despite an exact main-file match and clean integrity checks.
            if let copy {
                guard try LibraryRepair.fingerprints(backup) == held,
                      try LibraryRepair.fingerprints(copy) == replacement,
                      try LibraryRepair.files(url).isEmpty else { throw LibraryRepair.changed }
                try publishRestoredCopy(copy, at: url, damaged: backup, move: move)
            }
            guard try LibraryRepair.fingerprints(backup) == held,
                  try copy.map({ try LibraryRepair.files($0).isEmpty }) ?? true,
                  try LibraryRepair.fingerprints(url) == replacement else { throw LibraryRepair.changed }
        } catch {
            // Only a complete rollback of the exact original set can release
            // the record. Keep all remaining copies on any ambiguity.
            guard (try? LibraryRepair.files(backup).isEmpty) == true,
                  copy.map({ (try? LibraryRepair.fingerprints($0)) == replacement }) ?? true,
                  (try? LibraryRepair.fingerprints(url)) == held else {
                throw ShadowError.incompleteRepair("The repair could not verify every file. The damaged files begin with \(backup.lastPathComponent).")
            }
            try pending.finish()
            throw error
        }
        try pending.finish()
        return backup
    }

    // MARK: JSON columns

    // Empty lists and the default budget account for most JSON columns
    // in a new turn. Use the same wire format without repeated codec work.
    private static let standardBudgetJSON = json(Budget.standard)

    private static func stringList(_ values: [String]) -> String {
        values.isEmpty ? "[]" : json(values)
    }

    private static func list<T: Decodable>(_ type: T.Type, _ text: String?) -> [T] {
        text == "[]" ? [] : decode([T].self, text, default: [])
    }

    private static func json<T: Encodable>(_ value: T) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(value)).flatMap { String(data: $0, encoding: .utf8) } ?? "null"
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ text: String?, default value: T) -> T {
        guard let data = text?.data(using: .utf8) else { return value }
        return (try? JSONDecoder().decode(type, from: data)) ?? value
    }

    // MARK: Settings

    public func setting(_ key: String) throws -> String? {
        try db.query("SELECT value FROM settings WHERE key = ?", [key]).first?.string("value")
    }

    public func setSetting(_ key: String, _ value: String?) throws {
        if let value {
            try db.run("INSERT INTO settings(key, value) VALUES(?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value", [key, value])
        } else {
            try db.run("DELETE FROM settings WHERE key = ?", [key])
        }
    }

    // MARK: Workspaces

    private static func workspace(_ row: SQLRow) -> Workspace {
        Workspace(id: row.string("id") ?? "", name: row.string("name") ?? "", rootPath: row.string("root_path") ?? "",
                  createdAt: row.date("created_at") ?? .now)
    }

    public func workspaces() throws -> [Workspace] {
        try db.query("SELECT * FROM workspaces ORDER BY created_at").map(Self.workspace)
    }

    func workspace(_ id: String) throws -> Workspace? {
        try db.query("SELECT * FROM workspaces WHERE id = ?", [id]).first.map(Self.workspace)
    }

    public func insert(_ workspace: Workspace) throws {
        try db.run("INSERT INTO workspaces(id, name, root_path, created_at) VALUES(?,?,?,?)",
                   [workspace.id, workspace.name, workspace.rootPath, workspace.createdAt])
    }

    /// The project among `matching`, which already have the folder, or a new one at `path`. Of several, one with memories
    /// comes first. Nil when a project that isn't in `compared` was added meanwhile, so that two opens at the
    /// same moment share one project. Never asks the disk about a folder: every save would wait for a slow drive.
    func workspace(at path: String, name: String, matching: Set<String>, compared: Set<String>) throws -> (workspace: Workspace, added: Bool)? {
        let all = try workspaces(), known = all.filter { matching.contains($0.id) }
        if let found = try known.first(where: { try !memories(workspaceID: $0.id).isEmpty }) ?? known.first { return (found, false) }
        guard all.allSatisfy({ compared.contains($0.id) }) else { return nil }
        let new = Workspace(name: name, rootPath: path)
        try insert(new)
        return (new, true)
    }

    public func deleteWorkspace(_ id: String) throws {
        defer { changes.mark() }
        try db.transaction {
            for room in try db.query("SELECT id FROM rooms WHERE workspace_id = ?", [id]).compactMap({ $0.string("id") }) {
                try removeRoom(room)
            }
            try db.run("DELETE FROM workspaces WHERE id = ?", [id])
        }
    }

    // MARK: Agents

    private static func access(_ row: SQLRow) -> (Autonomy, Bool?) {
        let mode = Autonomy(rawValue: row.string("autonomy") ?? "") ?? .readOnly
        // Only a real NULL inherits the global preference. An unreadable override
        // must never turn into permission through rounding or inheritance.
        switch row["allow_commands"] {
        case .null: return (mode, nil)
        case .int(1): return (mode, true)
        default: return (mode, false)
        }
    }

    private static func agent(_ row: SQLRow) -> AgentRecord? {
        guard let kind = AgentKind(rawValue: row.string("kind") ?? "") else { return nil }
        var record = AgentRecord(id: row.string("id") ?? "", kind: kind, name: row.string("name") ?? "",
                           executablePath: row.string("executable_path") ?? "", modelID: row.string("model_id"),
                           state: AgentConnectionState(rawValue: row.string("state") ?? "") ?? .disconnected,
                           lastCheckAt: row.date("last_check_at"), lastCheckSummary: row.string("last_check_summary") ?? "",
                           createdAt: row.date("created_at") ?? .now, removedAt: row.date("removed_at"),
                           avatarRef: row.string("avatar_ref"))
        record.role = row.string("role") ?? ""
        record.instructions = row.string("instructions") ?? ""
        record.accent = row.string("accent")
        (record.autonomy, record.allowCommands) = access(row)
        return record
    }

    /// Agents the user has (not removed ones).
    public func agents() throws -> [AgentRecord] {
        try db.query("SELECT * FROM agents WHERE removed_at IS NULL ORDER BY created_at").compactMap(Self.agent)
    }

    func canDiscardRoutine(_ id: String) throws -> Bool {
        guard !db.hasOpenTransaction else { return false }
        return try db.query("SELECT 1 FROM agents WHERE id = ?", [id]).isEmpty
    }

    func agent(_ id: String) throws -> AgentRecord? {
        try db.query("SELECT * FROM agents WHERE id = ? AND removed_at IS NULL", [id]).first.flatMap(Self.agent)
    }

    /// Every agent that ever wrote in a room, removed ones included, for showing history.
    public func agentDirectory() throws -> [AgentRecord] {
        try db.query("SELECT * FROM agents ORDER BY created_at").compactMap(Self.agent)
    }

    public func save(_ agent: AgentRecord) throws {
        let saved = try db.run("""
            INSERT INTO agents(id, kind, name, executable_path, model_id, state, last_check_at, last_check_summary, created_at,
              avatar_ref, role, instructions, accent, autonomy, allow_commands)
            VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
            ON CONFLICT(id) DO UPDATE SET name = excluded.name, executable_path = excluded.executable_path,
              model_id = excluded.model_id, state = excluded.state, last_check_at = excluded.last_check_at,
              last_check_summary = excluded.last_check_summary, avatar_ref = excluded.avatar_ref, role = excluded.role,
              instructions = excluded.instructions, accent = excluded.accent, autonomy = excluded.autonomy,
              allow_commands = excluded.allow_commands
            WHERE agents.removed_at IS NULL
            """, [agent.id, agent.kind.rawValue, agent.name, agent.executablePath, agent.modelID, agent.state.rawValue,
                  agent.lastCheckAt, agent.lastCheckSummary, agent.createdAt, agent.avatarRef, agent.role, agent.instructions,
                  agent.accent, agent.autonomy.rawValue, agent.allowCommands])
        // A stale editor or a delayed setup must never rename a past sender.
        guard saved == 1 else { throw ShadowError.cancelled }
    }

    /// A launch or check can finish after the person has replaced the program.
    /// Read and update on this actor without suspending between the two operations.
    func recordConnection(for expected: AgentRecord, passed: Bool, summary: String,
                          executable: URL?, checkedAt: Date?) throws {
        guard var current = try agent(expected.id),
              current.kind == expected.kind, current.executablePath == expected.executablePath,
              current.modelID == expected.modelID, current.lastCheckAt == expected.lastCheckAt else {
            throw ShadowError.conflict("The agent’s connection changed. Review its profile and check again.")
        }
        current.state = passed ? .connected : .needsAttention
        current.lastCheckSummary = summary
        // Only a successful reply advances the check date or accepts a chosen program.
        if passed, let checkedAt { current.lastCheckAt = checkedAt }
        if passed, let executable { current.executablePath = executable.path }
        try save(current)
    }

    /// Removes an agent from every room and marks it removed. Its record stays as a
    /// tombstone (name, kind, picture, date), so messages it wrote keep their sender;
    /// stored messages are never rewritten.
    public func removeAgent(_ id: String) throws { try removeAgent(id, cleanup: nil) }

    func removeAgent(_ id: String, cleanup: AgentCleanup?) throws {
        try db.transaction {
            try db.run("DELETE FROM room_agents WHERE agent_id = ?", [id])
            let removed = try db.run("UPDATE agents SET removed_at = ?, state = 'disconnected' WHERE id = ? AND removed_at IS NULL", [Date.now, id])
            if let cleanup {
                guard removed == 1, cleanup.id == id else { throw ShadowError.cancelled }
                try rememberCleanup(cleanup)
            }
        }
    }

    // MARK: Rooms

    private func room(_ row: SQLRow) throws -> Room {
        let id = row.string("id") ?? ""
        let agents = try db.query("SELECT agent_id FROM room_agents WHERE room_id = ? ORDER BY position", [id])
            .compactMap { $0.string("agent_id") }
        let created = row.date("created_at") ?? .now
        let budget = row.string("budget").flatMap { try? JSONDecoder().decode(Budget.self, from: Data($0.utf8)) }
        var room = Room(id: id, workspaceID: row.string("workspace_id") ?? "", title: row.string("title") ?? "",
                    agentIDs: agents, paused: row.bool("paused"), createdAt: created,
                    objective: row.string("objective") ?? "", instructions: row.string("instructions") ?? "",
                    budget: budget, pinOrder: row.int("pin_order"), archivedAt: row.date("archived_at"),
                    lastActivityAt: row.date("last_activity_at") ?? created, revision: row.int("revision") ?? 0)
        room.activeBranchID = row.string("active_branch_id") ?? Branch.main
        return room
    }

    /// Rooms that exist (archived ones included; rooms waiting to be purged after Delete are not).
    public func rooms(workspaceID: String? = nil) throws -> [Room] {
        let rows = try workspaceID.map { try db.query("SELECT * FROM rooms WHERE workspace_id = ? AND deleted_at IS NULL ORDER BY created_at", [$0]) }
            ?? db.query("SELECT * FROM rooms WHERE deleted_at IS NULL ORDER BY created_at")
        return try rows.map(room)
    }

    public func room(_ id: String) throws -> Room? {
        try db.query("SELECT * FROM rooms WHERE id = ? AND deleted_at IS NULL", [id]).first.map(room)
    }

    /// Saves a room as given (creating it if new) and bumps its revision.
    public func save(_ room: Room, starterPrompt: String? = nil) throws {
        try db.transaction {
            try write(room)
            guard let starterPrompt, !starterPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            guard try saveDraftInTransaction(Draft(roomID: room.id, body: starterPrompt)) else {
                throw ShadowError.storage("Couldn’t save the starter draft. Try opening the room again.")
            }
        }
    }

    /// Saves an edit only if nobody changed the room since `room.revision` was read.
    @discardableResult
    public func update(_ room: Room) throws -> Room {
        try db.transaction {
            guard let current = try self.room(room.id) else { throw ShadowError.notFound("That room no longer exists.") }
            guard current.revision == room.revision else {
                throw ShadowError.conflict("This room was changed somewhere else while you were editing it. Close the sheet and try again.")
            }
            try write(room)
            return try self.room(room.id)!
        }
    }

    struct Admission: Sendable {
        let task: TaskRecord
        let ticket: TurnTicket
    }

    /// Read immediately after inserting the transition on this connection.
    private func admission(_ task: TaskRecord) -> Admission {
        Admission(task: task, ticket: TurnTicket(id: task.id, transition: db.lastInsertRowID))
    }

    /// Change only the pause flag. All waiting tasks follow it in the same transaction,
    /// so launch code never sees the first half of a failed resume.
    func setRoomPaused(_ paused: Bool, roomID: String) throws -> (Room, [Admission])? {
        try db.transaction {
            guard var current = try room(roomID) else { return nil }
            if current.paused != paused {
                try db.run("UPDATE rooms SET paused = ?, revision = revision + 1 WHERE id = ?", [paused, roomID])
                current.paused = paused
                current.revision += 1
            }
            // An edit can leave unsent work on a previous version. Only
            // resume the visible conversation, in durable insertion order.
            let waiting: TaskState = paused ? .queued : .paused
            let ids = try db.query("""
                SELECT id FROM tasks WHERE room_id = ? AND state = ?
                  AND (? = 1 OR branch_id = ?) ORDER BY rowid
                """, [roomID, waiting.rawValue, paused ? 1 : 0, current.activeBranchID])
            var ready: [Admission] = []
            for row in ids {
                guard let id = row.string("id") else {
                    throw ShadowError.unavailable(reason: "A waiting message in this room couldn't be read, so nothing was changed.",
                                                  nextStep: "Quit and reopen ShadowCode, then try again.")
                }
                let moved = try transitionInTransaction(id, to: paused ? .paused : .queued,
                                                        reason: paused ? "The room was paused." : "Resumed by you.")
                if !paused { ready.append(admission(moved)) }
            }
            return (current, ready)
        }
    }

    /// A toggle edits one membership against the latest room in the same
    /// transaction. Another toggle or a rename must survive a stale menu.
    func setParticipant(_ included: Bool, agentID: String, roomID: String) throws -> Bool {
        try db.transaction {
            guard var current = try room(roomID) else { throw ShadowError.notFound("That room no longer exists.") }
            guard current.agentIDs.contains(agentID) != included else { return false }
            if included {
                guard try !db.query("SELECT id FROM agents WHERE id = ? AND removed_at IS NULL", [agentID]).isEmpty else {
                    throw ShadowError.notFound("That agent is no longer connected.")
                }
                current.agentIDs.append(agentID)
            } else {
                current.agentIDs.removeAll { $0 == agentID }
            }
            try write(current)
            return true
        }
    }

    private func write(_ room: Room) throws {
        let budget: String? = room.budget.map { Self.json($0) }
        try db.run("""
            INSERT INTO rooms(id, workspace_id, title, paused, created_at, objective, instructions, budget, pin_order, archived_at,
              last_activity_at, revision, active_branch_id) VALUES(?,?,?,?,?,?,?,?,?,?,?,0,?)
            ON CONFLICT(id) DO UPDATE SET title = excluded.title, paused = excluded.paused, objective = excluded.objective,
              instructions = excluded.instructions, budget = excluded.budget, pin_order = excluded.pin_order,
              archived_at = excluded.archived_at, revision = rooms.revision + 1
            """, [room.id, room.workspaceID, room.title, room.paused, room.createdAt, room.objective, room.instructions, budget,
                  room.pinOrder, room.archivedAt, room.lastActivityAt, room.activeBranchID])
        try db.run("DELETE FROM room_agents WHERE room_id = ?", [room.id])
        for (position, agent) in room.agentIDs.enumerated() {
            try db.run("INSERT INTO room_agents(room_id, agent_id, position) VALUES(?,?,?)", [room.id, agent, position])
        }
    }

    /// Pins a room at the end of the pinned list, or unpins it.
    public func setPinned(_ pinned: Bool, roomID: String) throws {
        try db.transaction {
            if pinned {
                let top = try db.query("SELECT COALESCE(MAX(pin_order), -1) AS m FROM rooms WHERE deleted_at IS NULL")
                guard let last = top.first?.int("m"), last < Int.max else {
                    throw ShadowError.storage("The pinned room order is invalid. Reorder the pinned rooms and try again.")
                }
                let next = last + 1
                _ = try db.run("UPDATE rooms SET pin_order = ?, revision = revision + 1 WHERE id = ? AND pin_order IS NULL", [next, roomID])
            } else {
                _ = try db.run("UPDATE rooms SET pin_order = NULL, revision = revision + 1 WHERE id = ?", [roomID])
            }
        }
    }

    /// Sets the pinned order to `ids` (rooms not listed keep their pin state).
    public func reorderPinned(_ ids: [String]) throws {
        try db.transaction {
            for (index, id) in ids.enumerated() {
                _ = try db.run("UPDATE rooms SET pin_order = ?, revision = revision + 1 WHERE id = ? AND pin_order IS NOT NULL", [index, id])
            }
        }
    }

    public func setArchived(_ archived: Bool, roomID: String) throws {
        _ = try db.run("UPDATE rooms SET archived_at = ?, pin_order = CASE WHEN ? THEN NULL ELSE pin_order END, revision = revision + 1 WHERE id = ?",
                       [archived ? Date.now : nil, archived, roomID])
    }

    /// What deleting a room removes, for the confirmation.
    public func roomContents(_ id: String) throws -> RoomContents {
        let messages = try db.query("SELECT COUNT(*) AS n FROM messages WHERE room_id = ?", [id]).first?.int("n") ?? 0
        let approvals = try db.query("SELECT COUNT(*) AS n FROM approvals WHERE room_id = ?", [id]).first?.int("n") ?? 0
        let tasks = try db.query("SELECT state, COUNT(*) AS n FROM tasks WHERE room_id = ? GROUP BY state", [id])
        var total = 0, active = 0, queued = 0, paused = 0
        for row in tasks {
            let count = row.int("n") ?? 0
            total += count
            switch TaskState(rawValue: row.string("state") ?? "") {
            case .running?, .awaitingApproval?: active += count
            case .queued?: queued += count
            case .paused?: paused += count
            default: break
            }
        }
        return RoomContents(messages: messages, tasks: total, activeTasks: active,
                            queuedTasks: queued, pausedTasks: paused, approvals: approvals)
    }

    /// Hides a room at once (Delete); `purgeDeletedRooms` removes it for good later, so the
    /// delete can be undone until then.
    public func markDeleted(_ id: String) throws {
        _ = try db.run("UPDATE rooms SET deleted_at = ? WHERE id = ? AND deleted_at IS NULL", [Date.now, id])
    }

    /// Hide and cancel together, before any asynchronous session teardown.
    @discardableResult
    func markForUndo(_ id: String) throws -> Date {
        // A failed delete must leave the room's queue and its transition log intact.
        // Take the write lock before checking for work that may have just started.
        let marked = try db.transaction {
            guard let current = try room(id) else { throw ShadowError.conflict("The room is no longer available.") }
            let tasks = try openTasks(roomID: id)
            guard !tasks.contains(where: { $0.state.isActive }) else {
                throw ShadowError.conflict("An agent is still working in this room. Stop its work first, then delete the room.")
            }
            for task in tasks where task.state == .queued || task.state == .paused {
                _ = try transitionInTransaction(task.id, to: .cancelled, reason: "The room was deleted.")
            }
            let date = Date.now
            guard try db.run("UPDATE rooms SET deleted_at = ? WHERE id = ? AND deleted_at IS NULL", [date, id]) == 1 else {
                throw ShadowError.conflict("The room is no longer available.")
            }
            _ = try log("room", "Deleted room \(current.title)", roomID: id)
            return date
        }
        undoStates[id] = .closing
        return marked
    }

    /// The elapsed window starts after teardown. Wall time identifies the
    /// persisted deletion and cannot shorten the live countdown.
    func beginUndoWindow(_ id: String, window: Duration) -> ContinuousClock.Instant {
        let end = ContinuousClock.now + window
        undoStates[id] = .available(until: end)
        return end
    }

    /// Brings back a deleted room that hasn't been purged yet. Returns false if it's gone.
    public func undoDelete(_ id: String) throws -> Bool {
        if case .closing = undoStates[id] { return false }
        let changed = try db.run("UPDATE rooms SET deleted_at = NULL WHERE id = ? AND deleted_at IS NOT NULL", [id])
        // A skipped write must not discard the only live Undo deadline.
        if changed == 0, try !db.query("SELECT 1 FROM rooms WHERE id = ? AND deleted_at IS NOT NULL", [id]).isEmpty {
            throw ShadowError.conflict("The room could not be restored. Try Undo again before the countdown ends.")
        }
        undoStates[id] = nil
        return changed > 0
    }

    /// Permanently removes rooms deleted before `cutoff`, with their messages, tasks,
    /// approvals, drafts and activity (one transaction).
    @discardableResult
    public func purgeDeletedRooms(before cutoff: Date) throws -> [String] {
        defer { changes.mark() }
        let now = ContinuousClock.now
        let removed = try db.transaction {
            let rows = try db.query("SELECT id, deleted_at <= ? AS due FROM rooms WHERE deleted_at IS NOT NULL", [cutoff])
            let ids = rows.compactMap { row -> String? in
                guard let id = row.string("id") else { return nil }
                if case .closing = undoStates[id] { return nil }
                if cutoff != .distantFuture, case .available(let end) = undoStates[id] { return end <= now ? id : nil }
                return row.int("due") == 1 ? id : nil
            }
            for id in ids { try removeRoom(id) }
            return ids
        }
        for id in removed { undoStates[id] = nil }
        return removed
    }

    public func deleteRoom(_ id: String) throws {
        defer { changes.mark() }
        try db.transaction { try removeRoom(id) }
    }

    // MARK: Templates

    public func roomTemplates() throws -> [RoomTemplate] {
        try db.query("SELECT * FROM room_templates ORDER BY created_at").map { row in
            RoomTemplate(id: row.string("id") ?? "", name: row.string("name") ?? "", objective: row.string("objective") ?? "",
                         instructions: row.string("instructions") ?? "",
                         budget: row.string("budget").flatMap { try? JSONDecoder().decode(Budget.self, from: Data($0.utf8)) },
                         createdAt: row.date("created_at") ?? .now)
        }
    }

    public func save(_ template: RoomTemplate) throws {
        let budget: String? = template.budget.map { Self.json($0) }
        try db.run("""
            INSERT INTO room_templates(id, name, objective, instructions, budget, created_at) VALUES(?,?,?,?,?,?)
            ON CONFLICT(id) DO UPDATE SET name = excluded.name, objective = excluded.objective,
              instructions = excluded.instructions, budget = excluded.budget
            """, [template.id, template.name, template.objective, template.instructions, budget, template.createdAt])
    }

    public func deleteTemplate(_ id: String) throws {
        try db.run("DELETE FROM room_templates WHERE id = ?", [id])
    }

    // MARK: Drafts

    /// Only an absent optional table permits a text-only fallback. A busy or
    /// damaged table must surface the error instead of hiding saved references.
    static func draftAttachmentsDeferred(_ db: SQLiteConnection) throws -> Bool {
        try db.query("SELECT 1 FROM sqlite_master WHERE name = 'draft_attachments' COLLATE NOCASE").isEmpty
    }

    private static let textDrafts = "SELECT d.room_id, d.body, d.mentions, d.updated_at FROM drafts d"
    private static let attachedDrafts = """
        SELECT d.room_id, d.body, d.mentions, d.updated_at,
               a.room_id AS file_room, a.paths, a.updated_at AS file_time
        FROM drafts d LEFT JOIN draft_attachments a ON a.room_id = d.room_id
        """

    private static func validDraftReference(_ value: String) -> Bool {
        !value.isEmpty && !value.utf8.contains(0)
    }

    private static func draftList(_ text: String?) -> [String]? {
        if text == "[]" { return [] }
        guard let text, let values = try? JSONDecoder().decode([String].self, from: Data(text.utf8)),
              values.allSatisfy(validDraftReference) else { return nil }
        return values
    }

    private static func draftPaths(_ row: SQLRow) throws -> [String] {
        guard let room = row.string("file_room"), validDraftReference(room),
              let time = row.double("file_time"), time.nextUp.isFinite,
              let paths = draftList(row.string("paths")), !paths.isEmpty else {
            throw ShadowError.databaseDamaged("The saved draft’s file list is unreadable.")
        }
        return paths
    }

    private static func readDraft(_ row: SQLRow) throws -> Draft? {
        guard let room = row.string("room_id"), validDraftReference(room), let body = row.string("body"),
              let time = row.double("updated_at"), time.nextUp.isFinite,
              let mentions = draftList(row.string("mentions")) else {
            throw ShadowError.databaseDamaged("The saved draft or its mentions are unreadable.")
        }
        var files: [String] = []
        if row["file_room"] != .null {
            let paths = try draftPaths(row)
            // An older writer can replace the text without updating its file list.
            if row.double("file_time") == time { files = paths }
        }
        if body.isEmpty && files.isEmpty {
            guard mentions.isEmpty else { throw ShadowError.databaseDamaged("The saved draft is incomplete.") }
            return nil
        }
        return Draft(roomID: room, body: body, mentions: mentions, attachments: files, updatedAt: Date(timeIntervalSince1970: time))
    }

    static func verifyDrafts(_ db: SQLiteConnection, withAttachments: Bool) throws {
        try db.forEachRow(withAttachments ? attachedDrafts : textDrafts, strictText: true) { _ = try readDraft($0) }
        guard withAttachments else { return }
        // Early version 8 writers deleted cleared drafts. Keep those detached
        // file lists in the copy, but verify their contents as well.
        try db.forEachRow("""
            SELECT a.room_id AS file_room, a.paths, a.updated_at AS file_time
            FROM draft_attachments a WHERE NOT EXISTS (SELECT 1 FROM drafts d WHERE d.room_id = a.room_id)
            """, strictText: true) { _ = try draftPaths($0) }
    }

    public func draft(roomID: String) throws -> Draft? {
        let rows: [SQLRow]
        do {
            rows = try db.query(Self.attachedDrafts + " WHERE d.room_id = ?", [roomID], strictText: true)
        } catch {
            guard try Self.draftAttachmentsDeferred(db) else { throw error }
            rows = try db.query(Self.textDrafts + " WHERE d.room_id = ?", [roomID], strictText: true)
        }
        guard let row = rows.first else { return nil }
        guard rows.count == 1 else { throw ShadowError.databaseDamaged("This room has conflicting drafts.") }
        return try Self.readDraft(row)
    }

    /// Include clear markers. A Mac can restart with its clock set earlier than its last edit.
    func latestDraftTime() throws -> Double {
        try db.query("""
            SELECT MAX(updated_at) AS latest FROM drafts
            WHERE typeof(updated_at) IN ('integer','real') AND updated_at < ?
            """, [Double.greatestFiniteMagnitude]).first?.double("latest") ?? 0
    }

    /// Clear the body and mentions but remember when they were cleared. An autosave
    /// already queued before Send (including one with the same timestamp) must lose.
    @discardableResult
    public func saveDraft(_ draft: Draft) throws -> Bool {
        guard db.hasOpenTransaction else {
            return try db.transaction { try saveDraftInTransaction(draft) }
        }
        // A caller may be staging several changes together. A failed file
        // write must not leave partial draft text in its outer transaction.
        try db.execute("SAVEPOINT write_draft")
        do {
            let saved = try saveDraftInTransaction(draft)
            try db.execute("RELEASE write_draft")
            return saved
        } catch {
            if db.hasOpenTransaction {
                try db.execute("ROLLBACK TO write_draft")
                try db.execute("RELEASE write_draft")
            }
            throw error
        }
    }

    /// Text and file references share a timestamp. A partial update would hide
    /// the previous files and prevent retrying this same revision after failure.
    @discardableResult
    private func saveDraftInTransaction(_ draft: Draft) throws -> Bool {
        guard draft.updatedAt.timeIntervalSince1970.nextUp.isFinite else {
            throw ShadowError.storage("The draft time is invalid. Check the clock and try again.")
        }
        guard Self.validDraftReference(draft.roomID),
              draft.mentions.allSatisfy(Self.validDraftReference),
              draft.attachments.allSatisfy(Self.validDraftReference) else {
            throw ShadowError.invalidInput("The draft contains an invalid room, mention or file reference.")
        }
        let clear = draft.attachments.isEmpty && draft.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let writes = try db.run("""
            INSERT INTO drafts(room_id, body, mentions, updated_at) VALUES(?,?,?,?)
            ON CONFLICT(room_id) DO UPDATE SET body = excluded.body, mentions = excluded.mentions, updated_at = excluded.updated_at
            WHERE drafts.updated_at < excluded.updated_at
               OR (drafts.updated_at = excluded.updated_at AND ?)
            """, [draft.roomID, clear ? "" : draft.body, clear ? "[]" : Self.json(draft.mentions), draft.updatedAt, clear])
        guard writes == 0 else {
            if draft.attachments.isEmpty {
                do {
                    let removed = try db.run("DELETE FROM draft_attachments WHERE room_id = ?", [draft.roomID])
                    if removed == 0, try !db.query("SELECT 1 FROM draft_attachments WHERE room_id = ?", [draft.roomID]).isEmpty {
                        throw ShadowError.storage("Could not clear the draft's file list.")
                    }
                } catch {
                    guard try Self.draftAttachmentsDeferred(db) else { throw error }
                }
            } else {
                let attached = try db.run("""
                    INSERT OR REPLACE INTO draft_attachments(room_id, paths, updated_at) VALUES(?,?,?)
                    """, [draft.roomID, Self.json(draft.attachments), draft.updatedAt])
                guard attached == 1 else { throw ShadowError.storage("Could not save the draft's file list.") }
            }
            return true
        }
        // A retry of the same text is already durable. A different, newer edit
        // must win in storage without making the losing editor think it saved.
        let current = try self.draft(roomID: draft.roomID)
        if clear {
            // A newer edit must survive Send. An ignored write with no newer
            // row is a failure, even if the editor previously looked empty.
            guard let time = try db.query("SELECT updated_at FROM drafts WHERE room_id = ?", [draft.roomID])
                .first?.double("updated_at"), time > draft.updatedAt.timeIntervalSince1970 else {
                throw ShadowError.storage("Could not record the cleared draft. Try sending again.")
            }
            return current == nil
        }
        guard let current else { return false }
        // Canonically equivalent strings can encode different source text.
        return current.body.utf8.elementsEqual(draft.body.utf8) && current.mentions == draft.mentions
            && current.attachments == draft.attachments
    }

    // MARK: Messages

    private static func message(_ row: SQLRow) -> Message {
        Message(id: row.string("id") ?? "", workspaceID: row.string("workspace_id") ?? "", roomID: row.string("room_id") ?? "",
                sender: Party(encoded: row.string("sender") ?? "") ?? .system,
                recipient: Party(encoded: row.string("recipient") ?? "") ?? .system,
                correlationID: row.string("correlation_id") ?? "", createdAt: row.date("created_at") ?? .now,
                contentType: ContentType(rawValue: row.string("content_type") ?? "") ?? .markdown,
                body: row.string("body") ?? "", artifactLinks: list(String.self, row.string("artifact_links")),
                taskID: row.string("task_id"), complete: row.bool("complete"),
                branchID: row.string("branch_id") ?? Branch.main, revisionOf: row.string("revision_of"),
                pinnedAt: row.date("pinned_at"), mentions: list(String.self, row.string("mentions")))
    }

    public func messages(roomID: String, limit: Int = 500) throws -> [Message] {
        // The room/date index already yields the newest rows in reverse
        // order, including equal timestamps. Avoid sorting the message bodies again.
        try db.query("SELECT * FROM messages WHERE room_id = ? ORDER BY created_at DESC, rowid DESC LIMIT ?",
                     [roomID, limit]).reversed().map(Self.message)
    }

    /// One committed view of the room, sender names and complete history.
    /// Release the read transaction before formatting or touching the destination.
    func exportSnapshot(_ id: String) throws -> (Room, Workspace?, [RoomExporter.ExportedMessage]) {
        try db.transaction(readOnly: true) {
            guard let room = try room(id) else { throw ShadowError.notFound("That room no longer exists.") }
            let project = try workspace(room.workspaceID)
            let directory = Dictionary(uniqueKeysWithValues: try agentDirectory().map { ($0.id, $0) })
            var messages: [RoomExporter.ExportedMessage] = []
            // Omit attachments, branch metadata and mentions. A file needs none of
            // these, and decoding them would pin this snapshot longer on large rooms.
            try db.forEachRow("""
                SELECT id, sender, created_at, content_type, complete, body
                FROM messages WHERE room_id = ? ORDER BY created_at, rowid
                """, [id]) { row in
                try Task.checkCancellation()
                messages.append(RoomExporter.entry(
                    id: row.string("id") ?? "", sender: Party(encoded: row.string("sender") ?? "") ?? .system,
                    createdAt: row.date("created_at") ?? .now,
                    contentType: ContentType(rawValue: row.string("content_type") ?? "") ?? .markdown,
                    complete: row.bool("complete"), body: row.string("body") ?? "", agents: directory))
            }
            return (room, project, messages)
        }
    }

    public func insert(_ message: Message) throws {
        try db.run("""
            INSERT INTO messages(id, workspace_id, room_id, sender, recipient, correlation_id, created_at, content_type,
              body, artifact_links, task_id, complete, branch_id, revision_of, pinned_at, mentions) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
            """, [message.id, message.workspaceID, message.roomID, message.sender.encoded, message.recipient.encoded,
                  message.correlationID, message.createdAt, message.contentType.rawValue, message.body,
                  Self.stringList(message.artifactLinks), message.taskID, message.complete, message.branchID, message.revisionOf,
                  message.pinnedAt, Self.stringList(message.mentions)])
        try db.run("UPDATE rooms SET last_activity_at = MAX(COALESCE(last_activity_at, 0), ?) WHERE id = ?", [message.createdAt, message.roomID])
    }

    /// Every message in a room in stored order (all branches), up to `limit`.
    public func allMessages(roomID: String, limit: Int = 50_000) throws -> [Message] {
        try messages(roomID: roomID, limit: limit)
    }

    public func branches(roomID: String) throws -> [Branch] {
        try db.query("SELECT * FROM branches WHERE room_id = ? ORDER BY created_at", [roomID]).map { row in
            Branch(id: row.string("id") ?? "", roomID: roomID, parentID: row.string("parent_id") ?? Branch.main,
                   forkAfterMessageID: row.string("fork_after_message_id"), createdAt: row.date("created_at") ?? .now,
                   reason: row.string("reason") ?? "")
        }
    }

    // Never interpret a fork outside a display page as the beginning of the
    // conversation. Resolve the entire path in the same snapshot as its rows.
    // An edit of an inherited message can also cut off several generations.
    private struct HistoryPosition: Comparable {
        let time: Double
        let row: Int

        init(_ record: SQLRow) throws {
            guard let time = record.double("created_at"), let row = record.int("seq") else {
                throw ShadowError.storage("The conversation refers to a missing message.")
            }
            self.time = time
            self.row = row
        }

        static func < (lhs: Self, rhs: Self) -> Bool {
            (lhs.time, lhs.row) < (rhs.time, rhs.row)
        }
    }

    private struct BranchPath {
        let active: String
        // The active branch has no upper bound. A nil fork ends the path.
        var ends: [String: HistoryPosition] = [:]

        func includes(_ branch: String, at position: HistoryPosition) -> Bool {
            branch == active || ends[branch].map { position <= $0 } == true
        }
    }

    private func branchPath(roomID: String, branch: String) throws -> BranchPath {
        var path = BranchPath(active: branch)
        var current = branch
        while current != Branch.main {
            let record = try db.query("""
                SELECT b.parent_id, b.fork_after_message_id, m.created_at, m.rowid AS seq
                FROM branches b LEFT JOIN messages m ON m.room_id = b.room_id AND m.id = b.fork_after_message_id
                WHERE b.room_id = ? AND b.id = ?
                """, [roomID, current]).first
            guard let record, let parent = record.string("parent_id"), parent != branch, path.ends[parent] == nil else {
                throw ShadowError.storage("The conversation has a missing or circular version.")
            }
            guard record.string("fork_after_message_id") != nil else { break }
            let fork = try HistoryPosition(record)
            path.ends[parent] = min(path.ends[current] ?? fork, fork)
            current = parent
        }
        return path
    }

    // Walk the room/date index newest first. Only the active path consumes
    // slots. Bind row IDs and compare stored REALs so an equal timestamp or
    // a date rounded by JSON cannot move a fork. Never sort message bodies.
    private enum HistoryStop: Error { case done }

    private func walkHistory(roomID: String, path: BranchPath, limit: Int, before: HistoryPosition? = nil,
                             context: TaskRecord? = nil, columns: String = "m.*", _ consume: (SQLRow) throws -> Bool) throws {
        guard limit > 0 else { return }
        var values: [SQLBindable] = []
        var bounds = ""
        var predicate = "m.branch_id = ?"
        if !path.ends.isEmpty {
            bounds = """
                WITH bounds AS MATERIALIZED (
                    SELECT p.key AS branch, f.created_at AS time, f.rowid AS seq
                    FROM json_each(?) p JOIN messages f ON f.rowid = p.value
                )
                """
            predicate += """
                 OR EXISTS (SELECT 1 FROM bounds b WHERE b.branch = m.branch_id
                            AND (m.created_at, m.rowid) <= (b.time, b.seq))
                """
            values.append(Self.json(path.ends.mapValues(\.row)))
        }
        values.append(roomID)
        values.append(path.active)
        var range = ""
        if let before {
            range = "AND (m.created_at, m.rowid) < (?, ?)"
            values.append(before.time)
            values.append(before.row)
        }
        if let context {
            // A queued request can be older than the entire display page.
            // Only eligible historical quotes should consume the row budget.
            range += " AND m.created_at <= ? AND m.correlation_id <> ? AND m.content_type = ? AND m.body <> ''"
            values.append(context.createdAt)
            values.append(context.correlationID)
            values.append(ContentType.markdown.rawValue)
        }
        values.append(limit)
        do {
            try db.forEachRow("""
                \(bounds)
                SELECT \(columns) FROM messages m WHERE m.room_id = ? AND (\(predicate)) \(range)
                ORDER BY m.created_at DESC, m.rowid DESC LIMIT ?
                """, values) { row in
                if try !consume(row) { throw HistoryStop.done }
            }
        } catch HistoryStop.done { }
    }

    private static let historyLimit = 50_000

    private func projectedMessages(roomID: String, path: BranchPath, limit: Int) throws -> [Message] {
        var rows: [Message] = []
        try walkHistory(roomID: roomID, path: path, limit: min(limit, Self.historyLimit)) { row in
            rows.append(Self.message(row))
            return true
        }
        rows.reverse()
        return rows
    }

    /// The messages of the room's active branch (or branchID), in order.
    public func transcript(roomID: String, branchID: String? = nil) throws -> [Message] {
        try db.transaction(readOnly: true) {
            let branch = try branchID ?? room(roomID)?.activeBranchID ?? Branch.main
            let path = try branchPath(roomID: roomID, branch: branch)
            return try projectedMessages(roomID: roomID, path: path, limit: Self.historyLimit)
        }
    }

    /// Quick Chat uses the same path but only asks for a short suffix.
    func recentTranscript(roomID: String, limit: Int) throws -> [Message] {
        try db.transaction(readOnly: true) {
            let branch = try room(roomID)?.activeBranchID ?? Branch.main
            let path = try branchPath(roomID: roomID, branch: branch)
            return try projectedMessages(roomID: roomID, path: path, limit: limit)
        }
    }

    /// The formatter stops the cursor as soon as the quoted history budget is exhausted.
    func readHistory(before task: TaskRecord, _ consume: (Party, String) -> Bool) throws {
        try db.transaction(readOnly: true) {
            let path = try branchPath(roomID: task.roomID, branch: task.branchID)
            try walkHistory(roomID: task.roomID, path: path, limit: Self.historyLimit, context: task,
                            columns: "m.sender, m.body") { row in
                guard let body = row.string("body"), !body.isEmpty else { return true }
                return consume(Party(encoded: row.string("sender") ?? "") ?? .system, body)
            }
        }
    }

    /// Recheck membership and resolve the real predecessor while the edit or
    /// regeneration owns the write transaction, including the first row of a page.
    private func predecessor(of id: String, in room: Room) throws -> String? {
        let path = try branchPath(roomID: room.id, branch: room.activeBranchID)
        guard let target = try db.query("""
            SELECT branch_id, created_at, rowid AS seq FROM messages WHERE room_id = ? AND id = ?
            """, [room.id, id]).first else {
            throw ShadowError.notFound("That message no longer exists.")
        }
        let position = try HistoryPosition(target)
        guard let branch = target.string("branch_id"), path.includes(branch, at: position) else {
            throw ShadowError.conflict("That message isn't in the version of the conversation you're looking at. Use the arrows beside a message to open its other versions, then try again.")
        }
        var previous: String?
        try walkHistory(roomID: room.id, path: path, limit: 1, before: position, columns: "m.id") { row in
            previous = row.string("id")
            return true
        }
        return previous
    }

    // Capture the journal before opening the snapshot. Changes concurrent with this
    // read are therefore replayed on the next refresh, never acknowledged too early.
    private func historyRows(_ room: String, _ state: Changes.State) throws -> [Message] {
        decodedHistoryRows = 0
        let last = try db.query("SELECT max(rowid) AS last FROM messages").first?.int("last") ?? 0
        func save(_ rows: [Message]) -> [Message] {
            history = (room, state.generation, state.ids.count, last, rows)
            return rows
        }
        if let old = history, old.room == room, old.generation == state.generation,
           old.last <= last, last - old.last < 512 {
            let added = try db.query("""
                SELECT * FROM messages NOT INDEXED WHERE rowid > ? AND room_id = ? ORDER BY created_at, rowid
                """, [old.last, room]).map(Self.message)
            if added.isEmpty || old.rows.isEmpty || added[0].createdAt >= old.rows[old.rows.count - 1].createdAt {
                var rows = old.rows
                let dirty = Set(state.ids.dropFirst(old.offset))
                if !dirty.isEmpty {
                    for index in rows.indices where dirty.contains(rows[index].id) {
                        if let fresh = try message(rows[index].id) {
                            rows[index] = fresh
                            decodedHistoryRows += 1
                        }
                    }
                }
                decodedHistoryRows += added.count
                if !added.isEmpty { rows.append(contentsOf: added) }
                if rows.count > 50_000 { rows.removeFirst(rows.count - 50_000) }
                return save(rows)
            }
        }
        let rows = try allMessages(roomID: room)
        decodedHistoryRows = rows.count
        return save(rows)
    }

    package typealias VersionLabel = (number: Int, total: Int, previous: String?, next: String?)

    package struct Conversation: Sendable {
        package let messages: [Message]
        package let revisions: [String: [Message]]
        package var versionLabels: [String: VersionLabel] = [:]
        package var gapAfter: String?
    }
    private typealias ConversationRows = (all: [Message], visible: [Message])

    /// Keep the probe and the read on one actor turn. A paused burst can
    /// outgrow a page while the user looks at another room. If the writer
    /// still has the complete committed queue, avoid a cold second reader
    /// for up to two pages of small messages. Larger reads stay off the writer.
    func shortConversation(roomID: String) throws -> Conversation? {
        guard !db.hasOpenTransaction, !writerRetired else { return nil }
        // An edit through another writer bypasses our in-process journal.
        // Observe data_version on the primary connection, where our own
        // appends do not advance it. Both readers share the generation.
        let version = try db.query("PRAGMA data_version").first?.int("data_version")
        if version == nil || version != historyDataVersion {
            changes.mark()
            historyDataVersion = version
        }
        guard try needsSnapshot(historyIn: roomID) else { return try conversation(roomID: roomID) }
        guard let saved = taskSnapshot, saved.base.count > 512 else { return nil }
        let snapshot: ConversationRows? = try db.transaction(readOnly: true) {
            guard try pausedQueue(containing: roomID) != nil,
                  try room(roomID)?.activeBranchID == Branch.main,
                  try db.query("SELECT 1 FROM branches WHERE room_id = ? LIMIT 1", [roomID]).isEmpty else { return nil }
            // Measure stored bytes without decoding an oversized reply. If the
            // SQLite build lacks octet_length, use the usual display reader.
            let size = try? db.query("""
                SELECT count(*) AS n, sum(octet_length(body) + octet_length(artifact_links)
                    + octet_length(mentions)) AS bytes
                FROM (SELECT body, artifact_links, mentions FROM messages WHERE room_id = ? LIMIT 1025)
                """, [roomID]).first
            guard let count = size?.int("n"), count <= 1_024,
                  let bytes = size?.int("bytes"), bytes <= 1_048_576 else { return nil }
            // The task snapshot can be newer than the last conversation.
            // Read fresh committed rows in the same transaction as the bounds.
            let all = try allMessages(roomID: roomID, limit: 1_024)
            if all.allSatisfy({ $0.branchID == Branch.main }) { return (all, all) }
            return (all, all.filter { $0.branchID == Branch.main })
        }
        return snapshot.map(Self.groupRevisions)
    }

    /// One read for the current branch and the revision switchers. Unbranched
    /// rooms keep their incremental cache. A branched page must not share that
    /// cache since every version can have a different oldest visible row.
    func conversation(roomID: String, including selectedID: String? = nil) throws -> Conversation {
        let state = changes.state.withLock { $0 }
        return try db.transaction(readOnly: true) {
            let active = try room(roomID)?.activeBranchID ?? Branch.main
            if active == Branch.main, selectedID == nil,
               try db.query("SELECT 1 FROM branches WHERE room_id = ? LIMIT 1", [roomID]).isEmpty {
                let all = try historyRows(roomID, state)
                if all.allSatisfy({ $0.branchID == Branch.main && $0.revisionOf == nil }) { return Conversation(messages: all, revisions: [:]) }
                if all.count < Self.historyLimit {
                    return Self.groupRevisions((all, all.filter { $0.branchID == Branch.main }))
                }
            }

            let path = try branchPath(roomID: roomID, branch: active)
            var rows = try projectedMessages(roomID: roomID, path: path, limit: Self.historyLimit)
            decodedHistoryRows = rows.count
            // A revision or search can target a row older than the page.
            // Apply the same fork bounds to inherited rows as to the recent tail.
            var gapAfter: String?
            if rows.count == Self.historyLimit,
               let selectedID = try selectedID ?? setting("room.selection." + roomID),
               !rows.contains(where: { $0.id == selectedID }),
               let row = try db.query("SELECT *, rowid AS seq FROM messages WHERE room_id = ? AND id = ?", [roomID, selectedID]).first,
               let branch = row.string("branch_id"), try path.includes(branch, at: HistoryPosition(row)) {
                rows.removeFirst()
                rows.insert(Self.message(row), at: 0)
                gapAfter = selectedID
                decodedHistoryRows += 1
            }
            var page = try visibleRevisions(roomID: roomID, rows: rows)
            page.gapAfter = gapAfter
            return page
        }
    }

    /// Rank keys only for roots represented on screen. A room can have more
    /// revisions than display slots. Keep both immediate neighbours and the
    /// true ordinal even when loading every alternative would exceed the page.
    private func visibleRevisions(roomID: String, rows: [Message]) throws -> Conversation {
        let visible = Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let roots = Set(rows.map(\.revisionRoot))
        var groups: [String: [Message]] = [:]
        var labels: [String: VersionLabel] = [:]
        var available = Self.historyLimit
        var loadGroup = false
        var lastRank = 0
        func version(_ id: String) throws -> Message? {
            if let shown = visible[id] { return shown }
            decodedHistoryRows += 1
            return try message(id)
        }
        try db.forEachRow("""
            WITH roots AS MATERIALIZED (
                SELECT value AS root FROM json_each(?) r
                WHERE EXISTS (SELECT 1 FROM messages e WHERE e.revision_of = r.value AND e.room_id = ?)
            ), versions AS (
                SELECT r.root, m.id, m.created_at AS time, m.rowid AS seq
                FROM roots r CROSS JOIN messages m ON m.id = r.root WHERE m.room_id = ?
                UNION ALL
                SELECT r.root, m.id, m.created_at, m.rowid
                FROM roots r CROSS JOIN messages m ON m.revision_of = r.root WHERE m.room_id = ?
            )
            SELECT root, id, row_number() OVER ordered AS number, count(*) OVER (PARTITION BY root) AS total,
                   lag(id) OVER ordered AS previous, lead(id) OVER ordered AS next_id
            FROM versions WINDOW ordered AS (PARTITION BY root ORDER BY time, seq)
            ORDER BY root, time, seq
            """, [Self.json(roots), roomID, roomID, roomID]) { row in
            guard let root = row.string("root"), let id = row.string("id"),
                  let number = row.int("number"), let total = row.int("total"), total > 1 else { return }
            if number == 1 {
                loadGroup = total <= available
                if loadGroup { available -= total }
                lastRank = 0
            }
            if loadGroup {
                if let item = try version(id) { groups[root, default: []].append(item) }
            } else if visible[id] != nil {
                let previous = row.string("previous"), next = row.string("next_id")
                labels[id] = (number, total, previous, next)
                // Adjacent windows can overlap or have gaps. Append in rank order
                // once, and keep exact navigation IDs even after the body budget runs out.
                // The public conversation API exposes groups without labels.
                // Keep its first adjacent window per root, even if a preceding
                // group spent the entire budget for additional versions.
                let firstWindow = groups[root] == nil
                for (offset, candidate) in [previous, id, next].enumerated() {
                    let rank = number + offset - 1
                    guard firstWindow || available > 0, rank > lastRank, let candidate, let item = try version(candidate) else { continue }
                    groups[root, default: []].append(item)
                    lastRank = rank
                    available = max(0, available - 1)
                }
            }
        }
        return Conversation(messages: rows, revisions: groups, versionLabels: labels)
    }

    private static func groupRevisions(_ snapshot: ConversationRows) -> Conversation {
        let (all, visible) = snapshot
        // With no edits or regenerations each revision root is just the
        // message's own primary key. No version picker can have two entries.
        guard all.contains(where: { $0.revisionOf != nil }) else { return Conversation(messages: visible, revisions: [:]) }
        let revisions = Dictionary(grouping: all, by: \.revisionRoot).filter { $0.value.count > 1 }
        return Conversation(messages: visible, revisions: revisions)
    }

    /// Creates a branch and makes it the room's active one, in one transaction.
    public func createBranch(_ branch: Branch) throws {
        try db.transaction { try insertBranch(branch) }
    }

    private func insertBranch(_ branch: Branch) throws {
        try db.run("INSERT INTO branches(id, room_id, parent_id, fork_after_message_id, created_at, reason) VALUES(?,?,?,?,?,?)",
                   [branch.id, branch.roomID, branch.parentID, branch.forkAfterMessageID, branch.createdAt, branch.reason])
        try db.run("UPDATE rooms SET active_branch_id = ? WHERE id = ?", [branch.id, branch.roomID])
        try setSetting("room.selection." + branch.roomID, nil)
    }

    public func setActiveBranch(_ branchID: String, roomID: String, selecting messageID: String? = nil) throws {
        try db.transaction {
            guard try branchID == Branch.main || branches(roomID: roomID).contains(where: { $0.id == branchID }) else {
                throw ShadowError.notFound("That version of the conversation no longer exists. Open the room again to see the versions it has.")
            }
            guard try db.query("""
                SELECT 1 FROM tasks WHERE room_id = ? AND state IN ('queued','running','awaiting_approval') LIMIT 1
                """, [roomID]).isEmpty else {
                throw ShadowError.unavailable(reason: "Agents are still working in this room.",
                                              nextStep: "Wait for them to finish or stop them before switching versions.")
            }
            if let messageID {
                guard let selected = try message(messageID), selected.roomID == roomID, selected.branchID == branchID else {
                    throw ShadowError.conflict("That message changed. Reopen the conversation and try again.")
                }
            }
            guard try db.run("UPDATE rooms SET active_branch_id = ? WHERE id = ? AND deleted_at IS NULL", [branchID, roomID]) == 1 else {
                throw ShadowError.conflict("The room is no longer available.")
            }
            try setSetting("room.selection." + roomID, messageID)
        }
    }

    /// All versions of a message (the first and its revisions), oldest first.
    public func revisions(of rootID: String) throws -> [Message] {
        try db.query("SELECT *, rowid AS seq FROM messages WHERE id = ? OR revision_of = ? ORDER BY created_at, seq", [rootID, rootID]).map(Self.message)
    }

    public func message(_ id: String) throws -> Message? {
        try db.query("SELECT * FROM messages WHERE id = ?", [id]).first.map(Self.message)
    }

    public func setMessagePinned(_ pinned: Bool, messageID: String) throws {
        defer { changes.mark(messageID) }
        try db.run("UPDATE messages SET pinned_at = ? WHERE id = ?", [pinned ? Date.now : nil, messageID])
    }

    /// Finds messages whose text contains `query` (case-insensitive), newest first.
    public func searchMessages(_ query: String, limit: Int = 30) throws -> [Message] {
        // LIKE ignores case for ASCII letters only, but is faster.
        guard query.utf8.allSatisfy({ $0 < 0x80 }) else {
            return try db.query("""
                SELECT m.* FROM messages m JOIN rooms r ON r.id = m.room_id
                WHERE r.deleted_at IS NULL AND contains_text(m.body, ?) ORDER BY m.created_at DESC LIMIT ?
                """, [query, limit]).map(Self.message)
        }
        let escaped = query.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
        return try db.query("""
            SELECT m.* FROM messages m JOIN rooms r ON r.id = m.room_id
            WHERE r.deleted_at IS NULL AND m.body LIKE ? ESCAPE '\\' ORDER BY m.created_at DESC LIMIT ?
            """, ["%\(escaped)%", limit]).map(Self.message)
    }

    // MARK: Tool calls

    public func recordToolCall(taskID: String, roomID: String, callID: String, title: String?, kind: String?, status: String) throws {
        let now = Date.now
        try db.run("""
            INSERT INTO tool_calls(task_id, room_id, call_id, title, kind, status, started_at, updated_at) VALUES(?,?,?,?,?,?,?,?)
            ON CONFLICT(task_id, call_id) DO UPDATE SET status = excluded.status, updated_at = excluded.updated_at,
              title = CASE WHEN ? IS NULL THEN tool_calls.title ELSE excluded.title END,
              kind = CASE WHEN ? IS NULL THEN tool_calls.kind ELSE excluded.kind END
            """, [taskID, roomID, callID, title ?? "Tool", kind ?? "other", status, now, now, title, kind])
    }

    /// Keep empty and small logs on the writer. The room index makes the
    /// probe bounded even after years of tool activity.
    func shortToolLog(roomID: String) throws -> [ToolCallRecord]? {
        guard !db.hasOpenTransaction,
              try db.query("SELECT 1 FROM tool_calls WHERE room_id = ? LIMIT 1 OFFSET 512", [roomID]).isEmpty
        else { return nil }
        return try toolCalls(roomID: roomID)
    }

    public func toolCalls(roomID: String) throws -> [ToolCallRecord] {
        try toolLog("SELECT * FROM tool_calls WHERE room_id = ? ORDER BY id", roomID)
    }

    public func toolCalls(taskID: String) throws -> [ToolCallRecord] {
        try toolLog("SELECT * FROM tool_calls WHERE task_id = ? ORDER BY id", taskID)
    }

    private func toolLog(_ query: String, _ id: String) throws -> [ToolCallRecord] {
        var calls: [ToolCallRecord] = []
        try db.forEachRow(query, [id]) { row in
            calls.append(ToolCallRecord(
                id: Int64(row.int("id") ?? 0), taskID: row.string("task_id") ?? "", roomID: row.string("room_id") ?? "",
                callID: row.string("call_id") ?? "", title: row.string("title") ?? "", kind: row.string("kind") ?? "",
                status: row.string("status") ?? "", startedAt: row.date("started_at") ?? .now,
                updatedAt: row.date("updated_at") ?? .now))
        }
        return calls
    }

    public func updateMessage(id: String, body: String, complete: Bool) throws {
        guard !writerRetired else { throw ShadowError.cancelled }
        defer { changes.mark(id) }
        // A delayed checkpoint of streamed text must not undo quit settlement.
        try db.run("UPDATE messages SET body = ?, complete = ? WHERE id = ? AND (complete = 0 OR ?)",
                   [body, complete, id, complete])
    }

    // MARK: Tasks

    private static func task(_ row: SQLRow) -> TaskRecord? {
        guard let state = TaskState(rawValue: row.string("state") ?? "") else { return nil }
        let budget = row.string("budget")
        var task = TaskRecord(id: row.string("id") ?? "", workspaceID: row.string("workspace_id") ?? "",
                              roomID: row.string("room_id") ?? "", ownerAgentID: row.string("owner_agent_id") ?? "",
                              correlationID: row.string("correlation_id") ?? "", objective: row.string("objective") ?? "",
                              constraints: row.string("constraints") ?? "", expectedOutput: row.string("expected_output") ?? "",
                              dependencies: list(String.self, row.string("dependencies")),
                              budget: budget == standardBudgetJSON ? .standard : decode(Budget.self, budget, default: .standard),
                              completionCondition: row.string("completion_condition") ?? "", state: state,
                              createdAt: row.date("created_at") ?? .now)
        task.updatedAt = row.date("updated_at") ?? task.createdAt
        task.dispatchedAt = row.date("dispatched_at")
        task.finishedAt = row.date("finished_at")
        task.turnsUsed = row.int("turns_used") ?? 0
        task.tokensUsed = row.int("tokens_used") ?? 0
        task.resultSummary = row.string("result_summary")
        task.failureReason = row.string("failure_reason")
        task.branchID = row.string("branch_id") ?? Branch.main
        task.revisionOf = row.string("revision_of")
        task.plan = list(PlanStep.self, row.string("plan"))
        task.attentionClearedAt = row.date("attention_cleared_at")
        return task
    }

    public func task(_ id: String) throws -> TaskRecord? {
        try db.query("SELECT * FROM tasks WHERE id = ?", [id]).first.flatMap(Self.task)
    }

    public func tasks(roomID: String? = nil, limit: Int = 200) throws -> [TaskRecord] {
        let rows = try roomID.map { try db.query("SELECT * FROM tasks WHERE room_id = ? ORDER BY created_at DESC LIMIT ?", [$0, limit]) }
            ?? db.query("SELECT * FROM tasks ORDER BY created_at DESC LIMIT ?", [limit])
        return rows.compactMap(Self.task)
    }

    /// A quit decision must not depend on the last UI refresh or the history limit.
    func inProgressCount() throws -> Int {
        try db.query("""
            SELECT COUNT(*) AS n FROM tasks WHERE state IN ('queued','running','awaiting_approval')
            """).first?.int("n") ?? 0
    }

    private enum Work: String {
        case tasks, approvals

        var outstanding: String {
            switch self {
            case .tasks: "state IN ('queued','running','paused','awaiting_approval')"
            case .approvals: "state = 'pending'"
            }
        }
    }

    private static func earlier(_ a: SQLRow, _ b: SQLRow) -> Bool {
        let first = a.double("created_at") ?? 0
        let second = b.double("created_at") ?? 0
        if first != second { return first < second }
        return (a.int("seq") ?? 0) < (b.int("seq") ?? 0)
    }

    package static let displayHistoryLimit = 200

    /// The history limit never applies to live work. A single snapshot also prevents
    /// a task finishing between two reads from disappearing or showing up twice.
    private func openRows(_ work: Work, roomID: String?, includeHistory: Bool, approvalKeysOnly: Bool = false) throws -> [SQLRow] {
        let scope = roomID == nil ? "" : "room_id = ?1 AND "
        let fields = approvalKeysOnly ? "id, agent_id, created_at, state" : "*"
        let select = "SELECT rowid AS seq, \(fields) FROM \(work.rawValue)"
        // Only sort keys in SQLite. Sorting complete edits can spill both
        // versions of every file onto a different, possibly full, volume.
        let completed = """
            rowid IN (
                SELECT rowid FROM \(work.rawValue) WHERE \(scope)NOT (\(work.outstanding))
                ORDER BY created_at DESC, rowid DESC LIMIT \(Self.displayHistoryLimit)
            )
            """
        if work == .tasks, let roomID {
            // The room index already delivers tasks in timestamp and row order.
            let filter = includeHistory ? "\(work.outstanding) OR \(completed)" : work.outstanding
            return try db.query("""
                \(select) WHERE \(scope)(\(filter)) ORDER BY created_at DESC, rowid DESC
                """, [roomID])
        }
        let history = includeHistory ? "UNION ALL \(select) WHERE \(completed)" : ""
        var rows = try db.query("""
            \(select) WHERE \(scope)\(work.outstanding)
            \(history)
            """, roomID.map { [$0] } ?? [])
        rows.sort { Self.earlier($1, $0) }
        return rows
    }

    /// Only use an already materialized, all-paused queue. A global list
    /// with completed tasks can omit older room-specific history. Filtering
    /// the complete queue retains the persisted timestamp and rowid order.
    private func pausedQueue(containing roomID: String) throws -> TaskSnapshot? {
        guard let saved = taskSnapshot, saved.base.count > 512, saved.addedIDs.isEmpty,
              saved.changes == db.taskChanges,
              try db.query("PRAGMA data_version").first?.int("data_version") == saved.dataVersion else { return nil }
        var count = 0
        for task in saved.base {
            guard task.state == .paused else { return nil }
            if task.roomID == roomID { count += 1 }
        }
        return count > 512 ? saved : nil
    }

    /// Keep the probe and read in one actor turn. A small room can use
    /// the warm writer even when other rooms have long task histories.
    func shortTasks(roomID: String?) throws -> [TaskRecord]? {
        if let roomID {
            guard !db.hasOpenTransaction, !writerRetired else { return nil }
            if try !db.query("SELECT 1 FROM tasks WHERE room_id = ? LIMIT 1 OFFSET 512", [roomID]).isEmpty {
                return try pausedQueue(containing: roomID)?.base.filter { $0.roomID == roomID }
            }
            return try openTasks(roomID: roomID, includeHistory: true)
        }
        guard !db.hasOpenTransaction, !writerRetired else { return nil }
        // taskChanges covers this handle. data_version also catches writes
        // through another connection. A rolled-back batch never advances us.
        let version = try db.query("PRAGMA data_version").first?.int("data_version")
        if let saved = taskSnapshot, saved.changes == db.taskChanges, saved.dataVersion == version {
            guard !saved.addedIDs.isEmpty else { return saved.base }
            let added = try db.query("SELECT * FROM tasks ORDER BY rowid DESC LIMIT ?", [saved.addedIDs.count])
                .compactMap(Self.task)
            if saved.matches(added),
               try db.query("PRAGMA data_version").first?.int("data_version") == version {
                let combined = added + saved.base
                taskSnapshot = TaskSnapshot(base: combined, dataVersion: saved.dataVersion, changes: saved.changes)
                return combined
            }
        }
        taskSnapshot = nil
        guard try !needsSnapshot(historyIn: nil) else { return nil }
        let tasks = try openTasks(includeHistory: true)
        if let version {
            taskSnapshot = TaskSnapshot(base: tasks, dataVersion: version, changes: db.taskChanges)
        }
        return tasks
    }

    func openTasks(roomID: String? = nil, includeHistory: Bool = false) throws -> [TaskRecord] {
        try openRows(.tasks, roomID: roomID, includeHistory: includeHistory).compactMap(Self.task)
    }

    package enum ReplyIssue: Sendable, Equatable {
        case interrupted, cancelled, failed

        package init?(state: TaskState, failureReason: String?) {
            guard state.isTerminal, state != .succeeded else { return nil }
            let reason = failureReason ?? ""
            if reason.hasPrefix("Interrupted") || reason.hasPrefix("Stopped because ShadowCode quit") {
                self = .interrupted
            } else {
                self = state == .cancelled ? .cancelled : .failed
            }
        }
    }

    /// Recovery closes the stream even when its reply is partial. Read only the
    /// status of visible agent replies outside the room's recent task list.
    func olderReplyIssues(roomID: String, messages: [Message], listed: [TaskRecord]) throws -> [String: ReplyIssue] {
        let known = Set(listed.map(\.id))
        let ids = Set(messages.compactMap { message -> String? in
            guard case .agent = message.sender, let id = message.taskID, !known.contains(id) else { return nil }
            return id
        })
        guard !ids.isEmpty else { return [:] }
        var issues: [String: ReplyIssue] = [:]
        try db.forEachRow("""
            SELECT t.id, t.state, substr(t.failure_reason, 1, 64) AS reason
            FROM json_each(?) r CROSS JOIN tasks t ON t.id = r.value
            WHERE t.room_id = ? AND t.state IN ('failed', 'cancelled')
            """, [Self.json(ids), roomID]) { row in
            guard let id = row.string("id"), let state = TaskState(rawValue: row.string("state") ?? "") else { return }
            issues[id] = ReplyIssue(state: state, failureReason: row.string("reason"))
        }
        return issues
    }

    /// An earlier submission can dispatch last. On overflow, rank just the
    /// keys in this room and read one winning task per agent, including clears.
    func planTasks(roomID: String) throws -> [TaskRecord] {
        try db.query("""
            SELECT * FROM tasks WHERE rowid IN (
                SELECT seq FROM (
                    SELECT rowid AS seq, ROW_NUMBER() OVER (
                        PARTITION BY owner_agent_id
                        ORDER BY (state IN ('running','awaiting_approval')) DESC,
                                 COALESCE(dispatched_at, created_at) DESC, created_at DESC, rowid DESC
                    ) AS position
                    FROM tasks WHERE room_id = ?
                      AND (state IN ('running','awaiting_approval') OR dispatched_at IS NOT NULL OR plan <> '[]')
                ) WHERE position = 1
            )
            """, [roomID]).compactMap(Self.task)
    }

    /// Returns an existing non-cancelled, non-failed retry of `taskID`, if one already exists.
    /// Prevents duplicate retries of the same interrupted or failed task.
    public func existingRetry(for taskID: String, roomID: String, agentID: String) throws -> TaskRecord? {
        // Search the entire correlation before limiting the result. A later
        // task may depend on this job without being a retry of its objective.
        let rows = try db.query("""
            SELECT candidate.* FROM tasks AS candidate
            JOIN tasks AS original ON original.id = ? AND candidate.correlation_id = original.correlation_id
            WHERE candidate.room_id = ? AND candidate.owner_agent_id = ? AND candidate.branch_id = original.branch_id
              AND candidate.id != original.id AND candidate.state NOT IN (?, ?)
              AND EXISTS (SELECT 1 FROM json_each(candidate.dependencies) WHERE value = original.id)
            ORDER BY candidate.created_at DESC, candidate.id DESC LIMIT 1
            """, [taskID, roomID, agentID, TaskState.cancelled.rawValue, TaskState.failed.rawValue])
        return rows.first.flatMap(Self.task)
    }

    public func transitions(taskID: String) throws -> [TaskTransition] {
        try db.query("SELECT * FROM task_transitions WHERE task_id = ? ORDER BY id", [taskID]).compactMap { row in
            guard let to = TaskState(rawValue: row.string("to_state") ?? "") else { return nil }
            return TaskTransition(taskID: taskID, from: row.string("from_state").flatMap(TaskState.init(rawValue:)), to: to,
                                  at: row.date("at") ?? .now, reason: row.string("reason") ?? "")
        }
    }

    /// Resolve the standing limits in one statement so a settings change
    /// cannot interleave three separate reads while a turn is being prepared.
    func turnContext(in room: Room, budget: Budget?) throws -> ([AgentRecord], Budget) {
        let members = try agents().filter { room.agentIDs.contains($0.id) }
        if let override = budget ?? room.budget { return (members, override) }
        let row = try db.query("""
            SELECT (SELECT value FROM settings WHERE key = 'budget.max_turns') AS turns,
                   (SELECT value FROM settings WHERE key = 'budget.max_tokens') AS tokens,
                   (SELECT value FROM settings WHERE key = 'budget.deadline_seconds') AS seconds
            """).first
        var limits = Budget.standard
        if let turns = row?.string("turns").flatMap(Int.init) { limits.maxTurns = turns }
        if let tokens = row?.string("tokens").flatMap(Int.init) { limits.maxTokens = tokens }
        if let seconds = row?.string("seconds").flatMap(Int.init) { limits.deadlineSeconds = seconds }
        return (members, limits)
    }

    /// The message, its complete audience, initial states and any new branch are one user action.
    /// Recheck the room inside the write transaction, after the caller's asynchronous preparation.
    func commitTurn(_ tasks: [TaskRecord], message: Message?, in expected: Room, branch: Branch?,
                    revising messageID: String? = nil, clearDraftThrough: Date? = nil) throws -> [Admission] {
        #if SHADOWCODE_ROOM_PROBE
        RoomTrace.mark("writer.enter")
        #endif
        let previous = db.taskChanges
        let committed: [Admission] = try db.transaction {
            guard let current = try room(expected.id), !current.isArchived,
                  current.revision == expected.revision, current.activeBranchID == expected.activeBranchID,
                  current.agentIDs == expected.agentIDs, !tasks.isEmpty,
                  tasks.allSatisfy({ $0.roomID == current.id && current.agentIDs.contains($0.ownerAgentID)
                                    && $0.branchID == (branch?.id ?? current.activeBranchID) }) else {
                throw ShadowError.conflict("The room changed. Review the participants and try again.")
            }
            if var branch {
                guard branch.roomID == current.id, branch.parentID == current.activeBranchID,
                      try openTasks(roomID: current.id).allSatisfy({ $0.state == .paused }) else {
                    throw ShadowError.conflict("The conversation changed. Wait for pending replies before revising it.")
                }
                if let messageID { branch.forkAfterMessageID = try predecessor(of: messageID, in: current) }
                try insertBranch(branch)
            }
            #if SHADOWCODE_ROOM_PROBE
            RoomTrace.mark("serialize.message")
            #endif
            if let message { try insert(message) }
            if let cutoff = clearDraftThrough {
                try saveDraftInTransaction(Draft(roomID: current.id, body: "", updatedAt: cutoff))
            }
            #if SHADOWCODE_ROOM_PROBE
            RoomTrace.mark("serialize.tasks")
            #endif
            return try tasks.map { task in
                try insertTask(task)
                return admission(current.paused
                    ? try transitionInTransaction(task.id, to: .paused, reason: "The room is paused.")
                    : task)
            }
        }
        extendTaskSnapshot(committed, after: previous)
        return committed
    }

    private func extendTaskSnapshot(_ committed: [Admission], after previous: Int64) {
        guard let count = taskSnapshot?.addedIDs.count, let baseCount = taskSnapshot?.base.count else { return }
        let pending = count + committed.count
        // One insert and one transition per new paused task. Any extra
        // mutation, including a change caused by a trigger, invalidates it.
        // Keep at most two pages and never fetch more than one at a time.
        guard taskSnapshot?.changes == previous, pending <= 512, baseCount + pending <= 1_024,
              db.taskChanges &- previous == Int64(committed.count * 2),
              committed.allSatisfy({ $0.task.state == .paused }) else {
            taskSnapshot = nil
            return
        }
        taskSnapshot?.addedIDs.append(contentsOf: committed.map { $0.task.id })
        taskSnapshot?.changes = db.taskChanges
    }

    /// Both the version check and the write must see the same room, even
    /// if switching versions races a Resume or Retry click.
    private func activeRoom(for task: TaskRecord) throws -> Room {
        guard let room = try room(task.roomID), room.workspaceID == task.workspaceID, !room.isArchived else {
            throw ShadowError.conflict("Restore this room before sending work.")
        }
        guard room.activeBranchID == task.branchID else {
            throw ShadowError.conflict("This task belongs to another conversation version. Open its version first.")
        }
        return room
    }

    func resumeTask(_ id: String) throws -> Admission? {
        try db.transaction {
            guard let task = try task(id), task.state == .paused else { return nil }
            _ = try activeRoom(for: task)
            return admission(try transitionInTransaction(id, to: .queued, reason: "Resumed by you."))
        }
    }

    func queueRetry(_ task: TaskRecord, originalID: String) throws -> Admission {
        try db.transaction {
            let room = try activeRoom(for: task)
            guard try participant(task) != nil else {
                throw ShadowError.conflict("The original agent is no longer in this room. Review participants before retrying.")
            }
            try clearAttention(taskID: originalID)
            try insertTask(task)
            return admission(room.paused
                ? try transitionInTransaction(task.id, to: .paused, reason: "The room is paused.")
                : task)
        }
    }

    /// The activity list is newest first. Recover selected work in submission
    /// order, without also restarting unrelated manual pauses or other versions.
    func resumeHeld(_ ids: Set<String>) throws -> [Admission] {
        guard !ids.isEmpty else { return [] }
        return try db.transaction {
            try db.query("""
                SELECT t.id FROM tasks t JOIN rooms r ON r.id = t.room_id AND r.workspace_id = t.workspace_id
                WHERE t.state = 'paused' AND t.dispatched_at IS NULL AND t.branch_id = r.active_branch_id
                  AND r.deleted_at IS NULL AND r.archived_at IS NULL AND r.paused = 0
                ORDER BY t.rowid
                """).compactMap { row in
                    guard let id = row.string("id"), ids.contains(id) else { return nil }
                    return admission(try transitionInTransaction(id, to: .queued, reason: "Resumed after reopening."))
                }
        }
    }

    public func createTask(_ task: TaskRecord, message: Message?) throws {
        try db.transaction {
            if let message { try insert(message) }
            try insertTask(task)
        }
    }

    private func insertTask(_ task: TaskRecord) throws {
        try db.run("""
            INSERT INTO tasks(id, workspace_id, room_id, owner_agent_id, correlation_id, objective, constraints,
              expected_output, dependencies, budget, completion_condition, state, created_at, updated_at, branch_id, revision_of)
            VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
            """, [task.id, task.workspaceID, task.roomID, task.ownerAgentID, task.correlationID, task.objective,
                  task.constraints, task.expectedOutput, Self.stringList(task.dependencies),
                  task.budget == .standard ? Self.standardBudgetJSON : Self.json(task.budget),
                  task.completionCondition, task.state.rawValue, task.createdAt, task.updatedAt, task.branchID, task.revisionOf])
        try db.run("INSERT INTO task_transitions(task_id, from_state, to_state, at, reason) VALUES(?,?,?,?,?)",
                   [task.id, SQLValue.null, task.state.rawValue, task.createdAt, "Created"])
    }

    /// Queued turns can outlive the agent's membership. Never mark such a turn dispatched.
    func beginTurn(_ task: TaskRecord, ticket: TurnTicket, agentName: String) throws -> Bool {
        try db.transaction {
            // A Pause followed by Resume can leave the state queued again.
            // Only the new ticket may dispatch, at its new place in line.
            guard ticket.id == task.id, try db.query("""
                SELECT id FROM task_transitions WHERE task_id = ? ORDER BY id DESC LIMIT 1
                """, [task.id]).first?.int("id") == Int(ticket.transition) else { return false }
            guard try participant(task) != nil else {
                let reason = "The selected agent is no longer in this room. Review participants before retrying."
                _ = try transitionInTransaction(task.id, to: .failed, reason: reason, failureReason: reason)
                return false
            }
            _ = try transitionInTransaction(task.id, to: .running, reason: "Sent to \(agentName).", dispatch: true)
            return true
        }
    }

    private func participant(_ task: TaskRecord) throws -> SQLRow? {
        try db.query("""
            SELECT a.kind, a.executable_path, a.model_id, a.autonomy, a.allow_commands,
                   (SELECT value FROM settings WHERE key = 'agents.allow_commands') AS standing
            FROM room_agents ra JOIN agents a ON a.id = ra.agent_id JOIN rooms r ON r.id = ra.room_id
            WHERE ra.room_id = ? AND ra.agent_id = ? AND r.deleted_at IS NULL AND a.removed_at IS NULL
              AND r.workspace_id = ? AND r.active_branch_id = ? AND r.archived_at IS NULL
            """, [task.roomID, task.ownerAgentID, task.workspaceID, task.branchID]).first
    }

    /// Check the launch target, membership and effective permission in one snapshot.
    /// Edits to instructions affect future requests, not work already in progress.
    func validateDispatch(_ task: TaskRecord, agent: AgentRecord, allowCommands: Bool) throws {
        guard let row = try participant(task) else {
            throw ShadowError.conflict("The selected agent left the room before the message could be sent.")
        }
        guard row.string("kind") == agent.kind.rawValue, row.string("executable_path") == agent.executablePath,
              row.string("model_id") == agent.modelID else {
            throw ShadowError.conflict("The agent’s program or model changed. Review the agent and retry.")
        }
        let (mode, override) = Self.access(row)
        let allowed = mode != .readOnly && (override ?? (row.string("standing") == "1"))
        guard mode == agent.autonomy, allowed == allowCommands else {
            throw ShadowError.conflict("The agent’s permissions changed. Review the message and retry with the new permissions.")
        }
    }

    /// Moves a task to `next` if the state machine allows it, recording why. `dispatch`
    /// marks the moment the prompt is about to be sent; it is stored in the same
    /// transaction, so after a crash ShadowCode knows the agent may already have acted.
    @discardableResult
    public func transition(_ id: String, to next: TaskState, reason: String, dispatch: Bool = false,
                           resultSummary: String? = nil, failureReason: String? = nil) throws -> TaskRecord {
        try db.transaction {
            try transitionInTransaction(id, to: next, reason: reason, dispatch: dispatch, resultSummary: resultSummary,
                                        failureReason: failureReason)
        }
    }

    private func transitionInTransaction(_ id: String, to next: TaskState, reason: String, dispatch: Bool = false,
                                         resultSummary: String? = nil, failureReason: String? = nil) throws -> TaskRecord {
        do {
            guard var task = try self.task(id) else { throw ShadowError.notFound("That task no longer exists.") }
            guard task.state.canMove(to: next) else {
                throw ShadowError.conflict("A task can't go from \(task.state.label) to \(next.label).")
            }
            let now = Date.now
            let from = task.state
            task.state = next
            task.updatedAt = now
            if dispatch { task.dispatchedAt = now }
            if next.isTerminal { task.finishedAt = now }
            if let resultSummary { task.resultSummary = resultSummary }
            if let failureReason { task.failureReason = failureReason }
            guard try db.run("""
                UPDATE tasks SET state = ?, updated_at = ?, dispatched_at = ?, finished_at = ?, result_summary = ?,
                  failure_reason = ? WHERE id = ?
                """, [next.rawValue, now, task.dispatchedAt, task.finishedAt, task.resultSummary, task.failureReason, id]) == 1,
                  try db.run("INSERT INTO task_transitions(task_id, from_state, to_state, at, reason) VALUES(?,?,?,?,?)",
                             [id, from.rawValue, next.rawValue, now, reason]) == 1 else {
                throw ShadowError.conflict("The task change was not recorded. Try again.")
            }
            return task
        }
    }

    /// The agent's latest plan for the task (bounded by the session to 50 steps).
    public func savePlan(taskID: String, steps: [PlanStep]) throws {
        try db.run("UPDATE tasks SET plan = ? WHERE id = ?", [Self.json(Array(steps.prefix(50))), taskID])
    }

    /// Takes a failure off the Inbox. Only failed tasks need attention.
    public func clearAttention(taskID: String) throws {
        try db.run("UPDATE tasks SET attention_cleared_at = ? WHERE id = ? AND attention_cleared_at IS NULL", [Date.now, taskID])
    }

    public func recordUsage(taskID: String, turns: Int, tokens: Int) throws {
        guard !writerRetired else { throw ShadowError.cancelled }
        try db.run("UPDATE tasks SET turns_used = ?, tokens_used = ?, updated_at = ? WHERE id = ?", [turns, tokens, Date.now, taskID])
    }

    public struct RecoveryReport: Sendable, Equatable {
        public var interrupted: [String] = []
        public var held: [String] = []
        public var expiredApprovals: [String] = []
        /// The previous run ended without ShadowCode's own shutdown (a crash, a force quit,
        /// or the Mac losing power).
        public var uncleanExit = false
        public var isEmpty: Bool { interrupted.isEmpty && held.isEmpty && expiredApprovals.isEmpty && !uncleanExit }
        public init(interrupted: [String] = [], held: [String] = [], expiredApprovals: [String] = [], uncleanExit: Bool = false) {
            self.interrupted = interrupted; self.held = held; self.expiredApprovals = expiredApprovals; self.uncleanExit = uncleanExit
        }
    }

    /// Run once at launch, before any agent starts. Work that was sent to an agent but
    /// not finished is marked failed and never re-sent automatically (the agent may have
    /// acted already); work that was never sent is paused for the user to resume.
    public func recoverAfterRestart() throws -> RecoveryReport {
        try settleInterruptedWork(quitting: false)
    }

    /// Settle all turns, approval cards and partial replies in the same transaction.
    /// A failed commit must leave the running marker set so launch can repair it.
    func settleInterruptedWork(quitting: Bool, replies: [String: String] = [:]) throws -> RecoveryReport {
        defer { changes.mark() }
        let hold = quitting
            ? "ShadowCode quit before this was sent. Resume it when you're ready."
            : "ShadowCode restarted before this was sent. Resume it when you're ready."
        let reason = quitting
            ? "Stopped because ShadowCode quit. It isn't re-sent automatically, because the agent may already have acted."
            : "Interrupted: ShadowCode stopped unexpectedly while this was running. It was not retried automatically, because the agent may already have acted."
        return try db.transaction {
            var report = RecoveryReport()
            let now = Date.now
            for row in try db.query("SELECT id, state, dispatched_at FROM tasks WHERE state IN ('queued','running','awaiting_approval')") {
                guard let id = row.string("id"), let state = TaskState(rawValue: row.string("state") ?? "") else { continue }
                if state == .queued && row.date("dispatched_at") == nil {
                    try db.run("UPDATE tasks SET state = 'paused', updated_at = ? WHERE id = ?", [now, id])
                    try db.run("INSERT INTO task_transitions(task_id, from_state, to_state, at, reason) VALUES(?,?,?,?,?)",
                               [id, state.rawValue, "paused", now, hold])
                    report.held.append(id)
                } else {
                    try db.run("UPDATE tasks SET state = 'failed', updated_at = ?, finished_at = ?, failure_reason = ? WHERE id = ?",
                               [now, now, reason, id])
                    try db.run("INSERT INTO task_transitions(task_id, from_state, to_state, at, reason) VALUES(?,?,?,?,?)",
                               [id, state.rawValue, "failed", now, reason])
                    report.interrupted.append(id)
                }
            }
            for row in try db.query("SELECT id FROM approvals WHERE state = 'pending'") {
                if let id = row.string("id") { report.expiredApprovals.append(id) }
            }
            try db.run("UPDATE approvals SET state = 'expired', decided_at = ? WHERE state = 'pending'", [now])
            for (id, body) in replies {
                try db.run("UPDATE messages SET body = ? WHERE id = ? AND complete = 0", [body, id])
            }
            try db.run("UPDATE messages SET complete = 1 WHERE complete = 0")
            return report
        }
    }

    // MARK: Approvals

    /// Titles stored by older versions weren't redacted, so they are here.
    // Cache only titles verified to be unchanged by redaction. Never retain a raw
    // secret or reuse a result for different bytes, even for canonically equal strings.
    private var safeTitles = Set<Data>()
    private func safeTitle(_ title: String) -> String {
        guard title.utf8.count <= 512 else { return Redactor.redact(title) }
        let bytes = Data(title.utf8)
        if safeTitles.contains(bytes) { return title }
        let safe = Redactor.redact(title)
        if safe.utf8.elementsEqual(title.utf8) {
            if safeTitles.count >= 2048 { safeTitles.removeAll(keepingCapacity: true) }
            safeTitles.insert(bytes)
        }
        return safe
    }

    private func approval(_ row: SQLRow) -> ApprovalRequest? {
        Self.decodeApproval(row, title: safeTitle(row.string("title") ?? ""))
    }

    private static func decodeApproval(_ row: SQLRow, title: String) -> ApprovalRequest? {
        guard let kind = ApprovalKind(rawValue: row.string("kind") ?? ""),
              let state = ApprovalState(rawValue: row.string("state") ?? "") else { return nil }
        return ApprovalRequest(id: row.string("id") ?? "", taskID: row.string("task_id") ?? "", agentID: row.string("agent_id") ?? "",
                               roomID: row.string("room_id") ?? "", kind: kind, title: title,
                               detail: row.string("detail") ?? "", diffs: decode([FileDiff].self, row.string("diffs"), default: []),
                               options: decode([ApprovalOption].self, row.string("options"), default: []), state: state,
                               createdAt: row.date("created_at") ?? .now, decidedAt: row.date("decided_at"),
                               decision: row.string("decision"), expiresAt: row.date("expires_at"))
    }

    /// Stores the request and moves its task to awaiting approval together. The title and detail
    /// are kept redacted; later reasons and Activity reuse this title.
    public func openApproval(_ approval: ApprovalRequest) throws {
        let title = Redactor.redact(approval.title)
        try db.transaction {
            try db.run("""
                INSERT INTO approvals(id, task_id, agent_id, room_id, kind, title, detail, diffs, options, state, created_at, expires_at)
                VALUES(?,?,?,?,?,?,?,?,?,?,?,?)
                """, [approval.id, approval.taskID, approval.agentID, approval.roomID, approval.kind.rawValue, title,
                      Redactor.redact(approval.detail), Self.json(approval.diffs), Self.json(approval.options), approval.state.rawValue,
                      approval.createdAt, approval.expiresAt])
            _ = try transitionInTransaction(approval.taskID, to: .awaitingApproval, reason: "Asked to: \(title)")
        }
    }

    /// Records the decision (before the agent hears it) and returns the task to running.
    /// Refuses a second decision for the same request.
    @discardableResult
    public func decide(approvalID: String, optionID: String, approved: Bool) throws -> ApprovalRequest {
        try db.transaction {
            guard var approval = try db.query("SELECT * FROM approvals WHERE id = ?", [approvalID]).first.flatMap(self.approval) else {
                throw ShadowError.notFound("That approval request no longer exists.")
            }
            guard approval.state == .pending else {
                throw ShadowError.conflict(approval.state == .expired ? "This request expired and was denied. Ask the agent to try again." : "This request was already answered.")
            }
            if let deadline = approval.expiresAt, deadline <= .now {
                throw ShadowError.conflict("This request expired. Ask the agent to try again.")
            }
            try requireAvailableApprovals([approvalID], roomID: approval.roomID)
            approval.state = approved ? .approved : .denied
            approval.decidedAt = .now
            approval.decision = optionID
            try db.run("UPDATE approvals SET state = ?, decided_at = ?, decision = ? WHERE id = ?",
                       [approval.state.rawValue, approval.decidedAt, optionID, approvalID])
            _ = try transitionInTransaction(approval.taskID, to: .running, reason: approved ? "Approved: \(approval.title)" : "Denied: \(approval.title)")
            return approval
        }
    }

    /// Expires one pending request (its time ran out); the caller tells the agent "no".
    /// Returns false if it was answered first.
    public func expireApproval(_ id: String) throws -> ApprovalRequest? {
        try db.transaction {
            guard var approval = try db.query("SELECT * FROM approvals WHERE id = ?", [id]).first.flatMap(self.approval),
                  approval.state == .pending else { return nil }
            approval.state = .expired
            approval.decidedAt = .now
            try db.run("UPDATE approvals SET state = 'expired', decided_at = ? WHERE id = ?", [approval.decidedAt, id])
            _ = try transitionInTransaction(approval.taskID, to: .running, reason: "Approval expired, so it was denied: \(approval.title)")
            return approval
        }
    }

    /// An approval that never reached the agent is kept as expired. Returns nil if there was none.
    func expireUnsentApproval(_ id: String) throws -> ApprovalRequest? {
        guard !writerRetired else { throw ShadowError.cancelled }
        return try db.transaction {
            guard var approval = try db.query("SELECT * FROM approvals WHERE id = ?", [id]).first.flatMap(self.approval),
                  approval.state == .approved else { return nil }
            approval.state = .expired
            approval.decision = nil
            try db.run("UPDATE approvals SET state = 'expired', decision = NULL WHERE id = ?", [id])
            return approval
        }
    }

    /// Ends a pending request without a decision (the task was stopped).
    public func expireApprovals(taskID: String) throws {
        try db.run("UPDATE approvals SET state = 'expired', decided_at = ? WHERE task_id = ? AND state = 'pending'", [Date.now, taskID])
    }

    public func approvals(roomID: String? = nil, pendingOnly: Bool = false) throws -> [ApprovalRequest] {
        try openRows(.approvals, roomID: roomID, includeHistory: !pendingOnly).compactMap(self.approval)
    }

    func pendingApproval(_ id: String) throws -> ApprovalRequest? {
        try db.query("SELECT * FROM approvals WHERE id = ? AND state = 'pending'", [id]).first.flatMap(self.approval)
    }

    public func approvals(taskID: String) throws -> [ApprovalRequest] {
        var rows = try db.query("SELECT rowid AS seq, * FROM approvals WHERE task_id = ?", [taskID])
        rows.sort(by: Self.earlier)
        return rows.compactMap(self.approval)
    }

    /// Records that these approved requests took effect. Call it when their turn settles, with the
    /// requests whose result was checked. Requests that were not approved are ignored.
    func recordCompletedApprovals(_ ids: [String]) throws {
        guard !ids.isEmpty else { return }
        try db.transaction {
            try db.execute(Self.completionTable)
            for id in ids {
                try db.run("""
                    INSERT OR IGNORE INTO completed_approvals(approval_id, completed_at)
                    SELECT id, ? FROM approvals WHERE id = ? AND state = 'approved'
                    """, [Date.now, id])
            }
        }
    }

    /// The approved requests of a task that are known to have taken effect.
    func completedApprovals(taskID: String) throws -> Set<String> {
        guard try !db.query("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'completed_approvals'").isEmpty else { return [] }
        return Set(try db.query("""
            SELECT c.approval_id FROM completed_approvals c JOIN approvals a ON a.id = c.approval_id WHERE a.task_id = ?
            """, [taskID]).compactMap { $0.string("approval_id") })
    }

    /// Avoid opening the display reader for an empty inbox. A conflict
    /// needs two proposals. Neither check loads any file contents.
    func hasApprovalsForDisplay(comparing: Bool = false) throws -> Bool {
        if db.hasOpenTransaction { return true }
        return try !db.query("SELECT 1 FROM approvals LIMIT 1 OFFSET ?", [comparing ? 1 : 0]).isEmpty
    }

    struct EditReview: Sendable {
        let roomID: String
        let rows: [SQLRow]
        let agents: [String: AgentRecord]
        let resolved: Set<String>

        private static func isActive(_ row: SQLRow) -> Bool {
            let state = row.string("state")
            return state == "pending" || state == "approved"
        }

        /// Approval contents are immutable. Check the status and membership
        /// of both authors' proposals in the save transaction without reading
        /// the full file contents into memory again.
        static func stillCurrent(_ ids: Set<String>, in current: [SQLRow], comparing review: EditReview?) -> Bool {
            let selected = current.filter { ids.contains($0.string("id") ?? "") }
            guard selected.count == ids.count, selected.allSatisfy(isActive) else { return false }
            guard let review else { return true }
            let authors = Set(selected.compactMap { $0.string("agent_id") })
            func active(_ rows: [SQLRow]) -> [String: String] {
                var states: [String: String] = [:]
                for row in rows where isActive(row) && authors.contains(row.string("agent_id") ?? "") {
                    if let id = row.string("id") { states[id] = row.string("state") }
                }
                return states
            }
            return active(review.rows) == active(current)
        }

        func conflicts(at path: String? = nil) async -> [EditConflict] {
            let approvals = rows.filter(Self.isActive).compactMap { Store.decodeApproval($0, title: Redactor.redact($0.string("title") ?? "")) }
            return EditConflictDetector.detect(approvals: approvals, agents: agents, roomID: roomID, at: path)
                .filter { !resolved.contains($0.id) }
        }
    }

    /// A retained read transaction may predate this save. Fall back to
    /// the writer in that case. The journal still validates both authors.
    func currentReview(roomID: String) throws -> EditReview? {
        if db.hasOpenTransaction { return nil }
        return try editReview(roomID: roomID)
    }

    /// Release the read transaction before comparing file contents.
    func editReview(roomID: String) throws -> EditReview {
        try db.transaction(readOnly: true) {
            EditReview(roomID: roomID, rows: try openRows(.approvals, roomID: roomID, includeHistory: true),
                       agents: Dictionary(uniqueKeysWithValues: try agentDirectory().map { ($0.id, $0) }),
                       resolved: try activeConflictIDs(roomID: roomID))
        }
    }

    // MARK: Conflict resolutions

    /// Where a conflict resolution stands. `applying` is written before the file is replaced,
    /// so a relaunch can tell whether the new bytes reached the disk.
    /// `settled` is an applied resolution older than the Undo list: its text is dropped and the
    /// row is kept only so its review stays closed.
    /// `unchecked` was `applying` when ShadowCode stopped, and its file couldn't be read since. It
    /// holds back no approval and closes no review; each launch looks again.
    public enum ConflictResolutionState: String, Sendable {
        case applying, applied, undone, settled, unchecked
    }

    /// How many applied resolutions keep their full text (the Undo list), and how many undone
    /// ones are kept at all.
    public static let conflictHistoryLimit = 20

    private static func conflictResolution(_ row: SQLRow) -> ResolvedEditConflict? {
        guard let id = row.string("id"), let choice = EditConflictResolution(rawValue: row.string("choice") ?? "") else { return nil }
        return ResolvedEditConflict(id: id, conflictID: row.string("conflict_id") ?? "", roomID: row.string("room_id") ?? "",
                                    path: row.string("path") ?? "", firstAgentName: row.string("first_agent") ?? "",
                                    secondAgentName: row.string("second_agent") ?? "", choice: choice,
                                    beforeResolutionText: row.string("before_text") ?? "",
                                    afterResolutionText: row.string("after_text") ?? "",
                                    resolvedAt: row.date("resolved_at") ?? .now)
    }

    /// Approval history remains immutable. Suppress only the exact pair
    /// and path while its decision is active, independent of the Undo list limit.
    public func activeConflictIDs(roomID: String) throws -> Set<String> {
        Set(try db.query("""
            SELECT conflict_id FROM conflict_resolutions WHERE room_id = ? AND state IN (?, ?, ?)
            """, [roomID, ConflictResolutionState.applying.rawValue, ConflictResolutionState.applied.rawValue,
                  ConflictResolutionState.settled.rawValue])
            .compactMap { $0.string("conflict_id") })
    }

    /// The journal reserves each request only while the file
    /// exchange is in progress. Discarding a failed save releases it.
    func requireAvailableApprovals(_ ids: Set<String>, roomID: String) throws {
        guard !ids.isEmpty else { return }
        let active = try db.query("""
            SELECT approval_ids FROM conflict_resolutions WHERE state = ? AND room_id = ?
            """, [ConflictResolutionState.applying.rawValue, roomID])
        for row in active {
            let reserved = Self.decode([String].self, row.string("approval_ids"), default: [])
            guard ids.isDisjoint(with: reserved) else {
                throw ShadowError.conflict("An edit from this request is being saved. Wait for the review to finish.")
            }
        }
    }

    /// Records a resolution as `applying` before its file is written.
    public func beginConflictResolution(_ record: ResolvedEditConflict, approvalIDs: [String]) throws {
        try beginConflictResolution(record, approvalIDs: approvalIDs, reviewing: nil)
    }

    func beginConflictResolution(_ record: ResolvedEditConflict, approvalIDs: [String], reviewing review: EditReview?) throws {
        try db.transaction {
            let ids = Set(approvalIDs)
            try requireAvailableApprovals(ids, roomID: record.roomID)
            if !ids.isEmpty {
                let current = try openRows(.approvals, roomID: record.roomID, includeHistory: true, approvalKeysOnly: true)
                guard EditReview.stillCurrent(ids, in: current, comparing: review),
                      try !activeConflictIDs(roomID: record.roomID).contains(record.conflictID) else {
                    throw ShadowError.denied("This review is out of date. Refresh the conflict before writing.")
                }
            }
            try db.run("""
                INSERT INTO conflict_resolutions(id, conflict_id, room_id, path, first_agent, second_agent, choice,
                    before_text, after_text, approval_ids, state, resolved_at) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)
                """, [record.id, record.conflictID, record.roomID, record.path, record.firstAgentName, record.secondAgentName,
                      record.choice.rawValue, record.beforeResolutionText, record.afterResolutionText, Self.json(approvalIDs),
                      ConflictResolutionState.applying.rawValue, record.resolvedAt])
        }
    }

    /// Closes the conflict's still-pending approvals and marks the resolution applied, together.
    /// Returns the approvals it closed with the option chosen for each (nil when expired).
    public func finishConflictResolution(_ id: String) throws -> [(approval: ApprovalRequest, optionID: String?)] {
        try db.transaction {
            guard let row = try db.query("SELECT approval_ids, state FROM conflict_resolutions WHERE id = ?", [id]).first,
                  row.string("state") == ConflictResolutionState.applying.rawValue else {
                throw ShadowError.conflict("That conflict resolution is not waiting to be recorded.")
            }
            var closed: [(approval: ApprovalRequest, optionID: String?)] = []
            let now = Date.now
            for approvalID in Self.decode([String].self, row.string("approval_ids"), default: []) {
                guard var approval = try db.query("SELECT * FROM approvals WHERE id = ?", [approvalID]).first.flatMap(self.approval),
                      approval.state == .pending else { continue }
                let deny = approval.options.first(where: { $0.kind == "reject_once" }) ?? approval.options.first(where: { !$0.allows })
                approval.state = deny == nil ? .expired : .denied
                approval.decidedAt = now
                approval.decision = deny?.id
                try db.run("UPDATE approvals SET state = ?, decided_at = ?, decision = ? WHERE id = ?",
                           [approval.state.rawValue, now, deny?.id, approvalID])
                _ = try transitionInTransaction(approval.taskID, to: .running,
                                                reason: "Denied: \(approval.title)")
                closed.append((approval, deny?.id))
            }
            try db.run("UPDATE conflict_resolutions SET state = ? WHERE id = ?", [ConflictResolutionState.applied.rawValue, id])
            try pruneConflictResolutionsInTransaction()
            return closed
        }
    }

    /// Removes a resolution whose bytes never reached the disk (or were put back).
    public func discardConflictResolution(_ id: String) throws {
        try db.run("DELETE FROM conflict_resolutions WHERE id = ? AND state IN (?, ?)",
                   [id, ConflictResolutionState.applying.rawValue, ConflictResolutionState.unchecked.rawValue])
    }

    /// Marks an `applying` resolution applied without touching approvals (used by restart recovery,
    /// which has already expired every pending approval).
    public func markConflictResolutionApplied(_ id: String) throws {
        try db.run("UPDATE conflict_resolutions SET state = ? WHERE id = ? AND state IN (?, ?)",
                   [ConflictResolutionState.applied.rawValue, id, ConflictResolutionState.applying.rawValue,
                    ConflictResolutionState.unchecked.rawValue])
    }

    /// Marks an `applying` resolution whose file can't be read. Returns false if it was marked before.
    func markConflictResolutionUnchecked(_ id: String) throws -> Bool {
        try db.run("UPDATE conflict_resolutions SET state = ? WHERE id = ? AND state = ?",
                   [ConflictResolutionState.unchecked.rawValue, id, ConflictResolutionState.applying.rawValue]) == 1
    }

    /// Marks an applied resolution undone. Returns false if it was not applied (already undone).
    @discardableResult
    public func markConflictResolutionUndone(_ id: String) throws -> Bool {
        try db.run("UPDATE conflict_resolutions SET state = ? WHERE id = ? AND state = ?",
                   [ConflictResolutionState.undone.rawValue, id, ConflictResolutionState.applied.rawValue]) == 1
    }

    /// Bounds the journal. Applied resolutions beyond the Undo list become `settled` (their before
    /// and after text dropped, the conflict still closed); undone ones beyond the limit are removed.
    /// The order matches `conflictResolutions(state:limit:)`, so a row on the Undo list keeps its text.
    public func pruneConflictResolutions() throws {
        try db.transaction { try pruneConflictResolutionsInTransaction() }
    }

    private func pruneConflictResolutionsInTransaction() throws {
        let newest = "SELECT id FROM conflict_resolutions WHERE state = ? ORDER BY resolved_at DESC, rowid DESC LIMIT ?"
        try db.run("""
            UPDATE conflict_resolutions SET state = ?, before_text = '', after_text = '' WHERE state = ? AND id NOT IN (\(newest))
            """, [ConflictResolutionState.settled.rawValue, ConflictResolutionState.applied.rawValue,
                  ConflictResolutionState.applied.rawValue, Self.conflictHistoryLimit])
        try db.run("DELETE FROM conflict_resolutions WHERE state = ? AND id NOT IN (\(newest))",
                   [ConflictResolutionState.undone.rawValue, ConflictResolutionState.undone.rawValue, Self.conflictHistoryLimit])
    }

    public func conflictResolutions(state: ConflictResolutionState, limit: Int = Store.conflictHistoryLimit) throws -> [ResolvedEditConflict] {
        try db.query("SELECT * FROM conflict_resolutions WHERE state = ? ORDER BY resolved_at DESC, rowid DESC LIMIT ?",
                     [state.rawValue, limit]).compactMap(Self.conflictResolution)
    }

    // MARK: Memory

    private static func memory(_ row: SQLRow) -> MemoryRecord? {
        guard let kind = MemoryKind(rawValue: row.string("kind") ?? "") else { return nil }
        var record = MemoryRecord(id: row.string("id") ?? "", workspaceID: row.string("workspace_id") ?? "",
                                  scope: MemoryScope(rawValue: row.string("scope") ?? "") ?? .workspace,
                                  agentID: row.string("agent_id"), kind: kind, title: row.string("title") ?? "",
                                  body: row.string("body") ?? "", source: row.string("source") ?? "",
                                  confidence: Confidence(rawValue: row.string("confidence") ?? "") ?? .medium,
                                  reviewState: ReviewState(rawValue: row.string("review_state") ?? "") ?? .needsReview,
                                  createdAt: row.date("created_at") ?? .now, expiresAt: row.date("expires_at"))
        record.updatedAt = row.date("updated_at") ?? record.createdAt
        record.sourceRoomID = row.string("source_room_id")
        record.sourceMessageID = row.string("source_message_id")
        record.sourceTaskID = row.string("source_task_id")
        record.version = row.int("version") ?? 1
        record.reviewedAt = row.date("reviewed_at")
        return record
    }

    public func memory(_ id: String) throws -> MemoryRecord? {
        try db.query("SELECT * FROM memory_records WHERE id = ?", [id]).first.flatMap(Self.memory)
    }

    public func memoryVersions(_ id: String) throws -> [MemoryVersion] {
        try db.query("SELECT * FROM memory_versions WHERE memory_id = ? ORDER BY version DESC", [id]).compactMap { row in
            guard let kind = MemoryKind(rawValue: row.string("kind") ?? "") else { return nil }
            return MemoryVersion(memoryID: id, version: row.int("version") ?? 0, title: row.string("title") ?? "",
                                 body: row.string("body") ?? "", kind: kind,
                                 reviewState: ReviewState(rawValue: row.string("review_state") ?? "") ?? .needsReview,
                                 savedAt: row.date("saved_at") ?? .now, change: row.string("change") ?? "")
        }
    }

    private static let memoryQuery = "SELECT * FROM memory_records WHERE workspace_id = ? ORDER BY updated_at DESC"

    public func memories(workspaceID: String) throws -> [MemoryRecord] {
        try db.query(Self.memoryQuery, [workspaceID]).compactMap(Self.memory)
    }

    /// Read names, content and review state at the same point in time.
    func memoryExportSnapshot(workspaceID: String, ids: Set<String>?) throws -> (String, [MemoryRecord]) {
        try db.transaction(readOnly: true) {
            guard let project = try workspace(workspaceID) else { throw ShadowError.notFound("That project no longer exists.") }
            var records: [MemoryRecord] = []
            try db.forEachRow(Self.memoryQuery, [workspaceID]) { row in
                try Task.checkCancellation()
                if let ids, !ids.contains(row.string("id") ?? "") { return }
                if let record = Self.memory(row) { records.append(record) }
            }
            return (project.name, records)
        }
    }

    /// Saves the record as a new version and keeps the version in its history. Returns the
    /// stored record (with its version number).
    @discardableResult
    public func save(_ memory: MemoryRecord, change: String = "Saved") throws -> MemoryRecord {
        try db.transaction {
            var memory = memory
            let previous = try db.query("SELECT version FROM memory_records WHERE id = ?", [memory.id]).first?.int("version")
            memory.version = (previous ?? 0) + 1
            try db.run("""
                INSERT INTO memory_records(id, workspace_id, scope, agent_id, kind, title, body, source, confidence, review_state,
                  created_at, updated_at, expires_at, source_room_id, source_message_id, source_task_id, version, reviewed_at)
                  VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
                ON CONFLICT(id) DO UPDATE SET kind = excluded.kind, title = excluded.title, body = excluded.body,
                  source = excluded.source, confidence = excluded.confidence, review_state = excluded.review_state,
                  updated_at = excluded.updated_at, expires_at = excluded.expires_at, version = excluded.version,
                  reviewed_at = excluded.reviewed_at
                """, [memory.id, memory.workspaceID, memory.scope.rawValue, memory.agentID, memory.kind.rawValue, memory.title,
                      memory.body, memory.source, memory.confidence.rawValue, memory.reviewState.rawValue, memory.createdAt,
                      memory.updatedAt, memory.expiresAt, memory.sourceRoomID, memory.sourceMessageID, memory.sourceTaskID,
                      memory.version, memory.reviewedAt])
            try db.run("""
                INSERT INTO memory_versions(memory_id, version, title, body, kind, review_state, saved_at, change)
                VALUES(?,?,?,?,?,?,?,?)
                """, [memory.id, memory.version, memory.title, memory.body, memory.kind.rawValue, memory.reviewState.rawValue,
                      memory.updatedAt, change])
            return memory
        }
    }

    public func deleteMemory(_ id: String) throws {
        try db.run("DELETE FROM memory_records WHERE id = ?", [id])
    }

    // MARK: Activity

    @discardableResult
    public func log(_ kind: String, _ text: String, workspaceID: String? = nil, roomID: String? = nil, taskID: String? = nil,
                    agentID: String? = nil) throws -> ActivityEvent {
        let clean = Redactor.redact(text)
        let now = Date.now
        try db.run("INSERT INTO activity(workspace_id, room_id, task_id, agent_id, kind, text, at) VALUES(?,?,?,?,?,?,?)",
                   [workspaceID, roomID, taskID, agentID, kind, clean, now])
        return ActivityEvent(id: db.lastInsertRowID, workspaceID: workspaceID, roomID: roomID, taskID: taskID, agentID: agentID,
                             kind: kind, text: clean, at: now)
    }

    public func activity(limit: Int = 300) throws -> [ActivityEvent] {
        try db.query("SELECT * FROM activity ORDER BY id DESC LIMIT ?", [limit]).map { row in
            ActivityEvent(id: Int64(row.int("id") ?? 0), workspaceID: row.string("workspace_id"), roomID: row.string("room_id"),
                          taskID: row.string("task_id"), agentID: row.string("agent_id"), kind: row.string("kind") ?? "",
                          text: row.string("text") ?? "", at: row.date("at") ?? .now)
        }
    }

    // MARK: Local models

    public func installedModels() throws -> [InstalledModel] {
        try db.query("SELECT * FROM local_models ORDER BY installed_at").map { row in
            InstalledModel(id: row.string("id") ?? "", name: row.string("name") ?? "", fileName: row.string("file_name") ?? "",
                           sizeBytes: Int64(row.int("size_bytes") ?? 0), sha256: row.string("sha256") ?? "",
                           license: row.string("license") ?? "", sourceURL: row.string("source_url") ?? "",
                           contextLength: row.int("context_length") ?? 0, installedAt: row.date("installed_at") ?? .now)
        }
    }

    public func save(_ model: InstalledModel) throws {
        try db.run("""
            INSERT INTO local_models(id, name, file_name, size_bytes, sha256, license, source_url, context_length, installed_at)
            VALUES(?,?,?,?,?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET file_name = excluded.file_name,
              size_bytes = excluded.size_bytes, sha256 = excluded.sha256, installed_at = excluded.installed_at
            """, [model.id, model.name, model.fileName, model.sizeBytes, model.sha256, model.license, model.sourceURL,
                  model.contextLength, model.installedAt])
    }

    public func save(_ benchmark: ModelBenchmark) throws {
        try db.run("""
            INSERT INTO model_benchmarks(model_id, at, load_seconds, prompt_tokens, prompt_tps, generated_tokens, generated_tps,
              total_seconds, memory_bytes, timing_source, hardware, settings) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)
            """, [benchmark.modelID, benchmark.at, benchmark.loadSeconds, benchmark.promptTokens, benchmark.promptTokensPerSecond,
                  benchmark.generatedTokens, benchmark.generatedTokensPerSecond, benchmark.totalSeconds, benchmark.memoryBytes,
                  benchmark.timingSource, benchmark.hardware, benchmark.settings])
    }

    public func benchmarks(modelID: String? = nil) throws -> [ModelBenchmark] {
        let rows = try modelID.map { try db.query("SELECT * FROM model_benchmarks WHERE model_id = ? ORDER BY at DESC", [$0]) }
            ?? db.query("SELECT * FROM model_benchmarks ORDER BY at DESC")
        return rows.map { row in
            ModelBenchmark(id: Int64(row.int("id") ?? 0), modelID: row.string("model_id") ?? "", at: row.date("at") ?? .now,
                           loadSeconds: row.double("load_seconds"), promptTokens: row.int("prompt_tokens") ?? 0,
                           promptTokensPerSecond: row.double("prompt_tps") ?? 0, generatedTokens: row.int("generated_tokens") ?? 0,
                           generatedTokensPerSecond: row.double("generated_tps") ?? 0, totalSeconds: row.double("total_seconds") ?? 0,
                           memoryBytes: row.int("memory_bytes").map(Int64.init), timingSource: row.string("timing_source") ?? "",
                           hardware: row.string("hardware") ?? "", settings: row.string("settings") ?? "")
        }
    }

    public func deleteModel(_ id: String) throws {
        try db.run("DELETE FROM local_models WHERE id = ?", [id])
    }
}

public struct InstalledModel: Sendable, Codable, Identifiable, Equatable {
    public var id: String
    public var name: String
    public var fileName: String
    public var sizeBytes: Int64
    public var sha256: String
    public var license: String
    public var sourceURL: String
    public var contextLength: Int
    public var installedAt: Date
    public init(id: String, name: String, fileName: String, sizeBytes: Int64, sha256: String, license: String,
                sourceURL: String, contextLength: Int, installedAt: Date = .now) {
        self.id = id; self.name = name; self.fileName = fileName; self.sizeBytes = sizeBytes; self.sha256 = sha256
        self.license = license; self.sourceURL = sourceURL; self.contextLength = contextLength; self.installedAt = installedAt
    }
}


public struct RoomContents: Sendable, Equatable {
    public var messages: Int
    public var tasks: Int
    /// Tasks running or waiting for approval: an agent may be acting right now.
    public var activeTasks: Int
    /// Tasks waiting to start.
    public var queuedTasks: Int
    /// Held tasks are cancelled on deletion too, but are not in the queue.
    public var pausedTasks: Int
    public var approvals: Int

    public init(messages: Int, tasks: Int, activeTasks: Int, queuedTasks: Int = 0, pausedTasks: Int = 0, approvals: Int = 0) {
        self.messages = messages; self.tasks = tasks; self.activeTasks = activeTasks
        self.queuedTasks = queuedTasks; self.pausedTasks = pausedTasks; self.approvals = approvals
    }
}

/// Waits for a pause in writes, then checkpoints. Holds the store only while checking,
/// so closing it is never delayed by a pending checkpoint. Guarantees at most one active
/// loop and retries with bounded backoff if a reader temporarily pins the WAL.
final class IdleCheckpointer: @unchecked Sendable {
    private let lock = NSLock()
    private weak var store: Store?
    private var running = false
    private var pending = false

    func attach(_ store: Store) {
        let shouldStart = lock.withLock { () -> Bool in
            self.store = store
            guard pending, !running else { return false }
            running = true
            return true
        }
        if shouldStart { startLoop() }
    }

    func schedule() {
        let shouldStart = lock.withLock { () -> Bool in
            pending = true
            guard store != nil, !running else { return false }
            running = true
            return true
        }
        if shouldStart { startLoop() }
    }

    static func retryDelay(_ backoff: Duration, spent: Duration) -> Duration {
        max(Store.checkpointDelay, backoff - spent)
    }

    private func startLoop() {
        Task.detached(priority: .utility) { [self] in
            var delay = Store.checkpointDelay
            var backoff = Store.checkpointDelay
            while true {
                try? await Task.sleep(for: delay)
                let store = lock.withLock { () -> Store? in
                    pending = false
                    return self.store
                }
                guard let store else {
                    lock.withLock { running = false }
                    return
                }
                let attempt = ContinuousClock.now
                switch await store.checkpointIfIdle() {
                case .done:
                    let keepGoing = lock.withLock { () -> Bool in
                        if pending && self.store != nil { return true }
                        running = false
                        return false
                    }
                    if !keepGoing { return }
                    backoff = Store.checkpointDelay
                    delay = backoff
                case .busyWriting:
                    backoff = Store.checkpointDelay
                    delay = backoff
                case .blocked:
                    // Give a newly released reader one early retry. Charge
                    // queued and copying time against backoff, while keeping
                    // a real idle interval between attempts on a slow disk.
                    delay = Self.retryDelay(backoff, spent: attempt.duration(to: .now))
                    backoff = min(backoff * 2, .seconds(4))
                }
            }
        }
    }
}
