import AppKit
import SwiftUI

/// Colours for words (docs/ui-kit/design-tokens.json). The vivid system orange, green and red
/// are for symbols beside their word and for borders; as small text they are too faint in light
/// mode (about 2.3:1). A symbol that stands alone uses the ink too.
/// Every ink is at least 4.5:1 on the app's own surfaces, in both appearances. That includes
/// the grey window of the app's design version (scripts/stamp.sh). The status and hint inks
/// also hold on the fills drawn on that window: an agent's or a model's box, a group box, the
/// attachment chip and a badge's own wash, which are darker there than in Swift's test runner
/// (InkTests, scripts/shipped-style-tests.sh). With Increase Contrast the system strengthens
/// those fills, so every ink has a stronger value there.
extension ShapeStyle where Self == Color {
    /// Warnings and "waiting for you".
    static var warningInk: Color { InkColors.warning }
    static var successInk: Color { InkColors.success }
    static var dangerInk: Color { InkColors.danger }
    /// Work in progress. For words on the page itself: on a box in the dark grey window it is
    /// about 4.4:1.
    static var accentInk: Color { InkColors.accent }
    /// Hints and caption-size instructions. Ordinary secondary labels keep `.secondary`.
    static var hintInk: Color { InkColors.hint }
    /// Links, in text and as buttons. The system's link colour is about 4:1 on the grey window
    /// and on the boxes drawn on it.
    static var linkInk: Color { InkColors.link }
}

/// A status word on a faint wash of its own ink. A stronger wash takes the ink below 4.5:1.
let badgeWash = 0.08

/// A status label: the words in a readable ink, the symbol beside them in its vivid colour.
struct InkLabel: View {
    let text: String
    let systemImage: String
    let ink: Color
    let symbol: Color

    init(_ text: String, systemImage: String, ink: Color, symbol: Color) {
        self.text = text; self.systemImage = systemImage; self.ink = ink; self.symbol = symbol
    }

    var body: some View {
        Label { Text(text).foregroundStyle(ink) } icon: { Image(systemName: systemImage).foregroundStyle(symbol) }
    }
}

extension Image {
    /// The symbol of an icon menu that has an `accessibilityLabel`. macOS then tells VoiceOver the
    /// image's own description ("filter") instead of the label, so the words are in the image too.
    init(symbol: String, saying words: String) {
        if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: words) { self.init(nsImage: image) } else { self.init(systemName: symbol) }
    }
}

enum InkColors {
    static let warning = ink(light: 0x885912, dark: 0xFFC579, strongLight: 0x5F3D08, strongDark: 0xFFDCAE)
    static let success = ink(light: 0x217047, dark: 0x72D69D, strongLight: 0x124E2F, strongDark: 0xA6EBC3)
    static let danger = ink(light: 0xB72F37, dark: 0xFF858A, strongLight: 0x8A1820, strongDark: 0xFFC0C3)
    static let accent = ink(light: 0x1560CB, dark: 0x6AA3FF, strongLight: 0x0B3F8C, strongDark: 0xB3D0FF)
    static let hint = ink(light: 0x586575, dark: 0xABB2BF, strongLight: 0x3A4450, strongDark: 0xD5DAE2)
    static let link = ink(light: 0x145DC6, dark: 0x7DAFFF, strongLight: 0x0B3F8C, strongDark: 0xB3D0FF)
    /// Keywords, texts, numbers and comments in a code block. Its fill is darker than the boxes above,
    /// where the hint ink has nothing to spare, and on macOS 15 a little darker still.
    static let codeKeyword = ink(light: 0x8940AE, dark: 0xD694F7, strongLight: 0x5F2580, strongDark: 0xEBC9FC)
    static let codeString = ink(light: 0x7F5310, dark: 0xFFC579, strongLight: 0x5F3D08, strongDark: 0xFFDCAE)
    static let codeNumber = ink(light: 0x145DC6, dark: 0x7DAFFF, strongLight: 0x0B3F8C, strongDark: 0xD6E7FF)
    static let codeComment = ink(light: 0x535F6E, dark: 0xABB2BF, strongLight: 0x3A4450, strongDark: 0xD5DAE2)

    private static func ink(light: Int, dark: Int, strongLight: Int, strongDark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = switch appearance.bestMatch(from: [.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua]) {
            case .darkAqua: dark
            case .accessibilityHighContrastAqua: strongLight
            case .accessibilityHighContrastDarkAqua: strongDark
            default: light
            }
            return NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}
