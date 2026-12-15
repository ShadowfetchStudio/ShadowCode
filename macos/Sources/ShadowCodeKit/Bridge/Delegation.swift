import Foundation

// ShadowBridge stage 2 (supervised delegation) — DESIGNED, NOT WIRED.
//
// These types fix the shape of controlled delegation so stage 1's storage and UI don't
// paint it into a corner. Nothing in ShadowCode creates, launches or sends a delegation
// yet: the stage-1 client refuses every tool outside `T3ToolPolicy.readOnly`, and the
// sign-in asks for Read only. Stage 2 needs the owner's go-ahead (it would start threads
// that use the owner's Claude/Codex/Grok subscriptions inside T3 Code).
//
// The rules the types encode (SHADOWBRIDGE_SPEC.md, phase 2-4):
// - Intent first: a delegation is stored with an idempotency key *before* `t3_thread_launch`
//   is called; T3 Code's `clientRequestId` carries the same key (T3 derives the thread ID
//   from it, so a retried launch returns the same thread instead of a second one).
// - The external thread ID is stored the moment T3 Code returns it; after a restart,
//   ShadowCode reconciles by key instead of launching again.
// - Permission mode at most Supervised; never Full access by default.
// - One active writer per repository and branch; worktrees for parallel work.
// - Budgets: turns, wall-clock time, delegations per room; delegated work never delegates.
// - Every launch needs a ShadowCode approval card (provider, model, worktree, cost note).
// - "Done" needs evidence: build and test commands with their results, plus an
//   independent review on a different provider; at most 2 review cycles by default.

/// T3 Code's permission modes (docs/user/permission-modes.md), ordered by trust.
public enum T3PermissionMode: String, Sendable, Codable, Comparable, CaseIterable {
    case supervised = "approval-required"
    case autoAcceptEdits = "auto-accept-edits"
    case auto = "auto"
    case fullAccess = "full-access"

    private var order: Int { Self.allCases.firstIndex(of: self) ?? 0 }
    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.order < rhs.order }
}

public struct DelegationBudget: Sendable, Codable, Equatable {
    public var maxTurns: Int = 6
    public var maxWallClock: TimeInterval = 45 * 60
    public var maxDelegationsPerRoom: Int = 3
    public var maxReviewCycles: Int = 2
    public init() {}
}

/// What a ShadowCode agent asks T3 Code to do, before anyone approves it.
public struct DelegationRequest: Sendable, Codable, Equatable {
    /// Also sent as T3 Code's `clientRequestId`.
    public var idempotencyKey: String
    public var roomID: String
    public var requestedByAgentID: String
    public var t3ProjectID: String
    public var providerInstanceID: String
    public var model: String
    public var permissionMode: T3PermissionMode
    /// Base branch for a new worktree; nil only for read-only investigations.
    public var worktreeBase: String?
    public var title: String
    public var brief: String
    public var budget: DelegationBudget
    /// Set when this request came from delegated work (always refused: no recursion).
    public var parentDelegationKey: String?
}

/// A delegation's life. Transitions are checked by `DelegationState.canMove(to:)`.
public enum DelegationState: String, Sendable, Codable, Equatable {
    case proposed          // stored, waiting for the ShadowCode approval card
    case declined          // the person said no
    case launching         // approved; intent + key stored; t3_thread_launch in flight
    case running           // external thread ID stored
    case needsInput        // T3 Code waits on a person (shown as a ShadowCode approval)
    case settled           // the run ended; result not yet collected
    case reviewing         // independent review thread on another provider
    case verified          // evidence complete
    case failed
    case cancelled         // interrupt, then force stop if ignored

    public func canMove(to next: DelegationState) -> Bool {
        switch (self, next) {
        case (.proposed, .declined), (.proposed, .launching): true
        case (.launching, .running), (.launching, .failed): true
        case (.running, .needsInput), (.running, .settled), (.running, .cancelled), (.running, .failed): true
        case (.needsInput, .running), (.needsInput, .cancelled), (.needsInput, .settled): true
        case (.settled, .reviewing), (.settled, .verified), (.settled, .failed), (.settled, .running): true
        case (.reviewing, .verified), (.reviewing, .running), (.reviewing, .failed): true
        default: false
        }
    }
}

/// Proof that delegated work is done, collected from T3 Code and the repository.
public struct CompletionEvidence: Sendable, Codable, Equatable {
    public struct CommandResult: Sendable, Codable, Equatable {
        public var command: String
        public var exitCode: Int32
        public var summary: String
    }
    public var finalMessage: String?
    public var changedFiles: [String]
    public var build: CommandResult?
    public var tests: CommandResult?
    public var reviewThreadID: String?
    public var reviewProvider: String?
    public var pullRequestURL: String?

    /// Complete when build and tests passed and a different provider reviewed the work.
    public func isComplete(implementingProvider: String) -> Bool {
        build?.exitCode == 0 && tests?.exitCode == 0 && reviewThreadID != nil
            && reviewProvider != nil && reviewProvider != implementingProvider
    }
}

public struct DelegationRecord: Sendable, Codable, Equatable {
    public var request: DelegationRequest
    public var state: DelegationState
    /// T3 Code's thread ID, stored as soon as the launch returns.
    public var externalThreadID: String?
    public var evidence: CompletionEvidence?
    public var reviewCycles: Int
    public var createdAt: Date
    public var updatedAt: Date
}

public enum DelegationPolicy {
    /// Why a request can't even be proposed, or nil if it may go to the approval card.
    public static func refusal(_ request: DelegationRequest, activeInRoom: Int,
                               activeWriters: Set<String>, repositoryBranch: String) -> String? {
        if request.parentDelegationKey != nil { return "Delegated work can't delegate further." }
        if request.permissionMode > .supervised { return "Delegations run in Supervised mode at most." }
        if activeInRoom >= request.budget.maxDelegationsPerRoom { return "This room has reached its delegation limit." }
        if request.worktreeBase == nil && activeWriters.contains(repositoryBranch) {
            return "Another delegation is already changing \(repositoryBranch); use a worktree."
        }
        return nil
    }
}
