import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct PaletteNavigationTests {
    private func withFixture(_ check: @MainActor (InterfaceFixture) async throws -> Void) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do { try await check(app) } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test func replacingTheQueryDisarmsReturnAndRetainedButtonsImmediately() async throws {
        try await withFixture { app in
            let atlas = try await app.room("Atlas"), birch = try await app.room("Birch")
            let model = app.model, search = PaletteSearch()
            model.selection = .projects
            search.update(" Atlas\n", in: model)
            let original = search.request
            await search.load(original, in: model) { try await app.coordinator.search($0) }
            let old = try #require(search.entries(in: model).first)
            #expect(old.id == "room-\(atlas.id)")
            var dismissals = 0
            // No intervening redraw or task cancellation before Return and a retained click.
            search.update("Birch", in: model)
            #expect(search.pending)
            #expect(search.entries(in: model).isEmpty)
            search.submit(in: model) { dismissals += 1 }
            search.run(old, for: original) { dismissals += 1 }
            #expect(dismissals == 0 && model.selection == .projects)

            await search.load(search.request, in: model) { try await app.coordinator.search($0) }
            #expect(await eventually { app.spoken.last?.text == "1 result, Birch" })
            #expect(!app.spoken.contains { $0.text.contains("Atlas") })
            search.submit(in: model) { dismissals += 1 }
            #expect(dismissals == 1 && model.selection == .room(birch.id))

            search.update("Atlas", in: model)
            search.run(old, for: original) { dismissals += 1 }
            #expect(dismissals == 1 && model.selection == .room(birch.id))
            search.update("Show Inbox", in: model)
            search.submit(in: model) { dismissals += 1 }
            #expect(dismissals == 2 && model.selection == .inbox)
        }
    }

    @Test func arrowSelectionAndFeedbackFollowTheCommandAsRowsArrive() async throws {
        try await withFixture { app in
            _ = try await app.room("Show plans")
            let model = app.model, search = PaletteSearch()
            search.update("Show", in: model)
            search.move(1, in: model)
            #expect(await eventually { app.spoken.last?.text == "Show Activity" })
            await search.load(search.request, in: model) { try await app.coordinator.search($0) }
            let all = search.entries(in: model)
            try #require(all.first?.title == "Show plans")
            #expect(all[search.highlighted(in: all)].title == "Show Activity")
            #expect(await eventually { app.spoken.last?.text == "\(all.count) results, Show Activity" })
            search.submit(in: model) {}
            #expect(model.selection == .activity)
        }
    }

    /// Simulate a read that still delivers a batch after its task is cancelled.
    @MainActor private final class HeldRead {
        private var waiter: CheckedContinuation<Void, Never>?
        private var released = false
        var waiting: Bool { waiter != nil }

        func wait() async {
            if !released { await withCheckedContinuation { waiter = $0 } }
        }

        func release() {
            released = true
            waiter?.resume()
            waiter = nil
        }
    }

    enum Interruption: CaseIterable { case clear, replaceAndReturn, cancel }

    @Test(arguments: Interruption.allCases)
    func aLateReadCannotPublishOrSpeak(_ interruption: Interruption) async throws {
        try await withFixture { app in
            let model = app.model, search = PaletteSearch(), gate = HeldRead()
            let room = try await app.room("Atlas now")
            search.update("Atlas", in: model)
            let first = search.request
            let late = Task { @MainActor in
                await search.load(first, in: model) { _ in
                    await gate.wait()
                    var batch = Coordinator.SearchResults()
                    batch.rooms = [Room(workspaceID: room.workspaceID, title: "Atlas before")]
                    batch.agents = app.agents
                    batch.memories = [MemoryRecord(workspaceID: room.workspaceID, kind: .observation, title: "Old", body: "Atlas", source: "You")]
                    batch.messages = [Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user,
                                              recipient: .agent("ada"), correlationID: "old", body: "Atlas")]
                    return batch
                }
            }
            #expect(await eventually { gate.waiting })
            switch interruption {
            case .clear:
                search.update(" \n", in: model)
            case .replaceAndReturn:
                search.update("Birch", in: model)
                search.submit(in: model) { Issue.record("Return dismissed a pending search") }
                search.update("Atlas", in: model)
            case .cancel:
                late.cancel()
            }
            if interruption != .cancel {
                await search.load(search.request, in: model) { try await app.coordinator.search($0) }
            }
            gate.release()
            await late.value
            let all = search.entries(in: model)
            if interruption == .cancel {
                #expect(search.pending && all.isEmpty)
                #expect(app.spoken.isEmpty)
            } else {
                #expect(all.first?.id == "room-\(room.id)")
                #expect(all.dropFirst().allSatisfy { $0.section == "Commands" })
                if interruption == .replaceAndReturn { #expect(all.count == 1) }
                let count = all.count == 1 ? "1 result" : "\(all.count) results"
                #expect(await eventually { app.spoken.last?.text == "\(count), Atlas now" })
            }
        }
    }

    @Test func leavingMemoryOrChoosingAProjectCancelsAnUnconsumedResult() async throws {
        try await withFixture { app in
            let model = app.model
            let note = try await app.coordinator.saveMemory(MemoryRecord(workspaceID: app.workspace.id, kind: .observation,
                                                                        title: "Kept", body: "First", source: "You"))
            model.showMemory(of: note.workspaceID, recordID: note.id)
            #expect(model.memorySearchID == note.id)
            model.selection = .projects
            #expect(model.memorySearchID == nil)
            model.showMemory(of: note.workspaceID, recordID: note.id)
            model.showMemory(of: note.workspaceID)
            #expect(model.memorySearchID == nil)
        }
    }

    @Test(arguments: [false, true])
    func hiddenMemoryOpensInDetailsAcrossProjects(click: Bool) async throws {
        try await withFixture { app in
            let model = app.model
            let folder = app.root.appendingPathComponent("Second")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let second = try await app.coordinator.addWorkspace(name: "Second", folder: folder)
            for project in [app.workspace, second] {
                try await app.coordinator.saveMemory(MemoryRecord(workspaceID: project.id, kind: .observation, title: "Visible note",
                                                                  body: "Reviewed", source: "You", reviewState: .reviewed))
                for marker in ["North", "South"] {
                    try await app.coordinator.saveMemory(MemoryRecord(workspaceID: project.id, kind: .observation, title: "Quasar",
                                                                      body: "\(project.name) \(marker)", source: "You"))
                }
            }
            let matches = try await app.coordinator.search("Quasar").memories
            let target = try #require(click ? matches.last : matches.first)
            let other = target.workspaceID == second.id ? app.workspace : second
            let room = try await app.coordinator.createRoom(workspaceID: other.id, title: "Start", agentIDs: ["ada"])
            await model.reloadAll()
            let approved = MemoryView.Filter.approved.rawValue
            model.memoryFilter = approved
            model.selection = .room(room.id)
            let view = HostedView(RootView(), model: model)
            defer { view.close() }
            await view.settle()
            model.showCommandPalette = true
            try #require(await eventually { !view.sheetFields.isEmpty })
            let palette = try #require(view.window.attachedSheet)
            let field = try #require(view.sheetFields.first)
            palette.makeFirstResponder(field)
            let editor = try #require(palette.firstResponder as? NSTextView)
            editor.insertText("Quasar", replacementRange: NSRange(location: NSNotFound, length: 0))
            try #require(await eventually { app.spoken.last?.text == "4 results, Quasar" })
            if click {
                let row = try #require(await view.elements().first { $0.sheet && ($0.label + $0.value).contains(target.body) })
                let frame = view.frame(of: row)
                try #require(!frame.isEmpty)
                view.click(CGPoint(x: frame.midX, y: frame.midY), in: palette)
            } else {
                editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
            }
            try #require(await eventually {
                model.selection == .memory && model.memoryWorkspace?.id == target.workspaceID && model.memoriesLoaded
                    && !model.showCommandPalette && view.window.attachedSheet != nil && view.sheetFields.isEmpty
            })
            let details = await view.elements().filter(\.sheet).map { $0.label + $0.value }.joined(separator: "\n")
            #expect(details.contains(target.body))
            #expect(model.memorySearchID == nil)
            #expect(model.memories.first { $0.id == target.id }?.reviewState == .needsReview)
            #expect(await view.press("Done"))
            #expect(await eventually { view.window.attachedSheet == nil })
            let list = await view.elements().map { $0.label + $0.value }.joined(separator: "\n")
            #expect(list.contains("Visible note") && !list.contains("Quasar"))
            #expect(model.memoryFilter == approved && app.settings.string(forKey: "memory.filter") == approved)
        }
    }
}
