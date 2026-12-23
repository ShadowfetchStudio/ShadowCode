import AppKit
import ShadowCodeKit
import SwiftUI

/// The logo of a directory entry (onboarding and Settings › Agents). Open-source agents show
/// their project's own official logo, unmodified (sources, licences and brand terms in
/// THIRD_PARTY_NOTICES.md); only the tile around a logo that has none of its own comes from
/// the project's app icon definition or is a plain neutral backing. Entries without a usable
/// official logo (AutoGPT) show a neutral tile with their initials; Grok and Grok Bot keep
/// their original ShadowCode badges (no xAI marks are licensed).
public struct DirectoryLogo: View {
    let entry: DirectoryEntry
    let size: CGFloat

    public init(_ entry: DirectoryEntry, size: CGFloat = 40) { self.entry = entry; self.size = size }

    public var body: some View {
        Group {
            if let kind = entry.support.kind, AgentKind.allCases.contains(kind), entry.group == .subscription || OfficialAgentArt.hasOfficialArt(kind) {
                AgentAvatar(kind, size: size)
            } else {
                DirectoryTile(entry: entry, size: size)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(entry.name) logo")
    }
}

/// An entry's own logo, or its initials. `AgentAvatar` and `DirectoryLogo` both draw it, so it
/// must contain neither: macOS 15 follows view types that contain each other until the stack is
/// full, and the app crashes, whichever branch would be drawn.
struct DirectoryTile: View {
    let entry: DirectoryEntry
    let size: CGFloat
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            if let art = DirectoryArt.specs[entry.id], let image = DirectoryArt.image(art.file(dark: scheme == .dark)) {
                logo(image, art)
            } else {
                neutral
            }
        }
        .frame(width: size, height: size)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: size * 0.24, style: .continuous) }

    @ViewBuilder private func logo(_ image: NSImage, _ art: DirectoryArt.Spec) -> some View {
        let picture = Image(nsImage: image).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
        switch art.tile {
        case .own:
            picture.frame(width: size, height: size)
        case .fill:
            // A square logo that is its own tile: shown at full size in the avatar shape.
            picture.frame(width: size, height: size).clipShape(shape)
                .overlay(shape.strokeBorder(Color(nsColor: .separatorColor), lineWidth: max(0.5, size / 96)))
        case .backing(let light, let dark, let scale):
            ZStack {
                shape.fill(scheme == .dark ? dark : light)
                picture.frame(width: size * scale, height: size * scale)
            }
            .overlay(shape.strokeBorder(Color(nsColor: .separatorColor), lineWidth: max(0.5, size / 96)))
        }
    }

    private var neutral: some View {
        ZStack {
            shape.fill(Color(nsColor: .quaternaryLabelColor))
            Text(DirectoryArt.initials(entry.name))
                .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .minimumScaleFactor(0.5)
        }
        .overlay(shape.strokeBorder(Color(nsColor: .separatorColor), lineWidth: max(0.5, size / 96)))
    }
}

public enum DirectoryArt {
    public enum Tile: Sendable {
        /// The file is a complete icon with its own tile.
        case own
        /// A square, full-bleed logo: drawn at full size in the avatar shape.
        case fill
        /// A bare mark on a plain backing (light and dark), at a scale.
        case backing(light: Color, dark: Color, scale: CGFloat)
    }

    public struct Spec: Sendable {
        public var light: String
        public var dark: String
        public var tile: Tile
        public func file(dark isDark: Bool) -> String { isDark ? dark : light }
    }

    /// Files in Resources/AgentArt (see THIRD_PARTY_NOTICES.md for sources and checksums).
    public static let specs: [String: Spec] = [
        // OpenCode's brand kit: the dark logo on its light square, and the light logo on its dark square.
        "opencode": Spec(light: "opencode-logo-dark-square.svg", dark: "opencode-logo-light-square.svg", tile: .fill),
        // Pi's macOS icon (AppIcon.icon/icon.json): the logo on the system light or dark fill.
        "pi": Spec(light: "pi-logo.svg", dark: "pi-logo.svg", tile: .backing(light: .white, dark: .black, scale: 1)),
        // OpenHands' app icon (public/favicon.svg) carries its own tile.
        "openhands": Spec(light: "openhands-favicon.svg", dark: "openhands-favicon.svg", tile: .own),
        // Open Interpreter's site icon (a white circle with a black outline) on a neutral backing.
        "openinterpreter": Spec(light: "openinterpreter-icon.svg", dark: "openinterpreter-icon.svg",
                                tile: .backing(light: Color(white: 0.93), dark: Color(white: 0.16), scale: 0.86)),
        // goose's mark is black on transparent: a white backing keeps it visible in dark mode.
        "goose": Spec(light: "goose-icon.svg", dark: "goose-icon.svg", tile: .backing(light: .white, dark: .white, scale: 0.8)),
        "nanobot": Spec(light: "nanobot_mark.svg", dark: "nanobot_mark.svg",
                        tile: .backing(light: Color(white: 0.97), dark: Color(white: 0.16), scale: 0.82)),
    ]

    @MainActor private static var cache: [String: NSImage] = [:]

    @MainActor public static func image(_ name: String) -> NSImage? {
        if let cached = cache[name] { return cached }
        guard let directory = OfficialAgentArt.directory,
              let image = NSImage(contentsOf: directory.appendingPathComponent(name)) else { return nil }
        cache[name] = image
        return image
    }

    static func initials(_ name: String) -> String {
        let words = name.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        let letters = words.count > 1 ? words.prefix(2).compactMap(\.first) : Array(name.prefix(2))
        return String(letters).uppercased()
    }
}
