import Foundation
import Testing
@testable import ShadowCodeKit

/// The gateway forwards an agent's request with only a few top-level members changed, so
/// key order inside tool schemas reaches the model as the agent wrote it (D38).
@Suite struct JSONObjectEditTests {
    func edit(_ text: String, _ values: [(key: String, value: JSONValue)]) -> String? {
        JSONObjectEdit.setting(values, in: Data(text.utf8)).map { String(decoding: $0, as: UTF8.self) }
    }

    @Test func replacesMembersInPlaceAndKeepsEverythingElseByteForByte() {
        let body = #"{"model": "x", "tools": [{"type":"function","function":{"parameters":{"properties":{"path":{},"action":{},"old_text":{},"new_text":{}}}}}], "max_tokens":100000 ,"stream":true}"#
        let out = edit(body, [("model", "qwen"), ("max_tokens", 512)])
        #expect(out == #"{"model": "qwen", "tools": [{"type":"function","function":{"parameters":{"properties":{"path":{},"action":{},"old_text":{},"new_text":{}}}}}], "max_tokens":512 ,"stream":true}"#)
    }

    @Test func appendsMissingMembersAndHandlesEmptyObjects() {
        #expect(edit(#"{"b":1,"a":2}"#, [("max_tokens", 8)]) == #"{"b":1,"a":2,"max_tokens":8}"#)
        #expect(edit("{ }", [("a", 1), ("b", "x")]) == #"{ "a":1,"b":"x"}"#)
        #expect(edit(#"{"a":1,"a":2}"#, [("a", 3)]) == #"{"a":3,"a":3}"#)
    }

    @Test func stringsWithBracesQuotesAndEscapedKeysAreSkippedCorrectly() throws {
        let body = #"{"messages":[{"content":"a } ] \" { [ , \\"}],"mo\u0064el":"old","n":-1.5e3,"ok":null}"#
        let out = try #require(edit(body, [("model", "new")]))
        #expect(out == #"{"messages":[{"content":"a } ] \" { [ , \\"}],"mo\u0064el":"new","n":-1.5e3,"ok":null}"#)
        #expect(try JSONValue.decode(Data(out.utf8))["messages"][0]["content"].string == #"a } ] " { [ , \"#)
    }

    @Test func refusesAnythingThatIsNotOneObject() {
        for bad in ["[1]", #""x""#, #"{"a":1"#, #"{"a":1} {"#, #"{"a" 1}"#, "", #"{"a":"unterminated}"#] {
            #expect(edit(bad, [("a", 2)]) == nil, "\(bad)")
        }
    }
}
