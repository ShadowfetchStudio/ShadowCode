/// One running turn per room and agent. The store owns the prompts. Waiting
/// here only requires IDs and a membership check when a paused task resumes.
struct TurnQueue {
    private(set) var active: String?
    private var waiting: ArraySlice<String> = []
    private var pending: Set<String> = []

    /// True if this caller should start the turn now. The current turn can
    /// still be unwinding after a pause, so one later resume of it is valid.
    mutating func enqueue(_ id: String) -> Bool {
        guard active != nil else {
            active = id
            return true
        }
        if pending.insert(id).inserted { waiting.append(id) }
        return false
    }

    mutating func advance() -> String? {
        active = waiting.popFirst()
        if let active { pending.remove(active) }
        // Avoid retaining a long consumed prefix in a continuously busy room.
        if waiting.startIndex >= 128 && waiting.startIndex >= waiting.count {
            waiting = Array(waiting)[...]
        }
        return active
    }
}
