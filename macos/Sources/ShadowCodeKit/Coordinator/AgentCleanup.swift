import Foundation

/// A deletion receipt contains only an agent ID and the kinds of local items still to remove.
public struct AgentCleanup: Codable, Sendable, Equatable, Identifiable {
    enum Item: String, Codable, Sendable {
        case gateway = "gateway key"
        case budget = "context budget"
        case routine = "Grok Bot routine key"
        case webhook = "Grok Bot webhook"
    }

    public let id: String
    let abandonedSetup: Bool
    var items: [Item]

    public var message: String {
        let state = abandonedSetup ? "Grok Bot setup closed." : "Agent removed."
        return "\(state) Local cleanup is incomplete for the \(items.map(\.rawValue).joined(separator: ", "))."
    }

    static func key(for id: String) -> String { "cleanup.agent." + id }
    var key: String { Self.key(for: id) }

    static func validated(_ row: SQLRow) -> AgentCleanup? {
        guard let value = row.string("value"),
              let pending = try? JSONDecoder().decode(AgentCleanup.self, from: Data(value.utf8)),
              !pending.id.isEmpty, pending.key == row.string("key"),
              !pending.items.isEmpty, Set(pending.items).count == pending.items.count else { return nil }
        if pending.abandonedSetup && !pending.items.allSatisfy({ $0 == .routine || $0 == .webhook }) { return nil }
        return pending
    }
}

public struct AgentCleanupStatus: Sendable {
    public let pending: [AgentCleanup]
    public let hasUnreadable: Bool
}

extension Store {
    func rememberCleanup(_ cleanup: AgentCleanup) throws {
        let value: String? = cleanup.items.isEmpty ? nil : String(decoding: try JSONEncoder().encode(cleanup), as: UTF8.self)
        try setSetting(cleanup.key, value)
    }

    func agentCleanupStatus() throws -> AgentCleanupStatus {
        let rows = try db.query("SELECT key, value FROM settings WHERE key GLOB 'cleanup.agent.*' ORDER BY key")
        let valid = rows.compactMap(AgentCleanup.validated)
        return AgentCleanupStatus(pending: valid, hasUnreadable: valid.count != rows.count)
    }

    /// Read only the requested receipt. A failed lookup or a damaged receipt
    /// never authorizes removal of a credential.
    func cleanupForRetry(_ id: String) throws -> AgentCleanup? {
        guard !db.hasOpenTransaction else { throw ShadowError.cancelled }
        guard let row = try db.query("SELECT key, value FROM settings WHERE key = ?", [AgentCleanup.key(for: id)]).first else { return nil }
        guard let pending = AgentCleanup.validated(row), pending.id == id else {
            throw ShadowError.storage("Couldn't read this local cleanup record. Check the library before retrying.")
        }
        if pending.abandonedSetup {
            guard try canDiscardRoutine(id) else { return nil }
        } else {
            guard let row = try db.query("SELECT kind FROM agents WHERE id = ? AND removed_at IS NOT NULL", [id]).first else { return nil }
            if pending.items.contains(.routine) || pending.items.contains(.webhook) {
                guard row.string("kind") == AgentKind.grokBot.rawValue else { return nil }
            }
        }
        return pending
    }
}
