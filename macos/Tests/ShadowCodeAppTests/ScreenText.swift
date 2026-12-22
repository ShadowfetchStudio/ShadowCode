import AppKit
import SwiftUI
@testable import ShadowCodeApp

/// The words a view shows, read from its accessibility tree in an offscreen window. Tests use
/// it to check what a screen says, not only the shared sentence it should be using.
@MainActor enum ScreenText {
    struct Element {
        var words: String
        var frame: CGRect
    }

    static func of(_ view: some View, model: AppModel, size: CGSize = CGSize(width: 760, height: 1600)) async -> String {
        await elements(view, model: model, size: size).map(\.words).joined(separator: "\n")
    }

    static func elements(_ view: some View, model: AppModel, size: CGSize) async -> [Element] {
        let hosted = HostedView(view, model: model, size: size)
        defer { hosted.close() }
        NSApplication.shared.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        await hosted.settle(0.6)
        var found: [Element] = []
        func read(_ object: NSObject, _ name: String) -> Any? {
            object.responds(to: NSSelectorFromString(name)) ? object.value(forKey: name) : nil
        }
        func walk(_ object: NSObject, _ depth: Int) {
            for name in ["accessibilityLabel", "accessibilityTitle", "accessibilityValue"] {
                if let text = read(object, name) as? String, !text.isEmpty, found.last?.words != text {
                    found.append(Element(words: text, frame: (read(object, "accessibilityFrame") as? NSValue)?.rectValue ?? .zero))
                }
            }
            guard depth < 60 else { return }
            for child in read(object, "accessibilityChildren") as? [NSObject] ?? [] { walk(child, depth + 1) }
        }
        walk(hosted.hosting, 0)
        return found
    }
}
