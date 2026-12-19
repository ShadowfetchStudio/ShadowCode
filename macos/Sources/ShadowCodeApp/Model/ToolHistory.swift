import ShadowCodeKit

/// Index the offsets once, without copying the tool records into a second array.
/// A collapsed reply only needs a count. An expanded reply keeps database order.
struct ToolHistory: Sendable {
    let records: [ToolCallRecord]
    private let positions: [String: [Int]]

    init(_ records: [ToolCallRecord] = []) {
        self.records = records
        positions = Dictionary(grouping: records.indices) { records[$0].taskID }
    }

    func count(for taskID: String) -> Int { positions[taskID]?.count ?? 0 }

    func calls(for taskID: String) -> [ToolCallRecord] {
        positions[taskID]?.map { records[$0] } ?? []
    }

    static func read(_ roomID: String, from coordinator: Coordinator) async throws -> ToolHistory {
        let records = try await coordinator.toolCalls(roomID: roomID)
        return ToolHistory(records)
    }
}
