import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// SC-035: words are at least 4.5:1 on what is really behind them.
@MainActor @Suite(.serialized) struct InkTests {
    static let inks: [(String, Color)] = [("warning", .warningInk), ("success", .successInk), ("danger", .dangerInk), ("hint", .hintInk), ("accent", .accentInk)]

    /// Draws `view` and returns the colours at the given points.
    func draw(_ view: some View, size: CGSize, dark: Bool, at points: [(Int, Int)]) throws -> [[UInt8]] {
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height)
            .environment(\.colorScheme, dark ? .dark : .light))
        let pixels = Pixels(try #require(renderer.cgImage))
        return points.map { pixels[$0.0, $0.1] }
    }

    @Test(arguments: [false, true]) func inksReadOnEverySurface(dark: Bool) throws {
        let kit: [Int] = dark ? [0x191B20, 0x22242A, 0x292C33, 0x323232] : [0xFFFFFF, 0xF4F5F7, 0xF3F5F8, 0xECECEC]
        let surfaces = kit.map { Color(.sRGB, red: Double($0 >> 16) / 255, green: Double($0 >> 8 & 0xFF) / 255, blue: Double($0 & 0xFF) / 255) }
            + [Color(nsColor: .windowBackgroundColor), Color(nsColor: .textBackgroundColor), Color(nsColor: .controlBackgroundColor)]
        for (name, ink) in Self.inks {
            for (index, surface) in surfaces.enumerated() {
                let pixels = try draw(HStack(spacing: 0) { ink; surface }, size: CGSize(width: 40, height: 20), dark: dark,
                                      at: [(10, 10), (30, 10)])
                let ratio = contrast(pixels[0], pixels[1])
                #expect(ratio >= 4.5, "\(name) on surface \(index), dark \(dark): \(ratio)")
            }
        }
    }

    /// Mission Control's badges as drawn: the word's strongest pixel against the page.
    @Test(arguments: [false, true]) func missionControlPhasesRead(dark: Bool) throws {
        for phase in T3ThreadPhase.allCases {
            for (name, surface) in [("window", Color(nsColor: .windowBackgroundColor)), ("text", Color(nsColor: .textBackgroundColor))] {
                let view = PhaseBadge(phase: phase).font(.system(size: 60, weight: .black)).fixedSize().frame(width: 500, height: 100).background(surface)
                let renderer = ImageRenderer(content: view.environment(\.colorScheme, dark ? .dark : .light))
                let pixels = Pixels(try #require(renderer.cgImage))
                let page = pixels[2, 2]
                // Only words need 4.5:1, so the symbol at the start is left out.
                let drawn = (0..<500).filter { x in (0..<100).contains { pixels[x, $0] != page } }
                let end = try #require(drawn.last), start = end - (end - drawn[0]) * 2 / 5
                let word = (start...end).flatMap { x in (0..<100).map { contrast(pixels[x, $0], page) } }.max() ?? 0
                #expect(word >= 4.5, "\(phase) on \(name), dark \(dark): \(word)")
            }
        }
    }

    /// The badge as the app draws it. A row of full blocks shows the text colour without smoothing.
    @Test(arguments: [false, true]) func badgeTextReadsOnItsOwnWash(dark: Bool) throws {
        for (name, ink) in Self.inks.prefix(3) {
            for surface in [Color(nsColor: .windowBackgroundColor), Color(nsColor: .textBackgroundColor)] {
                let view = Badge(text: "██████", tint: ink).scaleEffect(4).frame(width: 400, height: 100).background(surface)
                let renderer = ImageRenderer(content: view.environment(\.colorScheme, dark ? .dark : .light))
                let pixels = Pixels(try #require(renderer.cgImage))
                let middle = pixels[200, 50]
                // The wash above the text, inside the capsule.
                let row = try #require((0..<50).first { pixels[200, $0] != pixels[2, 2] })
                let wash = pixels[200, row + 3]
                let ratio = contrast(middle, wash)
                #expect(ratio >= 4.5 && ratio < 12, "\(name) badge, dark \(dark): \(ratio)")
            }
        }
    }

    // MARK: The control style customers get
    //
    // macOS colours the window, and every translucent fill drawn on it, from the design version
    // stamped in the running program. With the app's stamp (scripts/stamp.sh) the window is grey,
    // #ECECEC and #323232 dark, where Swift's own test runner draws #FFFFFF and #1E1E1E. The
    // greys named in the next two tests were measured in a runner stamped like the app
    // (scripts/shipped-style-tests.sh), so a faint ink also fails the ordinary run. The tests
    // after them measure what this program really draws, whatever its stamp.

    static func colour(_ hex: Int) -> Color {
        Color(.sRGB, red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    /// A badge's word against the wash inside its capsule, drawn over `surface`.
    func badgeRatio(_ tint: Color, over surface: Color, dark: Bool) throws -> Double {
        let view = Badge(text: "██████", tint: tint).scaleEffect(4).frame(width: 400, height: 100).background(surface)
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, dark ? .dark : .light))
        let pixels = Pixels(try #require(renderer.cgImage))
        let row = try #require((0..<50).first { pixels[200, $0] != pixels[2, 2] })
        return contrast(pixels[200, 50], pixels[200, row + 3])
    }

    /// Every colour a setup card asks a badge for, the neutral one too: on the card's fill, where
    /// the app draws it, and on the grey window, where nothing behind the wash helps.
    @Test(arguments: [false, true]) func badgeWordsReadOnACardAndOnTheGreyWindow(dark: Bool) throws {
        let surfaces = dark ? [("a card", 0x1E1E1E), ("the grey window", 0x323232)] : [("a card", 0xFFFFFF), ("the grey window", 0xECECEC)]
        for (name, tint) in Array(Self.inks.prefix(3)) + [("neutral", Color.secondary)] {
            for (place, hex) in surfaces {
                let ratio = try badgeRatio(tint, over: Self.colour(hex), dark: dark)
                #expect(ratio >= 4.5 && ratio < 12, "\(name) badge on \(place), dark \(dark): \(ratio)")
            }
        }
    }

    /// The fills the app draws under status words, as the grey window colours them: the box of
    /// an agent or a model (quaternary at 40%), a group box, and the composer's attachment chip
    /// (quaternary on the white content). The accent ink is left out: the app only draws it on
    /// the page itself (Mission Control's "Working").
    @Test(arguments: [false, true]) func inksReadOnTheRaisedFillsOfTheGreyWindow(dark: Bool) throws {
        let fills = dark ? [("a box", 0x3B3B3B), ("a group box", 0x363636), ("an attachment chip", 0x393939)]
            : [("a box", 0xE4E4E4), ("a group box", 0xE8E8E8), ("an attachment chip", 0xE9E9E9)]
        for (name, ink) in Self.inks where name != "accent" {
            for (place, hex) in fills {
                let pixels = try draw(HStack(spacing: 0) { ink; Self.colour(hex) }, size: CGSize(width: 40, height: 20), dark: dark,
                                      at: [(10, 10), (30, 10)])
                let ratio = contrast(pixels[0], pixels[1])
                #expect(ratio >= 4.5, "\(name) on \(place), dark \(dark): \(ratio)")
            }
        }
    }

    /// Increase Contrast strengthens those fills, a box most: links and status words need their own values there.
    @Test(arguments: [false, true]) func inksReadOnTheStrongerFillsOfIncreaseContrast(dark: Bool) async throws {
        let app = try await InterfaceFixture(agents: [])
        let fills = dark ? [("a box", 0x4F4F4F), ("a group box", 0x3A3A3A)] : [("a box", 0xCFCFCF), ("a group box", 0xE6E6E6)]
        let inks = Self.inks.filter { $0.0 != "accent" } + [("link", Color.linkInk)], swatch = 30
        // In a window: a picture made without one does not get the stronger colours.
        let view = HostedView(HStack(spacing: 0) {
            ForEach(Array((inks.map(\.1) + fills.map { Self.colour($0.1) }).enumerated()), id: \.offset) { _, colour in colour.frame(width: CGFloat(swatch)) }
        }, model: app.model, size: CGSize(width: swatch * (inks.count + fills.count), height: 40), dark: dark, increasedContrast: true)
        await view.settle(0.5)
        let pixels = Pixels(try #require(view.bitmap.cgImage)), scale = pixels.height / 40
        func drawn(_ index: Int) -> [UInt8] { pixels[(index * swatch + swatch / 2) * scale, 20 * scale] }
        for (column, ink) in inks.enumerated() {
            for (row, fill) in fills.enumerated() {
                let ratio = contrast(drawn(column), drawn(inks.count + row))
                #expect(ratio >= 4.5, "\(ink.0) on \(fill.0) with Increase Contrast, dark \(dark): \(ratio)")
            }
        }
        view.close()
        await app.close()
    }

    /// The same fills as this program draws them in a window, with the window itself: every ink
    /// on the window, and the status and hint inks on each fill.
    @Test(arguments: [false, true], [false, true]) func inksReadOnTheFillsThisProgramDraws(dark: Bool, increasedContrast: Bool) async throws {
        let app = try await InterfaceFixture(agents: [])
        let window = Color(nsColor: .windowBackgroundColor)
        let fills: [(String, AnyView)] = [
            ("the window", AnyView(window)),
            ("a box", AnyView(window.overlay(Rectangle().fill(.quaternary.opacity(0.4))))),
            ("a group box", AnyView(GroupBox { Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity) }.background(window))),
            ("an attachment chip", AnyView(Rectangle().fill(.background).overlay(Rectangle().fill(.quaternary.opacity(increasedContrast ? 0.4 : 1))))),
        ]
        let (swatch, height) = (30, 40)
        let rows = VStack(spacing: 0) {
            ForEach(Array(fills.enumerated()), id: \.offset) { _, fill in
                HStack(spacing: 0) {
                    ForEach(Array(Self.inks.enumerated()), id: \.offset) { _, ink in ink.1.frame(width: CGFloat(swatch)) }
                    fill.1
                }
                .frame(height: CGFloat(height))
            }
        }
        let size = CGSize(width: 300, height: height * fills.count)
        let view = HostedView(rows, model: app.model, size: size, dark: dark, increasedContrast: increasedContrast)
        await view.settle(0.8)
        let pixels = Pixels(try #require(view.bitmap.cgImage))
        let scale = pixels.width / Int(size.width)
        for (row, fill) in fills.enumerated() {
            let y = (row * height + height / 2) * scale
            let behind = pixels[(swatch * Self.inks.count + 75) * scale, y]
            for (column, ink) in Self.inks.enumerated() where row == 0 || ink.0 != "accent" {
                let ratio = contrast(pixels[(column * swatch + swatch / 2) * scale, y], behind)
                #expect(ratio >= 4.5, "\(ink.0) on \(fill.0), dark \(dark), Increase Contrast \(increasedContrast): \(ratio)")
            }
        }
        view.close()
        await app.close()
    }

    /// Code in a reply. Each colour the highlighter gives a word, on the code block's fill
    /// (quaternary at 60%): on the page of a room, and on the grey window that Quick Chat is.
    @Test(arguments: [false, true], [false, true]) func codeWordsReadOnTheirBlock(dark: Bool, increasedContrast: Bool) async throws {
        let code = SyntaxHighlighter.highlight("let count = 42 // how many\nprint(\"text\")", language: "swift")
        let colours = code.runs.compactMap { run in run.foregroundColor.map { (String(code[run.range].characters), $0) } }
        try #require(colours.map(\.0) == ["let", "42", "// how many", "\"text\""])

        let app = try await InterfaceFixture(agents: [])
        let swatch = 40
        let view = HostedView(VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) { ForEach(Array(colours.enumerated()), id: \.offset) { _, colour in Rectangle().fill(colour.1).frame(width: CGFloat(swatch), height: 40) } }
            HStack(spacing: 0) { Color(nsColor: .windowBackgroundColor); Rectangle().fill(.background) }
                .overlay { HStack(spacing: 0) { ForEach(0..<2) { _ in CodeBlockView(language: "swift", code: "x").padding(10).frame(width: 150) } } }
        }, model: app.model, size: CGSize(width: 300, height: 140), dark: dark, increasedContrast: increasedContrast)
        await view.settle(0.8)
        let pixels = Pixels(try #require(view.bitmap.cgImage))
        let scale = pixels.width / 300
        // In the block's left margin, below its rounded corner.
        let drawn = [("the window", 14), ("the page", 164)].map { ($0.0, pixels[$0.1 * scale, 90 * scale]) }
        #expect(drawn[0].1 != pixels[4 * scale, 90 * scale] && drawn[1].1 != pixels[154 * scale, 90 * scale], "no block was drawn")
        let grey: [UInt8] = dark ? [0x40, 0x40, 0x40] : [0xE0, 0xE0, 0xE0]
        for (index, colour) in colours.enumerated() {
            let word = pixels[(index * swatch + swatch / 2) * scale, 20 * scale]
            for (place, fill) in drawn + [("the grey window", grey)] + (dark ? [] : [("the window on macOS 15", [222, 222, 222])]) {
                let ratio = contrast(word, fill)
                #expect(ratio >= 4.5, "\(colour.0) in a code block on \(place) \(fill), dark \(dark): \(ratio)")
            }
        }
        view.close()
        await app.close()
    }

    /// The message Find stands on has an accent wash behind it. On the grey window: the inks a
    /// message row uses ("Interrupted", a tool call's kind) on the wash, and code words on a
    /// block that lies on the wash.
    @Test(arguments: [false, true]) func wordsReadOnTheMessageFindStandsOn(dark: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Found")
        let agent = app.agents[0]
        let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: agent.id, correlationID: "c-found", objective: "Explain", state: .cancelled)
        try await app.coordinator.store.createTask(task, message: nil)
        let reply = Message(workspaceID: room.workspaceID, roomID: room.id, sender: .agent(agent.id), recipient: .user, correlationID: task.correlationID,
                            createdAt: .now, body: "```swift\nx\n```", taskID: task.id, complete: true)
        await app.model.reloadAll()
        let window = Self.colour(dark ? 0x323232 : 0xECECEC)
        let view = HostedView(MessageRow(message: reply, liveBody: nil, highlighted: true).padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(window), model: app.model, size: CGSize(width: 500, height: 240), dark: dark)
        await view.settle(0.8)
        #expect(await view.elements().contains { $0.value == "Stopped reply" }, "the row marks a stopped reply")
        let pixels = Pixels(try #require(view.bitmap.cgImage))
        let scale = pixels.width / 500
        // Inside the row's own margin, then down the code block's left margin.
        let page = pixels[4 * scale, 40 * scale], wash = pixels[23 * scale, 40 * scale]
        var column: [[UInt8]: Int] = [:]
        for y in (54 * scale)..<(200 * scale) { column[pixels[70 * scale, y], default: 0] += 1 }
        let block = try #require(column.filter { $0.key != page && $0.key != wash }.max { $0.value < $1.value }, "no code block was found")
        try #require(wash != page && block.value > 20 * scale)

        let code = SyntaxHighlighter.highlight("let count = 42 // how many\nprint(\"text\")", language: "swift")
        let words = code.runs.compactMap { run in run.foregroundColor.map { (String(code[run.range].characters), $0) } }
        for (names, fill, place) in [([("warning", Color.warningInk), ("hint", .hintInk)], wash, "the wash"), (words, block.key, "a code block on the wash")] {
            for (name, ink) in names {
                let ratio = contrast(try draw(ink, size: CGSize(width: 20, height: 20), dark: dark, at: [(10, 10)])[0], fill)
                #expect(ratio >= 4.5, "\(name) on \(place) \(fill), dark \(dark): \(ratio)")
            }
        }
        view.close()
        await app.close()
    }

    /// A word as a window shows it: its strongest pixel against the commonest colour in its
    /// frame, which is the fill behind it.
    static func wordRatio(of element: HostedView.Element, in view: HostedView, _ pixels: Pixels) -> Double? {
        let frame = view.frame(of: element), bounds = view.hosting.bounds
        let scale = CGFloat(pixels.width) / bounds.width
        let (x0, x1) = (Int((frame.minX * scale).rounded(.up)), Int((frame.maxX * scale).rounded(.down)))
        let (y0, y1) = (Int(((bounds.height - frame.maxY) * scale).rounded(.up)), Int(((bounds.height - frame.minY) * scale).rounded(.down)))
        guard x0 >= 0, y0 >= 0, x1 <= pixels.width, y1 <= pixels.height, x1 > x0, y1 > y0 else { return nil }
        var counts: [[UInt8]: Int] = [:]
        for y in y0..<y1 { for x in x0..<x1 { counts[pixels[x, y], default: 0] += 1 } }
        guard let fill = counts.max(by: { $0.value < $1.value })?.key else { return nil }
        return counts.keys.map { contrast($0, fill) }.max()
    }

    // MARK: Conflict resolution

    @Test(arguments: [false, true], [false, true])
    func conflictOutcomeAndAuthorsReadInTheInspector(dark: Bool, increased: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada", "Bo"])
        do {
            let room = try await app.room("Edits")
            app.model.selection = .room(room.id)
            await app.model.loadRoom(room.id)
            let result = ResolvedEditConflict(conflictID: "edit", roomID: room.id, path: "/x/notes.md",
                                              firstAgentName: "Ada", secondAgentName: "Bo", choice: .keepFirst,
                                              beforeResolutionText: "Old", afterResolutionText: "New")
            app.model.lastConflictResolution = result
            let view = HostedView(InspectorView().background(Color(nsColor: .windowBackgroundColor)),
                                  model: app.model, size: CGSize(width: 292, height: 560),
                                  dark: dark, increasedContrast: increased)
            defer { view.close() }
            await view.settle()
            let elements = await view.elements()
            let pixels = Pixels(try #require(view.bitmap.cgImage))
            for name in [result.outcome, result.contributors, "Resolved overlap", "Tasks", "Changed files", "Permissions"] {
                let element = try #require(elements.last { $0.label == name || $0.value == name }, "Inspector text for \(name)")
                let ratio = try #require(Self.ratio(at: element, in: view, pixels) { _ in true })
                print("Conflict contrast \(name), dark \(dark), increased \(increased): \(ratio)")
                #expect(ratio >= 4.5, "\(name) in inspector, dark \(dark), increased \(increased): \(ratio)")
            }
        } catch {
            await app.close()
            throw error
        }
        await app.close()
    }

    // MARK: Links

    /// The strongest pixel that `isInk` accepts, against the commonest colour in the strip the
    /// element stands in. `whole` widens the strip to the full width of the view.
    static func ratio(at element: HostedView.Element, in view: HostedView, _ pixels: Pixels, whole: Bool = false, _ isInk: ([UInt8]) -> Bool) -> Double? {
        let bounds = view.hosting.bounds, scale = CGFloat(pixels.width) / bounds.width
        var frame = view.frame(of: element)
        if whole { (frame.origin.x, frame.size.width) = (bounds.minX, bounds.width) }
        frame = frame.intersection(bounds)
        guard !frame.isEmpty else { return nil }
        var counts: [[UInt8]: Int] = [:]
        for y in Int((bounds.height - frame.maxY) * scale)..<Int((bounds.height - frame.minY) * scale) {
            for x in Int(frame.minX * scale)..<Int(frame.maxX * scale) { counts[pixels[x, y], default: 0] += 1 }
        }
        guard let fill = counts.max(by: { $0.value < $1.value })?.key else { return nil }
        return counts.keys.filter(isInk).map { contrast($0, fill) }.max()
    }
    static func isBlue(_ c: [UInt8]) -> Bool { Int(c[2]) - Int(c[0]) > 50 }

    /// Links are words too: in a reply (each kind of block), on the message Find stands on, on a
    /// model's box and as a button in the inspector.
    @Test(arguments: [false, true]) func linksReadWhereTheAppDrawsThem(dark: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Links")
        func check(_ place: String, _ view: some View, size: CGSize, _ names: [String]) async throws {
            let hosted = HostedView(view, model: app.model, size: size, dark: dark)
            #expect(await eventually { await hosted.elements().contains { ($0.label + $0.value).contains(names[0]) } })
            let elements = await hosted.elements(), pixels = Pixels(try #require(hosted.bitmap.cgImage))
            for name in names {
                // The innermost element: a row can hold the same words.
                let element = try #require(elements.last { ($0.label + $0.value).contains(name) }, "\(place) has no \(name)")
                let ratio = try #require(Self.ratio(at: element, in: hosted, pixels, Self.isBlue), "\(name) \(place) is not drawn as a link")
                #expect(ratio >= 4.5, "\"\(name)\" \(place), dark \(dark): \(ratio)")
            }
            hosted.close()
        }
        let link = "](https://example.invalid)"
        let body = "[Plain words\(link)\n\n# [Heading words\(link)\n\n- [Bullet words\(link)\n\n1. [Numbered words\(link)\n\n> [Quoted words\(link)"
        let message = Message(workspaceID: room.workspaceID, roomID: room.id, sender: .user, recipient: .user, correlationID: "c", createdAt: .now, body: body, taskID: nil, complete: true)
        for found in [false, true] {
            try await check(found ? "on the message Find stands on" : "in a message", MessageRow(message: message, liveBody: nil, highlighted: found).padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading), size: CGSize(width: 500, height: 260),
                            ["Plain words", "Heading words", "Bullet words", "Numbered words", "Quoted words"])
        }
        try await check("in a memory", Text(inlineMarkdown("[Memory words\(link)")).padding(20), size: CGSize(width: 300, height: 80), ["Memory words"])
        let entry = try #require(ModelCatalog.all.first { $0.downloadable })
        try await check("on a model's box", CatalogRow(entry: entry, installed: nil) {}.padding(24), size: CGSize(width: 760, height: 400), [entry.license, try #require(entry.pageURL.host())])
        try await app.approval("edit", in: room, title: "Edit notes.md")
        app.model.selection = .room(room.id)
        #expect(await eventually { app.model.messages.isEmpty && app.model.currentRoom?.id == room.id })
        try await check("in the inspector", InspectorView(), size: CGSize(width: 300, height: 700), ["Edit notes.md"])
        await app.close()
    }

    // MARK: Symbols

    /// A symbol with no word for its meaning beside it is at least 3:1: a thread's phase in
    /// Mission Control's list, and the tick or cross of a step in the two connection checks.
    @Test(arguments: [false, true]) func symbolsThatStandAloneAreSeen(dark: Bool) async throws {
        let app = try await InterfaceFixture(agents: [])
        let alone = T3ThreadPhase.allCases.map { ("\($0) in the thread list", AnyView(PhaseBadge(phase: $0, compact: true))) }
            + [("a waiting room's hand", AnyView(WaitingHand(count: 1)))]
        for (name, mark) in alone {
            let view = HostedView(List { HStack { mark.font(.body); Spacer() } }.listStyle(.inset), model: app.model, size: CGSize(width: 260, height: 80), dark: dark)
            await view.settle(0.5)
            let pixels = Pixels(try #require(view.bitmap.cgImage)), page = pixels[pixels.width / 2, pixels.height / 2]
            var symbol = 1.0
            for y in 0..<pixels.height { for x in 0..<pixels.width / 2 { symbol = max(symbol, contrast(pixels[x, y], page)) } }
            #expect(symbol >= 3, "\(name), dark \(dark): \(symbol)")
            view.close()
            // The chosen thread while the list has the keyboard: the row takes the selection colour.
            let chosen = HostedView(List(selection: .constant(Optional(1))) { HStack { mark.font(.body); Spacer() }.tag(1) }.listStyle(.inset),
                                    model: app.model, size: CGSize(width: 260, height: 80), dark: dark)
            for _ in 0..<2 {
                await chosen.settle(0.4)
                for row in chosen.views(NSTableRowView.self) { row.isEmphasized = true }
            }
            let drawn = Pixels(try #require(chosen.bitmap.cgImage)), scale = drawn.width / 260
            var counts: [[UInt8]: Int] = [:]
            for y in (13 * scale)..<(27 * scale) { for x in (18 * scale)..<(36 * scale) { counts[drawn[x, y], default: 0] += 1 } }
            let selection = try #require(counts.max { $0.value < $1.value }?.key)
            try #require(selection != page, "no selection was drawn")
            let onSelection = counts.keys.map { contrast($0, selection) }.max() ?? 0
            #expect(onSelection >= 3, "\(name), on the chosen row, dark \(dark): \(onSelection)")
            chosen.close()
        }
        func check(_ place: String, _ view: some View, _ steps: [(String, ([UInt8]) -> Bool)]) async throws {
            let hosted = HostedView(view, model: app.model, size: CGSize(width: 560, height: 420), dark: dark)
            let elements = await hosted.elements(), pixels = Pixels(try #require(hosted.bitmap.cgImage))
            for (name, isInk) in steps {
                let element = try #require(elements.first { ($0.label + $0.value).contains(name) }, "\(place) has no \(name)")
                let symbol = try #require(Self.ratio(at: element, in: hosted, pixels, whole: true, isInk), "no symbol beside \(name) \(place)")
                #expect(symbol >= 3, "\(name) \(place), dark \(dark): \(symbol)")
            }
            hosted.close()
        }
        let steps: [(String, ([UInt8]) -> Bool)] = [("Reach it", { Int($0[1]) - Int($0[0]) > 60 }), ("Sign in", { Int($0[0]) - Int($0[1]) > 60 })]
        let result = HealthCheck(outcome: .failed, summary: "No", steps: [.init(name: "Reach it", passed: true, detail: "Here"), .init(name: "Sign in", passed: false, detail: "Refused")], reply: nil, duration: .zero)
        try await check("in an agent's check", CheckResultView(check: result).padding(20), steps)
        app.model.bridge.step = .result(BridgeCheck(steps: [.init(name: "Reach it", detail: "Here", passed: true), .init(name: "Sign in", detail: "Refused", passed: false)], projects: []))
        try await check("in T3 Code's check", ConnectT3Sheet(), steps)
        await app.close()
    }

    // MARK: Explanations

    /// Caption-size text that explains or instructs, on the pages that draw it. The system's
    /// secondary grey is about 3.8:1 there in light mode.
    @Test(arguments: [false, true]) func smallExplanationsReadWhereTheAppDrawsThem(dark: Bool) async throws {
        let (model, project) = try await OnboardingTests().makeModel([.hermes: OnboardingTests.ScriptedAdapter(kind: .hermes, localModel: true)])
        model.modelLimits = ModelLimits(physicalBytes: 24 << 30)
        let setup = try #require(model.onboarding)
        await setup.locate()
        setup.selection = ["hermes"]
        func check(_ place: String, _ view: some View, height: CGFloat = 900, _ texts: [String]) async throws {
            let hosted = HostedView(view, model: model, size: CGSize(width: 760, height: height), dark: dark)
            #expect(await eventually(.seconds(5)) { await hosted.elements().contains { ($0.label + $0.value).contains(texts[0]) } }, "\(place) has no “\(texts[0])”")
            let elements = await hosted.elements(), pixels = Pixels(try #require(hosted.bitmap.cgImage))
            for text in texts {
                let element = try #require(elements.last { ($0.label + $0.value).contains(text) }, "\(place) has no “\(text)”")
                let ratio = try #require(Self.wordRatio(of: element, in: hosted, pixels), "“\(text)” is outside the picture of \(place)")
                #expect(ratio >= 4.5, "“\(text)” in \(place), dark \(dark): \(ratio)")
            }
            hosted.close()
        }
        while setup.step != .model { setup.next() }
        try await check("setup, Local Model", OnboardingView(onboarding: setup), ["ShadowCode checks its SHA-256"])
        try await check("setup, First Room", FirstRoomStep(onboarding: setup), ["nothing is sent until you press Send"])
        try await check("Settings, General", GeneralSettings(), [model.menuBarEnabled ? "Agents keep working after" : "Closing the window", "Opens Quick Chat from any app"])
        try await check("Settings, Local Models", LocalModelSettings(), ["Local models may use up to", "Unloading returns"])
        try await check("Settings, Agents", AgentSettings(), ["A task that reaches a limit"])
        try await check("Settings, Permissions", PermissionSettings(), ["The agent is told no", "This is the default for all agents", "Leave this off unless you need it"])
        try await check("Settings, Privacy", PrivacySettings(), height: 1400, ["You see the whole file", "To report a problem"])
        try await check("Grok Bot setup", GrokBotSetupView(setup: GrokBotSetupModel(app: model)), ["never shown again", "Results arrive in"])
        try await check("Connect T3 Code", ConnectT3Sheet(), ["copy the MCP URL"])
        var ada = AgentRecord(kind: .hermes, name: "Ada", executablePath: "/nonexistent", modelID: nil, state: .connected, lastCheckAt: nil, lastCheckSummary: "")
        ada.autonomy = .supervised
        try await check("a profile", AgentProfileSheet(agent: ada), height: 1800, ["Given to the agent when", "The most this agent may send"])
        try await check("Add Agent", AgentPermissionChoices(kind: .hermes, autonomy: .constant(.supervised), allowCommands: .constant(true)).padding(24), ["Off: it reads and searches"])
        model.openProject(project)
        #expect(await eventually { model.currentRoom != nil })
        let room = try #require(model.currentRoom)
        try await check("the inspector", PermissionsSection(room: room).padding(12), height: 300, [AgentKind.hermes.commandRule])
        try await check("the room editor", RoomEditorSheet(request: .edit(room)), height: 1200, ["Agents get the purpose and instructions"])
        await model.shutdown()
    }

    /// A11Y-R3-2: instructions, notes and next steps at the size of the text around them.
    @Test(arguments: [false, true]) func largerInstructionsAndNextStepsRead(dark: Bool) async throws {
        let (model, _) = try await OnboardingTests().makeModel([.hermes: OnboardingTests.ScriptedAdapter(kind: .hermes, localModel: true),
                                                                .opencode: OnboardingTests.ScriptedAdapter(kind: .opencode, ready: false)])
        model.modelLimits = ModelLimits(physicalBytes: 24 << 30)
        let setup = try #require(model.onboarding)
        await setup.locate()
        setup.selection = ["hermes", "opencode"]
        func check(_ place: String, _ view: some View, width: CGFloat = 760, height: CGFloat = 900, _ texts: [String]) async throws {
            let hosted = HostedView(view, model: model, size: CGSize(width: width, height: height), dark: dark)
            #expect(await eventually(.seconds(5)) { await hosted.elements().contains { ($0.label + $0.value).contains(texts[0]) } }, "\(place) has no “\(texts[0])”")
            let elements = await hosted.elements(), pixels = Pixels(try #require(hosted.bitmap.cgImage))
            for text in texts {
                let element = try #require(elements.last { ($0.label + $0.value).contains(text) }, "\(place) has no “\(text)”")
                let ratio = try #require(Self.wordRatio(of: element, in: hosted, pixels), "“\(text)” is outside the picture of \(place)")
                #expect(ratio >= 4.5, "“\(text)” in \(place), dark \(dark): \(ratio)")
            }
            hosted.close()
        }
        try await check("setup, Welcome", OnboardingView(onboarding: setup), ["ShadowCode puts your agents in one room"])
        while setup.step != .connect { setup.next() }
        let entry = try #require(AgentDirectory.entry("opencode"))
        await setup.connect(entry)
        try await check("setup, Connect", OnboardingView(onboarding: setup), ["Each agent is connected only after", setup.note(for: try #require(setup.states["opencode"]))])
        try await check("setup, First Room", FirstRoomStep(onboarding: setup), ["Agents work in a project folder you choose"])
        model.modelStatus = .failed(reason: "The model stopped.")
        try await check("Models", ModelsView(), height: 1400, ["Local models may use up to", "ShadowCode works only with", "Try again by sending a message", "Agents reach the model through"])
        model.bridge.step = .result(BridgeCheck(steps: [.init(name: "Read projects", detail: "Refused", passed: false)], projects: []))
        try await check("a failed T3 Code test", ConnectT3Sheet(), ["Nothing was saved. Fix the problem"])
        await model.shutdown()

        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Requests")
        app.model.selection = .room(room.id)
        #expect(await eventually { app.model.currentRoom?.id == room.id })
        let inspector = HostedView(InspectorView(), model: app.model, size: CGSize(width: 300, height: 900), dark: dark)
        let elements = await inspector.elements(), pixels = Pixels(try #require(inspector.bitmap.cgImage))
        for words in ["Files agents change with your approval"] {
            let element = try #require(elements.last { $0.value.contains(words) || $0.label.contains(words) }, "the inspector has no “\(words)”")
            let ratio = try #require(Self.wordRatio(of: element, in: inspector, pixels))
            #expect(ratio >= 4.5, "“\(words)” in the inspector, dark \(dark): \(ratio)")
        }
        inspector.close()
        await app.close()
    }

    /// "Missing" on the chip of an attached file that is gone, also with Increase Contrast.
    @Test(arguments: [false, true], [false, true]) func missingReadsOnAnAttachmentsChip(dark: Bool, increasedContrast: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let room = try await app.room("Files")
        app.model.stageDraft(Draft(roomID: room.id, body: "Look at this", attachments: [app.project.appendingPathComponent("gone.txt").path]))
        app.model.selection = .room(room.id)
        #expect(await eventually { app.model.currentRoom?.id == room.id })
        let view = HostedView(ComposerView(room: room).background(.background), model: app.model, size: CGSize(width: 600, height: 160), dark: dark, increasedContrast: increasedContrast)
        let name = "Remove attachment gone.txt"
        #expect(await eventually { await view.elements().contains { $0.label == name && $0.value == "Missing" } })
        let element = try #require(await view.elements().last { $0.label == name }), pixels = Pixels(try #require(view.bitmap.cgImage))
        let ratio = try #require(Self.ratio(at: element, in: view, pixels) { Int($0[0]) - Int($0[2]) > 50 }, "“Missing” was not drawn")
        #expect(ratio >= 4.5, "dark \(dark), Increase Contrast \(increasedContrast): \(ratio)")
        view.close()
        await app.close()
    }

    /// A11Y-R4-1: an empty page's explanation says what will appear there or what to do.
    @Test(arguments: [false, true]) func emptyPagesExplanationsRead(dark: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        for (view, words) in [(AnyView(InboxView()), "Requests to change files or run commands"),
                              (AnyView(MemoryView()), "Add a note, or choose Remember"),
                              (AnyView(ActivityView()), "Each message you send to an agent"),
                              (AnyView(NoLocalModelPage(limits: ModelLimits(physicalBytes: 8 << 30)) {}), "need a Mac with 16 GB"),
                              (AnyView(NoLocalModelPage(limits: ModelLimits(physicalBytes: 64 << 30)) {}), "Download a free model first")] {
            let hosted = HostedView(view, model: app.model, size: CGSize(width: 900, height: 700), dark: dark)
            #expect(await eventually(.seconds(5)) { await hosted.elements().contains { ($0.label + $0.value).contains(words) } }, "No “\(words)”")
            let elements = await hosted.elements(), pixels = Pixels(try #require(hosted.bitmap.cgImage))
            let element = try #require(elements.last { ($0.label + $0.value).contains(words) }, "No “\(words)”")
            let ratio = try #require(Self.wordRatio(of: element, in: hosted, pixels), "“\(words)” is outside the picture")
            #expect(ratio >= 4.5, "“\(words)”, dark \(dark): \(ratio)")
            hosted.close()
        }
        await app.close()
    }

    /// What a request is about, and the time left, decide whether it can still be answered, so they read as well
    /// as the note under Approve Once, which has the size of every other small explanation.
    @Test(arguments: [false, true]) func aRequestsTitleAndTimeLeftReadOnItsCard(dark: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let request = try await app.approval("a", in: try await app.room("One"), expiresAt: .now.addingTimeInterval(600))
        let view = HostedView(ApprovalCard(approval: request).padding(20), model: app.model, size: CGSize(width: 600, height: 300), dark: dark)
        let elements = await view.elements(), pixels = Pixels(try #require(view.bitmap.cgImage))
        for words in ["Run a", "Time left before it is denied automatically", "Approve Once allows this action only"] {
            let element = try #require(elements.last { ($0.label + $0.value).contains(words) }, "no “\(words)”")
            let ratio = try #require(Self.wordRatio(of: element, in: view, pixels))
            #expect(ratio >= 4.5, "“\(words)”, dark \(dark): \(ratio)")
        }
        view.close()
        await app.close()
    }

    // MARK: Displays and tokens

    /// The tests above read colours back through the display's profile, which can move a colour
    /// by a step. Code words keep 4.5:1 on their block through the widest profiles as well.
    @Test(arguments: [false, true]) func codeWordsKeepTheirContrastOnWideDisplays(dark: Bool) throws {
        let code = SyntaxHighlighter.highlight("let count = 42 // how many\nprint(\"text\")", language: "swift")
        let words = code.runs.compactMap { run in run.foregroundColor.map { (String(code[run.range].characters), $0) } }
        try #require(words.count == 4)
        let sRGB = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        func through(_ space: CGColorSpace, _ colour: [UInt8]) throws -> [UInt8] {
            let context = try #require(CGContext(data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 16, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.setFillColor(try #require(CGColor(colorSpace: sRGB, components: colour.map { CGFloat($0) / 255 } + [1])))
            context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
            return Pixels(try #require(context.makeImage()))[1, 1]
        }
        let block: [UInt8] = dark ? [0x40, 0x40, 0x40] : [0xE0, 0xE0, 0xE0]
        for name in [CGColorSpace.sRGB, CGColorSpace.displayP3, CGColorSpace.adobeRGB1998, CGColorSpace.itur_2020, CGColorSpace.rommrgb, CGColorSpace.acescgLinear] {
            let space = try #require(CGColorSpace(name: name))
            for (word, ink) in words {
                let colour = try draw(ink, size: CGSize(width: 20, height: 20), dark: dark, at: [(10, 10)])[0]
                let ratio = contrast(try through(space, colour), try through(space, block))
                #expect(ratio >= 4.5, "\(word) through \(name), dark \(dark): \(ratio)")
            }
        }
    }

    /// The token file names the app's own inks, so that copying a token does not bring back a faint word.
    @Test(arguments: [false, true]) func theTokenFileNamesTheAppsInks(dark: Bool) throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("docs/ui-kit/design-tokens.json")
        let all = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let tokens = try #require(all[dark ? "dark" : "light"] as? [String: String])
        for (name, ink) in [("muted", Color.hintInk), ("accent", .accentInk), ("danger", .dangerInk), ("warning", .warningInk), ("success", .successInk)] + Self.codeInks {
            let c = try draw(ink, size: CGSize(width: 20, height: 20), dark: dark, at: [(10, 10)])[0]
            #expect(tokens[name] == String(format: "#%02X%02X%02X", c[0], c[1], c[2]), "\(name), dark \(dark)")
        }
    }
    static let codeInks: [(String, Color)] = [("codeKeyword", InkColors.codeKeyword), ("codeString", InkColors.codeString), ("codeNumber", InkColors.codeNumber), ("codeComment", InkColors.codeComment), ("link", .linkInk)]

    /// The Models page's own boxes: the model's failure on its panel, and "runs well", "tight"
    /// and "too large" on a model's row, in the three status inks, and the row's links. With
    /// Increase Contrast the boxes are darker in light mode and lighter in dark mode.
    @Test(arguments: [false, true], [false, true]) func statusWordsReadOnTheModelsBoxes(dark: Bool, increasedContrast: Bool) async throws {
        let app = try await InterfaceFixture(agents: [])
        let reason = "The model stopped: not enough memory was free."
        app.model.modelStatus = .failed(reason: reason)
        let entry = try #require(ModelCatalog.all.first { $0.downloadable })
        let need = entry.estimatedMemoryBytes
        var seen: Set<String> = []
        // Memory limits under which the model runs well, is tight, and is too large.
        for budget in [need * 2, need * 10 / 9, need / 2] {
            var limits = ModelLimits()
            limits.budget = budget
            app.model.modelLimits = limits
            let view = HostedView(VStack(spacing: 16) { GatewayStatusPanel(); CatalogRow(entry: entry, installed: nil) {} }.padding(24),
                                  model: app.model, size: CGSize(width: 760, height: 560), dark: dark, increasedContrast: increasedContrast)
            await view.settle(0.8)
            let elements = await view.elements()
            let pixels = Pixels(try #require(view.bitmap.cgImage))
            for words in [reason, "Model problem", "Runs well on this Mac", "Tight on memory", "Too large for this Mac", "Over your memory limit"] {
                guard let element = elements.first(where: { $0.value == words || $0.label == words }) else { continue }
                let ratio = try #require(Self.wordRatio(of: element, in: view, pixels), "\(words) is outside the picture")
                #expect(ratio >= 4.5, "\"\(words)\" on its box, dark \(dark), Increase Contrast \(increasedContrast): \(ratio)")
                seen.insert(words)
            }
            for link in [entry.license, try #require(entry.pageURL.host())] {
                let element = try #require(elements.last { ($0.label + $0.value).contains(link) }, "no link \(link)")
                let ratio = try #require(Self.wordRatio(of: element, in: view, pixels))
                #expect(ratio >= 4.5, "the link \(link) on its box, dark \(dark), Increase Contrast \(increasedContrast): \(ratio)")
            }
            view.close()
        }
        #expect(seen.isSuperset(of: [reason, "Model problem", "Runs well on this Mac", "Tight on memory"]), "measured only \(seen.sorted())")
        #expect(seen.contains("Too large for this Mac") || seen.contains("Over your memory limit"), "measured only \(seen.sorted())")
        await app.close()
    }

    /// The setup page as the app draws it. For each agent's card, chosen or not: the badge's
    /// word against the wash inside its capsule, which lies on the card's own fill.
    @Test(arguments: [false, true]) func setupBadgesReadOnTheirCards(dark: Bool) async throws {
        let (model, _) = try await OnboardingTests().makeModel([.hermes: OnboardingTests.ScriptedAdapter(kind: .hermes, localModel: true),
                                                                .opencode: OnboardingTests.ScriptedAdapter(kind: .opencode)])
        let setup = try #require(model.onboarding)
        await setup.locate()
        if setup.step == .welcome { setup.next() }
        #expect(setup.step == .choose)
        let entries = AgentDirectory.subscriptions + AgentDirectory.openSource
        let view = HostedView(OnboardingView(onboarding: setup), model: model, size: CGSize(width: 760, height: 680), dark: dark)
        for chosen in [false, true] {
            setup.selection = chosen ? Set(entries.filter { setup.isSelectable($0) }.map(\.id)) : []
            await view.settle(0.8)
            let elements = await view.elements()
            let pixels = Pixels(try #require(view.bitmap.cgImage))
            let scale = CGFloat(pixels.width) / view.hosting.bounds.width
            var measured = 0
            for entry in entries {
                let card = try #require(elements.first { $0.role == "AXButton" && $0.label.hasPrefix(entry.name + ",") }, "no card for \(entry.name)")
                let frame = view.frame(of: card)
                // The badge is the last line of the card: right of the logo, under the name and the line below it.
                let (x0, x1) = (Int((frame.minX + 56) * scale), Int((frame.maxX - 8) * scale))
                let y1 = Int((view.hosting.bounds.height - frame.minY - 6) * scale), y0 = y1 - Int(24 * scale)
                try #require(x0 >= 0 && y0 >= 0 && x1 <= pixels.width && y1 <= pixels.height && x1 > x0, "the card for \(entry.name) is outside the picture")
                var counts: [[UInt8]: Int] = [:]
                for y in y0..<y1 { for x in x0..<x1 { counts[pixels[x, y], default: 0] += 1 } }
                // Most of the strip is the card's fill; the capsule's wash comes next.
                let ranked = counts.sorted { $0.value > $1.value }
                try #require(ranked.count > 2, "no badge was found on the card for \(entry.name)")
                let wash = ranked[1].key
                var (left, right, top, bottom) = (x1, x0, y1, y0)
                for y in y0..<y1 { for x in x0..<x1 where pixels[x, y] == wash { (left, right, top, bottom) = (min(left, x), max(right, x), min(top, y), max(bottom, y)) } }
                try #require(right - left >= Int(20 * scale) && bottom - top >= Int(8 * scale), "no badge was found on the card for \(entry.name)")
                var word = 1.0
                for y in top...bottom { for x in left...right { word = max(word, contrast(pixels[x, y], wash)) } }
                let text = AgentTile(entry: entry, onboarding: setup).badge.text
                #expect(word >= 4.5 && word < 12, "\"\(text)\" on the card for \(entry.name), chosen \(chosen), dark \(dark): \(word)")
                measured += 1
            }
            #expect(measured == entries.count)
        }
        view.close()
        await model.shutdown()
    }
}
