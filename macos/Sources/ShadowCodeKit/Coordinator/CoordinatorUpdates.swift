import Synchronization

/// One bounded queue per observer. Invalidations request a fresh snapshot,
/// so a second outstanding request for the same snapshot can share the first.
final class CoordinatorUpdates: Sendable {
    private let buffer = Mutex(Buffer())
    private let wake: AsyncStream<Void>.Continuation

    private init(_ wake: AsyncStream<Void>.Continuation) { self.wake = wake }

    static func makeStream(onTermination: @escaping @Sendable () -> Void)
        -> (stream: AsyncStream<CoordinatorEvent>, updates: CoordinatorUpdates) {
        // The queue owns the events. The signal just wakes an idle reader.
        let (ready, wake) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingOldest(1))
        let updates = CoordinatorUpdates(wake)
        wake.onTermination = { [weak updates] _ in
            updates?.buffer.withLock { $0.closed = true }
            onTermination()
        }
        // Only the reader owns 'ready'. Dropping an unread stream unregisters it.
        let stream = AsyncStream<CoordinatorEvent>(unfolding: {
            var iterator = ready.makeAsyncIterator()
            while !Task.isCancelled {
                if let next = updates.buffer.withLock({ $0.take() }) { return next }
                // The last write and finish may both occur before we start waiting.
                if await iterator.next() == nil { return updates.buffer.withLock { $0.take() } }
            }
            updates.finish()
            return nil
        }, onCancel: { updates.finish() })
        return (stream, updates)
    }

    func finish() {
        buffer.withLock { $0.closed = true }
        wake.finish()
    }

    /// The coordinator is the sole writer. Never resume a reader under the mutex.
    @discardableResult
    func yield(_ event: CoordinatorEvent) -> CoordinatorEvent? {
        let (notify, loss): (Bool, CoordinatorEvent?) = buffer.withLock { state in
            guard !state.closed else { return (false, nil) }
            let empty = state.events.isEmpty
            return (empty, state.append(event))
        }
        if notify { wake.yield(()) }
        return loss
    }

    private struct Buffer: Sendable {
        private struct Reply: Hashable { let room: String; let message: String }
        var closed = false
        var events: [CoordinatorEvent] = []
        var needsRoomSnapshot = false
        // One slot per kind of global invalidation, even when every regular
        // slot holds an independent warning. No room, workspace or model IDs
        // are used as keys here. Repeated status updates replace one another.
        private struct Deferred: Sendable {
            var event: CoordinatorEvent
            var preceding: Int
        }
        private var deferredGlobals: [Deferred] = []

        mutating func take() -> CoordinatorEvent? {
            // A recovered change must eventually reach the listener, even
            // when a new save warning arrives on every read. Returning it
            // to the primary queue would let that warning evict it again.
            if deferredGlobals.first?.preceding == 0 {
                return deferredGlobals.removeFirst().event
            }
            for i in deferredGlobals.indices where deferredGlobals[i].preceding > 0 {
                deferredGlobals[i].preceding -= 1
            }
            guard !events.isEmpty else { return nil }
            let first = events.removeFirst()
            // Use the newly available slot. Deliver preceding bodies before
            // reconciling the currently displayed rooms against the store.
            if needsRoomSnapshot, !events.contains(.roomSnapshotsChanged) {
                // If another burst overflowed after the last marker was
                // queued, one more must follow those later bodies.
                events.append(.roomSnapshotsChanged)
                needsRoomSnapshot = false
            }
            return first
        }

        private mutating func recover(_ lost: CoordinatorEvent) {
            if lost.isRoomProgress {
                needsRoomSnapshot = true
            } else if case .memoryChanged = lost {
                if !events.contains(.memorySnapshotChanged), !deferredGlobals.contains(where: { $0.event == .memorySnapshotChanged }) {
                    deferredGlobals.append(Deferred(event: .memorySnapshotChanged, preceding: events.count))
                }
            } else if lost.isGlobal {
                deferredGlobals.append(Deferred(event: lost, preceding: events.count))
            }
        }

        mutating func append(_ event: CoordinatorEvent) -> CoordinatorEvent? {
            if !deferredGlobals.isEmpty, event.isGlobal,
               let i = deferredGlobals.firstIndex(where: { $0.event == event || $0.event.isSameProgress(as: event) }) {
                deferredGlobals[i].event = event
                return nil
            }
            if events.isEmpty { events.append(event); return nil }
            switch event {
            case .messagesChanged(let room):
                if let i = events.lastIndex(of: event) {
                    // A final refresh must follow the room's last stream update.
                    // Unrelated rooms must never keep moving it to the back.
                    guard events[(i + 1)...].contains(where: {
                        if case .streaming(let owner, _, _) = $0 { return owner == room }
                        return false
                    }) else { return nil }
                    events.remove(at: i)
                }
            case .plan(let room, let agent, _):
                // A plan is a complete replacement, keyed like the inspector.
                if let i = events.lastIndex(where: {
                    if case .plan(let r, let a, _) = $0 { return r == room && a == agent }
                    return false
                }) {
                    events[i] = event
                    return nil
                }
            case .modelQueue, .modelStatus, .download:
                // These are complete snapshots, scoped per model for downloads.
                if let i = events.lastIndex(where: { $0.isSameProgress(as: event) }) {
                    events[i] = event
                    return nil
                }
            case .streaming, .recovered, .notSaved:
                break
            default:
                if events.contains(event) { return nil }
            }
            guard events.count == 256 else { events.append(event); return nil }

            // A stream carries the whole body to date. Under pressure only
            // replace a body already superseded by the same reply.
            var replies = Set<Reply>()
            if case .streaming(let room, let id, _) = event { replies.insert(Reply(room: room, message: id)) }
            for i in events.indices.reversed() {
                if case .streaming(let room, let id, _) = events[i],
                   !replies.insert(Reply(room: room, message: id)).inserted {
                    events.remove(at: i)
                    events.append(event)
                    return nil
                }
            }

            // Distinct work alone has exceeded the bound. Keep approvals,
            // recovery and save warnings. Report any actual eviction even if
            // the subsequent snapshot succeeds.
            let lost: CoordinatorEvent
            if let i = events.firstIndex(where: { $0.isRoomProgress }) {
                // One room recovery can rebuild these. Keep the outstanding
                // workspace, room list, agent and model invalidations.
                lost = events.remove(at: i)
            } else if event.isRoomProgress {
                needsRoomSnapshot = true
                return event
            } else if let i = events.firstIndex(where: { !$0.isNotice && !$0.isGlobal }) {
                lost = events.remove(at: i)
            } else if event.isNotice, let i = events.firstIndex(where: { !$0.isNotice }) {
                lost = events.remove(at: i)
            } else if event.isNotice, let i = events.firstIndex(where: {
                if case .notSaved = $0 { return true }
                return false
            }) {
                lost = events.remove(at: i)
            } else {
                recover(event)
                return event
            }
            events.append(event)
            recover(lost)
            return lost
        }
    }
}

private extension CoordinatorEvent {
    func isSameProgress(as other: CoordinatorEvent) -> Bool {
        switch (self, other) {
        case (.modelQueue, .modelQueue), (.modelStatus, .modelStatus): true
        case (.download(let a), .download(let b)): a.modelID == b.modelID
        default: false
        }
    }

    var isNotice: Bool {
        switch self {
        case .approvalsChanged, .recovered, .notSaved, .roomSnapshotsChanged: true
        default: false
        }
    }

    var isGlobal: Bool {
        switch self {
        case .workspacesChanged, .roomsChanged, .agentsChanged, .sessionsChanged,
             .modelsChanged, .modelQueue, .modelStatus, .approvalsChanged, .memorySnapshotChanged, .activity: true
        default: false
        }
    }

    var isRoomProgress: Bool {
        switch self {
        case .messagesChanged, .tasksChanged, .streaming, .plan, .toolCalls: true
        default: false
        }
    }
}
