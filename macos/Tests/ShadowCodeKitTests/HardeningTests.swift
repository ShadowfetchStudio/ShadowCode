import Foundation
import Testing
@testable import ShadowCodeKit

/// Regression tests for the defects found in the Crucible cycle of 2026-12-16
/// (`.ai-learning/CRUCIBLE_2026-12-16.md`, defect ids in each test's comment).

/// C1: JSON nested a few hundred levels deep overflowed the stack of the thread decoding it
/// (SIGBUS, the whole app gone). Every message from an agent, a tool client or the model
/// runtime is decoded with `JSONValue.decode`, so one hostile or broken line was enough.
@Suite struct DeepJSONTests {
    static func nested(_ depth: Int, object: Bool) -> Data {
        object ? Data((String(repeating: #"{"a":"#, count: depth) + "1" + String(repeating: "}", count: depth)).utf8)
            : Data((String(repeating: "[", count: depth) + String(repeating: "]", count: depth)).utf8)
    }

    /// Decodes on a cooperative thread (512 KB stack), where agent lines are decoded.
    static func decodeDetached(_ data: Data) async -> Result<JSONValue, Error> {
        await Task.detached { Result { try JSONValue.decode(data) } }.value
    }

    @Test(arguments: [300, 400, 511, 600, 100_000])
    func deepNestingIsRefusedNotACrash(depth: Int) async {
        for object in [false, true] {
            let result = await Self.decodeDetached(Self.nested(depth, object: object))
            guard case .failure(let error) = result else {
                Issue.record("depth \(depth) (object \(object)) was decoded")
                continue
            }
            #expect(error as? ShadowError == .invalidInput("Message is nested more than \(JSONValue.maxDepth) levels deep"))
        }
    }

    @Test func ordinaryNestingStillDecodes() async throws {
        for object in [false, true] {
            let value = try await Self.decodeDetached(Self.nested(JSONValue.maxDepth, object: object)).get()
            #expect(value != .null)
        }
        // Brackets inside strings (and escaped quotes) aren't nesting.
        let text = #"{"s":"[[[[\"{{{{","n":[1,{"b":[2]}]}"# + String(repeating: " ", count: 10)
        let value = try JSONValue.decode(Data((String(repeating: "[", count: 60) + text + String(repeating: "]", count: 60)).utf8))
        #expect(value[0][0].array != nil)
        #expect(JSONValue.nestingDepth(Data(#""[[[[""#.utf8)) == 0)
        #expect(JSONValue.nestingDepth(Data(#"[{"a":"\\"},[["x"]]]"#.utf8)) == 3)
    }
}
