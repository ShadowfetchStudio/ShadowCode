import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct JSONAndValidationTests {
    @Test func decodesNestedValuesAndIgnoresUnknownShapes() throws {
        let value = try JSONValue.decode(Data(#"{"a":[1,"x",true,null,{"b":2.5}],"c":"d"}"#.utf8))
        #expect(value["a"][0].int == 1)
        #expect(value["a"][1].string == "x")
        #expect(value["a"][2].bool == true)
        #expect(value["a"][3].isNull)
        #expect(value["a"][4]["b"].number == 2.5)
        #expect(value["missing"]["deeper"][3].isNull)
        #expect(value["c"].int == nil)
    }

    @Test func refusesOversizeAndInvalidJSON() {
        #expect(throws: ShadowError.self) { try JSONValue.decode(Data(repeating: 0x20, count: 100), limit: 10) }
        #expect(throws: ShadowError.self) { try JSONValue.decode(Data("{nope".utf8)) }
    }

    @Test func encodesIntegersWithoutFraction() throws {
        let data = try JSONValue.object(["n": 3, "f": .number(1.5)]).encoded()
        #expect(String(decoding: data, as: UTF8.self) == #"{"f":1.5,"n":3}"#)
    }

    @Test func redactsCredentialsButKeepsText() {
        // Built at run time so the source holds no token-shaped literal (scripts/check-secrets.mjs).
        let fakeGitHubToken = "ghp" + "_" + "abcdefghijklmnopqrstuvwxyz0123456789"
        let text = """
        key sk-proj-abcdefghijklmnopqrstuvwx and Bearer abcdefghijklmnop123 \
        OPENAI_API_KEY=supersecretvalue123 \(fakeGitHubToken) normal words
        """
        let clean = Redactor.redact(text)
        #expect(!clean.contains("abcdefghijklmnopqrstuvwx"))
        #expect(!clean.contains("supersecretvalue123"))
        #expect(!clean.contains("ghp_abc"))
        #expect(clean.contains("OPENAI_API_KEY=[redacted]"))
        #expect(clean.contains("normal words"))
        #expect(Redactor.redact("token here", knownSecrets: ["sc-local-xyz12345"]) == "token here")
        #expect(Redactor.redact("use sc-local-xyz12345 now", knownSecrets: ["sc-local-xyz12345"]) == "use [redacted] now")
    }

    @Test func pathGuardRejectsTraversalAndSymlinkEscape() throws {
        let root = temporaryDirectory()
        let outside = temporaryDirectory("outside")
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("link"), withDestinationURL: outside)
        let guardian = PathGuard(root: root)
        #expect(guardian.contains("notes.txt"))
        #expect(guardian.contains(root.appendingPathComponent("sub/new.txt").path))
        #expect(!guardian.contains("../escape.txt"))
        #expect(!guardian.contains("/etc/hosts"))
        #expect(!guardian.contains("link/inside-symlink.txt"))
        #expect(!guardian.contains(""))
        #expect(!guardian.contains("a\0b"))
    }

    @Test func limitsValidateNamesAndMessages() throws {
        #expect(try Limits.name("  Room 1 ", field: "Room") == "Room 1")
        #expect(throws: ShadowError.self) { try Limits.name("   ", field: "Room") }
        #expect(throws: ShadowError.self) { try Limits.name(String(repeating: "x", count: 81), field: "Room") }
        #expect(throws: ShadowError.self) { try Limits.name("bad\u{0007}", field: "Room") }
        #expect(throws: ShadowError.self) { try Limits.message(String(repeating: "x", count: Limits.messageCharacters + 1)) }
    }

    @Test func tokensAreRandomAndCompareInConstantTime() {
        let a = Tokens.random(), b = Tokens.random()
        #expect(a != b)
        #expect(a.count >= 43)
        #expect(Tokens.constantTimeEqual(a, a))
        #expect(!Tokens.constantTimeEqual(a, b))
        #expect(!Tokens.constantTimeEqual(a, String(a.dropLast())))
    }

    @Test func memoryBudgetLeavesRoomForMacOS() {
        let gib: Int64 = 1 << 30
        #expect(MemoryBudget.defaultBudget(physical: 24 * gib) == 16 * gib)
        #expect(MemoryBudget.defaultBudget(physical: 8 * gib) == 0)
        #expect(MemoryBudget.defaultBudget(physical: 64 * gib) == 48 * gib)
        #expect(MemoryBudget.fit(ModelCatalog.qwen3_4b, budget: 16 * gib) == .fits)
        #expect(MemoryBudget.fit(ModelCatalog.qwen3_4b, budget: 4 * gib) == .tooLarge)
    }

    @Test func taskStateMachineAllowsOnlyDocumentedMoves() {
        #expect(TaskState.queued.canMove(to: .running))
        #expect(TaskState.running.canMove(to: .awaitingApproval))
        #expect(TaskState.awaitingApproval.canMove(to: .running))
        #expect(!TaskState.succeeded.canMove(to: .running))
        #expect(!TaskState.failed.canMove(to: .succeeded))
        #expect(!TaskState.cancelled.canMove(to: .queued))
        #expect(!TaskState.queued.canMove(to: .succeeded))
        for state in TaskState.allCases where state.isTerminal {
            #expect(TaskState.allCases.allSatisfy { !state.canMove(to: $0) })
        }
    }
}

@Suite struct KeychainTests {
    @Test func secretStoreLifecycleWithoutSystemCredentials() throws {
        try exercise(MemorySecretStore())
    }

    // A temporary HOME does not isolate the login Keychain. CI opts in on a disposable Mac.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_TEST_LOGIN_KEYCHAIN"] == "1",
                   "Requires a disposable macOS account with an unlocked login Keychain"))
    func writesReadsUpdatesAndDeletesInTheLoginKeychain() throws {
        try exercise(Keychain(service: "com.shadowfetch.shadowcode.tests.\(UUID().uuidString)"))
    }

    private func exercise(_ keychain: any SecretStore) throws {
        let account = "test-account"
        defer { try? keychain.delete(account) }
        #expect(try keychain.read(account) == nil)
        try keychain.write("first-value", for: account)
        #expect(try keychain.read(account) == "first-value")
        try keychain.write("second-value", for: account)
        #expect(try keychain.read(account) == "second-value")
        try keychain.delete(account)
        #expect(try keychain.read(account) == nil)
        try keychain.delete(account) // deleting twice is fine
    }

    @Test func rejectsUnsafeAccountNames() {
        let keychain = Keychain(service: "com.shadowfetch.shadowcode.tests")
        #expect(throws: ShadowError.self) { try keychain.write("x", for: "") }
        #expect(throws: ShadowError.self) { try keychain.write("x", for: "has space") }
        #expect(throws: ShadowError.self) { try keychain.read(String(repeating: "a", count: 200)) }
    }
}
