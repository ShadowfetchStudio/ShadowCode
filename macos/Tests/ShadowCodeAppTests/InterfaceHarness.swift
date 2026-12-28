import AppKit
import Foundation
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// The real app model and coordinator with scripted agents in an isolated folder, for tests
/// that need the product's own views.
@MainActor final class InterfaceFixture {
    let root: URL
    let project: URL
    let coordinator: Coordinator
    /// What the model remembers stays in this fixture: nothing is read from or left in the
    /// settings of the program that runs the tests.
    let settings = MemorySettings()
    let model: AppModel
    let workspace: Workspace
    private(set) var agents: [AgentRecord] = []
    private(set) var spoken: [Announcer.Spoken] = []

    init(agents names: [String]) async throws {
        root = try appTestScratch.get().appendingPathComponent("sc-ui-\(UUID().uuidString.prefix(8))")
        project = root.appendingPathComponent("Project")
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        coordinator = try Coordinator(paths: AppPaths(root: root.appendingPathComponent("data")), secrets: MemorySecretStore(), home: root,
                                      llamaServer: nil, adapters: [.hermes: CrucibleR6AppTests.AppFakeAdapter(kind: .hermes)])
        model = AppModel(coordinator: coordinator, settings: settings)
        await model.start()
        workspace = try await coordinator.addWorkspace(name: "Project", folder: project)
        let passed = HealthCheck(outcome: .passed, summary: "ok", steps: [], reply: "ok", duration: .zero)
        for name in names {
            agents.append(try await coordinator.connect(kind: .hermes, name: name, executable: CrucibleR6AppTests.fakeAgent,
                                                        modelID: nil, agentID: name.lowercased(), check: passed))
        }
        // It opened because there were no agents yet.
        model.showOnboarding = false
        model.announcer.isFront = { true }
        model.announcer.speak = { [weak self] in self?.spoken.append($0) }
        await model.reloadAll()
    }

    func room(_ title: String, agents ids: [String]? = nil) async throws -> Room {
        let room = try await coordinator.createRoom(workspaceID: workspace.id, title: title, agentIDs: ids ?? agents.map(\.id))
        await model.reloadAll()
        return room
    }

    /// A running task with a request waiting, stored directly: no agent process is involved.
    @discardableResult
    func approval(_ id: String, in room: Room, agent: AgentRecord? = nil, kind: ApprovalKind = .execute, title: String? = nil,
                  detail: String = "", diffs: [FileDiff] = [], expiresAt: Date? = nil) async throws -> ApprovalRequest {
        let owner = agent ?? agents[0]
        let task = TaskRecord(workspaceID: room.workspaceID, roomID: room.id, ownerAgentID: owner.id, correlationID: "c-\(id)",
                              objective: "Work on \(id)", state: .running)
        try await coordinator.store.createTask(task, message: nil)
        let request = ApprovalRequest(id: id, taskID: task.id, agentID: owner.id, roomID: room.id, kind: kind, title: title ?? "Run \(id)",
                                      detail: detail, diffs: diffs, options: [
                                          ApprovalOption(id: "allow", kind: "allow_once", name: "Allow"),
                                          ApprovalOption(id: "deny", kind: "reject_once", name: "Deny"),
                                      ], state: .pending, createdAt: .now, expiresAt: expiresAt)
        try await coordinator.store.openApproval(request)
        await model.reloadAll()
        return request
    }

    func close() async {
        await model.shutdown()
        try? FileManager.default.removeItem(at: root)
    }
}

/// A view in a borderless window outside every display: never visible, never key.
/// Takes clicks although it is off screen.
private final class ClickableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var isKeyWindow: Bool { true }
}

@MainActor final class HostedView {
    let window: NSWindow
    let hosting: NSView

    init(_ view: some View, model: AppModel, size: CGSize = CGSize(width: 1180, height: 760), dark: Bool = false, increasedContrast: Bool = false) {
        if increasedContrast { standardContrast = Self.increaseContrast() }
        let app = NSApplication.shared
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)!
        app.appearance = appearance
        let host = NSHostingView(rootView: view.environment(model).environment(\.colorScheme, dark ? .dark : .light)
            .environment(\._colorSchemeContrast, increasedContrast ? .increased : .standard)
            .frame(width: size.width, height: size.height).background(Color(nsColor: .windowBackgroundColor)))
        hosting = host
        host.appearance = appearance
        window = ClickableWindow(contentRect: CGRect(origin: CGPoint(x: -30_000, y: -30_000), size: size),
                          styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = appearance
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.frame = CGRect(origin: .zero, size: size)
        window.orderBack(nil)
    }

