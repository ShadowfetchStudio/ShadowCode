import Foundation

/// How the user chooses to resolve an overlapping edit between two agents.
public enum EditConflictResolution: String, Sendable, Codable, CaseIterable {
    case keepFirst = "keep_first"
    case keepSecond = "keep_second"
    case keepBoth = "keep_both"
    case keepBase = "keep_base"

    public var label: String {
        switch self {
        case .keepFirst: "Keep first agent's edit"
        case .keepSecond: "Keep second agent's edit"
        case .keepBoth: "Keep both edits"
        case .keepBase: "Keep original lines"
        }
    }
}

/// One segment of a file involved in a two-agent overlapping edit.
public enum ConflictHunk: Sendable, Equatable, Identifiable {
    case unchanged(id: Int, baseRange: Range<Int>, lines: [String])
    case nonConflicting(id: Int, agentID: String, agentName: String, baseRange: Range<Int>, lines: [String])
    case conflicting(id: Int, baseRange: Range<Int>, baseLines: [String], firstLines: [String], secondLines: [String])

    public var id: Int {
        switch self {
        case .unchanged(let id, _, _), .nonConflicting(let id, _, _, _, _), .conflicting(let id, _, _, _, _):
            return id
        }
    }

    public var isConflicting: Bool {
        if case .conflicting = self { return true }
        return false
    }
}

/// An overlapping file edit proposed or applied by two distinct agents in the same room.
public struct EditConflict: Sendable, Equatable, Identifiable {
    public struct Candidate: Sendable, Equatable {
        public var approvalID: String
        public var taskID: String
        public var agentID: String
        public var agentName: String
        public var diff: FileDiff
        public var changedLineRange: ClosedRange<Int>

        public init(approvalID: String, taskID: String, agentID: String, agentName: String, diff: FileDiff, changedLineRange: ClosedRange<Int>) {
            self.approvalID = approvalID
            self.taskID = taskID
            self.agentID = agentID
            self.agentName = agentName
            self.diff = diff
            self.changedLineRange = changedLineRange
        }
    }

    public var id: String
    public var roomID: String
    public var path: String
    public var baseText: String
    public var first: Candidate
    public var second: Candidate
    public var overlappingLines: ClosedRange<Int>
    public var hunks: [ConflictHunk]

    public var fileName: String { URL(fileURLWithPath: path).lastPathComponent }

    public var sameAuthorNames: Bool { first.agentName.caseInsensitiveCompare(second.agentName) == .orderedSame }
    // A person can name an agent “Both”. Keep the single-edit commands
    // distinct from each other and from the combined “Keep Both” command.
    private var needsPositions: Bool {
        sameAuthorNames || [first.agentName, second.agentName].contains { $0.caseInsensitiveCompare("Both") == .orderedSame }
    }
    public var firstLabel: String { needsPositions ? "\(first.agentName) (first)" : first.agentName }
    public var secondLabel: String { needsPositions ? "\(second.agentName) (second)" : second.agentName }

    /// VoiceOver-ready summary naming both authors, the file, and the overlapping line span.
    public var accessibilitySummary: String {
        let rangeText = overlappingLines.lowerBound == overlappingLines.upperBound
            ? "line \(overlappingLines.lowerBound)"
            : "lines \(overlappingLines.lowerBound) to \(overlappingLines.upperBound)"
        return "Overlapping edit in \(fileName) on \(rangeText) between \(firstLabel) and \(secondLabel)."
    }

    public init(id: String, roomID: String, path: String, baseText: String, first: Candidate, second: Candidate,
                overlappingLines: ClosedRange<Int>, hunks: [ConflictHunk]) {
        self.id = id
        self.roomID = roomID
        self.path = path
        self.baseText = baseText
        self.first = first
        self.second = second
        self.overlappingLines = overlappingLines
        self.hunks = hunks
    }

