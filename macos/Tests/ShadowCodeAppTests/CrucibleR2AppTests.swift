import Foundation
import SwiftUI
import Testing
@testable import ShadowCodeApp
import ShadowCodeKit

@Suite(.serialized) struct SyntaxHighlightPerfTests {
    static let sampleCode: String = {
        let block = """
        // Process a batch of requests with bounds checking
        public func handleBatch(items: [String], limit: Int) async throws -> Int {
            var count = 0
            for item in items where count < limit {
                let message = "processing \\"item\\": \\(item) [ok]"
                if !message.isEmpty { count += 1 }
            }
            return count
        }

        """
        return String(repeating: block, count: 40) // 400 lines, ~12 KB
    }()

    @Test func syntaxHighlightLargeCodeBlockPerformance() {
        let clock = ContinuousClock()
        let start = clock.now
        var totalRuns = 0
        for _ in 0..<10 {
            let highlighted = SyntaxHighlighter.highlight(Self.sampleCode, language: "swift")
            totalRuns += highlighted.runs.count
        }
        let elapsed = clock.now - start
        print("PERF syntax_highlight_400lines_x10=\(elapsed) runs=\(totalRuns)")
        #expect(totalRuns > 0)
        #expect(elapsed < .seconds(5))
    }

    @Test func syntaxHighlighterHandlesEscapedQuotesInStrings() {
        let code = #"let s = "hello \"quoted\" world" + "next""#
        let highlighted = SyntaxHighlighter.highlight(code, language: "swift")
        let plain = String(highlighted.characters)
        #expect(plain == code)
        // Find the run containing `quoted`: it should still be colored orange (inside the first string).
        let quotedRange = highlighted.range(of: "quoted")
        #expect(quotedRange != nil)
        if let quotedRange {
            #expect(highlighted[quotedRange].foregroundColor == .orange)
        }
        // The `+` between strings should NOT be colored orange.
        let plusRange = highlighted.range(of: "+")
        #expect(plusRange != nil)
        if let plusRange {
            #expect(highlighted[plusRange].foregroundColor != .orange)
        }
    }
}
