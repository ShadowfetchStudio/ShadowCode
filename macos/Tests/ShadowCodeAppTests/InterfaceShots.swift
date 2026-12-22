import Foundation
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// Pictures of the room, Inbox, Memory and Projects with real content, for review
/// (opt-in: SHADOWCODE_SHOTS names the folder).
@MainActor @Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["SHADOWCODE_SHOTS"] != nil))
struct InterfaceShots {
    @Test func roomInboxMemoryAndProjects() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo", "Cy"])
        let model = app.model
        model.showInspector = false
        func shoot(_ name: String, compact: Bool = true) async throws {
            for dark in [false, true] {
                for (label, size) in [("default", CGSize(width: 1180, height: 760)), ("compact", CGSize(width: 820, height: 560))] where compact || label == "default" {
                    let view = HostedView(RootView(), model: model, size: size, dark: dark)
                    await view.settle(1)
                    if name.hasSuffix("mention-list"), let text = view.views(NSTextView.self).first {
                        text.setSelectedRange(NSRange(location: 0, length: 0))
                        text.setSelectedRange(NSRange(location: 1, length: 0))
                        await view.settle(0.6)
                    }
                    try view.shoot("\(name)-\(label)-\(dark ? "dark" : "light")")
                    view.close()
                }
            }
        }
        let quiet = try await app.room("Release notes")
        _ = try await app.coordinator.send("@Ada Write the release notes", roomID: quiet.id, mentions: [app.agents[0].id])
        #expect(await eventually { model.allTasks.contains { $0.roomID == quiet.id && $0.state == .succeeded } })
        model.selection = .room(quiet.id)
        try await shoot("room-empty-draft")
        model.stageDraft(Draft(roomID: quiet.id, body: "@"))
        try await shoot("room-mention-list")
        model.stageDraft(Draft(roomID: quiet.id, body: (1...14).map { "Line \($0) of a long draft" }.joined(separator: "\n")))
        try await shoot("room-long-draft")
        model.stageDraft(Draft(roomID: quiet.id, body: ""))

        let busy = try await app.room("Greeting")
        let file = app.project.appendingPathComponent("greeting.txt")
        let old = "one\ntwo\nthree\nhello\nfive\nsix\nseven\n"
        try old.write(to: file, atomically: true, encoding: .utf8)
        try await app.approval("edit", in: busy, kind: .edit, title: "Edit greeting.txt",
                               diffs: [FileDiff(path: file.path, oldText: old, newText: old.replacingOccurrences(of: "hello", with: "hello there"), insideWorkspace: true)],
                               expiresAt: .now.addingTimeInterval(600))
        try await app.approval("command", in: busy, agent: app.agents[1], title: "swift test", detail: "$ swift test", expiresAt: .now.addingTimeInterval(700))
        model.selection = .room(busy.id)
        try await shoot("room-approval")
        model.selection = .inbox
        try await shoot("inbox")

        model.lastConflictResolution = ResolvedEditConflict(conflictID: "c", roomID: quiet.id, path: file.path, firstAgentName: "Ada",
                                                            secondAgentName: "Bo", choice: .keepFirst, beforeResolutionText: old, afterResolutionText: old)
        model.selection = .room(quiet.id)
        try await shoot("room-conflict-resolved")
        model.showInspector = true
        try await shoot("room-conflict-resolved-inspector")
        model.showInspector = false

        let second = app.root.appendingPathComponent("Website")
        try FileManager.default.createDirectory(at: second, withIntermediateDirectories: true)
        let site = try await app.coordinator.addWorkspace(name: "Website", folder: second)
        _ = try await app.coordinator.saveMemory(MemoryRecord(workspaceID: site.id, kind: .observation, title: "Pages build with `make site`",
                                                              body: "The output goes to dist.", source: "Ada", confidence: .high, reviewState: .needsReview))
        let web = try await app.coordinator.createRoom(workspaceID: site.id, title: "Website", agentIDs: [app.agents[0].id])
        await model.reloadAll()
        model.selection = .room(web.id)
        try await Task.sleep(for: .milliseconds(300))
        model.selection = .memory
        try await shoot("memory-second-project")
        model.selection = .projects
        try await shoot("projects")
        await app.close()
    }
}