    func settle(_ seconds: Double = 0.6) async {
        let end = Date.now.addingTimeInterval(seconds)
        while Date.now < end {
            hosting.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            try? await Task.sleep(for: .milliseconds(30))
        }
    }

    /// Milliseconds of the main thread's own time that a change takes until it is on screen. macOS 15 does
    /// the work in a later turn of the run loop, not when it is told to lay out, so the clock on the wall
    /// around the layout would miss it.
    func work(_ change: () -> Void) async -> Double {
        let start = Self.mainThreadTime
        change()
        for _ in 0..<3 {
            hosting.layoutSubtreeIfNeeded()
            window.displayIfNeeded()
            try? await Task.sleep(for: .milliseconds(15))
        }
        return Self.mainThreadTime - start
    }

    /// Milliseconds of work the main thread has done so far.
    static var mainThreadTime: Double { Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) / 1e6 }

    func close() {
        window.orderOut(nil)
        window.contentView = nil
        standardContrast?()
        standardContrast = nil
    }

    private var standardContrast: (() -> Void)?

    // The AppKit implementation is process-wide. Two yielding test suites
    // can own windows at once and may close them in either order.
    private static var contrastUsers = 0
    private static var restoreContrast: (() -> Void)?

    private static func increaseContrast() -> () -> Void {
        if contrastUsers == 0 { restoreContrast = matchHighContrastNames() }
        contrastUsers += 1
        return {
            contrastUsers -= 1
            if contrastUsers == 0 {
                restoreContrast?()
                restoreContrast = nil
            }
        }
    }

    /// Increase Contrast can't be switched on for one program, and AppKit doesn't make its appearances by
    /// name. With the setting on, the appearance a dynamic colour is given matches the high-contrast
    /// names first; until the view is closed, appearances here answer the same way.
    private static func matchHighContrastNames() -> () -> Void {
        typealias Match = @convention(c) (NSAppearance, Selector, NSArray) -> NSAppearance.Name?
        let selector = #selector(NSAppearance.bestMatch(from:)), method = class_getInstanceMethod(NSAppearance.self, selector)!
        let original = method_getImplementation(method), match = unsafeBitCast(original, to: Match.self)
        let answer: @convention(block) (NSAppearance, NSArray) -> NSAppearance.Name? = { appearance, names in
            // Vibrant Dark can fall back to Aqua if only the two base names
            // are offered. Preserve the family of the actual AppKit surface.
            let dark: Bool
            switch appearance.name {
            case .darkAqua, .vibrantDark, .accessibilityHighContrastDarkAqua, .accessibilityHighContrastVibrantDark:
                dark = true
            case .aqua, .vibrantLight, .accessibilityHighContrastAqua, .accessibilityHighContrastVibrantLight:
                dark = false
            default:
                dark = match(appearance, selector, [NSAppearance.Name.aqua, .darkAqua] as NSArray) == .darkAqua
            }
            let strong: NSAppearance.Name = dark ? .accessibilityHighContrastDarkAqua : .accessibilityHighContrastAqua
            return names.contains(strong) ? strong : match(appearance, selector, names)
        }
        let replacement = imp_implementationWithBlock(answer)
        method_setImplementation(method, replacement)
        return {
            method_setImplementation(method, original)
            #expect(imp_removeBlock(replacement))
        }
    }

    /// A hardware-like key event sent the way the window receives a shortcut.
    @discardableResult
    func press(_ key: CGKeyCode, _ flags: CGEventFlags = .maskCommand, repeated: Bool = false, in target: NSWindow? = nil) -> Bool {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: true)!
        event.flags = flags
        event.setIntegerValueField(.keyboardEventAutorepeat, value: repeated ? 1 : 0)
        return (target ?? window).performKeyEquivalent(with: NSEvent(cgEvent: event)!)
    }

    /// Where an element is, in its window.
    func frame(of element: Element) -> CGRect {
        typealias Frame = @convention(c) (NSObject, Selector) -> CGRect
        let selector = NSSelectorFromString("accessibilityFrame")
        guard element.object.responds(to: selector) else { return .zero }
        let screen = unsafeBitCast(element.object.method(for: selector), to: Frame.self)(element.object, selector)
        return (window.attachedSheet.flatMap { $0.frame.contains(screen) && element.sheet ? $0 : nil } ?? window).convertFromScreen(screen)
    }

    /// A mouse click sent the way the window receives one. SwiftUI takes the end of the click from the window. A list,
    /// and an AppKit button, wait for it in an event loop of their own, which would never return here or would end the
    /// test process. (On macOS 15 a SwiftUI button with a border is an AppKit button.) For as long as the click lasts,
    /// any window that asks is told that the button came up where it went down.
    func click(_ point: CGPoint, count: Int = 1, in target: NSWindow? = nil) {
        AppExitProbe.mark("click-enter")
        defer { AppExitProbe.mark("click-return") }
        let target = target ?? window
        let number = target.windowNumber
        func event(_ type: NSEvent.EventType) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                               windowNumber: number, context: nil, eventNumber: 0, clickCount: count,
                               pressure: type == .leftMouseDown ? 1 : 0)!
        }
        var taken = false
        let method = class_getInstanceMethod(NSWindow.self, #selector(NSWindow.nextEvent(matching:until:inMode:dequeue:)))!
        let answer: @convention(block) (NSWindow, UInt, NSDate?, NSString, Bool) -> NSEvent? = { _, _, _, _, _ in
            MainActor.assumeIsolated { taken = true }
            return event(.leftMouseUp)
        }
        let replacement = imp_implementationWithBlock(answer)
        let original = method_setImplementation(method, replacement)
        defer {
            // Restore event tracking before releasing the block owned by the runtime.
            // A fresh click must not keep the previous window or its event state alive.
            method_setImplementation(method, original)
            #expect(imp_removeBlock(replacement))
        }
        // AppKit may stop the current run loop after a click in a list. It must not be the test runner's.
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] where !taken {
            CFRunLoopPerformBlock(CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue) {
                MainActor.assumeIsolated {
                    AppExitProbe.mark("send-enter \(type.rawValue)")
                    target.sendEvent(event(type))
                    AppExitProbe.mark("send-return \(type.rawValue)")
                }
            }
            // A real press lasts a moment.
            AppExitProbe.mark("loop-enter \(type.rawValue)")
            let result = CFRunLoopRunInMode(.defaultMode, 0.06, false)
            AppExitProbe.mark("loop-return \(type.rawValue) \(result.rawValue)")
        }
    }

    func views<T: NSView>(_ type: T.Type) -> [T] {
        func walk(_ view: NSView) -> [T] { ((view as? T).map { [$0] } ?? []) + view.subviews.flatMap(walk) }
        return walk(hosting)
    }

    var bitmap: NSBitmapImageRep {
        let image = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds)!
        window.appearance!.performAsCurrentDrawingAppearance { hosting.cacheDisplay(in: hosting.bounds, to: image) }
        return image
    }

    /// Saves a picture for the review record when SHADOWCODE_SHOTS names a folder.
    func shoot(_ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["SHADOWCODE_SHOTS"] else { return }
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try bitmap.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
    }

    /// The window with its open sheet or alert drawn where it sits.
    func shootWithSheet(_ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["SHADOWCODE_SHOTS"], let sheet = window.attachedSheet, let content = sheet.contentView,
              let top = content.bitmapImageRepForCachingDisplay(in: content.bounds) else { return }
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        let page = bitmap, size = hosting.bounds.size
        sheet.effectiveAppearance.performAsCurrentDrawingAppearance { content.cacheDisplay(in: content.bounds, to: top) }
        let picture = NSImage(size: size, flipped: false) { _ in
            page.draw(in: CGRect(origin: .zero, size: size))
            let place = CGRect(x: (size.width - content.bounds.width) / 2, y: (size.height - content.bounds.height) / 2, width: content.bounds.width, height: content.bounds.height)
            sheet.effectiveAppearance.performAsCurrentDrawingAppearance { NSColor.windowBackgroundColor.setFill(); place.fill() }
            // The system draws an alert's glass itself, so the plain backing stands in for it.
            top.draw(in: place, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            return true
        }
        let data = NSBitmapImageRep(data: try #require(picture.tiffRepresentation))?.representation(using: .png, properties: [:])
        try data?.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
    }

    /// Text fields in the open sheet.
    var sheetFields: [NSTextField] {
        func walk(_ view: NSView) -> [NSTextField] { ((view as? NSTextField).map { [$0] } ?? []) + view.subviews.flatMap(walk) }
        return window.attachedSheet?.contentView.map(walk)?.filter(\.isEditable) ?? []
    }

    // MARK: Accessibility

    struct Element { var role, label, value: String; var object: NSObject; var sheet = false }

    /// This is a command test, not a synthetic mouse click. AppKit's
    /// performClick enters a nested event loop in the Swift test process.
    /// A cell can dispatch an action even when its AX press reports false.
    func invoke(_ button: NSButton) -> Bool {
        guard button.window === (window.attachedSheet ?? window), button.isEnabled,
              !button.isHiddenOrHasHiddenAncestor, let action = button.action else { return false }
        return button.sendAction(action, to: button.target)
    }

    /// Use the accessibility action for SwiftUI. For AppKit push buttons
    /// exercise the command directly. Pointer tests use click(_:count:in:).
    @discardableResult
    func press(_ label: String) async -> Bool {
        let sheet = window.attachedSheet
        let tree = await elements()
        // The original question may have closed while the AX tree settled.
        // Never deliver its command to the window behind it or a new sheet.
        guard window.attachedSheet === sheet else { return false }
        for element in tree where element.label == label && element.sheet == (sheet != nil) {
            if let button = element.object as? NSButton {
                return element.role == NSAccessibility.Role.button.rawValue && invoke(button)
            }
            if let cell = element.object as? NSButtonCell {
                guard let button = cell.controlView as? NSButton, button.cell === cell else { return false }
                return element.role == NSAccessibility.Role.button.rawValue && invoke(button)
            }
            if let control = element.object as? NSControl, !control.isEnabled { return false }
            let selector = NSSelectorFromString("accessibilityPerformPress")
            guard element.object.responds(to: selector) else { continue }
            typealias Press = @convention(c) (NSObject, Selector) -> Bool
            let press = unsafeBitCast(element.object.method(for: selector), to: Press.self)
            if let toggle = element.object as? NSSwitch {
                // A SwiftUI switch can change state but return false from its
                // accessibility press. Verify the change without pressing again.
                guard toggle.window === (window.attachedSheet ?? window),
                      toggle.isEnabled, !toggle.isHiddenOrHasHiddenAncestor else { return false }
                let previous = toggle.state
                _ = press(toggle, selector)
                return toggle.state != previous
            }
            return press(element.object, selector)
        }
        // A system alert's own buttons.
        func buttons(_ view: NSView) -> [NSButton] { ((view as? NSButton).map { [$0] } ?? []) + view.subviews.flatMap(buttons) }
        guard let button = window.attachedSheet?.contentView.map(buttons)?.first(where: { $0.title == label }) else { return false }
        return invoke(button)
    }

    /// What VoiceOver reads. SwiftUI builds the tree only after an assistive client asks.
    func elements() async -> [Element] {
        NSApplication.shared.setValue(true, forKey: "accessibilityEnhancedUserInterface")
        await settle(0.6)
        var found: [Element] = []
        func read(_ object: NSObject, _ name: String) -> Any? {
            let selector = NSSelectorFromString(name)
            return object.responds(to: selector) ? object.perform(selector)?.takeUnretainedValue() : nil
        }
        var sheet = false
        func walk(_ object: NSObject, _ depth: Int) {
            let label = read(object, "accessibilityLabel") as? String ?? ""
            found.append(Element(role: read(object, "accessibilityRole") as? String ?? "",
                                 label: label.isEmpty ? read(object, "accessibilityTitle") as? String ?? "" : label,
                                 value: read(object, "accessibilityValue").map { "\($0)" } ?? "", object: object, sheet: sheet))
            guard depth < 60 else { return }
            // A List's rows hold their own hosting views.
            let children = object is NSTableRowView || object is NSTableView ? (object as? NSView)?.subviews ?? []
                : read(object, "accessibilityChildren") as? [NSObject] ?? []
            for child in children { walk(child, depth + 1) }
        }
        walk(hosting, 0)
        // A sheet's buttons can sit in its frame, outside its content.
        sheet = true
        if let open = window.attachedSheet { walk(open, 0) }
        return found
    }
}

@MainActor func eventually(_ timeout: Duration = .seconds(10), _ condition: () async throws -> Bool) async rethrows -> Bool {
    let deadline = ContinuousClock.now + timeout
    while ContinuousClock.now < deadline {
        if try await condition() { return true }
        try? await Task.sleep(for: .milliseconds(20))
    }
    return try await condition()
}

/// An image as plain sRGB bytes. (`NSBitmapImageRep.colorAt` converts through a calibrated
/// space and reads several percent too bright.)
struct Pixels {
    let width, height: Int
    private let bytes: [UInt8]

    init(_ image: CGImage) {
        width = image.width; height = image.height
        var data = [UInt8](repeating: 0, count: width * height * 4)
        let (w, h) = (width, height)
        data.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        bytes = data
    }

    /// Red, green, blue at a point measured from the top left.
    subscript(x: Int, y: Int) -> [UInt8] { let i = (y * width + x) * 4; return Array(bytes[i..<i + 3]) }
}

/// WCAG contrast between two sRGB colours.
func contrast(_ a: [UInt8], _ b: [UInt8]) -> Double {
    func luminance(_ color: [UInt8]) -> Double {
        let c = color.map { byte -> Double in
            let v = Double(byte) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    }
    let (x, y) = (luminance(a), luminance(b))
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)
}
