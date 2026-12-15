import Foundation

/// Workspace memory as a file the user keeps: each record with its review state, kind,
/// confidence, source and dates. Rejected and awaiting records are included and labelled,
/// so an export never passes an unreviewed proposal off as knowledge.
public enum MemoryExporter {
    struct ExportedRecord: Encodable {
        var id: String
        var title: String
        var body: String
        var kind: String
        var reviewState: String
        var confidence: String
        var source: String
        var createdAt: Date
        var updatedAt: Date
        var reviewedAt: Date?
        var expiresAt: Date?
        var version: Int
    }

    struct ExportedMemory: Encodable {
        var format = "shadowcode.memory.v1"
        var project: String
        var exportedAt: Date
        var records: [ExportedRecord]
    }

    public static func export(_ records: [MemoryRecord], projectName: String, format: RoomExportFormat,
                              now: Date = .now) throws -> Data {
        switch format {
        case .json:
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            return try encoder.encode(ExportedMemory(project: projectName, exportedAt: now, records: records.map {
                ExportedRecord(id: $0.id, title: $0.title, body: $0.body, kind: $0.kind.rawValue, reviewState: $0.reviewState.rawValue,
                               confidence: $0.confidence.rawValue, source: $0.source, createdAt: $0.createdAt, updatedAt: $0.updatedAt,
                               reviewedAt: $0.reviewedAt, expiresAt: $0.expiresAt, version: $0.version)
            }))
        case .markdown:
            var text = "# Memory: \(projectName)\n\nExported \(now.formatted(date: .long, time: .shortened)). "
            text += "Only records marked Approved are shared with agents.\n"
            for record in records {
                text += "\n## \(record.title)\n\n"
                text += "- State: \(record.reviewState.label)\n- Kind: \(record.kind.label)\n- Confidence: \(record.confidence.rawValue)\n"
                text += "- Source: \(record.source)\n- Updated: \(record.updatedAt.formatted(date: .abbreviated, time: .shortened)) (version \(record.version))\n"
                if let expires = record.expiresAt { text += "- Expires: \(expires.formatted(date: .abbreviated, time: .omitted))\n" }
                text += "\n\(record.body)\n"
            }
            return Data(text.utf8)
        }
    }
}
