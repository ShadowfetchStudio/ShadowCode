import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
import ShadowCodeKit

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

    /// The same fills as this program draws them in a window, with the window itself: every ink
    /// on the window, and the status and hint inks on each fill.
    @Test(arguments: [false, true]) func inksReadOnTheFillsThisProgramDraws(dark: Bool) async throws {
        let app = try await InterfaceFixture(agents: [])
        let window = Color(nsColor: .windowBackgroundColor)
        let fills: [(String, AnyView)] = [
            ("the window", AnyView(window)),
            ("a box", AnyView(window.overlay(Rectangle().fill(.quaternary.opacity(0.4))))),
            ("a group box", AnyView(GroupBox { Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity) }.background(window))),
            ("an attachment chip", AnyView(Rectangle().fill(.background).overlay(Rectangle().fill(.quaternary)))),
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
        let view = HostedView(rows, model: app.model, size: size, dark: dark)
        await view.settle(0.8)
        let pixels = Pixels(try #require(view.bitmap.cgImage))
        let scale = pixels.width / Int(size.width)
        for (row, fill) in fills.enumerated() {
            let y = (row * height + height / 2) * scale
            let behind = pixels[(swatch * Self.inks.count + 75) * scale, y]
            for (column, ink) in Self.inks.enumerated() where row == 0 || ink.0 != "accent" {
                let ratio = contrast(pixels[(column * swatch + swatch / 2) * scale, y], behind)
                #expect(ratio >= 4.5, "\(ink.0) on \(fill.0), dark \(dark): \(ratio)")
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

    /// The Models page's own boxes: the model's failure on its panel, and "runs well", "tight"
    /// and "too large" on a model's row, in the three status inks.
    @Test(arguments: [false, true]) func statusWordsReadOnTheModelsBoxes(dark: Bool) async throws {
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
                                  model: app.model, size: CGSize(width: 760, height: 560), dark: dark)
            await view.settle(0.8)
            let elements = await view.elements()
            let pixels = Pixels(try #require(view.bitmap.cgImage))
            for words in [reason, "Model problem", "Runs well on this Mac", "Tight on memory", "Too large for this Mac", "Over your memory limit"] {
                guard let element = elements.first(where: { $0.value == words || $0.label == words }) else { continue }
                let ratio = try #require(Self.wordRatio(of: element, in: view, pixels), "\(words) is outside the picture")
                #expect(ratio >= 4.5, "\"\(words)\" on its box, dark \(dark): \(ratio)")
                seen.insert(words)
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
