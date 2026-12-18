/// The transition row identifies one admission, even when a task pauses and
/// resumes between two actor calls. Dates can repeat or move backwards.
struct TurnTicket: Equatable, Sendable {
    let id: String
    let transition: Int64
}

/// A single writer per room and agent. Keep prompts in the store and skip
/// obsolete tickets without scanning the queue on every Resume.
struct TurnQueue {
    private(set) var active: TurnTicket?
    private var waiting: ArraySlice<TurnTicket> = []
    private var pending: [String: Int64] = [:]

    mutating func enqueue(_ ticket: TurnTicket) -> Bool {
        guard let active else {
            active = ticket
            return true
        }
        if active.id == ticket.id && active.transition >= ticket.transition { return false }
        if let last = pending[ticket.id], last >= ticket.transition { return false }
        pending[ticket.id] = ticket.transition
        waiting.append(ticket)
        // A long-running first turn must not retain an unlimited number
        // of superseded tickets for the same waiting task.
        if waiting.count > 128 && waiting.count > pending.count * 2 {
            waiting = waiting.filter { pending[$0.id] == $0.transition }[...]
        }
        return false
    }

    mutating func advance() -> TurnTicket? {
        active = nil
        while let next = waiting.popFirst() {
            guard pending[next.id] == next.transition else { continue }
            pending[next.id] = nil
            active = next
            break
        }
        if waiting.startIndex >= 128 && waiting.startIndex >= waiting.count {
            waiting = Array(waiting)[...]
        }
        return active
    }
}
