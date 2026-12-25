import Foundation

/// Changes top-level members of a JSON object without re-encoding the rest of it.
///
/// Decoding into `JSONValue` loses member order (and re-encoding sorts keys), but order
/// carries meaning in what agents send a model: a tool's JSON schema lists its parameters in
/// the order the model should fill them, and llama.cpp's tool-call grammar follows it. With
/// sorted keys Qwen3 4B wrote nanobot's `apply_patch` arguments as `action, new_text,
/// old_text, path` and garbled them (D38). So the gateway forwards the agent's own bytes and
/// replaces only the members it must change (`model`, the token caps).
public enum JSONObjectEdit {
    /// `data` with each member named in `values` set: an existing member's value is replaced
    /// in place (every copy, if the key repeats), and a missing one is appended at the end.
    /// Nil if `data` isn't a single JSON object.
    public static func setting(_ values: [(key: String, value: JSONValue)], in data: Data) -> Data? {
        let bytes = [UInt8](data)
        guard let members = topLevelMembers(bytes) else { return nil }
        // Coalesce duplicate keys so the last value wins (preserving first-seen order).
        var ordered: [(key: String, value: JSONValue)] = []
        var indexByKey: [String: Int] = [:]
        for (key, value) in values {
            if let index = indexByKey[key] {
                ordered[index].value = value
            } else {
                indexByKey[key] = ordered.count
                ordered.append((key, value))
            }
        }
        var replacements: [(range: Range<Int>, text: [UInt8])] = []
        var appended: [UInt8] = []
        for (key, value) in ordered {
            guard let encoded = try? value.encoded() else { return nil }
            let matches = members.members.filter { $0.key == key }
            if matches.isEmpty {
                guard let name = try? JSONValue.string(key).encoded() else { return nil }
                if !(members.members.isEmpty && appended.isEmpty) { appended.append(UInt8(ascii: ",")) }
                appended += [UInt8](name) + [UInt8(ascii: ":")] + [UInt8](encoded)
            } else {
                for match in matches { replacements.append((match.value, [UInt8](encoded))) }
            }
        }
        var result = bytes
        replacements.append((members.close..<members.close, appended))
        for replacement in replacements.sorted(by: { $0.range.lowerBound > $1.range.lowerBound }) {
            result.replaceSubrange(replacement.range, with: replacement.text)
        }
        return Data(result)
    }

    private struct Members {
        var members: [(key: String, value: Range<Int>)]
        /// Index of the object's closing brace.
        var close: Int
    }

    private static func topLevelMembers(_ b: [UInt8]) -> Members? {
        var i = 0
        func skipSpace() { while i < b.count, [0x20, 0x09, 0x0A, 0x0D].contains(b[i]) { i += 1 } }
        /// End index (exclusive) of the string starting at `start` (its opening quote).
        func stringEnd(_ start: Int) -> Int? {
            var j = start + 1
            while j < b.count {
                switch b[j] {
                case UInt8(ascii: "\\"): j += 2
                case UInt8(ascii: "\""): return j + 1
                default: j += 1
                }
            }
            return nil
        }
        /// End index (exclusive) of the value starting at `start`.
        func valueEnd(_ start: Int) -> Int? {
            guard start < b.count else { return nil }
            switch b[start] {
            case UInt8(ascii: "\""): return stringEnd(start)
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                var depth = 0
                var j = start
                while j < b.count {
                    switch b[j] {
                    case UInt8(ascii: "\""):
                        guard let end = stringEnd(j) else { return nil }
                        j = end
                        continue
                    case UInt8(ascii: "{"), UInt8(ascii: "["): depth += 1
                    case UInt8(ascii: "}"), UInt8(ascii: "]"):
                        depth -= 1
                        if depth == 0 { return j + 1 }
                    default: break
                    }
                    j += 1
                }
                return nil
            default:
                var j = start
                while j < b.count, ![UInt8(ascii: ","), UInt8(ascii: "}"), UInt8(ascii: "]"), 0x20, 0x09, 0x0A, 0x0D].contains(b[j]) { j += 1 }
                return j > start ? j : nil
            }
        }
        skipSpace()
        guard i < b.count, b[i] == UInt8(ascii: "{") else { return nil }
        i += 1
        var members: [(key: String, value: Range<Int>)] = []
        skipSpace()
        if i < b.count, b[i] == UInt8(ascii: "}") {
            let close = i
            i += 1
            skipSpace()
            return i == b.count ? Members(members: [], close: close) : nil
        }
        while true {
            skipSpace()
            guard i < b.count, b[i] == UInt8(ascii: "\""), let keyEnd = stringEnd(i),
                  let key = (try? JSONValue.decode(Data(b[i..<keyEnd])))?.string else { return nil }
            i = keyEnd
            skipSpace()
            guard i < b.count, b[i] == UInt8(ascii: ":") else { return nil }
            i += 1
            skipSpace()
            guard let end = valueEnd(i) else { return nil }
            members.append((key, i..<end))
            i = end
            skipSpace()
            guard i < b.count else { return nil }
            if b[i] == UInt8(ascii: ",") { i += 1; continue }
            guard b[i] == UInt8(ascii: "}") else { return nil }
            let close = i
            i += 1
            skipSpace()
            return i == b.count ? Members(members: members, close: close) : nil
        }
    }
}
