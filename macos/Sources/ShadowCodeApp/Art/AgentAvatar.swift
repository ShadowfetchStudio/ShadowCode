import AppKit
import ShadowCodeKit
import SwiftUI

/// Agent avatars. Hermes and OpenClaw use their projects' official icons (MIT, approved by the
/// owner; see Resources/AgentArt/ATTRIBUTION.md), drawn unmodified from the SVG masters.
/// Muse, Dot, Grok and Grok Bot use original concept badges (not official logos): a rounded tile in the
/// agent's colour with a white vector glyph. Geometry is defined on a 100 x 100 grid; below 24 pt a simplified
/// glyph with heavier strokes is drawn so the mark stays crisp in lists and the Dock menu.
/// The same geometry is exported as SVG masters by `scripts/export-artwork.swift`.
public struct AgentAvatar: View {
    let kind: AgentKind
    let size: CGFloat
    var customRef: String?
    var label: String
    @Environment(\.colorSchemeContrast) private var contrast

    public init(_ kind: AgentKind, size: CGFloat = 28) {
        self.kind = kind
        self.size = size
        self.label = kind.displayName
    }

    /// An agent's own picture if the user chose one, else its runtime's art. Removed agents
    /// keep theirs (the private copy is not deleted with the agent).
    public init(_ agent: AgentRecord, size: CGFloat = 28) {
        self.kind = agent.kind
        self.size = size
        self.customRef = agent.avatarRef
        self.label = agent.name
    }

    @Environment(\.colorScheme) private var scheme

    public var body: some View {
        Group {
            if let customRef, let image = CustomAvatars.image(customRef) {
                Image(nsImage: image).resizable().interpolation(.high)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .strokeBorder(Color(nsColor: .separatorColor), lineWidth: max(0.5, size / 96)))
            } else if let official = OfficialAgentArt.image(kind, dark: scheme == .dark) {
                OfficialAvatar(kind: kind, image: official, size: size)
            } else if let entry = AgentDirectory.entry(for: kind), DirectoryArt.specs[entry.id] != nil {
                // Open-source agents from the directory: their own official logo.
                DirectoryTile(entry: entry, size: size)
            } else {
                conceptBadge
            }
        }
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private var conceptBadge: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        return ZStack {
            shape.fill(AgentPalette.gradient(kind, increasedContrast: contrast == .increased))
            AgentGlyph(kind: kind, compact: size < 24)
                .stroke(.white, style: StrokeStyle(lineWidth: AgentGlyph.lineWidth(kind, compact: size < 24) * size / 100,
                                                   lineCap: .round, lineJoin: .round))
            AgentGlyph(kind: kind, compact: size < 24, filledParts: true).fill(.white)
        }
        .frame(width: size, height: size)
        .overlay(shape.strokeBorder(.white.opacity(contrast == .increased ? 0.6 : 0.18), lineWidth: max(0.5, size / 64)))
    }
}

/// Custom agent pictures: private normalized copies in the data folder (see
/// `Coordinator.setAvatar`). `root` is set once at launch.
public enum CustomAvatars {
    @MainActor public static var root: URL?
    @MainActor private static var cache: [String: NSImage] = [:]

    @MainActor public static func image(_ ref: String) -> NSImage? {
        if let cached = cache[ref] { return cached }
        guard let root, !ref.contains(".."), let image = NSImage(contentsOf: root.appendingPathComponent(ref)) else { return nil }
        cache[ref] = image
        return image
    }
}

/// Who wrote a message, as history shows it. Removed agents keep the name and picture they
/// had (their tombstone); an ID with no record at all (from before tombstones) falls back.
public struct SenderLabel: Equatable {
    public var name: String
    public var agent: AgentRecord?
    public var removed: Bool

    public init(_ party: Party, directory: [String: AgentRecord]) {
        switch party {
        case .user: name = "You"; agent = nil; removed = false
        case .agent(let id):
            if let record = directory[id] {
                name = record.name; agent = record; removed = record.isRemoved
            } else {
                name = "Removed agent"; agent = nil; removed = true
            }
        case .system, .room: name = "ShadowCode"; agent = nil; removed = false
        }
    }
}