    /// Produces the resolved file text for `choice`, preserving all non-conflicting edits from both agents
    /// as well as any unrelated edits already present in `currentDiskText`.
    public func resolvedText(for choice: EditConflictResolution, currentDiskText: String? = nil) -> String {
        let trailingNewline = baseText.hasSuffix("\n") || first.diff.newText.hasSuffix("\n") || second.diff.newText.hasSuffix("\n")
        var out: [String] = []
        for hunk in hunks {
            switch hunk {
            case .unchanged(_, _, let lines):
                out += lines
            case .nonConflicting(_, _, _, _, let lines):
                out += lines
            case .conflicting(_, _, let base, let firstLines, let secondLines):
                switch choice {
                case .keepFirst: out += firstLines
                case .keepSecond: out += secondLines
                case .keepBoth: out += firstLines + secondLines
                case .keepBase: out += base
                }
            }
        }
        let merged = Self.joinLines(out, trailingNewline: trailingNewline)
        guard let currentDiskText, currentDiskText != baseText, currentDiskText != merged else {
            return merged
        }
        // Preserve any unrelated edits present on disk outside the conflicting lines.
        return EditConflictMerge.threeWay(base: baseText, preferred: merged, secondary: currentDiskText)
    }

    static func splitLines(_ text: String) -> [String] {
        guard !text.isEmpty else { return [] }
        let utf8 = text.utf8
        var lines: [String] = []
        var start = utf8.startIndex
        var index = start
        while index < utf8.endIndex {
            if utf8[index] == 0x0A {
                lines.append(String(text[start..<index]))
                utf8.formIndex(after: &index)
                start = index
            } else {
                utf8.formIndex(after: &index)
            }
        }
        if start < utf8.endIndex {
            lines.append(String(text[start..<utf8.endIndex]))
        }
        return lines
    }

    static func joinLines(_ lines: [String], trailingNewline: Bool) -> String {
        guard !lines.isEmpty else { return "" }
        return lines.joined(separator: "\n") + (trailingNewline ? "\n" : "")
    }
}

/// Snapshot kept after resolving a conflict so Undo restores only the resolved region
/// while preserving any unrelated edits made elsewhere in the file.
public struct ResolvedEditConflict: Sendable, Equatable, Identifiable {
    public var id: String
    public var conflictID: String
    public var roomID: String
    public var path: String
    public var firstAgentName: String
    public var secondAgentName: String
    public var choice: EditConflictResolution
    public var beforeResolutionText: String
    public var afterResolutionText: String
    public var resolvedAt: Date

    public var fileName: String { URL(fileURLWithPath: path).lastPathComponent }

    /// Use the names captured at resolution, even if an agent is later removed.
    public var outcome: String {
        let same = firstAgentName.caseInsensitiveCompare(secondAgentName) == .orderedSame
        switch choice {
        case .keepFirst: return same ? "Kept \(firstAgentName)’s first edit" : "Kept \(firstAgentName)’s edit"
        case .keepSecond: return same ? "Kept \(secondAgentName)’s second edit" : "Kept \(secondAgentName)’s edit"
        case .keepBoth: return "Kept both edits"
        case .keepBase: return "Kept the original lines"
        }
    }

    public var contributors: String {
        if firstAgentName.caseInsensitiveCompare(secondAgentName) == .orderedSame {
            return "Two agents named \(firstAgentName) proposed changes."
        }
        return "Proposals from \(firstAgentName) and \(secondAgentName)."
    }

    public var outcomeSummary: String { "\(outcome) in \(fileName)." }

    public init(id: String = newID(), conflictID: String, roomID: String, path: String, firstAgentName: String,
                secondAgentName: String, choice: EditConflictResolution, beforeResolutionText: String,
                afterResolutionText: String, resolvedAt: Date = .now) {
        self.id = id
        self.conflictID = conflictID
        self.roomID = roomID
        self.path = path
        self.firstAgentName = firstAgentName
        self.secondAgentName = secondAgentName
        self.choice = choice
        self.beforeResolutionText = beforeResolutionText
        self.afterResolutionText = afterResolutionText
        self.resolvedAt = resolvedAt
    }

    /// Computes the text to write when undoing this conflict resolution.
    /// Reverts the conflict resolution while preserving any unrelated edits in `currentDiskText`.
    public func undoneText(currentDiskText: String) -> String {
        if currentDiskText == afterResolutionText {
            return beforeResolutionText
        }
        return EditConflictMerge.threeWay(base: afterResolutionText, preferred: beforeResolutionText, secondary: currentDiskText)
    }
}

