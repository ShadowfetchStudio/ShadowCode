import Foundation
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

struct ReviewLinesTests {
    private func edit(_ old: String?, _ new: String) -> FileDiff {
        FileDiff(path: "/fixture/Change.swift", oldText: old, newText: new, insideWorkspace: true)
    }

    private func sample(lines: Int) -> FileDiff {
        let prefix = (0..<lines).map { "Context \($0)" }.joined(separator: "\n") + "\n"
        return edit(prefix + "Before\n", prefix + "After\n")
    }

    @Test func fullReviewIncludesTheLastReplacement() throws {
        let lines = try ReviewLines(.init(diff: sample(lines: 5_010)))
        #expect(!lines.isExcerpt)
        #expect(lines.rows.count == 5_012)
        #expect(lines.changeStarts == [5_010])
        #expect(lines.rows.suffix(2).map(\.mark) == ["−", "+"])
        #expect(lines.rows.suffix(2).map(\.text) == ["Before", "After"])
    }

    @Test func previewStartsNearTheEditAndConflictReviewIncludesIt() throws {
        let diff = sample(lines: 5_010)
        let preview = try ReviewLines(.init(diff: diff, preview: true))
        #expect(preview.isExcerpt)
        #expect(preview.firstRow == 5_007)
        #expect(preview.rows.last?.text == "After")
        #expect(preview.changeStarts == [3])
        let resolution = try ReviewLines(.init(diff: diff))
        #expect(resolution.rows.last?.text == "After")
        #expect(resolution.rows.count == preview.total)
    }

    @Test func everyComparisonReconstructsBothFilesByteForByte() throws {
        let inputs: [String?] = [nil, "", "\n", "a\n", "a", "a\r\n", "A\n\nZ\n", "e\u{301}", "é",
                                 "a\nb\nc", "a\nc", "a\nb\nb\nc", "👩‍💻\n\n👋", "same\nother\nsame\n"]
        for old in inputs {
            for new in inputs.compactMap({ $0 }) {
                try verify(edit(old, new))
            }
        }
        let a = ReviewLines.Input(diff: edit("e\u{301}", "old"))
        let b = ReviewLines.Input(diff: edit("é", "old"))
        #expect(a != b)
        let lines = try ReviewLines(.init(diff: edit("A\r\n", "A")))
        #expect(lines.rows.map(\.ending) == ["CRLF", "No final newline"])
    }

    @Test func sparseChangesKeepTheirContextAndLongReplacementsKeepBothVersions() throws {
        let between = String(repeating: "unchanged\n", count: 10_000)
        let diff = edit("first\n" + between + "last\n", "new first\n" + between + "new last\n")
        let lines = try ReviewLines(.init(diff: diff))
        #expect(!lines.grouped)
        #expect(lines.changeStarts == [0, 10_002])
        try verify(diff)
        let replacement = edit(between, String(repeating: "other\n", count: 10_001))
        let large = try ReviewLines(.init(diff: replacement))
        #expect(large.grouped && large.rows.count == 20_001)
        try verify(replacement)
        let preview = try ReviewLines(.init(diff: replacement, preview: true))
        #expect(preview.rows.count == 400 && preview.isExcerpt && preview.hidesReplacement)
        let equalLength = edit(between, String(repeating: "new line\n", count: 10_000))
        #expect(try ReviewLines(.init(diff: equalLength, preview: true)).hidesReplacement)
        #expect(try !ReviewLines(.init(diff: edit(between, ""), preview: true)).hidesReplacement)
    }

    @Test func conflictOpensAtTheSharedEditAfterUnrelatedChanges() throws {
        let context = String(repeating: "unchanged\n", count: 5_100)
        let original = "first\n" + context + "last\n"
        for name in ["Alice", "Ben"] {
            let diff = edit(original, name + "\n" + context + "final \(name)\n")
            let review = try ReviewLines(.init(diff: diff, focusLine: 5_102))
            #expect(review.initialChange == 1)
            #expect(review.initialRow == 5_102)
            #expect(review.rows[review.initialRow].text == "last")
        }
        let shifted = edit("one\ntwo\nthree\n", "extra\none\ntwo\nnew\n")
        let review = try ReviewLines(.init(diff: shifted, focusLine: 3))
        #expect(review.initialChange == 1 && review.initialRow == 3)
    }

    @Test func aCancelledComparisonDoesNotPublishAPartialResult() async {
        let input = ReviewLines.Input(diff: sample(lines: 1_000))
        let work = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try ReviewLines(input)
        }
        await #expect(throws: CancellationError.self) { _ = try await work.value }
    }

    private func verify(_ diff: FileDiff) throws {
        let lines = try ReviewLines(.init(diff: diff))
        let before = lines.rows.filter { $0.kind != .added }.map(\.content).joined()
        let after = lines.rows.filter { $0.kind != .removed }.map(\.content).joined()
        #expect(String(before).utf8.elementsEqual((diff.oldText ?? "").utf8))
        #expect(String(after).utf8.elementsEqual(diff.newText.utf8))
        #expect(lines.changeStarts.isEmpty == (diff.oldText ?? "").utf8.elementsEqual(diff.newText.utf8))
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_BENCH"] == "1"))
    func comparisonsForABurstOfLargeApprovals() throws {
        for size in [2_600, 10_000] {
            let input = ReviewLines.Input(diff: sample(lines: size), preview: true)
            var samples: [Double] = []
            for _ in 0..<40 {
                let start = ContinuousClock.now
                let lines = try ReviewLines(input)
                samples.append(start.duration(to: .now) / .milliseconds(1))
                try #require(lines.rows.last?.text == "After")
            }
            print("REVIEW-ROWS n=\(size) total=\(samples.reduce(0, +)) p95=\(samples.sorted()[37]) max=\(samples.max() ?? 0)")
        }
    }
}
