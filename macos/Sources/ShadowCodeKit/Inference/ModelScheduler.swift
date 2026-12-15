import Dispatch
import Foundation

/// Who is using, or waiting for, the one model slot.
public struct ModelSlotEntry: Sendable, Equatable, Identifiable {
    public enum Purpose: String, Sendable, Equatable {
        /// An agent's chat request through the gateway.
        case agent
        /// The user pressed Load Now in Models.
        case load
        /// The user pressed Measure Speed in Models.
        case benchmark
    }

    public var id: UUID
    /// The agent the request came from; `ModelSlotEntry.user` for the user's own actions.
    public var agentID: String
    /// The model the request asked for (nil: the model selected when it is served).
    public var modelID: String?
    public var purpose: Purpose
    public var enqueuedAt: Date
    /// Set when the request got the slot.
    public var startedAt: Date?

    public static let user = "shadowcode.user"

    public init(id: UUID = UUID(), agentID: String, modelID: String?, purpose: Purpose = .agent,
                enqueuedAt: Date = .now, startedAt: Date? = nil) {
        self.id = id; self.agentID = agentID; self.modelID = modelID; self.purpose = purpose
        self.enqueuedAt = enqueuedAt; self.startedAt = startedAt
    }
}

/// macOS's memory pressure level, from a `DispatchSource` memory-pressure source.
public enum MemoryPressureLevel: String, Sendable, Equatable {
    case normal, warning, critical

    public var allowsLoading: Bool { self == .normal }
}

/// What the model slot is doing right now, for the menu bar, Models and Activity.
public struct ModelQueueSnapshot: Sendable, Equatable {
    /// The request holding the slot.
    public var active: ModelSlotEntry?
    /// Waiting requests in the order they will be served.
    public var waiting: [ModelSlotEntry]
    public var pressure: MemoryPressureLevel
    /// A model is being loaded for the active request.
    public var loadingModelID: String?

    public init(active: ModelSlotEntry? = nil, waiting: [ModelSlotEntry] = [], pressure: MemoryPressureLevel = .normal,
                loadingModelID: String? = nil) {
        self.active = active; self.waiting = waiting; self.pressure = pressure; self.loadingModelID = loadingModelID
    }

    /// 1-based place in line of the agent's first waiting request, or nil when it isn't waiting.
    public func position(of agentID: String) -> Int? {
        waiting.firstIndex { $0.agentID == agentID }.map { $0 + 1 }
    }

    public func isServing(_ agentID: String) -> Bool { active?.agentID == agentID }
}

/// A fair line for the one model slot: each agent (and the user) has its own first-in,
/// first-out line, and the slot goes to the lines in turn, so a busy agent can't starve the
/// others. Bounded per agent and in total; past the bounds a request is refused (the agent
/// gets HTTP 429 and retries), which is the backpressure.
public struct FairQueue: Sendable {
    public var perAgentLimit: Int
    public var totalLimit: Int
    private var lines: [String: [ModelSlotEntry]] = [:]
    /// Agents with waiting entries, in the order they will be served.
    private var rotation: [String] = []
    public private(set) var active: ModelSlotEntry?

    public enum Refusal: Error, Equatable {
        case agentLineFull(limit: Int)
        case queueFull(limit: Int)
    }

    public init(perAgentLimit: Int = 3, totalLimit: Int = 12) {
        self.perAgentLimit = max(1, perAgentLimit)
        self.totalLimit = max(1, totalLimit)
    }

    public var waitingCount: Int { lines.values.reduce(0) { $0 + $1.count } }
    public var isIdle: Bool { active == nil && waitingCount == 0 }

    /// Takes the slot at once when it's free and nobody waits; returns true then.
    /// Otherwise queues the entry (or refuses it) and returns false.
    public mutating func arrive(_ entry: ModelSlotEntry) throws(Refusal) -> Bool {
        if active == nil && waitingCount == 0 {
            var started = entry
            started.startedAt = .now
            active = started
            return true
        }
        let line = lines[entry.agentID] ?? []
        guard line.count < perAgentLimit else { throw .agentLineFull(limit: perAgentLimit) }
        guard waitingCount < totalLimit else { throw .queueFull(limit: totalLimit) }
        lines[entry.agentID] = line + [entry]
        if !rotation.contains(entry.agentID) { rotation.append(entry.agentID) }
        return false
    }

    /// Frees the slot and hands it to the next line in turn. Returns the entry that now holds it.
    public mutating func release() -> ModelSlotEntry? {
        active = nil
        guard let agent = rotation.first, var line = lines[agent], !line.isEmpty else { return nil }
        var next = line.removeFirst()
        rotation.removeFirst()
        if line.isEmpty { lines[agent] = nil } else { lines[agent] = line; rotation.append(agent) }
        next.startedAt = .now
        active = next
        return next
    }