/// Detects overlapping edits between distinct agents in a room and builds 3-way conflict hunks.
public enum EditConflictDetector {
    struct LineEdit: Sendable, Equatable {
        /// Half-open range of 0-based line indices in `base` replaced by `replacement`.
        var baseRange: Range<Int>
        var replacement: [String]

        func overlaps(_ other: LineEdit) -> Bool {
            if baseRange.isEmpty && other.baseRange.isEmpty {
                return baseRange.lowerBound == other.baseRange.lowerBound
            }
            if baseRange.isEmpty {
                return baseRange.lowerBound >= other.baseRange.lowerBound && baseRange.lowerBound <= other.baseRange.upperBound
            }
            if other.baseRange.isEmpty {
                return other.baseRange.lowerBound >= baseRange.lowerBound && other.baseRange.lowerBound <= baseRange.upperBound
            }
            return baseRange.lowerBound < other.baseRange.upperBound && other.baseRange.lowerBound < baseRange.upperBound
        }
    }

    /// Finds overlapping edits across pending (and recently approved) approvals from different agents in `roomID`.
    public static func detect(approvals: [ApprovalRequest], agents: [String: AgentRecord], roomID: String) -> [EditConflict] {
        detect(approvals: approvals, agents: agents, roomID: roomID, at: nil)
    }

    /// Rechecking a single file still needs the latest proposal from
    /// each author on that path, but no line comparisons for other files.
    static func detect(approvals: [ApprovalRequest], agents: [String: AgentRecord], roomID: String,
                       at target: String?) -> [EditConflict] {
        // Consider pending and approved edit requests in chronological order (oldest first).
        let relevant = approvals
            .filter { $0.roomID == roomID && ($0.state == .pending || $0.state == .approved) && !$0.diffs.isEmpty }
            .sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }

        struct Entry {
            var approval: ApprovalRequest
            var diff: FileDiff
            var path: String
        }

        var byPath: [String: [Entry]] = [:]
        for approval in relevant {
            for diff in approval.diffs {
                let std = URL(fileURLWithPath: diff.path).standardizedFileURL.path
                if let target, std != target { continue }
                byPath[std, default: []].append(Entry(approval: approval, diff: diff, path: std))
            }
        }

