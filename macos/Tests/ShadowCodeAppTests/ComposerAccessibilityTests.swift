import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

@MainActor @Suite(.serialized) struct ComposerAccessibilityTests {
    @Test func collisionNamesUseOnlyTheNecessaryParents() {
        let paths = ["/Users/first/alpha/docs/notes.md", "/Users/first/other/beta/docs/notes.md",
                     "/Users/first/archive/notes.md", "/Users/first/alpha/docs/only.txt"]
        let files = paths.map { URL(fileURLWithPath: $0, isDirectory: false) }
        let names = ["alpha/docs/notes.md", "beta/docs/notes.md", "archive/notes.md", "only.txt"]
        #expect(ComposerView.attachmentNames(files) == names)
        #expect(ComposerView.attachmentNames(Array(files.reversed())) == Array(names.reversed()))

        let privateFiles = ["first", "second"].map { URL(fileURLWithPath: "/Users/\($0)/docs/report.pdf", isDirectory: false) }
        let tied = ComposerView.attachmentNames(privateFiles)
        #expect(Set(tied).count == 2)
        #expect(tied.allSatisfy { !$0.contains("first") && !$0.contains("second") && !$0.contains("Users") })
    }

    @Test(arguments: [false, true], [false, true])
    func removeByDistinctNameAfterReopening(reverse: Bool, missing: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let room = try await app.room("Files")
            let folders = reverse ? ["beta", "alpha"] : ["alpha", "beta"]
            let files = folders.map { app.project.appendingPathComponent($0).appendingPathComponent("notes.md") }
            for file in files {
                try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try "fixture".write(to: file, atomically: true, encoding: .utf8)
            }
            app.model.stageDraft(Draft(roomID: room.id, body: "Read", attachments: files.map(\.path)))
            try await app.model.flushDraft(room.id)
            app.model.selection = .room(room.id)
            let names = folders.map { "Remove attachment \($0)/notes.md" }
            let original = HostedView(ComposerView(room: room), model: app.model)
            let labels = await original.elements().map(\.label).filter { $0.hasPrefix("Remove attachment ") }
            original.close()
            #expect(labels == names)
            let removed = missing ? 0 : 1
            if missing { try FileManager.default.removeItem(at: files[removed]) }

            let reopened = HostedView(ComposerView(room: room), model: app.model)
            defer { reopened.close() }
            let chips = await reopened.elements().filter { $0.label.hasPrefix("Remove attachment ") }
            #expect(chips.map(\.label) == names)
            #expect(chips.filter { $0.value == "Missing" }.map(\.label) == (missing ? [names[removed]] : []))
            let help = NSSelectorFromString("accessibilityHelp")
            for (chip, folder) in zip(chips, folders) {
                try #require(chip.object.responds(to: help))
                let words = try #require(chip.object.perform(help)?.takeUnretainedValue() as? String)
                #expect(words.contains("\(folder)/notes.md") && !words.contains(app.project.path))
            }
            try #require(await reopened.press(names[removed]))
            #expect(await reopened.elements().contains { $0.label == "Remove attachment notes.md" })
            try await app.model.flushDraft(room.id)
            #expect(try await app.coordinator.draft(roomID: room.id)?.attachments == [files[1 - removed].path])
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test(arguments: [false, true])
    func missingStatusCannotImpersonateAnActualFilename(reverse: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let room = try await app.room("Files")
            let missing = app.project.appendingPathComponent("notes.md")
            let present = app.project.appendingPathComponent("notes.md, missing")
            try "fixture".write(to: present, atomically: true, encoding: .utf8)
            let files = reverse ? [present, missing] : [missing, present]
            app.model.stageDraft(Draft(roomID: room.id, body: "Read", attachments: files.map(\.path)))
            try await app.model.flushDraft(room.id)
            app.model.selection = .room(room.id)
            let view = HostedView(ComposerView(room: room), model: app.model)
            defer { view.close() }
            let chips = await view.elements().filter { $0.label.hasPrefix("Remove attachment ") }
            #expect(chips.map(\.label) == files.map { "Remove attachment \($0.lastPathComponent)" })
            #expect(chips.filter { $0.value == "Missing" }.map(\.label) == ["Remove attachment notes.md"])
            try #require(await view.press("Remove attachment notes.md"))
            try await app.model.flushDraft(room.id)
            #expect(try await app.coordinator.draft(roomID: room.id)?.attachments == [present.path])
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    /// Sample only the leading checkmark slot. The avatar, title and row
    /// tint must not pass the test for a missing mark.
    private func checkMarks(in view: HostedView, selected: String, other: String?) async throws {
        let rows = await view.elements().filter { $0.role == "AXButton" }
        let pixels = Pixels(try #require(view.bitmap.cgImage))
        let bounds = view.hosting.bounds
        let scale = CGFloat(pixels.width) / bounds.width
        for name in [selected, other].compactMap({ $0 }) {
            let row = try #require(rows.first { $0.label == name || $0.label.hasPrefix(name + ",") })
            let frame = view.frame(of: row)
            let x = Int((frame.minX + 8) * scale), y = Int((bounds.height - frame.midY - 8) * scale)
            let side = Int(16 * scale)
            try #require(x >= 0 && y >= 0 && x + side <= pixels.width && y + side <= pixels.height)
            var colors: [[UInt8]: Int] = [:]
            for i in x..<(x + side) {
                for j in y..<(y + side) { colors[pixels[i, j], default: 0] += 1 }
            }
            let fill = try #require(colors.max { $0.value < $1.value }?.key)
            let marked = colors.reduce(0) { $0 + (contrast($1.key, fill) >= 3 ? $1.value : 0) }
            #expect((marked >= Int(4 * scale * scale)) == (name == selected), "\(name) has \(marked) contrasting pixels")
        }
    }

    @Test(arguments: [false, true])
    func mentionMatchesTheSpokenAgentAfterWrappingAndFiltering(filter: Bool) async throws {
        let app = try await InterfaceFixture(agents: (1...14).map { "Agent\($0)" })
        do {
            let room = try await app.room("Mentions")
            app.model.selection = .room(room.id)
            let view = HostedView(ComposerView(room: room), model: app.model, size: CGSize(width: 440, height: 360),
                                  dark: filter, increasedContrast: filter)
            defer { view.close() }
            await view.settle()
            let field = try #require(view.views(NSTextView.self).first)
            field.insertText("@", replacementRange: NSRange(location: 0, length: 0))
            #expect(await eventually { app.spoken.last?.text == "14 agents, Agent1" })
            try await checkMarks(in: view, selected: "Agent1", other: "Agent2")
            field.doCommand(by: #selector(NSResponder.moveUp(_:)))
            #expect(await eventually { app.spoken.last?.text == "Agent14" })
            try await checkMarks(in: view, selected: "Agent14", other: "Agent13")
            if filter {
                // The query can change while the set of matching IDs stays the same.
                field.insertText("A", replacementRange: NSRange(location: 1, length: 0))
                #expect(await eventually { app.spoken.last?.text == "14 agents, Agent1" })
                field.insertText("gent2", replacementRange: NSRange(location: 2, length: 0))
                #expect(await eventually { app.spoken.last?.text == "1 agent, Agent2" })
            } else {
                // Removing an earlier participant shifts the selected agent's index.
                app.model.agentDirectory[app.agents[0].id] = nil
                #expect(await eventually { app.spoken.last?.text == "13 agents, Agent14" })
            }
            let agent = app.agents[filter ? 1 : 13]
            try await checkMarks(in: view, selected: agent.name, other: nil)
            #expect(view.window.firstResponder === field)
            field.doCommand(by: filter ? #selector(NSResponder.insertTab(_:)) : #selector(NSResponder.insertNewline(_:)))
            await view.settle()
            #expect(field.string == "@\(agent.name) ")
            #expect(view.window.firstResponder === field)
            #expect(try await app.model.roomDraft(room.id)?.mentions == [agent.id])
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test(arguments: [false, true], [false, true])
    func navigationAndRecoveryDetailsRead(dark: Bool, increased: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        do {
            let room = try await app.room("Review")
            try await app.approval("waiting", in: room)
            let sidebar = HostedView(RootView(), model: app.model, size: Layout.minWindow, dark: dark, increasedContrast: increased)
            defer { sidebar.close() }
            let rows = await sidebar.elements()
            let pixels = Pixels(try #require(sidebar.bitmap.cgImage))
            for title in ["Rooms", "Workspace", "Settings", "Status: " + app.model.statusLine.text] {
                let row = try #require(rows.last {
                    ($0.label == title || $0.value == title) && sidebar.frame(of: $0).midX < Layout.sidebar.ideal
                }, "Missing \(title)")
                let ratio = try #require(InkTests.wordRatio(of: row, in: sidebar, pixels))
                #expect(ratio >= 4.5, "\(title), dark \(dark), increased \(increased): \(ratio)")
            }

            let empty = try await app.room("Start")
            app.model.selection = .room(empty.id)
            try #require(await eventually { app.model.currentRoom?.id == empty.id && app.model.messages.isEmpty })
            let heading = try #require(await sidebar.elements().first {
                ($0.label + $0.value).contains("Start the conversation")
            })
            let rendered = Pixels(try #require(sidebar.bitmap.cgImage))
            let headingRatio = try #require(InkTests.wordRatio(of: heading, in: sidebar, rendered))
            #expect(headingRatio >= 4.5, "Empty room heading, dark \(dark), increased \(increased): \(headingRatio)")

            let paths = AppPaths(root: app.root.appendingPathComponent(String(repeating: "long-folder-", count: 7)))
            let failure = StartupFailure(CocoaError(.fileWriteOutOfSpace), paths: paths, libraryClosed: true)
            let recovery = HostedView(StartupFailureView(failure), model: app.model, size: CGSize(width: 480, height: 360),
                                      dark: dark, increasedContrast: increased)
            defer { recovery.close() }
            let folder = try #require(await recovery.elements().last { $0.label == paths.root.path || $0.value == paths.root.path })
            let image = Pixels(try #require(recovery.bitmap.cgImage))
            let ratio = try #require(InkTests.wordRatio(of: folder, in: recovery, image))
            #expect(ratio >= 4.5, "Recovery folder, dark \(dark), increased \(increased): \(ratio)")
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    @Test func linkFeedbackKeepsPolicyDecisionsAndOmitsDestinations() throws {
        let root = try appTestScratch.get()
        let missing = root.appendingPathComponent("private-name-\(UUID()).pdf")
        let unsupported = root.appendingPathComponent("private-name-\(UUID()).xyz")
        for url in [missing, unsupported] {
            guard case .refuse(let reason) = LinkPolicy.decide(url, dataRoot: root) else {
                Issue.record("Expected a refused file")
                continue
            }
            let feedback = try #require(MarkdownView.refusal(for: url, dataRoot: root))
            #expect(reason == (url == missing ? "That file isn't there any more." : "ShadowCode doesn't open this kind of file from a message."))
            #expect(feedback.hasPrefix(reason) && feedback.contains("Ask for a new copy"))
            #expect(!feedback.contains("private-name") && !feedback.contains(root.path))
        }
        let allowed = try #require(URL(string: "https://example.invalid/guide"))
        #expect(MarkdownView.refusal(for: allowed, dataRoot: root) == nil)
    }

    @Test(arguments: [true, false])
    func aRefusalIsReadableAndSpokenOncePerActivation(assistive: Bool) async throws {
        let app = try await InterfaceFixture(agents: [])
        do {
            let url = try #require(URL(string: "fixture://private-name/guide"))
            let notice = try #require(MarkdownView.refusal(for: url, dataRoot: nil))
            #expect(!notice.contains("private-name") && notice.contains("HTTPS"))
            let reply = MarkdownView(text: "[Read the guide](\(url.absoluteString))")
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding()
            let view = HostedView(reply, model: app.model, size: CGSize(width: 440, height: 160))
            defer { view.close() }
            for count in 1...2 {
                let link = try #require(await view.elements().first {
                    $0.role == NSAccessibility.Role.link.rawValue && $0.label == "Read the guide"
                })
                if assistive {
                    #expect(await view.press(link.label))
                } else {
                    let frame = view.frame(of: link)
                    view.click(CGPoint(x: frame.midX, y: frame.midY))
                }
                let focused = view.window.firstResponder
                let rows = await view.elements().filter { $0.label == notice || $0.value == notice }
                #expect(rows.count == 1)
                #expect(view.window.firstResponder === focused)
                #expect(app.spoken.map(\.text) == Array(repeating: notice, count: count))
            }
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }
}
