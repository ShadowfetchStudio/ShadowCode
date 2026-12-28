import Foundation

/// ShadowBridge's copy of what T3 Code reported: kept so Mission Control can show the last
/// known state while T3 Code is offline, and so each T3 thread keeps its T3 ID (the
/// persistent external ID) across restarts. Nothing here is a secret; the sign-in token
/// lives only in the Keychain.
extension Store {
    private static func bridgeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }

    private static func bridgeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }

    public func saveBridgeProjects(_ projects: [T3Project]) throws {
        try db.transaction { try upsertBridgeProjects(projects) }
    }

    private func upsertBridgeProjects(_ projects: [T3Project]) throws {
        let now = Date.now
        for project in projects {
            try db.run("""
                INSERT INTO bridge_projects(id, title, workspace_root, archived, last_seen_at) VALUES(?,?,?,?,?)
                ON CONFLICT(id) DO UPDATE SET title = excluded.title, workspace_root = excluded.workspace_root,
                    archived = excluded.archived, last_seen_at = excluded.last_seen_at
                """, [project.id, project.title, project.workspaceRoot, project.archived, now])
        }
    }

    public func bridgeProjects() throws -> [T3Project] {
        try db.query("SELECT * FROM bridge_projects ORDER BY title COLLATE NOCASE").map {
            T3Project(id: $0.string("id") ?? "", title: $0.string("title") ?? "", workspaceRoot: $0.string("workspace_root") ?? "",
                      archived: $0.bool("archived"), updatedAt: $0.date("last_seen_at"))
        }
    }

    /// Inserts or updates threads by T3 thread ID. Returns the IDs seen for the first time.
    @discardableResult
    public func saveBridgeThreads(_ threads: [T3Thread]) throws -> [String] {
        try db.transaction { try upsertBridgeThreads(threads) }
    }

    private func upsertBridgeThreads(_ threads: [T3Thread]) throws -> [String] {
        let now = Date.now
        let encoder = Self.bridgeEncoder()
        var added: [String] = []
        for thread in threads {
            let data = String(decoding: try encoder.encode(thread), as: UTF8.self)
            let existed = try !db.query("SELECT 1 FROM bridge_threads WHERE id = ?", [thread.id]).isEmpty
            if !existed { added.append(thread.id) }
            try db.run("""
                INSERT INTO bridge_threads(id, project_id, data, phase, first_seen_at, last_seen_at, updated_at) VALUES(?,?,?,?,?,?,?)
                ON CONFLICT(id) DO UPDATE SET project_id = excluded.project_id, data = excluded.data, phase = excluded.phase,
                    last_seen_at = excluded.last_seen_at, updated_at = excluded.updated_at
                """, [thread.id, thread.projectID, data, thread.phase.rawValue, now, now, thread.updatedAt])
        }
        return added
    }

    public func bridgeThreads() throws -> [T3Thread] {
        let decoder = Self.bridgeDecoder()
        return try db.query("SELECT data FROM bridge_threads ORDER BY updated_at DESC").compactMap { row in
            row.string("data").flatMap { try? decoder.decode(T3Thread.self, from: Data($0.utf8)) }
        }
    }

    public func bridgeThreadFirstSeen(_ id: String) throws -> Date? {
        try db.query("SELECT first_seen_at FROM bridge_threads WHERE id = ?", [id]).first?.date("first_seen_at")
    }

    /// Records a milestone once (T3's milestone ID is the same in every delivery mode).
    /// Returns false if it was already recorded.
    @discardableResult
    public func recordBridgeEvent(_ event: T3Milestone, receivedAt: Date = .now) throws -> Bool {
        try db.transaction { try insertBridgeEvent(event, receivedAt: receivedAt) }
    }

    private func insertBridgeEvent(_ event: T3Milestone, receivedAt: Date) throws -> Bool {
        let data = String(decoding: try Self.bridgeEncoder().encode(event), as: UTF8.self)
        let changed = try db.run("""
            INSERT OR IGNORE INTO bridge_events(milestone_id, event_id, type, project_id, thread_id, occurred_at, received_at, data)
            VALUES(?,?,?,?,?,?,?,?)
            """, [event.id, event.eventID, event.type, event.projectID, event.threadID, event.occurredAt, receivedAt, data])
        if changed > 0 {
            // Kept bounded: the newest 2,000 milestones.
            try db.run("DELETE FROM bridge_events WHERE milestone_id NOT IN (SELECT milestone_id FROM bridge_events ORDER BY occurred_at DESC LIMIT 2000)")
        }
        return changed > 0
    }

    public func bridgeEvents(threadID: String? = nil, projectID: String? = nil, limit: Int = 200) throws -> [T3Milestone] {
        let decoder = Self.bridgeDecoder()
        let rows = if let threadID, let projectID {
            try db.query("SELECT data FROM bridge_events WHERE thread_id = ? AND project_id = ? ORDER BY occurred_at DESC LIMIT ?",
                         [threadID, projectID, limit])
        } else if let threadID {
            try db.query("SELECT data FROM bridge_events WHERE thread_id = ? ORDER BY occurred_at DESC LIMIT ?", [threadID, limit])
        } else {
            try db.query("SELECT data FROM bridge_events ORDER BY occurred_at DESC LIMIT ?", [limit])
        }
        return rows.compactMap { row in row.string("data").flatMap { try? decoder.decode(T3Milestone.self, from: Data($0.utf8)) } }
    }

    enum SavedBridge: Sendable {
        case absent
        case connection(BridgeConnection)
        case cleanup(BridgeCleanup)
    }

    /// Only a successful lookup with no row counts as absent. A damaged
    /// record may still be the only reference to a grant-specific item.
    func savedBridge() throws -> SavedBridge {
        guard let row = try db.query("SELECT value FROM settings WHERE key = ?", [ShadowBridge.connectionKey]).first else {
            return .absent
        }
        let invalid = ShadowError.storage("Couldn't read the saved T3 Code connection.")
        guard let text = row.string("value") else { throw invalid }
        let data = Data(text.utf8)
        if let pending = try? JSONDecoder().decode(BridgeCleanup.self, from: data) {
            guard pending.validReceipt else { throw invalid }
            return .cleanup(pending)
        }
        guard let connection = try? JSONDecoder().decode(BridgeConnection.self, from: data) else { throw invalid }
        return .connection(connection)
    }

    /// The cursor, the saved scope and its cached private rows must change together.
    /// A full connection exchange also resets data belonging to the previous identity.
    func commitBridgeConnection(_ connection: BridgeConnection, projects: [T3Project]? = nil,
                                session: BridgeSession) throws {
        let data = try JSONEncoder().encode(connection)
        try session.check()
        if case .cleanup = try savedBridge() {
            throw ShadowError.invalidInput("In Settings › ShadowBridge, retry local cleanup before connecting again.")
        }
        try db.transaction {
            if let projects {
                try db.execute("DELETE FROM bridge_projects; DELETE FROM bridge_threads; DELETE FROM bridge_events;")
                try upsertBridgeProjects(projects)
            } else {
                let allowed = Set(connection.projectScope)
                for row in try db.query("SELECT project_id FROM bridge_threads UNION SELECT project_id FROM bridge_events") {
                    guard let id = row.string("project_id"), !allowed.contains(id) else { continue }
                    try db.run("DELETE FROM bridge_threads WHERE project_id = ?", [id])
                    try db.run("DELETE FROM bridge_events WHERE project_id = ?", [id])
                }
                try db.run("DELETE FROM bridge_events WHERE project_id IS NULL")
            }
            try db.run("DELETE FROM settings WHERE key LIKE 'bridge.cursor.%'")
            try setSetting(ShadowBridge.connectionKey, String(decoding: data, as: UTF8.self))
            try session.check()
        }
    }

    /// Do not publish a new project list if a later page of threads fails.
    /// Keep first_seen_at for retained rows, and remove threads missing on a complete refresh.
    func commitBridgeListing(_ projects: [T3Project], threads: [T3Thread], session: BridgeSession) throws {
        let keep = Set(threads.map(\.id))
        try session.check()
        try db.transaction {
            try db.run("DELETE FROM bridge_projects")
            try upsertBridgeProjects(projects)
            for row in try db.query("SELECT id FROM bridge_threads") {
                if let id = row.string("id"), !keep.contains(id) {
                    try db.run("DELETE FROM bridge_threads WHERE id = ?", [id])
                }
            }
            _ = try upsertBridgeThreads(threads)
            try session.check()
        }
    }

    func resumeDuplicateBridgeEvent(_ event: T3Milestone, cursor: (String, String)?,
                                    session: BridgeSession) throws -> Bool {
        try session.check()
        if let row = try db.query("SELECT project_id, thread_id, type FROM bridge_events WHERE milestone_id = ?",
                                  [event.id]).first {
            guard row.string("project_id") == event.projectID, row.string("thread_id") == event.threadID,
                  row.string("type") == event.type else { throw MCPError.malformed("inconsistent milestone identity") }
        } else {
            // A late item outside the retained window would be inserted, immediately
            // evicted and applied anew on every replay. Consume it without publishing.
            guard let cutoff = try db.query("""
                SELECT MIN(occurred_at) AS oldest FROM bridge_events HAVING count(*) >= 2000
                """).first?.date("oldest"), event.occurredAt < cutoff else { return false }
        }
        if let (key, value) = cursor { try commitBridgeCursor(key, value, session: session) }
        return true
    }

    /// Apply the milestone only when the correlated detail has been read successfully.
    /// A duplicate delivery may not regress the data already on display.
    func commitBridgeEvent(_ event: T3Milestone, thread: T3Thread?, receivedAt: Date,
                           cursor: (String, String)?, session: BridgeSession) throws -> Bool {
        try session.check()
        return try db.transaction {
            let inserted = try insertBridgeEvent(event, receivedAt: receivedAt)
            if inserted, let thread { _ = try upsertBridgeThreads([thread]) }
            if let (key, value) = cursor { try setSetting(key, value) }
            try session.check()
            return inserted
        }
    }

    func commitBridgeCursor(_ key: String, _ cursor: String, session: BridgeSession) throws {
        try session.check()
        try setSetting(key, cursor)
    }

    /// Only the active library changes. Existing recovery copies are preserved.
    public func clearBridgeData() throws { try clearBridgeData(pendingCleanup: nil) }

    func clearBridgeData(pendingCleanup: String?) throws {
        try db.transaction {
            try db.execute("DELETE FROM bridge_projects; DELETE FROM bridge_threads; DELETE FROM bridge_events;")
            try db.run("DELETE FROM settings WHERE key LIKE 'bridge.%'")
            if let pendingCleanup { try setSetting(ShadowBridge.connectionKey, pendingCleanup) }
        }
    }
}
