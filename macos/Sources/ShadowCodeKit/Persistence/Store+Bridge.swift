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
        let now = Date.now
        try db.transaction {
            for project in projects {
                try db.run("""
                    INSERT INTO bridge_projects(id, title, workspace_root, archived, last_seen_at) VALUES(?,?,?,?,?)
                    ON CONFLICT(id) DO UPDATE SET title = excluded.title, workspace_root = excluded.workspace_root,
                        archived = excluded.archived, last_seen_at = excluded.last_seen_at
                    """, [project.id, project.title, project.workspaceRoot, project.archived, now])
            }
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
        let now = Date.now
        let encoder = Self.bridgeEncoder()
        var added: [String] = []
        try db.transaction {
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
        let data = String(decoding: try Self.bridgeEncoder().encode(event), as: UTF8.self)
        return try db.transaction {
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
    }

    public func bridgeEvents(threadID: String? = nil, limit: Int = 200) throws -> [T3Milestone] {
        let decoder = Self.bridgeDecoder()
        let rows = if let threadID {
            try db.query("SELECT data FROM bridge_events WHERE thread_id = ? ORDER BY occurred_at DESC LIMIT ?", [threadID, limit])
        } else {
            try db.query("SELECT data FROM bridge_events ORDER BY occurred_at DESC LIMIT ?", [limit])
        }
        return rows.compactMap { row in row.string("data").flatMap { try? decoder.decode(T3Milestone.self, from: Data($0.utf8)) } }
    }

    /// Disconnecting removes ShadowCode's whole copy of T3 Code's data.
    public func clearBridgeData() throws {
        try db.transaction {
            try db.execute("DELETE FROM bridge_projects; DELETE FROM bridge_threads; DELETE FROM bridge_events;")
            try db.run("DELETE FROM settings WHERE key LIKE 'bridge.%'")
        }
    }
}