    /// Removes a waiting entry (its request was cancelled). Returns true when it was waiting.
    @discardableResult
    public mutating func remove(_ id: UUID) -> Bool {
        for (agent, line) in lines {
            guard let index = line.firstIndex(where: { $0.id == id }) else { continue }
            var rest = line
            rest.remove(at: index)
            if rest.isEmpty { lines[agent] = nil; rotation.removeAll { $0 == agent } } else { lines[agent] = rest }
            return true
        }
        return false
    }

    /// Ids of an agent's waiting entries.
    public func waitingIDs(of agentID: String) -> [UUID] { (lines[agentID] ?? []).map(\.id) }

    /// Waiting entries in the order `release()` would hand them the slot.
    public var waitingInOrder: [ModelSlotEntry] {
        var copy = self
        copy.active = nil
        var order: [ModelSlotEntry] = []
        while let next = copy.release() { order.append(next) }
        // `release()` stamps startedAt; these haven't started.
        return order.map { var entry = $0; entry.startedAt = nil; return entry }
    }
}

/// How many tokens a request may use: the agent's budget (Settings for that agent), never
/// more than the model's context, with room kept for the reply.
public struct ContextBudget: Sendable, Equatable {
    public var budgetTokens: Int
    public var promptTokens: Int

    /// Tokens kept free for the reply: an eighth of the budget, at most 1,024.
    public var replyReserve: Int { min(1_024, max(64, budgetTokens / 8)) }
    public var fits: Bool { promptTokens + replyReserve <= budgetTokens }
    /// The most the reply may use without running past the budget.
    public var maxReplyTokens: Int { max(0, budgetTokens - promptTokens) }

    public init(budgetTokens: Int, promptTokens: Int) {
        self.budgetTokens = max(1, budgetTokens); self.promptTokens = max(0, promptTokens)
    }

    public static func effective(agentBudget: Int?, modelContext: Int) -> Int {
        guard let agentBudget, agentBudget > 0 else { return modelContext }
        return min(agentBudget, modelContext)
    }
}

/// Something the gateway refused or noticed that the user should see in the room that sent
/// the request (the agent only gets an HTTP error and may word it poorly).
public struct GatewayNotice: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// The prompt is larger than the agent's context budget.
        case contextTooLarge(promptTokens: Int, budgetTokens: Int)
        /// A model wasn't loaded because macOS reported memory pressure.
        case loadRefused(pressure: MemoryPressureLevel, modelID: String)
        /// The agent's line was full and the request was refused.
        case busy
    }
    public var agentID: String
    public var kind: Kind
    public var at: Date

    public init(agentID: String, kind: Kind, at: Date = .now) {
        self.agentID = agentID; self.kind = kind; self.at = at
    }

    public var message: String {
        switch kind {
        case .contextTooLarge(let prompt, let budget):
            "The request was about \(prompt.formatted()) tokens, more than this agent's context budget of \(budget.formatted()) tokens (with room kept for the reply). Start a new room, shorten the message, or raise the budget in the agent's profile."
        case .loadRefused(let pressure, let modelID):
            "ShadowCode didn't load \(modelID) because macOS reports \(pressure == .critical ? "critical" : "high") memory pressure. Quit apps you don't need, or wait, then try again."
        case .busy:
            "The local model's waiting line for this agent was full, so a request was refused. The agent usually retries."
        }
    }
}

/// Watches macOS memory pressure (normal, warning, critical) with a dispatch source and
/// reports changes. One per app.
public final class MemoryPressureWatcher: @unchecked Sendable {
    private let source: DispatchSourceMemoryPressure
    private let lock = NSLock()
    private var current: MemoryPressureLevel = .normal

    public init(onChange: @escaping @Sendable (MemoryPressureLevel) -> Void) {
        source = DispatchSource.makeMemoryPressureSource(eventMask: [.normal, .warning, .critical],
                                                         queue: DispatchQueue(label: "com.shadowfetch.shadowcode.memory-pressure"))
        source.setEventHandler { [weak self] in
            guard let self else { return }
            let event = self.source.data
            let level: MemoryPressureLevel = event.contains(.critical) ? .critical : event.contains(.warning) ? .warning : .normal
            let changed = self.lock.withLock { () -> Bool in
                defer { self.current = level }
                return self.current != level
            }
            if changed { onChange(level) }
        }
        source.activate()
    }

    public var level: MemoryPressureLevel { lock.withLock { current } }

    deinit { source.cancel() }
}
