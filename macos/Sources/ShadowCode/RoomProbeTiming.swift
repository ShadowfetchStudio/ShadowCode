#if SHADOWCODE_ROOM_PROBE
import Foundation
import ShadowCodeKit
import ShadowCodeApp

extension RoomProbe {
    static var withStream: Bool { environment["SHADOWCODE_PROBE_STREAM"] == "1" }
    static var warm: Bool { environment["SHADOWCODE_PROBE_WARM"] == "1" }

    /// Diagnostic workload only. A real second ACP session shares the
    /// coordinator and store. It never shares the approval room or its queue.
    @MainActor final class Stream {
        private var observer: Task<Void, Never>?
        private(set) var chunks = 0
        private var taskID: String?
        private var messageID: String?
        private var received = 0
        private var before = 0
        private var during = 0

        func start(_ c: Coordinator, workspace: Workspace, agent: AgentRecord) async throws {
            guard withStream else { return }
            let room = try await c.createRoom(workspaceID: workspace.id, title: "Stream", agentIDs: [agent.id])
            await c.observeProbeStream(in: room.id)
            let events = await c.events()
            observer = Task { [weak self] in
                for await event in events {
                    if case .streaming(let owner, let id, let text) = event, owner == room.id {
                        self?.messageID = id
                        self?.received = text.utf8.count
                        self?.chunks += 1
                        RoomTrace.mark("stream.chunk")
                    }
                }
            }
            taskID = try await c.send("HANG", roomID: room.id).first?.id
            let end = ContinuousClock.now + .seconds(10)
            while chunks == 0 {
                guard ContinuousClock.now < end else { throw ShadowError.timeout("No ACP stream before the fill.") }
                try await Task.sleep(for: .milliseconds(10))
            }
        }

        func noteStart() { before = chunks }
        func noteEnd() { during = chunks - before }

        func stop(_ c: Coordinator, model: AppModel, start: ContinuousClock.Instant,
                  committed: ContinuousClock.Instant) async throws {
            guard withStream else { return }
            defer { observer?.cancel() }
            guard let taskID, try await c.store.task(taskID)?.state == .running else {
                throw ShadowError.conflict("The second room stopped early.")
            }
            let timestamps = await c.probeStreamTimes()
            let through = timestamps.prefix { $0 <= committed }.count
            let count = through - timestamps.prefix { $0 < start }.count
            // After the passive-settle boundary, prove the model received
            // every dot up to the last chunk inside the original timer.
            guard let messageID else { throw ShadowError.conflict("Missing second-room reply.") }
            let limit = ContinuousClock.now + .seconds(2)
            while received < through || (model.streaming[messageID]?.utf8.count ?? 0) < through {
                guard ContinuousClock.now < limit else { throw ShadowError.timeout("Stream did not reach the model.") }
                try await Task.sleep(for: .milliseconds(5))
            }
            guard let text = model.streaming[messageID], text.hasPrefix(String(repeating: ".", count: through)) else {
                throw ShadowError.conflict("Second-room text did not match the incoming stream.")
            }
            try await c.stop(taskID: taskID)
            let end = ContinuousClock.now + .seconds(10)
            while try await c.store.task(taskID)?.state != .cancelled {
                guard ContinuousClock.now < end else { throw ShadowError.timeout("Second room did not cancel.") }
                try await Task.sleep(for: .milliseconds(10))
            }
            report("stream active=1 before=\(before) during_fill=\(count) ui_during_fill=\(during) delivered=\(through) cancelled=1")
        }
    }

    /// Inspect only after the original timer and passive-settle boundary. The
    /// room model is the source for the lazy list. A model row is not a frame.
    static func checkVisible(_ model: AppModel, roomID: String, count: Int, history: Int, length: Int) throws {
        let delivered = model.messages.filter { $0.sender == .user }
        let rows = model.probeOpenTasks
        guard model.currentRoom?.id == roomID, delivered.count == history + 1 + count,
              delivered.allSatisfy({ $0.roomID == roomID }),
              delivered.prefix(history).enumerated().allSatisfy({ offset, message in
                  message.taskID == nil && message.body == earlier(offset, length: length)
              }) else { throw ShadowError.conflict("Room history changed before the queue settled.") }

        let request = delivered[history]
        guard rows.count == count + 1, let edit = rows.first, edit.roomID == roomID,
              edit.state == .awaitingApproval, edit.dispatchedAt != nil,
              edit.objective == "EDIT note.txt", request.body == edit.objective, request.taskID == edit.id,
              model.pendingApprovals.count == 1, let card = model.pendingApprovals.first,
              card.state == .pending, card.taskID == edit.id, card.roomID == roomID, card.agentID == edit.ownerAgentID else {
            throw ShadowError.conflict("The pending approval must belong to the interrupted edit.")
        }
        var once = Set<String>()
        for (index, task) in rows.dropFirst().enumerated() {
            let prompt = delivered[history + 1 + index]
            guard task.roomID == roomID, task.id != edit.id, once.insert(task.id).inserted,
                  task.state == .queued, task.dispatchedAt == nil, prompt.taskID == task.id,
                  prompt.body == "Waiting \(index + 1)", task.objective == prompt.body else {
                throw ShadowError.conflict("Ordered prompts or task links missing from the displayed model.")
            }
        }
        report("observed ordered=\(once.count) trace=\(RoomTrace.enabled ? 1 : 0) stream=\(withStream ? 1 : 0) warm=\(warm ? 1 : 0)")
    }

    static func saveTimings(_ sends: [Duration]) throws {
        let nanos = sends.map { String(Int64(($0 / .nanoseconds(1)).rounded())) }
        report("durations_ns=" + nanos.joined(separator: ","))
        if RoomTrace.enabled {
            let trace = try RoomTrace.finish()
            try JSONEncoder().encode(trace).write(to: root.appendingPathComponent("trace.json"), options: .withoutOverwriting)
            report("trace_events=\(trace.count)")
        }
    }
}
#endif
