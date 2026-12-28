import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct CompactWindowTests {
    private func enabled(_ element: HostedView.Element) throws -> Bool {
        if let control = element.object as? NSControl { return control.isEnabled }
        let selector = NSSelectorFromString("isAccessibilityEnabled")
        try #require(element.object.responds(to: selector))
        typealias Read = @convention(c) (NSObject, Selector) -> Bool
        return unsafeBitCast(element.object.method(for: selector), to: Read.self)(element.object, selector)
    }

    private final class Destination: NSView {
        override var acceptsFirstResponder: Bool { true }
    }

    enum DraftFocus: CaseIterable, Sendable { case editor, anotherControl, sameSelectionElsewhere }

    @Test(arguments: DraftFocus.allCases)
    func closingTheInspectorReturnsToTheUnsentDraft(focus: DraftFocus) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let room = try await app.room("Draft")
            app.model.selection = .room(room.id)
            app.model.showInspector = false
            await app.model.reloadAll()
            let view = HostedView(RootView(), model: app.model, size: Layout.minWindow)
            defer { view.close() }
            await view.settle(1.2)
            let fields = view.views(NSTextView.self).filter(\.isEditable)
            let editor = try #require(view.window.firstResponder as? NSTextView,
                                      "Editable fields: \(fields.count), attached: \(fields.filter { $0.window === view.window }.count), Find: \(app.model.showFind)")
            editor.insertText("unfinished draft", replacementRange: NSRange(location: NSNotFound, length: 0))
            await view.settle(0.4)
            editor.setSelectedRange(NSRange(location: 3, length: 2))
            await view.settle(0.4)
            try #require(editor.selectedRange() == NSRange(location: 3, length: 2))
            app.model.inspectorVisible = true
            await view.settle(0.8)
            #expect(view.window.firstResponder !== editor)
            #expect(view.press(53, []))
            await view.settle(0.8)
            #expect(!app.model.inspectorVisible)
            #expect(view.window.firstResponder === editor)
            #expect(editor.string == "unfinished draft")
            #expect(editor.selectedRange() == NSRange(location: 3, length: 2))

            // Returning to the editor yourself supersedes the opening range.
            app.model.inspectorVisible = true
            await view.settle(0.8)
            try #require(view.window.makeFirstResponder(editor))
            let newer = focus == .sameSelectionElsewhere ? NSRange(location: 3, length: 2) : NSRange(location: 7, length: 1)
            editor.setSelectedRange(newer)
            let destination = Destination(frame: .zero)
            if focus != .editor {
                view.hosting.addSubview(destination)
                try #require(view.window.makeFirstResponder(destination))
                try #require(view.window.firstResponder === destination)
            }
            try #require(editor.selectedRange() == newer)
            app.model.inspectorVisible = false
            await view.settle(0.8)
            if focus != .editor {
                #expect(view.window.firstResponder === destination)
            } else {
                #expect(view.window.firstResponder === editor)
            }
            #expect(editor.selectedRange() == newer)
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test
    func aCoveredOutsideChangeExplainsWhyApprovalIsUnavailable() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let room = try await app.room("Outside")
            let request = try await app.approval("outside", in: room, kind: .edit, diffs: [
                FileDiff(path: "/elsewhere/file", oldText: nil, newText: "x", insideWorkspace: false)
            ])
            app.model.selection = .room(room.id)
            app.model.showInspector = true
            await app.model.reloadAll()
            let view = HostedView(RootView(), model: app.model, size: Layout.minWindow)
            defer { view.close() }
            await view.settle(1.4)
            #expect(view.press(ApprovalKeyTests.y))
            await view.settle(1.2)
            #expect(!app.model.inspectorVisible)
            #expect(app.spoken.contains { $0.text.contains("only be denied") && $0.text.contains("⌘D") })
            #expect(!app.spoken.contains { $0.text.contains("Press again to answer") })
            #expect(try await app.coordinator.approvals(pendingOnly: true).map(\.id) == [request.id])
            #expect(view.press(ApprovalKeyTests.d))
            #expect(try await eventually { try await app.coordinator.approvals().first?.state == .denied })
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test(arguments: ["Ada", "Bo"])
    func reviewIdentifiesTheRequesterAndRoomAndClosesFirst(_ name: String) async throws {
        let app = try await InterfaceFixture(agents: [name])
        do {
            let room = try await app.room("Draft review")
            let request = try await app.approval("same", in: room, title: "Run build")
            app.model.selection = .room(room.id)
            app.model.showInspector = true
            await app.model.reloadAll()
            let view = HostedView(RootView(), model: app.model, size: Layout.minWindow)
            defer { view.close() }
            await view.settle(1.5)
            try #require(await view.press("Review…"))
            await view.settle(0.8)
            let sheet = try #require(view.window.attachedSheet)
            let content = await view.elements().filter(\.sheet)
            #expect(content.contains { $0.label == "\(name) in Draft review" || $0.value == "\(name) in Draft review" })
            #expect(view.press(53, [], in: sheet))
            await view.settle(0.8)
            #expect(view.window.attachedSheet == nil)
            #expect(app.model.inspectorVisible)
            #expect(try await app.coordinator.approvals(pendingOnly: true).map(\.id) == [request.id])
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test(arguments: [false, true], [false, true])
    func firstKeyRevealsACoveredRequestAndOnlyAFreshKeyAnswers(approve: Bool, compact: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let room = try await app.room("Approval")
            let request = try await app.approval("build", in: room)
            app.model.selection = .room(room.id)
            app.model.showInspector = true
            await app.model.reloadAll()
            let size = compact ? Layout.minWindow : CGSize(width: 1280, height: 800)
            let view = HostedView(RootView(), model: app.model, size: size)
            defer { view.close() }
            let key = approve ? ApprovalKeyTests.y : ApprovalKeyTests.d
            await view.settle(1.5)
            let elements = await view.elements()
            try #require(app.model.inspectorVisible)
            try #require(elements.contains { $0.label == "Close Inspector" } == compact)
            let button = try #require(elements.first { $0.label == "Approve Once" })
            let frame = view.frame(of: button)
            try #require(!frame.isEmpty)
            if compact {
                // Being inside the scroll view does not mean it can be seen.
                try #require(frame.midX > size.width - Layout.inspector.ideal)
                #expect(view.press(key))
                await view.settle(0.2)
                view.press(key)
                await view.settle(1)
                view.press(key, repeated: true)
                await view.settle(0.2)
                #expect(!app.model.inspectorVisible)
                try #require(try await app.coordinator.approvals(pendingOnly: true).map(\.id) == [request.id])
            }
            #expect(view.press(key))
            let expected: ApprovalState = approve ? .approved : .denied
            #expect(try await eventually {
                try await app.coordinator.approvals().first { $0.id == request.id }?.state == expected
            })
            #expect(app.model.inspectorVisible == !compact)
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test(arguments: ["Approve Once", "Deny"])
    func coveredRequestCannotBeAnsweredThroughItsAccessibilityAction(_ label: String) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let room = try await app.room("Approval")
            let request = try await app.approval("build", in: room)
            app.model.selection = .room(room.id)
            app.model.showInspector = true
            await app.model.reloadAll()
            let view = HostedView(RootView(), model: app.model, size: Layout.minWindow)
            defer { view.close() }
            await view.settle(1.5)
            let elements = await view.elements()
            try #require(elements.contains { $0.label == "Close Inspector" })
            let hidden = try #require(elements.first { $0.label == label })
            #expect(try !enabled(hidden))
            _ = await view.press(label)
            await view.settle(0.6)
            #expect(try await app.coordinator.approvals(pendingOnly: true).map(\.id) == [request.id])
            try #require(await view.press("Close Inspector"))
            await view.settle(1)
            let visible = try #require(await view.elements().first { $0.label == label })
            #expect(try enabled(visible))
            try #require(await view.press(label))
            let expected: ApprovalState = label == "Deny" ? .denied : .approved
            #expect(try await eventually { try await app.coordinator.approvals().first?.state == expected })
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test(arguments: [false, true])
    func closeInspectorRevealsTheQuestionWithoutAnsweringIt(dark: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let room = try await app.room("Edits")
            let request = try await app.approval("draft", in: room)
            app.model.selection = .room(room.id)
            app.model.showInspector = true
            await app.model.reloadAll()
            let view = HostedView(RootView(), model: app.model, size: Layout.minWindow, dark: dark)
            defer { view.close() }
            let link = try #require(ApprovalLink.requests([request], model: app.model).first)
            try #require(await view.elements().contains { $0.label == link.label })
            let mode = dark ? "dark" : "light"
            try view.shoot("inspector-covered-\(mode)")
            try #require(await view.press("Close Inspector"))
            #expect(!app.model.inspectorVisible)
            let revealed = await view.elements()
            try view.shoot("inspector-revealed-\(mode)")
            #expect(!revealed.contains { $0.label == "Close Inspector" })
            for label in ["Review…", "Approve Once", "Deny"] {
                let button = try #require(revealed.first { $0.label == label })
                let frame = view.frame(of: button)
                #expect(!frame.isEmpty && view.hosting.bounds.contains(frame))
            }
            #expect(app.model.selection == .room(room.id))
            #expect(app.model.pendingApprovals.map(\.id) == [request.id])

            // Also send a mouse event to the actual visible close control.
            app.model.inspectorVisible = true
            let close = try #require(await view.elements().first { $0.label == "Close Inspector" })
            let closeFrame = view.frame(of: close)
            try #require(!closeFrame.isEmpty)
            view.click(CGPoint(x: closeFrame.midX, y: closeFrame.midY))
            await view.settle(0.5)
            #expect(!app.model.inspectorVisible)
            #expect(try await app.coordinator.approvals(pendingOnly: true).map(\.id) == [request.id])

            // Opening the same overlay and using its existing request link
            // should still dismiss it and leave the decision to the person.
            app.model.inspectorVisible = true
            try #require(await view.press(link.label))
            #expect(!app.model.inspectorVisible)
            #expect(try await app.coordinator.approvals(pendingOnly: true).map(\.id) == [request.id])
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test(arguments: [false, true], [false, true])
    func contrastRestoresOnlyAfterBothWindowsClose(dark: Bool, firstClosesFirst: Bool) async throws {
        let app = try await InterfaceFixture(agents: [])
        let names: [NSAppearance.Name] = [.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua]
        let surface = try #require(NSAppearance(named: dark ? .darkAqua : .aqua))
        let original = surface.bestMatch(from: names)
        let first = HostedView(Text("First"), model: app.model, dark: dark, increasedContrast: true)
        let second = HostedView(Text("Second"), model: app.model, dark: dark, increasedContrast: true)
        (firstClosesFirst ? first : second).close()
        #expect(surface.bestMatch(from: names) == (dark ? .accessibilityHighContrastDarkAqua : .accessibilityHighContrastAqua))
        (firstClosesFirst ? second : first).close()
        #expect(surface.bestMatch(from: names) == original)
        await app.close()
    }

    @Test(arguments: [false, true], [false, true])
    func navigationSymbolsRemainVisibleAgainstTheSidebar(dark: Bool, increased: Bool) async throws {
        let app = try await InterfaceFixture(agents: [])
        do {
            let view = HostedView(RootView(), model: app.model, size: Layout.minWindow, dark: dark, increasedContrast: increased)
            defer { view.close() }
            let elements = await view.elements()
            let pixels = Pixels(try #require(view.bitmap.cgImage))
            try view.shoot("sidebar-\(dark ? "dark" : "light")-\(increased ? "increased" : "standard")")
            if increased {
                let names: [NSAppearance.Name] = dark ? [.darkAqua, .vibrantDark] : [.aqua, .vibrantLight]
                for name in names {
                    let appearance = try #require(NSAppearance(named: name))
                    let best = appearance.bestMatch(from: [.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua])
                    #expect(best == (dark ? .accessibilityHighContrastDarkAqua : .accessibilityHighContrastAqua),
                            "Requested \(name.rawValue), resolved \(appearance.name.rawValue)")
                }
            }
            let bounds = view.hosting.bounds
            let scale = CGFloat(pixels.width) / bounds.width
            // Use the accessibility frame to locate each row. Limit the sample
            // to the leading symbol so text to its right cannot pass this test.
            for title in ["New Conversation", "Search", "Inbox", "Activity", "Agents", "Models", "Projects", "Memory"] {
                let item = try #require(elements.first {
                    ($0.label == title || $0.value == title) && view.frame(of: $0).midX < Layout.sidebar.ideal
                }, "Missing sidebar row \(title)")
                let frame = view.frame(of: item)
                let center = bounds.height - frame.midY
                try #require(center >= 10 && center <= bounds.height - 10)
                var samples: [[UInt8]: Int] = [:]
                for y in Int((center - 10) * scale)..<Int((center + 10) * scale) {
                    for x in Int(12 * scale)..<Int(39 * scale) { samples[pixels[x, y], default: 0] += 1 }
                }
                let background = try #require(samples.max { $0.value < $1.value }?.key)
                let visible = samples.reduce(0) { $0 + (contrast($1.key, background) >= 3 ? $1.value : 0) }
                #expect(visible >= Int(4 * scale * scale), "Sidebar \(title) symbol, dark \(dark), increased \(increased)")
            }
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }
}
