import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// The composer, the approval card and the reply text, measured in hosted views.
@MainActor @Suite(.serialized) struct InterfaceRoomTests {
    @MainActor @Observable final class Measured { var height: CGFloat = 0 }

    struct ComposerStage: View {
        let room: Room
        let measured: Measured
        var body: some View {
            VStack(spacing: 0) {
                Color.clear
                ComposerView(room: room).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured.height = $0 }
            }
        }
    }

    // MARK: SC-033

    @Test func theComposerFitsItsText() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        let room = try await app.room("One")
        app.model.selection = .room(room.id)
        let measured = Measured()
        let view = HostedView(ComposerStage(room: room, measured: measured), model: app.model, size: CGSize(width: 700, height: 560))
        await view.settle(0.6)
        #expect(measured.height >= Layout.composerHeight.min && measured.height <= 100, "empty: \(measured.height)")
        let text = try #require(view.views(NSTextView.self).first)
        // The field sits at the bottom, not in the middle of spare space.
        let field = text.enclosingScrollView!
        let below = view.hosting.bounds.height - view.hosting.convert(field.bounds, from: field).maxY
        #expect(below < 40, "space below the field: \(below)")
        text.insertText((1...40).map { "Line \($0)" }.joined(separator: "\n"), replacementRange: NSRange(location: 0, length: 0))
        await view.settle(0.6)
        #expect(measured.height > 150 && measured.height <= Layout.composerHeight.max, "long: \(measured.height)")
        #expect(field.frame.height == ComposerTextView.maxTextHeight)
        view.close()
        await app.close()
    }

    @Test func aLongMentionListLeavesTheFieldAndSendInView() async throws {
        let names = (1...14).map { "Agent\($0)" }
        let app = try await InterfaceFixture(agents: names)
        let room = try await app.room("One")
        app.model.selection = .room(room.id)
        let measured = Measured()
        let view = HostedView(ComposerStage(room: room, measured: measured), model: app.model, size: CGSize(width: 700, height: 560))
        await view.settle(0.6)
        let text = try #require(view.views(NSTextView.self).first)
        text.insertText((1...12).map { "Line \($0)" }.joined(separator: "\n") + "\n@", replacementRange: NSRange(location: 0, length: 0))
        await view.settle(0.6)
        #expect(measured.height <= Layout.composerHeight.max + 120, "\(measured.height)")
        let field = text.enclosingScrollView!
        let frame = view.hosting.convert(field.bounds, from: field)
        #expect(frame.minY >= view.hosting.bounds.height - measured.height && frame.maxY <= view.hosting.bounds.height, "\(frame)")
        // Every agent is still reachable with the arrow keys, and shown when highlighted.
        for _ in 0..<13 { text.doCommand(by: #selector(NSResponder.moveDown(_:))) }
        await view.settle(0.5)
        try view.shoot("composer-many-agents")
        text.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        await view.settle(0.3)
        #expect(text.string.hasSuffix("@Agent14 "))
        view.close()
        await app.close()
    }

    /// The same parts in the real window, at its smallest size.
    @Test(arguments: [Layout.minWindow, CGSize(width: 1180, height: 760)])
    func theWindowShowsTheConversationTheChangeAndTheField(size: CGSize) async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo", "Cy"])
        let room = try await app.room("One")
        _ = try await app.coordinator.send("@Ada Write the release notes", roomID: room.id, mentions: [app.agents[0].id])
        #expect(await eventually { app.model.allTasks.contains { $0.roomID == room.id && $0.state == .succeeded } })
        app.model.showInspector = false
        app.model.selection = .room(room.id)
        #expect(await eventually { app.model.messages.count == 2 })
        let view = HostedView(RootView(), model: app.model, size: size)
        await view.settle(1)
        #expect(await view.elements().contains { ($0.label + $0.value).contains("Write the release notes") }, "the messages are drawn")
        let text = try #require(view.views(NSTextView.self).first)
        text.insertText("@", replacementRange: NSRange(location: 0, length: 0))
        await view.settle(0.8)
        #expect(await view.elements().contains { $0.label.contains("Bo") }, "the list is open")
        let field = text.enclosingScrollView!
        let frame = view.hosting.convert(field.bounds, from: field)
        #expect(view.hosting.bounds.contains(frame), "with the list open: \(frame)")
        text.insertText("", replacementRange: NSRange(location: 0, length: 1))
        view.close()

        let old = "one\ntwo\nthree\nhello\nfive\nsix\nseven\n"
        try await app.approval("edit", in: room, kind: .edit, diffs: [
            FileDiff(path: app.project.path + "/a.txt", oldText: old, newText: old.replacingOccurrences(of: "hello", with: "hello there"), insideWorkspace: true)])
        let card = HostedView(RootView(), model: app.model, size: size)
        await card.settle(1.2)
        try card.shoot("window-\(Int(size.width))")
        #expect(await card.elements().contains { ($0.label + $0.value).contains("Ada wants to") }, "the request is drawn")
        let box = try #require(card.views(NSScrollView.self).first { (90...130).contains($0.documentView?.frame.height ?? 0) })
        #expect(abs(box.frame.height - box.documentView!.frame.height) < 2, "blank: \(box.frame.height - box.documentView!.frame.height)")
        card.close()
        await app.close()
    }

    // MARK: SC-077

    @Test(arguments: [false, true]) func aRoomWithOneRequestIsNeverBlank(inspector: Bool) async throws {
        for size in [Layout.minWindow, CGSize(width: 1180, height: 760), CGSize(width: 1500, height: 1000)] {
            let app = try await InterfaceFixture(agents: ["Ada"])
            let room = try await app.room("One")
            app.model.showInspector = inspector
            try await app.approval("a", in: room)
            app.model.selection = .room(room.id)
            let view = HostedView(RootView(), model: app.model, size: size)
            await view.settle(1.2)
            #expect(await view.elements().contains { ($0.label + $0.value).contains("Ada wants to") }, "\(size)")
            view.close()
            await app.close()
        }
    }

    @Test func aGrowingReplyIsFollowedOnlyFromTheEnd() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Long")
        app.model.showInspector = false
        app.model.selection = .room(room.id)
        await app.model.reloadAll()
        app.model.messages = (0..<30).map { index in
            Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .user, correlationID: "c\(index)",
                    createdAt: .now.addingTimeInterval(Double(index)), body: String(repeating: "word \(index) ", count: 60))
        }
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1.5)
        let list = try #require(view.views(NSScrollView.self).filter { $0.frame.width > 480 }.max { $0.frame.height < $1.frame.height })
        func fromEnd() -> CGFloat { list.documentView!.frame.height - list.contentView.bounds.maxY }
        #expect(abs(fromEnd()) < 24, "a room opens at its end")
        let last = try #require(app.model.messages.last).id
        func grow(_ range: ClosedRange<Int>) async {
            for size in range { app.model.streaming[last] = String(repeating: "grow ", count: 400 * size); await view.settle(0.3) }
        }
        await grow(1...3)
        #expect(abs(fromEnd()) < 24, "the end stays in view")
        // The person scrolls up. AppKit reports a live scroll.
        let center = NotificationCenter.default
        center.post(name: NSScrollView.willStartLiveScrollNotification, object: list)
        for y in stride(from: 1200.0, through: 700, by: -100) {
            list.contentView.scroll(to: NSPoint(x: 0, y: y))
            list.reflectScrolledClipView(list.contentView)
            center.post(name: NSScrollView.didLiveScrollNotification, object: list)
            await view.settle(0.04)
        }
        center.post(name: NSScrollView.didEndLiveScrollNotification, object: list)
        await view.settle(0.5)
        await grow(4...6)
        #expect(abs(list.contentView.bounds.minY - 700) < 2, "their place is kept: \(list.contentView.bounds.minY)")
        view.close()
        await app.close()
    }

    // MARK: SC-037

    @Test func mentionSuggestionsAreSpoken() async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo", "Cy"])
        let room = try await app.room("One")
        app.model.selection = .room(room.id)
        let view = HostedView(ComposerStage(room: room, measured: Measured()), model: app.model, size: CGSize(width: 700, height: 560))
        await view.settle(0.6)
        let text = try #require(view.views(NSTextView.self).first)
        text.insertText("@", replacementRange: NSRange(location: 0, length: 0))
        await view.settle(0.5)
        text.doCommand(by: #selector(NSResponder.moveDown(_:)))
        await view.settle(0.4)
        text.doCommand(by: #selector(NSResponder.moveDown(_:)))
        await view.settle(0.4)
        text.insertText("b", replacementRange: NSRange(location: 1, length: 0))
        await view.settle(0.5)
        #expect(app.spoken.map(\.text) == ["3 agents, Ada", "Bo", "Cy", "1 agent, Bo"])
        view.close()
        await app.close()
    }

    // MARK: SC-036

    @Test func timersSpeakTheTimeLeft() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let request = try await app.approval("timed", in: room, expiresAt: .now.addingTimeInterval(600))
        let card = HostedView(ApprovalCard(approval: request), model: app.model, size: CGSize(width: 600, height: 300))
        let spoken = await card.elements().first { $0.label == "Time left before it is denied automatically" }
        #expect(spoken?.value.contains("minutes") == true, "\(String(describing: spoken?.value))")
        card.close()
        let other = try await app.room("Two")
        app.model.deleteRoom(other)
        #expect(await eventually { app.model.pendingDeletion != nil })
        let banner = HostedView(UndoDeleteBanner(), model: app.model, size: CGSize(width: 600, height: 300))
        let undo = await banner.elements().first { $0.label == "Time left to undo" }
        #expect(undo?.value.contains("second") == true, "\(String(describing: undo?.value))")
        banner.close()
        let queue = ModelQueueSnapshot(active: ModelSlotEntry(agentID: "ada", modelID: "m", enqueuedAt: .now.addingTimeInterval(-130),
                                                              startedAt: .now.addingTimeInterval(-125)))
        let list = HostedView(ModelQueueList(queue: queue, compact: false), model: app.model, size: CGSize(width: 600, height: 300))
        let row = await list.elements().map { $0.label + " " + $0.value }.first { $0.contains("time with the model") }
        #expect(row?.contains("2 minutes") == true, "\(String(describing: row))")
        list.close()
        await app.close()
    }

    // MARK: SC-073

    @Test(arguments: [1, 7, 60], [false, true]) func aDiffBoxEndsWithItsLastLine(lines: Int, long: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let old = (1...lines).map { "line \($0)" }.joined(separator: "\n") + "\n"
        let diff = FileDiff(path: app.project.path + "/a.txt", oldText: old, newText: old.replacingOccurrences(of: "line 1\n", with: "first line " + String(repeating: "long ", count: long ? 60 : 1) + "\n"),
                            insideWorkspace: true)
        let view = HostedView(DiffView(diff: diff, maxHeight: 180), model: app.model, size: CGSize(width: 600, height: 400))
        await view.settle(1)
        let box = try #require(view.views(NSScrollView.self).first)
        let content = try #require(box.documentView).frame.size
        #expect(box.frame.height <= 180)
        #expect(box.frame.height - content.height < 20, "blank: \(box.frame.height - content.height)")
        try view.shoot("diff-\(lines)-\(long)")
        if lines < 60 {
            // The last line, or the end of a long one that wraps, is not cut off, and no scroll bar covers it.
            #expect(box.frame.height - content.height >= 0)
            #expect(box.contentSize.height == box.frame.height)
        } else {
            #expect(box.frame.height == 180)
        }
        view.close()
        await app.close()
    }

    // MARK: SC-050

    /// Milliseconds to show one more word at the end of a long reply.
    @Test func oneMoreWordInALongReplyIsCheap() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let paragraph = "The **quick** brown fox reads `file.txt` and writes a short answer about it, then checks the result again. "
        var text = ""
        while text.utf8.count < 128 * 1024 { text += String(repeating: paragraph, count: 4) + "\n\n" }
        text += "And"
        let holder = LongReply(text)
        let view = HostedView(LongReplyView(holder: holder), model: app.model, size: CGSize(width: 760, height: 700))
        await view.settle(1.5)
        var samples: [Double] = []
        for index in 0..<30 {
            holder.text += " word\(index)"
            let start = ContinuousClock.now
            view.hosting.layoutSubtreeIfNeeded()
            view.window.displayIfNeeded()
            samples.append(Double((ContinuousClock.now - start).components.attoseconds) / 1e15)
            try await Task.sleep(for: .milliseconds(30))
        }
        let median = samples.sorted()[samples.count / 2]
        print("LONG REPLY one word: median \(median) ms, worst \(samples.max()!) ms")
        #expect(median < 16)
        view.close()
        await app.close()
    }

    @MainActor @Observable final class LongReply { var text: String; init(_ text: String) { self.text = text } }
    struct LongReplyView: View {
        let holder: LongReply
        var body: some View { ScrollView { MarkdownView(text: holder.text).padding(20) } }
    }
}
