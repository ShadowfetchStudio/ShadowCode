import Foundation
import ShadowCodeKit

/// Display only. Saving and merging always use the original file contents.
struct ReviewLines: Sendable {
    struct Row: Sendable {
        enum Kind: Sendable { case context, removed, added }
        let kind: Kind
        let content: Substring

        var text: Substring { content.utf8.last == 10 ? content.dropLast() : content }
        var mark: String {
            switch kind {
            case .context: " "
            case .removed: "−"
            case .added: "+"
            }
        }
        var ending: String? {
            guard kind != .context else { return nil }
            if content.last == "\r\n" { return "CRLF" }
            return content.last == "\n" ? nil : "No final newline"
        }
    }

    /// A change in spelling, line endings or Unicode encoding must invalidate
    /// an earlier rendering, even when Swift considers the strings equivalent.
    struct Input: Equatable, Sendable {
        let diff: FileDiff
        var preview: Bool = false
        var focusLine: Int?

        static func == (a: Input, b: Input) -> Bool {
            guard a.preview == b.preview, a.focusLine == b.focusLine, a.diff.path == b.diff.path,
                  a.diff.newText.utf8.elementsEqual(b.diff.newText.utf8) else { return false }
            switch (a.diff.oldText, b.diff.oldText) {
            case (nil, nil): return true
            case (let a?, let b?): return a.utf8.elementsEqual(b.utf8)
            default: return false
            }
        }
    }

    let input: Input
    let rows: [Row]
    let changeStarts: [Int]
    let grouped: Bool
    let hidesReplacement: Bool
    let initialChange: Int
    let initialRow: Int
    let firstRow: Int
    let total: Int
    var isExcerpt: Bool { rows.count < total }

    init(_ input: Input) throws {
        try Task.checkCancellation()
        self.input = input
        let old = try Self.split(input.diff.oldText ?? "")
        let new = try Self.split(input.diff.newText)
        var start = 0, a = old.count, b = new.count
        while start < a, start < b, Self.equal(old[start], new[start]) {
            if start.isMultiple(of: 1024) { try Task.checkCancellation() }
            start += 1
        }
        while a > start, b > start, Self.equal(old[a - 1], new[b - 1]) {
            if a.isMultiple(of: 1024) { try Task.checkCancellation() }
            a -= 1
            b -= 1
        }
        try Task.checkCancellation()

        // Bound the worst case for completely different files. On a large
        // rewrite, show both versions of the replaced block in their entirety.
        let large = max(a, b) - start > 768
        grouped = large && a > start && b > start && a != b
        var removed = IndexSet(), added = IndexSet()
        if large, a == b {
            // Preserve distant edits with unchanged lines between them.
            for i in start..<a {
                if i.isMultiple(of: 1024) { try Task.checkCancellation() }
                if !Self.equal(old[i], new[i]) { removed.insert(i) }
            }
            added = removed
        } else if grouped || a == start || b == start {
            removed.insert(integersIn: start..<a)
            added.insert(integersIn: start..<b)
        } else {
            for change in new[start..<b].difference(from: old[start..<a], by: Self.equal) {
                switch change {
                case .remove(let i, _, _): removed.insert(start + i)
                case .insert(let i, _, _): added.insert(start + i)
                }
            }
        }
        try Task.checkCancellation()
        total = old.count + added.count
        let limit = input.preview ? 400 : total
        let changed = !removed.isEmpty || !added.isEmpty
        let offset = input.preview && changed ? max(0, start - 3) : 0
        firstRow = offset
        var buffer: [Row] = [], starts: [Int] = []
        buffer.reserveCapacity(min(total, limit))
        // A conflict points into the old file. Insertions before it can
        // move the corresponding row in the displayed comparison.
        let focus = input.focusLine.map { max(1, $0) - 1 }
        var focused: (change: Int, row: Int)?
        var i = offset, j = offset
        while buffer.count < limit && (i < old.count || j < new.count) {
            if buffer.count.isMultiple(of: 1024) { try Task.checkCancellation() }
            let oldIndex = i
            let row: Row
            if removed.contains(i) {
                row = Row(kind: .removed, content: old[i])
                i += 1
            } else if added.contains(j) {
                row = Row(kind: .added, content: new[j])
                j += 1
            } else {
                row = Row(kind: .context, content: new[j])
                i += 1
                j += 1
            }
            if row.kind != .context && (buffer.isEmpty || buffer.last?.kind == .context) { starts.append(buffer.count) }
            if focus == oldIndex, focused == nil, row.kind != .context {
                focused = (starts.count - 1, buffer.count)
            }
            buffer.append(row)
        }
        initialChange = focused?.change ?? 0
        initialRow = focused?.row ?? starts.first ?? 0
        hidesReplacement = input.preview && !added.isEmpty && !buffer.contains { $0.kind == .added }
        rows = buffer
        changeStarts = starts
    }

    private static func equal(_ lhs: Substring, _ rhs: Substring) -> Bool {
        let a = lhs.utf8, b = rhs.utf8
        guard a.count == b.count else { return false }
        if let fast = a.withContiguousStorageIfAvailable({ abuf -> Bool? in
            b.withContiguousStorageIfAvailable { bbuf -> Bool in
                guard abuf.count == bbuf.count else { return false }
                guard abuf.count > 0, let ap = abuf.baseAddress, let bp = bbuf.baseAddress else { return true }
                return memcmp(ap, bp, abuf.count) == 0
            }
        }), let fast {
            return fast
        }
        return a.elementsEqual(b)
    }

    /// Retain the line ending, including CRLF. A final newline changes
    /// the preceding line and does not introduce a phantom empty row.
    private static func split(_ text: String) throws -> [Substring] {
        let bytes = text.utf8
        var lines: [Substring] = []
        lines.reserveCapacity(max(16, bytes.count / 40))
        if let fast = try bytes.withContiguousStorageIfAvailable({ buffer -> [Substring] in
            guard let base = buffer.baseAddress else { return [] }
            let total = buffer.count
            var pos = 0
            var startIdx = bytes.startIndex
            var scanned = 0
            while pos < total {
                if scanned >= 65_536 {
                    try Task.checkCancellation()
                    scanned = 0
                }
                if let found = memchr(base.advanced(by: pos), 10, total - pos) {
                    let endOffset = (UnsafeRawPointer(found) - UnsafeRawPointer(base)) + 1
                    let len = endOffset - pos
                    let endIdx = bytes.index(startIdx, offsetBy: len)
                    lines.append(text[startIdx..<endIdx])
                    scanned += len
                    pos = endOffset
                    startIdx = endIdx
                } else {
                    lines.append(text[startIdx...])
                    break
                }
            }
            return lines
        }) {
            return fast
        }
        var start = text.startIndex
        for (offset, i) in bytes.indices.enumerated() {
            if offset.isMultiple(of: 65_536) { try Task.checkCancellation() }
            guard bytes[i] == 10 else { continue }
            let end = bytes.index(after: i)
            lines.append(text[start..<end])
            start = end
        }
        if start < text.endIndex { lines.append(text[start...]) }
        return lines
    }
}
