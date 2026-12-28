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

    /// What macOS does by itself, and what the app does on versions that don't.
    nonisolated static let systems: [Bool] = if #available(macOS 27, *) { [true, false] } else { [false] }

    @Test(arguments: systems) func aGrowingReplyIsFollowedOnlyFromTheEnd(system: Bool) async throws {
        let current = ConversationView.isCurrentSystem
        ConversationView.isCurrentSystem = system
        defer { ConversationView.isCurrentSystem = current }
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
        var seen = ["opened \(fromEnd()), insets \(list.contentInsets.top) \(list.contentInsets.bottom)"]
        let last = try #require(app.model.messages.last).id
        func grow(_ range: ClosedRange<Int>) async {
            for size in range {
                app.model.streaming[last] = String(repeating: "grow ", count: 400 * size)
                for _ in 0..<3 { await view.settle(0.1); seen.append("\(Int(fromEnd())) of \(Int(list.documentView!.frame.height))") }
            }
        }
        await grow(1...3)
        #expect(abs(fromEnd()) < 24, "the end stays in view: \(seen)")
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
        // On a slow Mac the last step of the scroll can be lost. What counts is that the reply doesn't move the page.
        let place = list.contentView.bounds.minY
        #expect(place <= 1100, "scrolled up: \(place)")
        await grow(4...6)
        #expect(abs(list.contentView.bounds.minY - place) < 2, "their place is kept: \(list.contentView.bounds.minY), not \(place)")
        view.close()
        await app.close()
    }

    /// A room opened at an older message stays there while a reply arrives.
    @Test(arguments: systems) func aRoomOpenedAtAnOlderMessageStaysThere(system: Bool) async throws {
        let current = ConversationView.isCurrentSystem
        ConversationView.isCurrentSystem = system
        defer { ConversationView.isCurrentSystem = current }
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Long")
        app.model.showInspector = false
        app.model.selection = .room(room.id)
        await app.model.reloadAll()
        app.model.messages = (0..<30).map { index in
            Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .user, correlationID: "c\(index)",
                    createdAt: .now.addingTimeInterval(Double(index)), body: String(repeating: "word \(index) ", count: 60))
        }
        app.model.scrollTarget = app.model.messages[4].id
        let view = HostedView(RootView(), model: app.model)
        var seen: [String] = []
        for _ in 0..<15 {
            await view.settle(0.1)
            let list = view.views(NSScrollView.self).filter { $0.frame.width > 480 }.max { $0.frame.height < $1.frame.height }
            seen.append("\(Int(list?.contentView.bounds.minY ?? -1)) of \(Int(list?.documentView?.frame.height ?? -1))")
        }
        let list = try #require(view.views(NSScrollView.self).filter { $0.frame.width > 480 }.max { $0.frame.height < $1.frame.height })
        func fromEnd() -> CGFloat { list.documentView!.frame.height - list.contentView.bounds.maxY }
        let place = list.contentView.bounds.minY
        #expect(fromEnd() > 1000, "opened at the fifth message: \(seen)")
        let last = try #require(app.model.messages.last).id
        for size in 1...3 { app.model.streaming[last] = String(repeating: "grow ", count: 400 * size); await view.settle(0.3) }
        #expect(abs(list.contentView.bounds.minY - place) < 2, "\(list.contentView.bounds.minY), not \(place)")
        view.close()
        await app.close()
    }

    @MainActor @Observable final class GrowingPage { var rows = 40; var position = ScrollPosition(idType: Int.self); var follows = true; var height: CGFloat = 300; var showsEnd = false; var tail: CGFloat = 0; let place = PagePlace() }
    struct GrowingPageView: View {
        @Bindable var page: GrowingPage
        var body: some View {
            let list = ScrollView { VStack(spacing: 0) { ForEach(0..<page.rows, id: \.self) { Text("Row \($0)").frame(height: 30) }; Color.clear.frame(height: page.tail) } }.scrollPosition($page.position)
            Group { if page.follows { list.followsGrowth($page.position, place: page.place, systemDoes: false) } else { list } }
                .onChange(of: page.rows) { if page.showsEnd { page.position.scrollTo(edge: .bottom) } }
                .frame(height: page.height).frame(maxHeight: .infinity, alignment: .top)
        }
    }

    /// The same without the help of macOS, which follows a growing reply on some versions only.
    @Test(arguments: [true, false]) func aGrowingPageIsFollowedWithoutTheSystem(follows: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let page = GrowingPage()
        page.follows = follows
        let view = HostedView(GrowingPageView(page: page), model: app.model, size: CGSize(width: 400, height: 300))
        await view.settle(0.5)
        let list = try #require(view.views(NSScrollView.self).first)
        func fromEnd() -> CGFloat { list.documentView!.frame.height - list.contentView.bounds.maxY }
        // A little short of the end, as a room can be on macOS 15 when it has opened.
        page.position.scrollTo(y: 880)
        await view.settle(0.4)
        #expect(abs(fromEnd() - 20) < 2)
        for _ in 0..<3 { page.rows += 5; await view.settle(0.3) }
        #expect(abs(fromEnd() - (follows ? 0 : 470)) < 2, "\(fromEnd()) from the end")
        page.position.scrollTo(y: 300)
        await view.settle(0.4)
        page.rows += 5
        await view.settle(0.3)
        #expect(abs(list.contentView.bounds.minY - 300) < 2, "their place is kept: \(list.contentView.bounds.minY)")
        view.close()
        await app.close()
    }

    /// Someone scrolls back slowly while lines arrive. Each step is small, and none may be taken back.
    /// macOS 15 reports the page's move first, and only then that a person made it.
    @Test(arguments: [(1.0, 90), (6.0, 3), (3.0, 5), (15.0, 3)], [false, true]) func aSlowScrollUpIsNotTakenBack(steps: (Double, Int), saidLater: Bool) async throws {
        let (step, every) = steps
        let app = try await InterfaceFixture(agents: ["Ada"])
        let page = GrowingPage()
        let view = HostedView(GrowingPageView(page: page), model: app.model, size: CGSize(width: 400, height: 300))
        await view.settle(0.5)
        let list = try #require(view.views(NSScrollView.self).first)
        page.position.scrollTo(y: 900)
        await view.settle(0.4)
        page.rows += 5
        await view.settle(0.3)
        var y = list.contentView.bounds.minY
        #expect(abs(y - 1050) < 2, "it follows first: \(y)")
        let center = NotificationCenter.default
        center.post(name: NSScrollView.willStartLiveScrollNotification, object: list)
        for event in 1...90 {
            y = list.contentView.bounds.minY - step
            list.contentView.scroll(to: NSPoint(x: 0, y: y))
            list.reflectScrolledClipView(list.contentView)
            if saidLater { await view.settle(0.01) }
            center.post(name: NSScrollView.didLiveScrollNotification, object: list)
            await view.settle(0.01)
            if event % every == 0 { page.rows += 1; await view.settle(0.05) }
            if abs(list.contentView.bounds.minY - y) >= 2 || y < 300 { break }
        }
        center.post(name: NSScrollView.didEndLiveScrollNotification, object: list)
        #expect(abs(list.contentView.bounds.minY - y) < 2, "taken from \(y) to \(list.contentView.bounds.minY)")
        #expect(y <= 961, "scrolled up: \(y)")
        // Back at the end, it follows again.
        list.contentView.scroll(to: NSPoint(x: 0, y: list.documentView!.frame.height - 300))
        list.reflectScrolledClipView(list.contentView)
        await view.settle(0.3)
        page.rows += 5
        await view.settle(0.3)
        #expect(abs(list.documentView!.frame.height - list.contentView.bounds.maxY) < 2, "it follows again")
        view.close()
        await app.close()
    }

    enum Order: CaseIterable { case together, windowFirst, pageFirst }

    /// macOS 15 pushes the page up when the window gets shorter, by a little more than that when it does so afterwards.
    /// This does the same by hand, in one update and in two, right after the person scrolled. They keep their first line each time, and may scroll on.
    @Test(arguments: Order.allCases, [-27.0, 27]) func anotherWindowHeightDoesNotPushWhatSomeoneReads(order: Order, change: Double) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let page = GrowingPage()
        let view = HostedView(GrowingPageView(page: page), model: app.model, size: CGSize(width: 400, height: 400))
        await view.settle(0.5)
        let list = try #require(view.views(NSScrollView.self).first)
        page.position.scrollTo(y: 900)
        await view.settle(0.3)
        list.contentView.scroll(to: NSPoint(x: 0, y: 600))
        list.reflectScrolledClipView(list.contentView)
        NotificationCenter.default.post(name: NSScrollView.didLiveScrollNotification, object: list)
        await view.settle(0.3)
        var events: [String] = []
        PagePlace.trace = { events.append($0) }
        defer { PagePlace.trace = nil }
        for time in 1...3 {
            let height = 300 + change * Double(time)
            func push() {
                list.contentView.scroll(to: NSPoint(x: 0, y: 600 - change * (order == .windowFirst ? 27.0 / 22 : 1)))
                list.reflectScrolledClipView(list.contentView)
            }
            if order == .pageFirst { push(); await view.settle(0.03) }
            page.height = height
            if order == .windowFirst { await view.settle(0.03) }
            if order != .pageFirst { view.hosting.layoutSubtreeIfNeeded(); push() }
            await view.settle(0.4)
            #expect(abs(list.contentView.bounds.height - height) < 2, "\(list.contentView.bounds)")
            #expect(abs(list.contentView.bounds.minY - 600) < 2, "time \(time): \(list.contentView.bounds.minY)\n\(events.joined(separator: "\n"))")
        }
        list.contentView.scroll(to: NSPoint(x: 0, y: 627))
        list.reflectScrolledClipView(list.contentView)
        NotificationCenter.default.post(name: NSScrollView.didLiveScrollNotification, object: list)
        await view.settle(0.3)
        #expect(abs(list.contentView.bounds.minY - 627) < 2, "a later scroll stays: \(list.contentView.bounds.minY)")
        view.close()
        await app.close()
    }

    /// The end of the page grows many times a second. A row that leaves later is then still seen as a change of its own,
    /// and small steps that AppKit does not report are not taken back.
    @Test(arguments: [false, true]) func aGrowingReplyDoesNotMixUpLaterChanges(steps: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let page = GrowingPage()
        let view = HostedView(GrowingPageView(page: page), model: app.model, size: CGSize(width: 400, height: 400))
        await view.settle(0.5)
        let list = try #require(view.views(NSScrollView.self).first)
        func top() -> CGFloat { list.contentView.bounds.minY }
        func scroll(_ y: CGFloat) { list.contentView.scroll(to: NSPoint(x: 0, y: y)); list.reflectScrolledClipView(list.contentView) }
        page.position.scrollTo(y: 900)
        await view.settle(0.3)
        scroll(600)
        NotificationCenter.default.post(name: NSScrollView.didLiveScrollNotification, object: list)
        await view.settle(0.3)
        let reply = Task { while !Task.isCancelled { page.tail += 2; try await Task.sleep(for: .milliseconds(40)) } }
        await view.settle(0.2)
        page.height = 278
        view.hosting.layoutSubtreeIfNeeded()
        scroll(top() + 27)
        await view.settle(0.8)
        #expect(abs(top() - 600) < 2, "a row came: \(top())")
        if steps {
            for _ in 1...10 { scroll(top() + 10); await view.settle(0.1) }
            #expect(abs(top() - 700) < 2, "ten steps down: \(top())")
        } else {
            page.height = 300
            view.hosting.layoutSubtreeIfNeeded()
            scroll(top() - 27)
            await view.settle(0.5)
            #expect(abs(top() - 600) < 2, "the row left: \(top())")
        }
        reply.cancel()
        view.close()
        await app.close()
    }

    /// A message the person sends can add a row to the task strip at the same moment. Going there counts, not the way back.
    @Test(arguments: [false, true], [false, true]) func aJumpIsNotUndoneByAnotherWindowHeight(end: Bool, rowFirst: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let page = GrowingPage()
        let view = HostedView(GrowingPageView(page: page), model: app.model, size: CGSize(width: 400, height: 400))
        await view.settle(0.5)
        let list = try #require(view.views(NSScrollView.self).first)
        page.position.scrollTo(y: 900)
        await view.settle(0.3)
        list.contentView.scroll(to: NSPoint(x: 0, y: 600))
        list.reflectScrolledClipView(list.contentView)
        NotificationCenter.default.post(name: NSScrollView.didLiveScrollNotification, object: list)
        await view.settle(0.3)
        func row() {
            page.height = 273
            view.hosting.layoutSubtreeIfNeeded()
            list.contentView.scroll(to: NSPoint(x: 0, y: 627))
            list.reflectScrolledClipView(list.contentView)
            view.hosting.layoutSubtreeIfNeeded()
        }
        func jump() {
            if end { page.place.jump(); page.position.scrollTo(edge: .bottom) } else { page.place.leave(); page.position.scrollTo(y: 90) }
        }
        if rowFirst { row(); jump() } else { jump(); row() }
        await view.settle(0.5)
        let top = list.contentView.bounds.minY
        #expect(abs(top - 600) > 2, "not back at the old place: \(top)")
        if rowFirst { #expect(abs(top - (end ? 927 : 90)) < 2, "\(top)") }
        view.close()
        await app.close()
    }

    /// The next message comes while the page still catches up with the last one. That once made SwiftUI lay out the
    /// page forever, so a failure here can be a run that stops.
    /// Several times, because macOS 15 failed here only now and then.
    @Test(.timeLimit(.minutes(1)), arguments: 1...5) func messagesRightAfterEachOtherAreFollowed(time: Int) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let page = GrowingPage()
        let view = HostedView(GrowingPageView(page: page), model: app.model, size: CGSize(width: 400, height: 300))
        await view.settle(0.5)
        let list = try #require(view.views(NSScrollView.self).first)
        page.position.scrollTo(y: 900)
        await view.settle(0.3)
        // In the same update as the scroll, before it is drawn.
        var same = 0, events: [String] = []
        PagePlace.trace = { events.append($0); if $0 == "catch up", same < 20 { same += 1; page.showsEnd = true; page.rows += 1 } }
        defer { PagePlace.trace = nil }
        for _ in 1...20 { page.showsEnd = false; page.rows += 1; await view.settle(0.05) }
        #expect(same > 0)
        await view.settle(0.3)
        #expect(abs(list.documentView!.frame.height - list.contentView.bounds.maxY) < 2, "\(list.contentView.bounds)\n\(events.suffix(60).joined(separator: "\n"))")
        view.close()
        await app.close()
    }

    /// Two scrolls to the end can cross: the page is at the new end, and the older one then takes it back up.
    /// That is not a person leaving. macOS 15 also went back one step further for a moment, and up a single point
    /// just when a line arrived (0).
    @Test(arguments: [0, 1, 2]) func anOlderScrollToTheEndDoesNotStopFollowing(back: Int) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let page = GrowingPage()
        let view = HostedView(GrowingPageView(page: page), model: app.model, size: CGSize(width: 400, height: 300))
        await view.settle(0.5)
        let list = try #require(view.views(NSScrollView.self).first)
        func fromEnd() -> CGFloat { list.documentView!.frame.height - list.contentView.bounds.maxY }
        page.position.scrollTo(y: 900)
        await view.settle(0.3)
        page.rows += 5
        await view.settle(0.05)
        var older = list.contentView.bounds.minY
        // On a busy macOS 15 the first scroll to the end can be lost. The next try comes 100 ms later.
        for _ in 0..<10 where abs(older - 1050) >= 2 { await view.settle(0.05); older = list.contentView.bounds.minY }
        if back == 2 { page.rows += 5; await view.settle(0.05) }
        #expect(abs(older - 1050) < 2, "it follows first: \(older)")
        if back == 0 {
            page.rows += 1
            view.hosting.layoutSubtreeIfNeeded()
        } else {
            page.showsEnd = true
            page.rows += 5
            await view.settle(0.03)
            #expect(abs(fromEnd()) < 2)
            page.showsEnd = false
        }
        list.contentView.scroll(to: NSPoint(x: 0, y: back == 0 ? older - 1 : older))
        list.reflectScrolledClipView(list.contentView)
        await view.settle(0.3)
        #expect(abs(fromEnd()) < 2, "back at the end: \(fromEnd())")
        page.rows += 5
        await view.settle(0.3)
        #expect(abs(fromEnd()) < 2, "still followed: \(fromEnd())")
        view.close()
        await app.close()
    }

    enum Jump: CaseIterable { case end, place, row, animatedRow }

    /// A jump in the same update as a new line. A scroll made during that layout once made SwiftUI lay out the page forever.
    @Test(.timeLimit(.minutes(1)), arguments: Jump.allCases) func aJumpWhileThePageGrowsArrives(jump: Jump) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let page = GrowingPage()
        let view = HostedView(GrowingPageView(page: page), model: app.model, size: CGSize(width: 400, height: 300))
        await view.settle(0.5)
        let list = try #require(view.views(NSScrollView.self).first)
        page.position.scrollTo(y: 900)
        await view.settle(0.4)
        page.rows += 5
        if jump != .end { page.place.leave() }
        switch jump {
        case .end: page.position.scrollTo(edge: .bottom)
        case .place: page.position.scrollTo(y: 300)
        case .row: page.position.scrollTo(id: 10, anchor: .top)
        case .animatedRow: withAnimation(.easeOut(duration: 0.15)) { page.position.scrollTo(id: 10, anchor: .top) }
        }
        await view.settle(0.6)
        let top = list.contentView.bounds.minY
        #expect(abs(top - (jump == .end ? 1050 : 300)) < 2, "\(top)")
        page.rows += 5
        await view.settle(0.3)
        #expect(abs(list.contentView.bounds.minY - (jump == .end ? 1200 : 300)) < 2, "after one more: \(list.contentView.bounds.minY)")
        view.close()
        await app.close()
    }

    @Test func latePinMeasurementRespectsNewerNavigation() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let page = GrowingPage()
        page.height = 676
        let view = HostedView(GrowingPageView(page: page), model: app.model, size: CGSize(width: 400, height: 676))
        defer { view.close() }
        await view.settle()
        page.place.leave()
        page.position.scrollTo(y: 80)
        await view.settle(0.3)
        let requested = ContinuousClock.now
        let corrected = try #require(page.place.pinDestination(offset: 380.96, since: requested))
        #expect(abs(corrected - 412.96) < 2)
        let clipped = try #require(page.place.pinDestination(offset: -19.10, since: requested))
        #expect(abs(clipped - 12.90) < 2)
        #expect(page.place.pinDestination(offset: 600, since: requested) == 524)
        #expect(page.place.pinDestination(offset: -160, since: requested) == 0)
        #expect(page.place.pinDestination(offset: 48, since: requested) == nil)
        #expect(page.place.pinDestination(offset: 1, since: requested) == nil)
        #expect(page.place.pinDestination(offset: 380.96, since: requested - .seconds(1)) == nil)
        page.place.jump()
        #expect(page.place.pinDestination(offset: 380.96, since: requested) == nil)
        let list = try #require(view.views(NSScrollView.self).first)
        let keyRequest = ContinuousClock.now
        let previous = PagePlace.scrollKeyIsRecent
        defer { PagePlace.scrollKeyIsRecent = previous }
        PagePlace.scrollKeyIsRecent = { true }
        list.contentView.scroll(to: NSPoint(x: 0, y: 70))
        list.reflectScrolledClipView(list.contentView)
        await view.settle(0.15)
        PagePlace.scrollKeyIsRecent = { false }
        #expect(page.place.pinDestination(offset: 100, since: keyRequest) == nil)
        let next = ContinuousClock.now
        #expect(page.place.pinDestination(offset: 100, since: next) != nil)
        NotificationCenter.default.post(name: NSScrollView.didLiveScrollNotification, object: list)
        #expect(page.place.pinDestination(offset: -19.10, since: next) == nil)
        #expect(page.place.pinDestination(offset: 380.96, since: next) == nil)
        await app.close()
    }

    /// The same in a room, for Find and for a pinned message.
    @Test(.timeLimit(.minutes(1)), arguments: [false, true], systems) func aRoomJumpsWhileAReplyGrows(find: Bool, system: Bool) async throws {
        let current = ConversationView.isCurrentSystem
        ConversationView.isCurrentSystem = system
        defer { ConversationView.isCurrentSystem = current }
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Long")
        let ids = try await fill(room, in: app)
        app.model.showInspector = false
        app.model.selection = .room(room.id)
        await app.model.reloadAll()
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1.5)
        let list = try #require(view.views(NSScrollView.self).filter { $0.frame.width > 480 }.max { $0.frame.height < $1.frame.height })
        func fromEnd() -> CGFloat { list.documentView!.frame.height - list.contentView.bounds.maxY }
        #expect(abs(fromEnd()) < 24)
        func grow(_ size: Int) { app.model.streaming[ids[29]] = String(repeating: "grow ", count: 400 * size) }
        grow(1)
        await view.settle(0.3)
        grow(2)
        if find { app.model.findMatchID = ids[4] } else { app.model.scrollTarget = ids[4] }
        for size in 3...5 { await view.settle(0.05); grow(size) }
        await view.settle(0.6)
        #expect(fromEnd() > 1000, "at the message, not the end: \(fromEnd())")
        let message = try #require(await top(of: "word 4 ", in: list, of: view))
        // In view. On a very busy Mac the rows above are measured late, and the exact place is then about 100 points off.
        #expect((-5...list.frame.height * (find ? 0.8 : 0.5)).contains(message), "\(message) from the top")
        view.close()
        await app.close()
    }

    /// The up arrow moves the page a little, and AppKit reports no live scroll for it.
    @Test func smallStepsWithTheKeyboardAreNotTakenBack() async throws {
        let recent = PagePlace.scrollKeyIsRecent
        defer { PagePlace.scrollKeyIsRecent = recent }
        let app = try await InterfaceFixture(agents: ["Ada"])
        let page = GrowingPage()
        let view = HostedView(GrowingPageView(page: page), model: app.model, size: CGSize(width: 400, height: 300))
        await view.settle(0.5)
        let list = try #require(view.views(NSScrollView.self).first)
        page.position.scrollTo(y: 900)
        await view.settle(0.4)
        PagePlace.scrollKeyIsRecent = { true }
        list.contentView.scroll(to: NSPoint(x: 0, y: 890))
        list.reflectScrolledClipView(list.contentView)
        await view.settle(0.3)
        page.rows += 5
        await view.settle(0.3)
        #expect(abs(list.contentView.bounds.minY - 890) < 2, "their place is kept: \(list.contentView.bounds.minY)")
        view.close()
        await app.close()
    }

    /// A search also finds messages of a version that isn't shown. The app says so and doesn't jump there later.
    @Test(arguments: [false, true]) func aMessageOfAnotherVersionIsNotSilentlyMissed(open: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Long")
        let ids = try await fill(room, in: app)
        if open {
            app.model.selection = .room(room.id)
            await app.model.reloadAll()
            app.model.scrollTarget = ids[3]
            try await Task.sleep(for: .milliseconds(300))
            #expect(app.model.error == nil && app.model.scrollTarget == ids[3], "a message that is there")
        } else {
            await app.model.reloadAll()
            app.model.selection = .room(room.id)
        }
        app.model.scrollTarget = "elsewhere"
        #expect(await eventually { app.model.error?.message.contains("isn't in the conversation shown here") == true })
        #expect(app.model.scrollTarget == nil)
        await app.close()
    }

    /// A waiting request shows the page before the messages are read. The message asked for still comes into view.
    @Test(arguments: [false, true], systems) func aRoomWithARequestOpensAtTheMessageAskedFor(waiting: Bool, system: Bool) async throws {
        let current = ConversationView.isCurrentSystem
        ConversationView.isCurrentSystem = system
        defer { ConversationView.isCurrentSystem = current }
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Long"), other = try await app.room("Other")
        let ids = try await fill(room, in: app)
        if waiting { try await app.approval("a", in: room) }
        app.model.showInspector = false
        app.model.selection = .room(other.id)
        await app.model.reloadAll()
        let view = HostedView(RootView(), model: app.model)
        await view.settle(0.8)
        app.model.selection = .room(room.id)
        app.model.scrollTarget = ids[4]
        #expect(await eventually { app.model.messages.count == 30 })
        await view.settle(1.5)
        #expect(app.model.scrollTarget == nil)
        let list = try #require(view.views(NSScrollView.self).filter { $0.frame.width > 480 }.max { $0.frame.height < $1.frame.height })
        let end = list.documentView!.frame.height - list.contentView.bounds.maxY
        #expect(end > 1000 && list.contentView.bounds.minY > 100, "\(list.contentView.bounds.minY), \(end) from the end")
        view.close()
        await app.close()
    }

    enum Arrival: CaseIterable { case reply, request, own, version }

    /// Someone reading further up keeps their place when an agent starts a reply or asks for something.
    /// What they send themselves is shown.
    @Test(arguments: Arrival.allCases, systems) func whatArrivesDoesNotMoveSomeoneReadingBack(arrival: Arrival, system: Bool) async throws {
        let current = ConversationView.isCurrentSystem
        ConversationView.isCurrentSystem = system
        defer { ConversationView.isCurrentSystem = current }
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Long")
        try await fill(room, in: app)
        app.model.showInspector = false
        app.model.selection = .room(room.id)
        await app.model.reloadAll()
        let view = HostedView(RootView(), model: app.model)
        await view.settle(1.5)
        let list = try #require(view.views(NSScrollView.self).filter { $0.frame.width > 480 }.max { $0.frame.height < $1.frame.height })
        func fromEnd() -> CGFloat { list.documentView!.frame.height - list.contentView.bounds.maxY }
        func arrive(_ id: String) async throws {
            if arrival == .request { try await app.approval(id, in: room); return }
            // The arrows on an edited message show another version, with fewer messages here.
            if arrival == .version { app.model.messages.removeLast(3); return }
            try await app.coordinator.store.insert(Message(workspaceID: room.workspaceID, roomID: room.id, sender: arrival == .own ? .user : .agent("ada"), recipient: .user,
                                                           correlationID: id, body: arrival == .own ? "One more" : "", complete: arrival == .own))
            await app.model.reloadAll()
        }
        #expect(abs(fromEnd()) < 24, "a room opens at its end: \(fromEnd())")
        // On GitHub's Macs this is the only way to see what an older macOS did.
        var events: [String] = []
        PagePlace.trace = { events.append("\(Int(Date.now.timeIntervalSinceReferenceDate * 1000) % 100_000) \($0)") }
        defer { PagePlace.trace = nil }
        try await arrive("first")
        await view.settle(0.8)
        #expect(abs(fromEnd()) < 24, "at the end, what arrives is shown: \(fromEnd())\n\(events.joined(separator: "\n"))")
        // The room's own messages are older than what someone just sent.
        if arrival == .version { for index in app.model.messages.indices { app.model.messages[index].createdAt -= 3600 } }
        let center = NotificationCenter.default
        center.post(name: NSScrollView.willStartLiveScrollNotification, object: list)
        let start = list.contentView.bounds.minY
        for step in 1...6 {
            list.contentView.scroll(to: NSPoint(x: 0, y: start - CGFloat(step) * 100))
            list.reflectScrolledClipView(list.contentView)
            center.post(name: NSScrollView.didLiveScrollNotification, object: list)
            await view.settle(0.04)
        }
        center.post(name: NSScrollView.didEndLiveScrollNotification, object: list)
        await view.settle(0.5)
        let place = list.contentView.bounds.minY
        #expect(fromEnd() > 300, "scrolled up: \(fromEnd())")
        events = ["\(list.contentView.bounds), insets \(list.contentInsets.top) \(list.contentInsets.bottom)"]
        try await arrive("second")
        await view.settle(0.8)
        if arrival == .request { try await arrive("third"); await view.settle(0.8) }
        if arrival == .own { #expect(abs(fromEnd()) < 24, "what they sent is shown: \(fromEnd())") }
        else { #expect(abs(list.contentView.bounds.minY - place) < 2, "their place is kept: \(list.contentView.bounds.minY), not \(place)\n\(events.joined(separator: "\n"))") }
        view.close()
        await app.close()
    }

    /// The Inbox link opens the room at the request it belongs to, not at the last one.
    @Test(arguments: systems) func aRoomOpensAtTheRequestAskedFor(system: Bool) async throws {
        let current = ConversationView.isCurrentSystem
        ConversationView.isCurrentSystem = system
        defer { ConversationView.isCurrentSystem = current }
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Long"), other = try await app.room("Other")
        try await fill(room, in: app)
        let long = (1...12).map { "echo \($0)" }.joined(separator: "\n")
        for id in ["a", "b", "c", "d", "e", "f"] { try await app.approval(id, in: room, title: "Run \(id)", detail: long) }
        app.model.showInspector = false
        app.model.selection = .room(other.id)
        await app.model.reloadAll()
        let view = HostedView(RootView(), model: app.model)
        await view.settle(0.8)
        app.model.selection = .room(room.id)
        app.model.scrollTarget = app.model.pendingApprovals[1].id
        #expect(await eventually { app.model.messages.count == 30 })
        await view.settle(1.5)
        let list = try #require(view.views(NSScrollView.self).filter { $0.frame.width > 480 }.max { $0.frame.height < $1.frame.height })
        let end = list.documentView!.frame.height - list.contentView.bounds.maxY
        #expect(end > 250, "\(end) from the end")
        // The second card is at the top, with the space of the toolbar and the card's own first line.
        let title = try #require(await top(of: "Run \(app.model.pendingApprovals[1].id)", in: list, of: view))
        #expect((-5...120).contains(title), "\(title) from the top")
        view.close()
        await app.close()
    }

    /// The keys answer the first request, so only its card names them.
    @Test func onlyTheFirstCardNamesTheKeys() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("One")
        let request = try await app.approval("a", in: room)
        for primary in [true, false] {
            let view = HostedView(ApprovalCard(approval: request, primary: primary), model: app.model, size: CGSize(width: 600, height: 300))
            await view.settle(0.5)
            let help = await view.elements().filter { ["Deny", "Review…", "Approve Once"].contains($0.label) }
                .map { element in
                    let help = NSSelectorFromString("accessibilityHelp")
                    return element.object.responds(to: help) ? element.object.perform(help)?.takeUnretainedValue() as? String ?? "" : ""
                }
            #expect(help.count == 3 && help.allSatisfy { !$0.isEmpty && $0.contains("⌘") == primary }, "\(help)")
            view.close()
        }
        await app.close()
    }

    /// How far below the top of a list a text starts, as VoiceOver finds it.
    private func top(of text: String, in list: NSScrollView, of view: HostedView) async -> CGFloat? {
        guard let element = await view.elements().first(where: { $0.value.hasPrefix(text) || $0.label.hasPrefix(text) }) else { return nil }
        return list.convert(list.bounds, to: nil).maxY - view.frame(of: element).maxY
    }

    /// Thirty messages in the library.
    @discardableResult private func fill(_ room: Room, in app: InterfaceFixture) async throws -> [String] {
        var ids: [String] = []
        for index in 0..<30 {
            let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: "ada", correlationID: "c\(index)", objective: "Work \(index)", state: .succeeded)
            let message = Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .agent("ada"), correlationID: task.correlationID,
                                  createdAt: .now.addingTimeInterval(Double(index - 100)), body: String(repeating: "word \(index) ", count: 60), taskID: task.id)
            try await app.coordinator.store.createTask(task, message: message)
            ids.append(message.id)
        }
        return ids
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

    @Test func anExpiredCountdownCannotSpeakPositiveTime() async throws {
        let start = ContinuousClock.now
        let undo = SpokenTimer("Undo", until: start + .seconds(30))
        #expect(undo.seconds(now: Date.now.addingTimeInterval(60), instant: start + .seconds(5)) == 25)
        let app = try await InterfaceFixture(agents: [])
        let timer = HostedView(SpokenTimer("Expired", until: Date.now.addingTimeInterval(-35)),
                               model: app.model, size: CGSize(width: 300, height: 80))
        defer { timer.close() }
        let value = await timer.elements().first { $0.label == "Expired" }?.value
        #expect(value == SpokenTimer.spoken(0))
        await app.close()
    }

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
        let elements = await banner.elements()
        #expect(elements.contains { ($0.label + $0.value).contains("Quitting ends Undo") })
        let undo = elements.first { $0.label == "Time left to undo" }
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

    @Test func aReplacedFileIsNeverCalledNew() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let sentence = "Replaces an existing file. Its current content isn't shown, because it isn't text."
        for unshown in [sentence, nil] {
            let diff = FileDiff(path: app.project.path + "/photo.png", oldText: nil, newText: "new\n", insideWorkspace: true, unshown: unshown)
            let view = HostedView(DiffView(diff: diff, maxHeight: 180, preview: true), model: app.model, size: CGSize(width: 420, height: 200))
            await view.settle(1)
            let words = await view.elements().map { $0.label.isEmpty ? $0.value : $0.label }.joined(separator: "\n")
            #expect(words.contains("(new file)") == (unshown == nil), "\(words)")
            #expect(words.contains(sentence) == (unshown != nil), "\(words)")
            try view.shoot("replaced-\(unshown != nil)")
            view.close()
        }
        await app.close()
    }

    // MARK: SC-050

    @Test func proseKeepsMarkdownBoundariesWhileGrowing() {
        let first = "Read **this** [guide](https://example.org) and `file`  "
        let text = first + "\nnext line.\n\n  # Title\n+3. Signed\n-2. Negative\n* List\n> Quote\n" +
            "Résumé\n\u{2003}\n  leading space  \n\nFollows\n" +
            "  ```swift\nAlpha\n\n# Literal\n"
        let prefix: [MarkdownBlock] = [
            .paragraph(first + "\nnext line."), .heading(1, "Title"),
            .numbered(3, "Signed"), .numbered(-2, "Negative"), .bullet("List"), .quote("Quote"),
            .paragraph("Résumé"), .paragraph("  leading space  "), .paragraph("Follows")
        ]
        let code = "Alpha\n\n# Literal"
        #expect(MarkdownBlock.parse(text) == prefix + [.code("swift", code + "\n", closed: false)])
        let finished = prefix + [.code("swift", code, closed: true)]
        for tail in ["And", "And then", "And then **more**. "] {
            #expect(MarkdownBlock.parse(text + "```\n" + tail) == finished + [.paragraph(tail)])
        }
    }

    @Test func markdownLineBreaksKeepTheOriginalBytes() {
        let pieces = ["", "\n", "\n\n", "\r", "\r\n", "\0", "  ", "e\u{301}",
                      "é", "\u{2028}", "👩🏽‍💻", "## Text", "\n```swift\n", "```\n"]
        for left in pieces {
            for right in pieces {
                let text = left + right
                let expected = text.components(separatedBy: "\n").map { Array($0.utf8) }
                #expect(MarkdownBlock.lines(text).map { Array($0.utf8) } == expected)
            }
        }
        let body = String(repeating: "α👩🏽‍💻e\u{301} ", count: 12_000)
        let unfinished = "```swift\n" + body + "\n\n"
        #expect(MarkdownBlock.parse(unfinished) == [.code("swift", body + "\n\n", closed: false)])
        #expect(MarkdownBlock.parse(unfinished + "```\nTail") ==
                [.code("swift", body + "\n", closed: true), .paragraph("Tail")])
    }

    @Test func groupedCodeRespectsTheLongCodeStyleBoundary() {
        func group(_ body: String, growing: Bool = false) -> MarkdownGroup {
            MarkdownGroup(blocks: [MarkdownBlockView(block: .code("swift", body, closed: false),
                                                      growing: growing, longCodeIsPlain: true)], linkNotice: .constant(nil))
        }
        // Equal Swift strings can cross the UTF-8 byte limit in different forms.
        let short = String(repeating: "\u{e9}", count: 3_000)
        let long = String(repeating: "e\u{301}", count: 3_000)
        #expect(short == long)
        #expect(group(short) != group(long))
        #expect(group(short, growing: true) != group(short))
        #expect(group(short, growing: true) == group(long, growing: true))
    }

    private struct MarkdownSample: View {
        let holder: LongReply
        var body: some View { MarkdownView(text: holder.text) }
    }

    @Test func longRepliesUpdateTheMiddleAndTailWithoutLosingParagraphs() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        var paragraphs = (1...65).map { "Section \($0) ends here" }
        let holder = LongReply(paragraphs.joined(separator: "\n\n"))
        let view = HostedView(MarkdownSample(holder: holder), model: app.model, size: CGSize(width: 640, height: 2_600))
        func sections() async -> [String] {
            await view.elements().filter { $0.role == "AXStaticText" }.map { $0.value.isEmpty ? $0.label : $0.value }
        }
        #expect(await eventually { await sections() == paragraphs })
        paragraphs[31] = "A revised middle section"
        paragraphs[32] = "Another revision"
        paragraphs[64] += " with a final word"
        holder.text = paragraphs.joined(separator: "\n\n")
        #expect(await eventually { await sections() == paragraphs })
        paragraphs.removeLast(33)
        holder.text = paragraphs.joined(separator: "\n\n")
        #expect(await eventually { await sections() == paragraphs })
        paragraphs.append("A new section after shortening")
        holder.text = paragraphs.joined(separator: "\n\n")
        #expect(await eventually { await sections() == paragraphs })
        view.close()
        await app.close()
    }

    /// Milliseconds to show one more word at the end of a long reply.
    @Test func oneMoreWordInALongReplyIsCheap() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let paragraph = "The **quick** brown fox reads `file.txt` and writes a short answer about it, then checks the result again. "
        var text = ""
        while text.utf8.count < 128 * 1024 { text += String(repeating: paragraph, count: 4) + "\n\n" }
        text += "And"
        let holder = LongReply(text)
        let before = HostedView.mainThreadTime
        let view = HostedView(LongReplyView(holder: holder), model: app.model, size: CGSize(width: 760, height: 700))
        await view.settle(1.5)
        let whole = HostedView.mainThreadTime - before
        var samples: [Double] = []
        for index in 0..<30 {
            samples.append(await view.work { holder.text += " word\(index)" })
        }
        let median = samples.sorted()[samples.count / 2]
        print("LONG REPLY one word: median \(median) ms, worst \(samples.max()!) ms, the whole reply \(whole) ms")
        // Against the same Mac's time for the whole reply: a slow or busy Mac needs more for both.
        #expect(median < whole / 8)
        // Also on this system, where the time is known: the fault this guards against took 31 ms, and now it takes 8 to 10.
        if ConversationView.isCurrentSystem { #expect(median < 20) }
        // Sample unrelated main-thread work separately, after both gates.
        // This observation is never deducted from the update time.
        var idle: [Double] = []
        for _ in 0..<10 { idle.append(await view.work {}) }
        print("LONG REPLY idle median \(idle.sorted()[idle.count / 2]) ms")
        view.close()
        await app.close()
    }

    @Test func scrollingReplyKeepsEveryParagraphAfterAppending() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let sentence = String(repeating: "The quick brown fox checks a file and reports the result. ", count: 8)
        var paragraphs = (1...312).map { "Section \($0). " + sentence + "End." } + ["And"]
        let holder = LongReply(paragraphs.joined(separator: "\n\n"))
        let view = HostedView(LongReplyView(holder: holder), model: app.model, size: CGSize(width: 760, height: 700))
        await view.settle()
        for index in 0..<30 {
            let addition = " word\(index)"
            paragraphs[312] += addition
            holder.text += addition
            await Task.yield()
        }
        let observed = await view.elements().filter { $0.role == "AXStaticText" }.map { $0.value.isEmpty ? $0.label : $0.value }
        #expect(observed.count == paragraphs.count)
        // Report an index on failure instead of logging an entire transcript.
        let mismatch = paragraphs.indices.first { !observed.indices.contains($0) || observed[$0] != paragraphs[$0] }
        #expect(mismatch == nil)
        view.close()
        await app.close()
    }

    // MARK: SC-107

    @MainActor @Observable final class GrowingReply {
        var message: Message
        var live: String?
        init(_ message: Message) { self.message = message }
    }
    struct GrowingReplyView: View {
        let reply: GrowingReply
        var body: some View {
            ScrollView { MessageRow(message: reply.message, liveBody: reply.live, highlighted: false).padding(20) }
        }
    }

    func growing(_ app: InterfaceFixture, _ text: String) async throws -> GrowingReply {
        let room = try await app.room("One")
        let reply = GrowingReply(Message(workspaceID: room.workspaceID, roomID: room.id, sender: .agent(app.agents[0].id), recipient: .user,
                                         correlationID: "c", body: "", complete: false))
        reply.live = text
        return reply
    }

    /// A code block that is still arriving is plain. Its words get their colours when the block ends,
    /// and also when the reply ends inside it.
    @Test func codeIsColouredWhenItsBlockIsFinished() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let open = "```swift\nlet a = b\nfunc c() { return d }\n"
        let reply = try await growing(app, open)
        let view = HostedView(GrowingReplyView(reply: reply), model: app.model, size: CGSize(width: 500, height: 260))
        /// Points in the ink of a code keyword, right of the agent's picture.
        func coloured() async throws -> Int {
            await view.settle(0.4)
            let pixels = Pixels(try #require(view.bitmap.cgImage))
            var count = 0
            for y in 0..<pixels.height { for x in (70 * pixels.width / 500)..<pixels.width {
                let p = pixels[x, y].map(Int.init)
                if p[0] > p[1] + 40, p[2] > p[1] + 40 { count += 1 }
            } }
            return count
        }
        #expect(try await coloured() == 0, "a block that is still arriving")
        reply.live = open + "```\nNow the text"
        #expect(try await coloured() > 20, "a finished block in a reply that goes on")
        reply.live = open
        #expect(try await coloured() == 0)
        reply.message.body = open
        reply.message.complete = true
        reply.live = nil
        #expect(try await coloured() > 20, "a reply that ended inside its block")
        view.close()
        await app.close()
    }

    /// A block in pieces looks like the same block as one text, so nothing moves when it ends.
    @Test(arguments: [1, 99, 100, 101, 350]) func codeInPiecesTakesTheSameSpace(lines: Int) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        for tail in ["", "\n", "\n\nend"] {
            let code = (1...lines).map { "line \($0)" }.joined(separator: "\n") + tail
            #expect(CodeBlockView.pieces(code).joined(separator: "\n") == code)
            var heights: [CGFloat] = []
            for pieces in [true, false] {
                let measured = Measured()
                let view = HostedView(CodeBlockView(language: "", code: code, coloured: false, inPieces: pieces)
                    .fixedSize(horizontal: false, vertical: true).onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured.height = $0 },
                                      model: app.model, size: CGSize(width: 400, height: 300))
                await view.settle(0.2)
                heights.append(measured.height)
                view.close()
            }
            #expect(heights[0] > 0 && abs(heights[0] - heights[1]) < 2, "\(lines) lines, \(tail.count): \(heights)")
        }
        await app.close()
    }

    /// Where macOS is slow with colours, a long finished block has none. A shorter one has.
    @Test func aLongBlockIsPlainWhereColoursAreSlow() {
        let long = String(repeating: "let a = 1\n", count: 900)
        for (code, slow, plain) in [(long, true, true), (long, false, false), ("let a = 1", true, false)] {
            let view = MarkdownBlockView(block: .code("swift", code, closed: true), longCodeIsPlain: slow)
            #expect((view == MarkdownBlockView(block: .code("swift", code, closed: true))) == !plain)
        }
    }

    /// One more word in a 32 KB code block, against the same change in a finished, coloured one.
    @Test func oneMoreWordInALongCodeBlockCostsLess() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let line = "    let result = try await store.read(\"file\", limit: 42) // checks the next one\n"
        var text = "```swift\n"
        while text.utf8.count < 32 * 1024 { text += line }
        var samples: [Bool: [Double]] = [true: [], false: []]
        for round in 0..<4 {
            let grows = round % 2 == 0
            let reply = try await growing(app, text)
            if !grows { reply.message.complete = true }
            let view = HostedView(GrowingReplyView(reply: reply), model: app.model, size: CGSize(width: 760, height: 700))
            await view.settle(1)
            for index in 0..<12 {
                samples[grows]!.append(await view.work { reply.live? += " word\(index)" })
            }
            view.close()
        }
        let growing = samples[true]!.sorted()[12], finished = samples[false]!.sorted()[12]
        print("LONG CODE one word: growing \(growing) ms, finished \(finished) ms")
        #expect(growing < finished * 0.7)
        #expect(growing < 60)
        // The block ends, and its room opens later. The window waits for both.
        let reply = try await self.growing(app, text)
        let view = HostedView(GrowingReplyView(reply: reply), model: app.model, size: CGSize(width: 760, height: 700))
        await view.settle(1)
        let ends = await view.work { reply.live? += "```\n" }
        view.close()
        let before = HostedView.mainThreadTime
        let opened = HostedView(GrowingReplyView(reply: reply), model: app.model, size: CGSize(width: 760, height: 700))
        await opened.settle(1.5)
        let opens = HostedView.mainThreadTime - before
        opened.close()
        print("LONG CODE 32 KB: ends \(ends) ms, opens \(opens) ms")
        #expect(ends < 600)
        #expect(opens < 600)
        await app.close()
    }

    @MainActor @Observable final class LongReply { var text: String; init(_ text: String) { self.text = text } }
    struct LongReplyView: View {
        let holder: LongReply
        var body: some View { ScrollView { MarkdownView(text: holder.text).padding(20) } }
    }
}
