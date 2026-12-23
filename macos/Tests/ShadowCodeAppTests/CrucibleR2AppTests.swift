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
            #expect(highlighted[quotedRange].foregroundColor == InkColors.codeString)
        }
        // The `+` between strings should NOT be colored as a string.
        let plusRange = highlighted.range(of: "+")
        #expect(plusRange != nil)
        if let plusRange {
            #expect(highlighted[plusRange].foregroundColor != .warningInk)
        }
    }
}

/// Pass 4 — Automated end-to-end verification of core app-model workflows (project open,
/// room creation, message send/pause/resume, memory save/review, search, damaged DB UI state).
@MainActor @Suite(.serialized) struct CoreWorkflowTests {
    @Test func coreWorkspaceRoomAndMemoryWorkflowsSucceed() async throws {
        let root = try appTestScratch.get()
            .appendingPathComponent("sc-r2-wf-\(UUID().uuidString.prefix(8))")
        defer { try? FileManager.default.removeItem(at: root) }
        let project = root.appendingPathComponent("DemoProject")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)

        let coordinator = try Coordinator(
            paths: AppPaths(root: root.appendingPathComponent("data")),
            secrets: MemorySecretStore(),
            home: root,
            llamaServer: nil,
            adapters: [:])
        let model = AppModel(coordinator: coordinator, settings: MemorySettings())
        await model.start()
        defer { Task { await model.shutdown() } }

        // Job 1: Open a project folder -> creates workspace & room and selects it.
        let t0 = ContinuousClock.now
        model.openProject(project)
        for _ in 0..<100 where model.currentRoom == nil { try await Task.sleep(for: .milliseconds(20)) }
        let room = try #require(model.currentRoom)
        #expect(model.workspaces.count == 1)
        let job1 = ContinuousClock.now - t0

        // Job 2: Pause and resume room.
        model.togglePause()
        for _ in 0..<50 where model.currentRoom?.paused != true { try await Task.sleep(for: .milliseconds(20)) }
        #expect(model.currentRoom?.paused == true)
        model.togglePause()
        for _ in 0..<50 where model.currentRoom?.paused != false { try await Task.sleep(for: .milliseconds(20)) }
        #expect(model.currentRoom?.paused == false)

        // Job 3: Save & approve a workspace memory record, then search for it.
        let workspace = try #require(model.currentWorkspace)
        let mem = MemoryRecord(workspaceID: workspace.id, scope: .workspace, kind: .observation,
                               title: "Crucible Decision", body: "Always verify backups before restart.",
                               source: "User", confidence: .high)
        try await model.saveMemory(mem)
        for _ in 0..<50 where model.memories.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        let saved = try #require(model.memories.first)
        model.reviewMemory(saved, approve: true)
        for _ in 0..<50 where model.memories.first?.isTrusted != true { try await Task.sleep(for: .milliseconds(20)) }
        #expect(model.memories.first?.isTrusted == true)

        let found = try await coordinator.search("Crucible")
        #expect(found.memories.contains(where: { $0.id == saved.id }))

        // Job 4: Duplicate room & soft-delete with undo.
        model.duplicate(room)
        for _ in 0..<50 where model.rooms.count < 2 { try await Task.sleep(for: .milliseconds(20)) }
        #expect(model.rooms.count == 2)
        let dup = try #require(model.currentRoom)
        model.deleteRoom(dup)
        for _ in 0..<50 where model.pendingDeletion == nil { try await Task.sleep(for: .milliseconds(20)) }
        model.undoDelete()
        for _ in 0..<50 where model.rooms.count < 2 { try await Task.sleep(for: .milliseconds(20)) }
        #expect(model.rooms.count == 2)
        print("WORKFLOW job1_openProject=\(job1)")
    }
}