        var conflicts: [EditConflict] = []
        for (path, entries) in byPath.sorted(by: { $0.key < $1.key }) {
            // Compare the latest entry from each distinct agent on this file.
            var latestByAgent: [String: Entry] = [:]
            for entry in entries {
                latestByAgent[entry.approval.agentID] = entry
            }
            let distinct = latestByAgent.values.sorted { ($0.approval.createdAt, $0.approval.id) < ($1.approval.createdAt, $1.approval.id) }
            guard distinct.count >= 2 else { continue }
            // Approved edits to this file in the order they were approved.
            let approved = entries.filter { $0.approval.state == .approved }.enumerated()
                .map { (at: $1.approval.decidedAt ?? $1.approval.createdAt, order: $0, text: $1.diff.newText) }
                .sorted { ($0.at, $0.order) < ($1.at, $1.order) }

            for i in 0..<distinct.count {
                for j in (i + 1)..<distinct.count {
                    let a = distinct[i]
                    let b = distinct[j]
                    // At least one side must be pending, or both approved with differing final text.
                    guard a.approval.state == .pending || b.approval.state == .pending || a.diff.newText != b.diff.newText else { continue }
                    guard a.diff.newText != b.diff.newText else { continue }
                    // Made in turn: `b` starts from the file as the latest edit approved before it
                    // left it, so it already contains `a` (or whatever replaced `a`).
                    if a.approval.state == .approved, (a.approval.decidedAt ?? a.approval.createdAt) <= b.approval.createdAt,
                       let start = b.diff.oldText,
                       let latest = approved.last(where: { $0.at <= b.approval.createdAt }),
                       latest.text.utf8.elementsEqual(start.utf8) { continue }
                    let nameA = agents[a.approval.agentID]?.name ?? "Agent A"
                    let nameB = agents[b.approval.agentID]?.name ?? "Agent B"
                    if let conflict = buildConflict(roomID: roomID, path: path,
                                                    firstApproval: a.approval, firstDiff: a.diff, firstName: nameA,
                                                    secondApproval: b.approval, secondDiff: b.diff, secondName: nameB) {
                        conflicts.append(conflict)
                    }
                }
            }
        }
        return conflicts
    }

    /// Builds an `EditConflict` if `firstDiff` and `secondDiff` touch overlapping lines relative to their base.
    public static func buildConflict(roomID: String, path: String,
                                     firstApproval: ApprovalRequest, firstDiff: FileDiff, firstName: String,
                                     secondApproval: ApprovalRequest, secondDiff: FileDiff, secondName: String) -> EditConflict? {
        let baseText = firstDiff.oldText ?? secondDiff.oldText ?? ""
        let baseLines = EditConflict.splitLines(baseText)
        let firstLines = EditConflict.splitLines(firstDiff.newText)
        let secondLines = EditConflict.splitLines(secondDiff.newText)

        let editsA = computeLineEdits(base: baseLines, target: firstLines)
        let editsB = computeLineEdits(base: baseLines, target: secondLines)
        guard !editsA.isEmpty, !editsB.isEmpty else { return nil }

        // Check if any edit from A overlaps any edit from B (with differing replacement).
        var overlapLower = Int.max
        var overlapUpper = Int.min
        var hasOverlap = false
        for ea in editsA {
            for eb in editsB where ea.overlaps(eb) && ea.replacement != eb.replacement {
                hasOverlap = true
                let low = min(ea.baseRange.lowerBound, eb.baseRange.lowerBound)
                let high = max(ea.baseRange.upperBound, eb.baseRange.upperBound)
                overlapLower = min(overlapLower, low)
                overlapUpper = max(overlapUpper, max(low + 1, high))
            }
        }
        guard hasOverlap else { return nil }

        let hunks = buildHunks(base: baseLines, editsA: editsA, editsB: editsB,
                               agentAID: firstApproval.agentID, agentAName: firstName,
                               agentBID: secondApproval.agentID, agentBName: secondName)

        let rangeA = overallLineRange(editsA, lineCount: baseLines.count)
        let rangeB = overallLineRange(editsB, lineCount: baseLines.count)
        let overlap1Based = (overlapLower + 1)...max(overlapLower + 1, overlapUpper)

        let first = EditConflict.Candidate(approvalID: firstApproval.id, taskID: firstApproval.taskID,
                                           agentID: firstApproval.agentID, agentName: firstName,
                                           diff: firstDiff, changedLineRange: rangeA)
        let second = EditConflict.Candidate(approvalID: secondApproval.id, taskID: secondApproval.taskID,
                                            agentID: secondApproval.agentID, agentName: secondName,
                                            diff: secondDiff, changedLineRange: rangeB)
        let id = "\(firstApproval.id):\(secondApproval.id):\(path)"
        return EditConflict(id: id, roomID: roomID, path: path, baseText: baseText,
                            first: first, second: second, overlappingLines: overlap1Based, hunks: hunks)
    }

    static func computeLineEdits(base: [String], target: [String]) -> [LineEdit] {
        var prefix = 0
        let minCount = min(base.count, target.count)
        while prefix < minCount && base[prefix] == target[prefix] { prefix += 1 }
        var suffix = 0
        let remaining = minCount - prefix
        while suffix < remaining && base[base.count - 1 - suffix] == target[target.count - 1 - suffix] { suffix += 1 }
        let baseEnd = base.count - suffix
        let targetEnd = target.count - suffix
        if prefix == baseEnd && prefix == targetEnd { return [] }
        if prefix == baseEnd {
            return [LineEdit(baseRange: prefix..<prefix, replacement: Array(target[prefix..<targetEnd]))]
        }
        if prefix == targetEnd {
            return [LineEdit(baseRange: prefix..<baseEnd, replacement: [])]
        }
        let baseMid = base[prefix..<baseEnd]
        let targetMid = target[prefix..<targetEnd]
        let diff = targetMid.difference(from: baseMid)
        let baseMidCount = baseEnd - prefix
        let targetMidCount = targetEnd - prefix
        var removed = [Bool](repeating: false, count: baseMidCount)
        var inserted = [String?](repeating: nil, count: targetMidCount)
        for change in diff {
            switch change {
            case .remove(let offset, _, _): removed[offset] = true
            case .insert(let offset, let element, _): inserted[offset] = element
            }
        }
        // Walk baseMid (b) and targetMid (t) in lockstep to coalesce contiguous changed spans into hunks.
        var edits: [LineEdit] = []
        var b = 0
        var t = 0
        while b < baseMidCount || t < targetMidCount {
            let isRemoved = b < baseMidCount && removed[b]
            let isInserted = t < targetMidCount && inserted[t] != nil
            if !isRemoved && !isInserted {
                b += 1
                t += 1
                continue
            }
            let startB = b
            var replacement: [String] = []
            while (b < baseMidCount && removed[b]) || (t < targetMidCount && inserted[t] != nil) {
                if b < baseMidCount && removed[b] {
                    b += 1
                } else if t < targetMidCount, let line = inserted[t] {
                    replacement.append(line)
                    t += 1
                }
            }
            edits.append(LineEdit(baseRange: (prefix + startB)..<(prefix + b), replacement: replacement))
        }
        return edits
    }

    private static func overallLineRange(_ edits: [LineEdit], lineCount: Int) -> ClosedRange<Int> {
        guard let first = edits.first, let last = edits.last else { return 1...max(1, lineCount) }
        let start = first.baseRange.lowerBound + 1
        let end = max(start, last.baseRange.upperBound)
        return start...end
    }

    private static func buildHunks(base: [String], editsA: [LineEdit], editsB: [LineEdit],
                                   agentAID: String, agentAName: String,
                                   agentBID: String, agentBName: String) -> [ConflictHunk] {
        var hunks: [ConflictHunk] = []
        var nextID = 0
        var pos = 0
        var iA = 0
        var iB = 0

        func emitUnchanged(_ range: Range<Int>) {
            guard !range.isEmpty else { return }
            hunks.append(.unchanged(id: nextID, baseRange: range, lines: Array(base[range])))
            nextID += 1
        }

        while iA < editsA.count || iB < editsB.count {
            let nextA = iA < editsA.count ? editsA[iA] : nil
            let nextB = iB < editsB.count ? editsB[iB] : nil

            switch (nextA, nextB) {
            case let (ea?, eb?):
                if ea.overlaps(eb) {
                    // Expand a conflict cluster if subsequent edits also overlap the cluster.
                    var clusterStart = min(ea.baseRange.lowerBound, eb.baseRange.lowerBound)
                    var clusterEnd = max(ea.baseRange.upperBound, eb.baseRange.upperBound)
                    var groupA = [ea]
                    var groupB = [eb]
                    iA += 1
                    iB += 1
                    var expanded = true
                    while expanded {
                        expanded = false
                        if iA < editsA.count && editsA[iA].baseRange.lowerBound <= clusterEnd {
                            clusterStart = min(clusterStart, editsA[iA].baseRange.lowerBound)
                            clusterEnd = max(clusterEnd, editsA[iA].baseRange.upperBound)
                            groupA.append(editsA[iA])
                            iA += 1
                            expanded = true
                        }
                        if iB < editsB.count && editsB[iB].baseRange.lowerBound <= clusterEnd {
                            clusterStart = min(clusterStart, editsB[iB].baseRange.lowerBound)
                            clusterEnd = max(clusterEnd, editsB[iB].baseRange.upperBound)
                            groupB.append(editsB[iB])
                            iB += 1
                            expanded = true
                        }
                    }
                    if pos < clusterStart { emitUnchanged(pos..<clusterStart) }
                    let span = clusterStart..<clusterEnd
                    let firstExpanded = apply(groupA, to: base, over: span)
                    let secondExpanded = apply(groupB, to: base, over: span)
                    if firstExpanded == secondExpanded {
                        hunks.append(.nonConflicting(id: nextID, agentID: agentAID, agentName: agentAName, baseRange: span, lines: firstExpanded))
                    } else {
                        hunks.append(.conflicting(id: nextID, baseRange: span, baseLines: Array(base[span]),
                                                  firstLines: firstExpanded, secondLines: secondExpanded))
                    }
                    nextID += 1
                    pos = clusterEnd
                } else if ea.baseRange.lowerBound < eb.baseRange.lowerBound {
                    if pos < ea.baseRange.lowerBound { emitUnchanged(pos..<ea.baseRange.lowerBound) }
                    hunks.append(.nonConflicting(id: nextID, agentID: agentAID, agentName: agentAName,
                                                 baseRange: ea.baseRange, lines: ea.replacement))
                    nextID += 1
                    pos = ea.baseRange.upperBound
                    iA += 1
                } else {
                    if pos < eb.baseRange.lowerBound { emitUnchanged(pos..<eb.baseRange.lowerBound) }
                    hunks.append(.nonConflicting(id: nextID, agentID: agentBID, agentName: agentBName,
                                                 baseRange: eb.baseRange, lines: eb.replacement))
                    nextID += 1
                    pos = eb.baseRange.upperBound
                    iB += 1
                }
            case let (ea?, nil):
                if pos < ea.baseRange.lowerBound { emitUnchanged(pos..<ea.baseRange.lowerBound) }
                hunks.append(.nonConflicting(id: nextID, agentID: agentAID, agentName: agentAName,
                                             baseRange: ea.baseRange, lines: ea.replacement))
                nextID += 1
                pos = ea.baseRange.upperBound
                iA += 1
            case let (nil, eb?):
                if pos < eb.baseRange.lowerBound { emitUnchanged(pos..<eb.baseRange.lowerBound) }
                hunks.append(.nonConflicting(id: nextID, agentID: agentBID, agentName: agentBName,
                                             baseRange: eb.baseRange, lines: eb.replacement))
                nextID += 1
                pos = eb.baseRange.upperBound
                iB += 1
            case (nil, nil):
                break
            }
        }
        if pos < base.count { emitUnchanged(pos..<base.count) }
        return hunks
    }

    private static func apply(_ edits: [LineEdit], to base: [String], over span: Range<Int>) -> [String] {
        var result: [String] = []
        var cursor = span.lowerBound
        for edit in edits {
            if cursor < edit.baseRange.lowerBound {
                result += base[cursor..<edit.baseRange.lowerBound]
            }
            result += edit.replacement
            cursor = edit.baseRange.upperBound
        }
        if cursor < span.upperBound {
            result += base[cursor..<span.upperBound]
        }
        return result
    }
}

