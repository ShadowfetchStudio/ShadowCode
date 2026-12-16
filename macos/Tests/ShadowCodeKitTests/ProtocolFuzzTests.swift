import Foundation
import Testing
@testable import ShadowCodeKit

/// Property and fuzz tests for the parsers that read what agents and local programs send:
/// JSON (every protocol), the gateway's in-place JSON edit, ShadowCode's MCP tool server and
/// the gateway's HTTP request reader. Seeded, so a failure repeats; the seed is in the message.
@Suite struct ProtocolFuzzTests {
    // MARK: Generators

    /// Random JSON with awkward strings (quotes, backslashes, brackets, control characters,
    /// emoji) and numbers that survive a round trip exactly.
    static func value(_ rng: inout SplitMix64, depth: Int = 0) -> JSONValue {
        let pick = depth >= 5 ? Int.random(in: 0..<4, using: &rng) : Int.random(in: 0..<6, using: &rng)
        switch pick {
        case 0: return .null
        case 1: return .bool(Bool.random(using: &rng))
        case 2:
            let integer = Double(Int.random(in: -1_000_000...1_000_000, using: &rng))
            return .number(Bool.random(using: &rng) ? integer : integer / 4)
        case 3: return .string(string(&rng))
        case 4: return .array((0..<Int.random(in: 0...4, using: &rng)).map { _ in value(&rng, depth: depth + 1) })
        default:
            var object: [String: JSONValue] = [:]
            for _ in 0..<Int.random(in: 0...4, using: &rng) { object[string(&rng)] = value(&rng, depth: depth + 1) }
            return .object(object)
        }
    }

    static let pieces: [String] = ["a", "model", "\"", "\\", "{", "}", "[", "]", ":", ",", " ", "\n", "\u{1}", "\u{1F}", "é", "😀", "\u{2028}", "max_tokens", "\\u0041", "/"]

    static func string(_ rng: inout SplitMix64) -> String {
        (0..<Int.random(in: 0...6, using: &rng)).map { _ in pieces.randomElement(using: &rng)! }.joined()
    }

    /// Serializes with random spacing and random (valid) escaping, the way different agents'
    /// JSON libraries write it.
    static func text(_ value: JSONValue, _ rng: inout SplitMix64) -> String {
        func space() -> String { ["", " ", "\n  ", "\t", "\r\n"].randomElement(using: &rng)! }
        switch value {
        case .null: return "null"
        case .bool(let flag): return flag ? "true" : "false"
        case .number(let number):
            if number.rounded() == number { return String(Int64(number)) }
            return Bool.random(using: &rng) ? String(number) : String(format: "%.2fe0", number)
        case .string(let string): return quoted(string, &rng)
        case .array(let items): return "[" + space() + items.map { text($0, &rng) }.joined(separator: space() + "," + space()) + space() + "]"
        case .object(let members):
            let body = members.shuffled(using: &rng).map { quoted($0.key, &rng) + space() + ":" + space() + text($0.value, &rng) }
            return "{" + space() + body.joined(separator: space() + "," + space()) + space() + "}"
        }
    }

