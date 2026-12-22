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
}
