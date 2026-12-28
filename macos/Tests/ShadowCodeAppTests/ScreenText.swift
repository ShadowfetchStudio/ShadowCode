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
        await hosted.settle(0.6)
        return elements(in: hosted.hosting)
    }

    static func text(in hosted: HostedView) -> String { elements(in: hosted.hosting).map(\.words).joined(separator: "\n") }

    /// Presses the first enabled button with this label, the way VoiceOver does.
    static func press(_ label: String, in hosted: HostedView) -> Bool {
        var pressed = false
        visit(hosted.hosting) { object in
            guard !pressed, ["accessibilityLabel", "accessibilityTitle"].contains(where: { read(object, $0) as? String == label }),
                  read(object, "isAccessibilityEnabled") as? Bool != false else { return }
            // SwiftUI's elements don't adopt NSAccessibilityProtocol, so this goes by name too.
            pressed = read(object, "accessibilityPerformPress") as? Bool ?? false
        }
        return pressed
    }

    static func elements(in hosted: NSView, role: NSAccessibility.Role? = nil) -> [Element] {
        var found: [Element] = []
        visit(hosted) { object in
            if let role, read(object, "accessibilityRole") as? String != role.rawValue { return }
            for name in ["accessibilityLabel", "accessibilityTitle", "accessibilityValue"] {
                if let text = read(object, name) as? String, !text.isEmpty, found.last?.words != text {
                    found.append(Element(words: text, frame: (read(object, "accessibilityFrame") as? NSValue)?.rectValue ?? .zero))
                }
            }
        }
        return found
    }

    private static func read(_ object: NSObject, _ name: String) -> Any? {
        object.responds(to: NSSelectorFromString(name)) ? object.value(forKey: name) : nil
    }

    private static func visit(_ hosted: NSView, _ body: (NSObject) -> Void) {
        NSApplication.shared.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        hosted.layoutSubtreeIfNeeded()
        func walk(_ object: NSObject, _ depth: Int) {
            body(object)
            guard depth < 60 else { return }
            for child in read(object, "accessibilityChildren") as? [NSObject] ?? [] { walk(child, depth + 1) }
        }
        walk(hosted, 0)
    }
}