/// 3-way line merge helper used to preserve unrelated edits during conflict resolution and undo.
enum EditConflictMerge {
    /// Never apply a stale decision over a later edit to the same region.
    /// Touching insertion boundaries are ambiguous, so ask for another review.
    static func requireDisjoint(base: String, proposed: String, disk: String) throws {
        guard !disk.utf8.elementsEqual(base.utf8) else { return }
        let source = EditConflict.splitLines(base)
        let edits = EditConflictDetector.computeLineEdits(base: source, target: EditConflict.splitLines(proposed))
        let local = EditConflictDetector.computeLineEdits(base: source, target: EditConflict.splitLines(disk))
        // Swift String equality folds canonically equivalent Unicode. Confirm
        // the line edits reproduce every byte before trusting the merge.
        var reconstructed: [String] = []
        var cursor = 0
        for change in local {
            reconstructed += source[cursor..<change.baseRange.lowerBound]
            reconstructed += change.replacement
            cursor = change.baseRange.upperBound
        }
        reconstructed += source[cursor...]
        let text = reconstructed.joined(separator: "\n") + (base.hasSuffix("\n") ? "\n" : "")
        guard text.utf8.elementsEqual(disk.utf8) else {
            throw ShadowError.denied("The file encoding or line endings changed. Review the file before merging.")
        }
        var next = 0
        for edit in edits {
            while next < local.count && local[next].baseRange.upperBound < edit.baseRange.lowerBound { next += 1 }
            var index = next
            while index < local.count && local[index].baseRange.lowerBound <= edit.baseRange.upperBound {
                if edit.overlaps(local[index]) {
                    throw ShadowError.denied("These lines changed on disk. Review the current file before trying again.")
                }
                index += 1
            }
        }
    }

