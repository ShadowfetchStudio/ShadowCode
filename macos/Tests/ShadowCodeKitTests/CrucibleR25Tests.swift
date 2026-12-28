import Foundation
import Testing
@testable import ShadowCodeKit

@Suite struct CrucibleR25Tests {
    @Test func threeWayMergePreservesPreferredLinesWhenSecondarySpansFurther() {
        let base1 = "a\nb\nc\n"
        let pref1 = "A\nb\nc\n"
        let sec1 = "X\n"
        #expect(EditConflictMerge.threeWay(base: base1, preferred: pref1, secondary: sec1) == "A\nb\nc\n")

        let base2 = "a\nb\nc\nd\n"
        let pref2 = "A\nb\nC\nd\n"
        let sec2 = "X\n"
        #expect(EditConflictMerge.threeWay(base: base2, preferred: pref2, secondary: sec2) == "A\nb\nC\nd\n")

        // Non-overlapping secondary edit outside the overlapping cluster is still preserved.
        let base3 = "a\nb\nc\nd\ne\n"
        let pref3 = "A\nb\nc\nd\ne\n"
        let sec3 = "X\nd\nE\n"
        #expect(EditConflictMerge.threeWay(base: base3, preferred: pref3, secondary: sec3) == "A\nb\nc\nd\nE\n")
    }

    @Test func repeatedAndEmbeddedMentionsPreserveWholeNames() {
        let agents = ["A", "B", "A @B", "Café"].map {
            AgentRecord(id: $0, kind: .hermes, name: $0, executablePath: "/bin/true",
                        modelID: nil, state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        }
        let body = String(repeating: "@A @B ", count: 5_000) + "@CAFE\u{301}"
        #expect(Coordinator.addressed(body, mentions: [], agents: agents).map(\.id) == ["A @B", "Café"])
    }

    @Test func addressedIgnoresHyphenatedUnderscoredAndDottedIdentifiers() {
        let claude = AgentRecord(id: "claude", kind: .hermes, name: "Claude", executablePath: "/bin/true",
                                 modelID: nil, state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        let codex = AgentRecord(id: "codex", kind: .hermes, name: "Codex", executablePath: "/bin/true",
                                modelID: nil, state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        let agents = [claude, codex]

        #expect(Coordinator.addressed("Please upgrade @claude-code/sdk", mentions: [], agents: agents).isEmpty)
        #expect(Coordinator.addressed("Check @claude_helper and @claude.swift", mentions: [], agents: agents).isEmpty)
        #expect(Coordinator.addressed("Look at @codex.json", mentions: [], agents: agents).isEmpty)

        // Genuine mentions followed by punctuation or sentence-ending period still route.
        #expect(Coordinator.addressed("@Claude, please check this", mentions: [], agents: agents).map(\.id) == ["claude"])
        #expect(Coordinator.addressed("Ask @Claude.", mentions: [], agents: agents).map(\.id) == ["claude"])
        #expect(Coordinator.addressed("@Claude: review this", mentions: [], agents: agents).map(\.id) == ["claude"])
    }

    @Test func runtimeCommitDirectoryRollsBackExistingInstallOnMoveFailure() throws {
        let root = temporaryDirectory()
        let destination = root.appendingPathComponent("hermes", isDirectory: true)
        let staging = root.appendingPathComponent("hermes.partial-1234", isDirectory: true)
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        try Data("working-v1".utf8).write(to: destination.appendingPathComponent("marker.txt"))
        try Data("new-v2".utf8).write(to: staging.appendingPathComponent("marker.txt"))

        struct SimulatedFailure: Error {}
        var moves = 0
        #expect(throws: SimulatedFailure.self) {
            try RuntimeInstall.commitDirectory(staging: staging, to: destination, backupPrefix: "hermes") { from, to in
                moves += 1
                if moves == 2 { throw SimulatedFailure() }
                try FileManager.default.moveItem(at: from, to: to)
            }
        }
        // The prior working installation must be restored intact.
        let restored = try Data(contentsOf: destination.appendingPathComponent("marker.txt"))
        #expect(String(decoding: restored, as: UTF8.self) == "working-v1")
    }
}