    static func quoted(_ string: String, _ rng: inout SplitMix64) -> String {
        var out = "\""
        for scalar in string.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case _ where scalar.value < 0x20: out += String(format: "\\u%04x", scalar.value)
            default:
                guard Int.random(in: 0..<4, using: &rng) == 0 else { out.unicodeScalars.append(scalar); continue }
                for unit in String(scalar).utf16 { out += String(format: "\\u%04X", unit) }
            }
        }
        return out + "\""
    }

    static func depth(_ value: JSONValue) -> Int {
        switch value {
        case .array(let items): 1 + (items.map(depth).max() ?? 0)
        case .object(let members): 1 + (members.values.map(depth).max() ?? 0)
        default: 0
        }
    }

    static func mutate(_ bytes: [UInt8], _ rng: inout SplitMix64) -> [UInt8] {
        var bytes = bytes
        let alphabet = Array("{}[]\":,\\ 0e-.tnu".utf8) + [0x00, 0xFF, 0xC3]
        for _ in 0..<Int.random(in: 1...4, using: &rng) {
            switch Int.random(in: 0..<4, using: &rng) {
            case 0 where !bytes.isEmpty: bytes[Int.random(in: 0..<bytes.count, using: &rng)] = alphabet.randomElement(using: &rng)!
            case 1: bytes.insert(alphabet.randomElement(using: &rng)!, at: Int.random(in: 0...bytes.count, using: &rng))
            case 2 where !bytes.isEmpty: bytes.remove(at: Int.random(in: 0..<bytes.count, using: &rng))
            default: bytes = Array(bytes.prefix(Int.random(in: 0...bytes.count, using: &rng)))
            }
        }
        return bytes
    }

    // MARK: JSON

    @Test func jsonRoundTripsAndDepthMatchesTheStructure() throws {
        var rng = SplitMix64(seed: 0x5EED_0001)
        for index in 0..<3_000 {
            let original = Self.value(&rng)
            let written = Self.text(original, &rng)
            let decoded = try JSONValue.decode(Data(written.utf8))
            #expect(decoded == original, "case \(index): \(written.prefix(200))")
            #expect(try JSONValue.decode(decoded.encoded()) == original, "case \(index): re-encoding changed the value")
            #expect(JSONValue.nestingDepth(Data(written.utf8)) == Self.depth(original), "case \(index): \(written.prefix(200))")
        }
    }

    @Test func mutatedAndRandomJSONNeverCrashesTheDecoder() {
        var rng = SplitMix64(seed: 0x5EED_0002)
        var accepted = 0
        for index in 0..<6_000 {
            let bytes: [UInt8] = index % 3 == 0
                ? (0..<Int.random(in: 0...64, using: &rng)).map { _ in UInt8.random(in: 0...255, using: &rng) }
                : Self.mutate(Array(Self.text(Self.value(&rng), &rng).utf8), &rng)
            if let value = try? JSONValue.decode(Data(bytes)) {
                accepted += 1
                // What decodes re-encodes (or is a number JSON can't carry) and decodes the same.
                if let again = try? value.encoded() { #expect((try? JSONValue.decode(again)) == value, "case \(index)") }
            }
        }
        print("FUZZ json: 6000 random or mutated inputs, \(accepted) accepted")
        #expect(accepted > 100)
    }

    // MARK: Gateway JSON edit

    /// The gateway forwards an agent's own bytes and replaces only `model` and the token caps.
    /// For any object, the edited bytes must decode to the object with those members set.
    @Test func editingMembersInPlaceMatchesDecodingAndSetting() throws {
        var rng = SplitMix64(seed: 0x5EED_0003)
        for index in 0..<3_000 {
            var members = (Self.value(&rng, depth: 1).object ?? [:])
            if Bool.random(using: &rng) { members["model"] = Self.value(&rng, depth: 4) }
            if Bool.random(using: &rng) { members["max_tokens"] = .number(Double(Int.random(in: 0...100_000, using: &rng))) }
            let written = Self.text(.object(members), &rng)
            let changes: [(key: String, value: JSONValue)] = [("model", .string("qwen3-4b")), ("max_tokens", .number(512))]
            let edited = try #require(JSONObjectEdit.setting(changes, in: Data(written.utf8)), "case \(index): \(written.prefix(200))")
            var expected = members
            for change in changes { expected[change.key] = change.value }
            #expect(try JSONValue.decode(edited) == .object(expected), "case \(index): \(written.prefix(200))")
        }
    }

    @Test func editingMalformedBytesNeverCrashesAndNeverInventsAnObject() {
        var rng = SplitMix64(seed: 0x5EED_0004)
        var edited = 0, checked = 0
        defer { print("FUZZ edit: 6000 mangled objects, \(edited) edited, \(checked) of them valid objects checked against decoding") }
        for index in 0..<6_000 {
            let bytes = Self.mutate(Array(Self.text(.object(Self.value(&rng, depth: 1).object ?? [:]), &rng).utf8), &rng)
            guard let result = JSONObjectEdit.setting([("model", .string("m"))], in: Data(bytes)) else { continue }
            edited += 1
            // The gateway only edits bodies that decoded as an object. When the input was one,
            // the result must be one too, with the member set.
            if let original = (try? JSONValue.decode(Data(bytes)))?.object {
                checked += 1
                var expected = original
                expected["model"] = .string("m")
                #expect((try? JSONValue.decode(result)) == .object(expected), "case \(index): \(String(decoding: bytes.prefix(200), as: UTF8.self))")
            }
        }
    }

    // MARK: MCP tool server

    @Test func toolServerAnswersEveryBodyWithoutCrashing() async throws {
        let broker = ActionBroker()
        let token = "sc-test-fuzz-token"
        await broker.reserve(token: token)
        var rng = SplitMix64(seed: 0x5EED_0005)
        var statuses: [Int: Int] = [:]
        defer { print("FUZZ mcp: 2000 bodies, statuses \(statuses.sorted { $0.key < $1.key })") }
        let methods = ["initialize", "ping", "tools/list", "tools/call", "resources/list", "", "tools/call\u{0}", "notifications/initialized"]
        for index in 0..<2_000 {
            var message: [String: JSONValue] = ["jsonrpc": "2.0"]
            if Bool.random(using: &rng) { message["id"] = Self.value(&rng, depth: 4) }
            if Int.random(in: 0..<5, using: &rng) > 0 { message["method"] = Int.random(in: 0..<6, using: &rng) == 0 ? Self.value(&rng, depth: 4) : .string(methods.randomElement(using: &rng)!) }
            if Bool.random(using: &rng) { message["params"] = Self.value(&rng, depth: 2) }
            var body = Array(Self.text(.object(message), &rng).utf8)
            if index % 4 == 0 { body = Self.mutate(body, &rng) }
            let authorization = index % 50 == 0 ? "Bearer sc-test-wrong" : "Bearer \(token)"
            let (status, reply) = await broker.handle(authorization: authorization, body: Data(body))
            statuses[status, default: 0] += 1
            #expect([200, 202, 400, 401].contains(status), "case \(index): status \(status)")
            if status == 200, let reply {
                #expect(reply["jsonrpc"].string == "2.0")
                #expect(reply["result"] != .null || reply["error"] != .null)
                if let sent = try? JSONValue.decode(Data(body)), sent["id"] != .null { #expect(reply["id"] == sent["id"], "case \(index)") }
            }
        }
    }

    // MARK: Gateway HTTP reader

    /// Random and mangled requests sent to the gateway over loopback, each followed by a
    /// half-close: every connection must be answered or closed, none left open, and the
    /// gateway must still serve a real request afterwards.
    @Test func gatewayAnswersOrClosesEveryMangledRequest() async throws {
        let base = GatewayTests()
        let harness = try await base.makeHarness { $0.requestReadTimeout = .seconds(2) }
        defer { Task { await harness.gateway.stop() } }
        let port = UInt16(harness.base.port!)
        var rng = SplitMix64(seed: 0x5EED_0006)
        let lines = ["POST /v1/chat/completions HTTP/1.1", "GET /v1/models HTTP/1.1", "GET / HTTP/1.0", "POST /shadowcode/v1/mcp HTTP/1.1",
                     "BREW /pot HTCPCP/1.0", "GET", "", "GET /v1/models HTTP/1.1 extra", "\u{0}\u{1}"]
        let headers = ["Authorization: Bearer \(harness.token)", "Authorization: Bearer", "Content-Length: 5", "Content-Length: -1",
                       "Content-Length: 99999999999999999999", "Content-Length: 4194305", "Content-Length: abc", "Transfer-Encoding: chunked",
                       "no colon here", ": empty name", "Host: 127.0.0.1", "Content-Type: application/json", "X-\u{7F}: \u{1}"]
        var answered = 0, closed = 0
        for index in 0..<300 {
            var request = lines.randomElement(using: &rng)! + "\r\n"
            for _ in 0..<Int.random(in: 0...4, using: &rng) { request += headers.randomElement(using: &rng)! + "\r\n" }
            request += "\r\n" + (Bool.random(using: &rng) ? #"{"model":"fake-model","messages":[]}"# : "")
            var bytes = Array(request.utf8)
            if index % 3 == 0 { bytes = Self.mutate(bytes, &rng) }
            let fd = GatewayConnectionLimitTests.connectLoopback(port: port)
            #expect(fd >= 0)
            _ = bytes.withUnsafeBytes { send(fd, $0.baseAddress, $0.count, 0) }
            shutdown(fd, SHUT_WR)
            var reply = [UInt8](repeating: 0, count: 512)
            var descriptor = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            _ = poll(&descriptor, 1, 5_000)
            let count = recv(fd, &reply, reply.count, MSG_DONTWAIT)
            if count > 0 { answered += 1; #expect(String(decoding: reply.prefix(count), as: UTF8.self).hasPrefix("HTTP/1.1 "), "case \(index)") }
            else { closed += 1 }
            close(fd)
        }
        print("FUZZ http: \(answered) answered, \(closed) closed without a reply")
        #expect(try await eventually(.seconds(10)) { await harness.gateway.openConnections == 0 })
        let (_, response) = try await URLSession.shared.data(for: base.request(harness, path: "models"))
        #expect((response as? HTTPURLResponse)?.statusCode == 200)
    }
}
