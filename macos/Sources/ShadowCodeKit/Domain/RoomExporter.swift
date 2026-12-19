import Foundation

public enum RoomExportFormat: String, Sendable, CaseIterable {
    case markdown, json
    public var fileExtension: String { self == .markdown ? "md" : "json" }
}

/// Turns a room's conversation into a file the user keeps. Includes who said what and when,
/// the room's purpose and instructions, and nothing else: no keys, settings, agent files or
/// private reasoning (ShadowCode never stores an agent's reasoning).
public enum RoomExporter {
    struct ExportedMessage: Encodable, Sendable {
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

    static func entry(id: String, sender: Party, createdAt: Date, contentType: ContentType, complete: Bool,
                      body: String, agents: [String: AgentRecord]) -> ExportedMessage {
        let author = senderName(sender, agents: agents)
        return ExportedMessage(id: id, sender: author.name, senderKind: author.kind, senderRemoved: author.removed,
                               createdAt: createdAt, contentType: contentType.rawValue, complete: complete, body: body)
    }

    public static func export(room: Room, project: Workspace?, messages: [Message], agents: [String: AgentRecord],
                              format: RoomExportFormat, now: Date = .now) throws -> Data {
        let entries = messages.map {
            entry(id: $0.id, sender: $0.sender, createdAt: $0.createdAt, contentType: $0.contentType,
                  complete: $0.complete, body: $0.body, agents: agents)
        }
        return try encode(room: room, project: project, messages: entries, format: format, now: now)
    }

    static func encode(room: Room, project: Workspace?, messages: [ExportedMessage],
                       format: RoomExportFormat, now: Date = .now) throws -> Data {
        switch format {
        case .json:
            let exported = ExportedRoom(title: room.title, project: project?.name, objective: room.objective,
                                        instructions: room.instructions, exportedAt: now, messages: messages)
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
                var heading = "\n### \(message.sender)"
                if message.senderRemoved { heading += " (removed)" }
                heading += " · \(iso.string(from: message.createdAt))"
                if !message.complete { heading += " · incomplete" }
                if message.contentType == ContentType.error.rawValue { heading += " · error" }
                out += heading + "\n\n" + message.body + "\n"
            }
            return Data(out.utf8)
        }
    }
}