public enum AgentPalette {
    /// sRGB hex values; the darker set is used with Increase Contrast.
    public static let colors: [AgentKind: (top: UInt32, bottom: UInt32, contrast: UInt32)] = [
        .muse: (0xA77BF0, 0x7A45D1, 0x5B2CA8),     // amethyst
        .hermes: (0xF5B04A, 0xE07E1F, 0xA85A0B),   // amber
        .dot: (0x35C8BE, 0x13968F, 0x0B6E69),      // teal
        .grok: (0x5C9BFF, 0x2F68DE, 0x1D4BB0),     // blue
        .openclaw: (0xFF8A73, 0xE5533F, 0xB43A28), // coral
        .grokBot: (0x8A93AE, 0x58617D, 0x3B4259),  // slate
        .opencode: (0x6E6E73, 0x3A3A3C, 0x1C1C1E), // graphite (accent only; the avatar is OpenCode's logo)
        .pi: (0x8E8E93, 0x48484A, 0x2C2C2E), // grey (accent only; the avatar is Pi's logo)
        .goose: (0x8E8E93, 0x48484A, 0x2C2C2E), // grey (accent only; the avatar is goose's icon)
        .openinterpreter: (0x8E8E93, 0x48484A, 0x2C2C2E), // grey (accent only; the avatar is Open Interpreter's icon)
        .nanobot: (0x5E5CE6, 0x3634A3, 0x24226B), // indigo (accent only; the avatar is nanobot's mark)
    ]

    public static func color(_ kind: AgentKind) -> Color { Color(hex: colors[kind]!.bottom) }

    static func gradient(_ kind: AgentKind, increasedContrast: Bool) -> AnyShapeStyle {
        let entry = colors[kind]!
        if increasedContrast { return AnyShapeStyle(Color(hex: entry.contrast)) }
        return AnyShapeStyle(LinearGradient(colors: [Color(hex: entry.top), Color(hex: entry.bottom)], startPoint: .top, endPoint: .bottom))
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

/// The glyphs. `filledParts` draws only the solid pieces (dots, the spark); otherwise only strokes.
public struct AgentGlyph: Shape {
    let kind: AgentKind
    let compact: Bool
    var filledParts = false

    public init(kind: AgentKind, compact: Bool, filledParts: Bool = false) {
        self.kind = kind; self.compact = compact; self.filledParts = filledParts
    }

    public static func lineWidth(_ kind: AgentKind, compact: Bool) -> CGFloat {
        switch kind {
        case .muse: 0
        case .hermes: compact ? 11 : 8
        case .dot: compact ? 12 : 9
        case .grok: compact ? 10 : 7
        case .openclaw: compact ? 11 : 8
        case .grokBot: compact ? 11 : 8
        case .opencode, .pi, .goose, .openinterpreter, .nanobot: 0
        }
    }

    public func path(in rect: CGRect) -> Path {
        let s = rect.width / 100
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        var path = Path()
        switch kind {
        case .muse:
            // Four-point creative spark with a small companion spark.
            guard filledParts else { return path }
            func spark(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ waist: CGFloat) {
                path.move(to: p(cx, cy - r))
                path.addQuadCurve(to: p(cx + r, cy), control: p(cx + waist, cy - waist))
                path.addQuadCurve(to: p(cx, cy + r), control: p(cx + waist, cy + waist))
                path.addQuadCurve(to: p(cx - r, cy), control: p(cx - waist, cy + waist))
                path.addQuadCurve(to: p(cx, cy - r), control: p(cx - waist, cy - waist))
                path.closeSubpath()
            }
            spark(46, 54, compact ? 30 : 28, compact ? 7 : 5)
            if !compact { spark(73, 27, 11, 2.5) }
        case .hermes:
            // Flowing wing: three swept feathers from a common root.
            guard !filledParts else { return path }
            let feathers: [(CGFloat, CGFloat, CGFloat, CGFloat)] = compact
                ? [(22, 68, 78, 26), (30, 76, 80, 48)]
                : [(20, 66, 80, 22), (26, 74, 82, 40), (34, 80, 80, 58)]
            for (x0, y0, x1, y1) in feathers {
                path.move(to: p(x0, y0))
                path.addQuadCurve(to: p(x1, y1), control: p((x0 + x1) / 2 - 4, y1 + 4))
            }
        case .dot:
            // Signal ring with a centre dot.
            if filledParts {
                let r: CGFloat = compact ? 10 : 9
                path.addEllipse(in: CGRect(origin: p(50 - r, 50 - r), size: CGSize(width: 2 * r * s, height: 2 * r * s)))
            } else {
                let r: CGFloat = compact ? 28 : 29
                path.addEllipse(in: CGRect(origin: p(50 - r, 50 - r), size: CGSize(width: 2 * r * s, height: 2 * r * s)))
            }
        case .grok:
            // A planet with one tilted orbital stroke and a satellite.
            if filledParts {
                let planet: CGFloat = compact ? 11 : 15
                path.addEllipse(in: CGRect(origin: p(50 - planet, 50 - planet), size: CGSize(width: 2 * planet * s, height: 2 * planet * s)))
                if !compact {
                    let moon: CGFloat = 6
                    path.addEllipse(in: CGRect(origin: p(84 - moon, 30 - moon), size: CGSize(width: 2 * moon * s, height: 2 * moon * s)))
                }
            } else {
                let orbit = CGRect(origin: p(50 - 40, 50 - 11), size: CGSize(width: 80 * s, height: 22 * s))
                let center = p(50, 50)
                let tilt = CGAffineTransform(translationX: center.x, y: center.y).rotated(by: -.pi / 6).translatedBy(x: -center.x, y: -center.y)
                path.addEllipse(in: orbit, transform: tilt)
            }
        case .openclaw:
            // Three claw strokes, curved like a swipe.
            guard !filledParts else { return path }
            let offsets: [CGFloat] = compact ? [-15, 0, 15] : [-17, 0, 17]
            for dx in offsets {
                path.move(to: p(38 + dx, 22))
                path.addQuadCurve(to: p(58 + dx, 80), control: p(64 + dx, 40))
            }
        case .grokBot:
            // A result arriving in a tray: tasks go out, results come back to this Mac.
            guard !filledParts else { return path }
            let top: CGFloat = compact ? 20 : 22
            path.move(to: p(50, top)); path.addLine(to: p(50, 58))
            path.move(to: p(37, 46)); path.addLine(to: p(50, 59)); path.addLine(to: p(63, 46))
            path.move(to: p(22, 58)); path.addLine(to: p(22, 76)); path.addLine(to: p(78, 76)); path.addLine(to: p(78, 58))
        case .opencode, .pi, .goose, .openinterpreter, .nanobot:
            break  // Shown with its official logo (DirectoryArt), never a drawn glyph.
        }
        return path
    }
}

#Preview("Avatars") {
    VStack(spacing: 12) {
        ForEach([64.0, 28, 16], id: \.self) { size in
            HStack(spacing: 12) { ForEach(AgentKind.allCases) { AgentAvatar($0, size: size) } }
        }
    }
    .padding()
}

/// The official icons bundled for Hermes and OpenClaw. Loaded once from the app's resources
/// (Contents/Resources/AgentArt); in development builds from the package's Resources folder.
/// NSImage renders the SVG masters as vectors, so they stay sharp at every size.
public enum OfficialAgentArt {
    static let files: [AgentKind: (light: String, dark: String)] = [
        .hermes: ("hermes-icon-master.svg", "hermes-icon-master-dark.svg"),
        .openclaw: ("openclaw-molty.svg", "openclaw-molty.svg"),
    ]

