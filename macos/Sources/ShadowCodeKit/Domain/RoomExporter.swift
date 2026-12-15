import Foundation

public enum RoomExportFormat: String, Sendable, CaseIterable {
    case markdown, json
    public var fileExtension: String { self == .markdown ? "md" : "json" }
}

/// Turns a room's conversation into a file the user keeps. Includes who said what and when,
/// the room's purpose and instructions, and nothing else: no keys, settings, agent files or
/// private reasoning (ShadowCode never stores an agent's reasoning).
public enum RoomExporter {
    struct ExportedMessage: Encodable {
        var id: String
        var sender: String
        var senderKind: String
        var senderRemoved: Bool
        var createdAt: Date
        var contentType: String
        var complete: Bool
        var body: String
    }

    struct ExportedRoom: Encodable {
        var format = "shadowcode.room.v1"
        var title: String
        var project: String?
        var objective: String
        var instructions: String
        var exportedAt: Date
        var messages: [ExportedMessage]
    }

    public static func senderName(_ party: Party, agents: [String: AgentRecord]) -> (name: String, kind: String, removed: Bool) {
        switch party {
        case .user: ("You", "user", false)
        case .agent(let id):
            if let agent = agents[id] { (agent.name, agent.kind.rawValue, agent.isRemoved) } else { ("Removed agent", "agent", true) }
        case .system, .room: ("ShadowCode", "system", false)
        }
    }

    public static func export(room: Room, project: Workspace?, messages: [Message], agents: [String: AgentRecord],
                              format: RoomExportFormat, now: Date = .now) throws -> Data {
        switch format {
        case .json:
            let exported = ExportedRoom(title: room.title, project: project?.name, objective: room.objective,
                                        instructions: room.instructions, exportedAt: now,
                                        messages: messages.map { message in
                                            let sender = senderName(message.sender, agents: agents)
                                            return ExportedMessage(id: message.id, sender: sender.name, senderKind: sender.kind,
                                                                   senderRemoved: sender.removed, createdAt: message.createdAt,
                                                                   contentType: message.contentType.rawValue,
                                                                   complete: message.complete, body: message.body)
                                        })
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            encoder.dateEncodingStrategy = .iso8601
            return try encoder.encode(exported)
        case .markdown:
            let iso = ISO8601DateFormatter()
            var out = "# \(room.title)\n\n"
            if let project { out += "Project: \(project.name)  \n" }
            out += "Exported: \(iso.string(from: now))\n\n"
            if !room.objective.isEmpty { out += "**Purpose:** \(room.objective)\n\n" }
            if !room.instructions.isEmpty { out += "**Instructions:** \(room.instructions)\n\n" }
            out += "---\n"
            for message in messages {
                let sender = senderName(message.sender, agents: agents)
                var heading = "\n### \(sender.name)"
                if sender.removed { heading += " (removed)" }
                heading += " · \(iso.string(from: message.createdAt))"
                if !message.complete { heading += " · incomplete" }
                if message.contentType == .error { heading += " · error" }
                out += heading + "\n\n" + message.body + "\n"
            }
            return Data(out.utf8)
        }
    }
}