    /// Merges `preferred` and `secondary` relative to `base`.
    /// Disjoint edits from both sides are kept; if both sides touch the exact same line range, `preferred` wins.
    static func threeWay(base: String, preferred: String, secondary: String) -> String {
        let trailing = preferred.hasSuffix("\n") || secondary.hasSuffix("\n") || base.hasSuffix("\n")
        let baseLines = EditConflict.splitLines(base)
        let prefLines = EditConflict.splitLines(preferred)
        let secLines = EditConflict.splitLines(secondary)

        let editsP = EditConflictDetector.computeLineEdits(base: baseLines, target: prefLines)
        let editsS = EditConflictDetector.computeLineEdits(base: baseLines, target: secLines)

        var out: [String] = []
        var pos = 0
        var iP = 0
        var iS = 0

        while iP < editsP.count || iS < editsS.count {
            let nextP = iP < editsP.count ? editsP[iP] : nil
            let nextS = iS < editsS.count ? editsS[iS] : nil

            switch (nextP, nextS) {
            case let (ep?, es?):
                if ep.overlaps(es) {
                    var clusterStart = min(ep.baseRange.lowerBound, es.baseRange.lowerBound)
                    var clusterEnd = max(ep.baseRange.upperBound, es.baseRange.upperBound)
                    var groupP = [ep]
                    iP += 1
                    iS += 1
                    var grew = true
                    while grew {
                        grew = false
                        while iP < editsP.count {
                            let cand = editsP[iP]
                            if cand.baseRange.lowerBound < clusterEnd || (cand.baseRange.isEmpty && cand.baseRange.lowerBound <= clusterEnd) {
                                groupP.append(cand)
                                clusterStart = min(clusterStart, cand.baseRange.lowerBound)
                                clusterEnd = max(clusterEnd, cand.baseRange.upperBound)
                                iP += 1
                                grew = true
                            } else {
                                break
                            }
                        }
                        while iS < editsS.count {
                            let cand = editsS[iS]
                            if cand.baseRange.lowerBound < clusterEnd || (cand.baseRange.isEmpty && cand.baseRange.lowerBound <= clusterEnd) {
                                clusterStart = min(clusterStart, cand.baseRange.lowerBound)
                                clusterEnd = max(clusterEnd, cand.baseRange.upperBound)
                                iS += 1
                                grew = true
                            } else {
                                break
                            }
                        }
                    }
                    if pos < clusterStart { out += baseLines[pos..<clusterStart] }
                    // Preferred wins across the entire overlapping cluster: emit every line
                    // preserved or replaced by preferred so pos advances monotonically.
                    var cursor = max(pos, clusterStart)
                    for edit in groupP {
                        if cursor < edit.baseRange.lowerBound { out += baseLines[cursor..<edit.baseRange.lowerBound] }
                        out += edit.replacement
                        cursor = max(cursor, edit.baseRange.upperBound)
                    }
                    if cursor < clusterEnd { out += baseLines[cursor..<clusterEnd] }
                    pos = max(pos, clusterEnd)
                } else if ep.baseRange.lowerBound < es.baseRange.lowerBound {
                    if pos < ep.baseRange.lowerBound { out += baseLines[pos..<ep.baseRange.lowerBound] }
                    out += ep.replacement
                    pos = ep.baseRange.upperBound
                    iP += 1
                } else {
                    if pos < es.baseRange.lowerBound { out += baseLines[pos..<es.baseRange.lowerBound] }
                    out += es.replacement
                    pos = es.baseRange.upperBound
                    iS += 1
                }
            case let (ep?, nil):
                if pos < ep.baseRange.lowerBound { out += baseLines[pos..<ep.baseRange.lowerBound] }
                out += ep.replacement
                pos = ep.baseRange.upperBound
                iP += 1
            case let (nil, es?):
                if pos < es.baseRange.lowerBound { out += baseLines[pos..<es.baseRange.lowerBound] }
                out += es.replacement
                pos = es.baseRange.upperBound
                iS += 1
            case (nil, nil):
                break
            }
        }
        if pos < baseLines.count { out += baseLines[pos..<baseLines.count] }
        return EditConflict.joinLines(out, trailingNewline: trailing)
    }
}