    /// OpenClaw's macOS icon (icon.json): Molty at 86 % on a solid off-white tile.
    static let openClawTile = Color(.sRGB, red: 0.96471, green: 0.96078, blue: 0.95294, opacity: 1)
    static let openClawScale: CGFloat = 0.86

    static let directory: URL? = {
        let candidates = [
            Bundle.main.resourceURL?.appendingPathComponent("AgentArt"),
            // Development: swift run / swift test / the artwork tool, from this source file.
            URL(fileURLWithPath: #filePath).deletingLastPathComponent()
                .appendingPathComponent("../../../Resources/AgentArt").standardizedFileURL,
        ]
        return candidates.compactMap { $0 }.first { FileManager.default.fileExists(atPath: $0.path) }
    }()

    @MainActor private static var cache: [String: NSImage] = [:]

    public static func hasOfficialArt(_ kind: AgentKind) -> Bool { files[kind] != nil }

    @MainActor public static func image(_ kind: AgentKind, dark: Bool) -> NSImage? {
        guard let names = files[kind], let directory else { return nil }
        let name = dark ? names.dark : names.light
        if let cached = cache[name] { return cached }
        guard let image = NSImage(contentsOf: directory.appendingPathComponent(name)) else { return nil }
        cache[name] = image
        return image
    }
}

struct OfficialAvatar: View {
    let kind: AgentKind
    let image: NSImage
    let size: CGFloat

    var body: some View {
        switch kind {
        case .openclaw:
            // The mark is a bare SVG; its tile and scale come from OpenClaw's own icon.json.
            let shape = RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
            ZStack {
                shape.fill(OfficialAgentArt.openClawTile)
                Image(nsImage: image).resizable().interpolation(.high)
                    .frame(width: size * OfficialAgentArt.openClawScale, height: size * OfficialAgentArt.openClawScale)
            }
            .frame(width: size, height: size)
            // A hairline keeps the light tile's edge visible on light backgrounds.
            .overlay(shape.strokeBorder(Color(nsColor: .separatorColor), lineWidth: max(0.5, size / 96)))
        default:
            // Hermes' masters carry their own rounded tile.
            Image(nsImage: image).resizable().interpolation(.high)
                .frame(width: size, height: size)
        }
    }
}
