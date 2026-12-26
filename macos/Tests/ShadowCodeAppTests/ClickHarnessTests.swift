import AppKit
import SwiftUI
import Testing
@testable import ShadowCodeApp
@testable import ShadowCodeKit

/// The simulated click itself. A control can wait for the end of a click in an event loop of its
/// own, and which controls do so differs between macOS versions. This one always does, so a click
/// that reaches only the other kind shows here on every version.
@MainActor @Suite(.serialized) struct ClickHarnessTests {
    private final class Counter: NSObject {
        var count = 0
        @objc func pressed(_ sender: NSButton) { count += 1 }
    }

    private struct Command: NSViewRepresentable {
        let counter: Counter
        let name: String
        func makeNSView(context: Context) -> NSButton {
            NSButton(title: name, target: counter, action: #selector(Counter.pressed(_:)))
        }
        func updateNSView(_ button: NSButton, context: Context) {
            button.isEnabled = context.environment.isEnabled
        }
    }

    @Test func nativeButtonCommandIsDeliveredOnce() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let counter = Counter()
        let view = HostedView(VStack {
            Command(counter: counter, name: "Unavailable").disabled(true)
            Command(counter: counter, name: "Count this press")
        }, model: app.model, size: CGSize(width: 300, height: 200))
        await view.settle()
        let disabled = view.views(NSButton.self).filter { $0.title == "Unavailable" }
        #expect(disabled.count == 1 && disabled.first?.isEnabled == false)
        #expect(!(await view.press("Unavailable")))
        #expect(disabled.first?.isEnabled == false)
        #expect(counter.count == 0)
        let buttons = view.views(NSButton.self).filter { $0.title == "Count this press" }
        #expect(buttons.count == 1)
        #expect(await view.press("Count this press"))
        #expect(counter.count == 1)
        view.close()
        if let button = buttons.first { #expect(!view.invoke(button)) }
        await app.close()
        // A lost application run loop previously ended the worker with
        // status zero while the next test was running.
        try await Task.sleep(for: .seconds(1))
        #expect(counter.count == 1)
    }

    @Observable final class SheetState {
        var visible = false
    }

    private struct BothCommands: View {
        @Bindable var sheet: SheetState
        let parent: Counter
        let modal: Counter
        var body: some View {
            Command(counter: parent, name: "Continue")
                .sheet(isPresented: $sheet.visible) {
                    Command(counter: modal, name: "Continue").frame(width: 180, height: 100)
                }
        }
    }

    @Test func aCommandNeverFallsThroughADisappearingSheet() async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let sheet = SheetState()
        let parent = Counter(), modal = Counter()
        let view = HostedView(BothCommands(sheet: sheet, parent: parent, modal: modal),
                              model: app.model, size: CGSize(width: 400, height: 300))
        await view.settle()
        sheet.visible = true
        await view.settle(1)
        #expect(view.window.attachedSheet != nil)
        #expect(await view.press("Continue"))
        #expect(parent.count == 0 && modal.count == 1)
        // Dismiss between starting the lookup and reading the settled tree.
        let closing = Task { @MainActor in sheet.visible = false }
        #expect(!(await view.press("Continue")))
        await closing.value
        #expect(view.window.attachedSheet == nil)
        #expect(parent.count == 0 && modal.count == 1)
        #expect(await view.press("Continue"))
        #expect(parent.count == 1 && modal.count == 1)
        view.close()
        await app.close()
    }

    private final class WaitingButton: NSView {
        var presses = 0
        weak var eventHandler: AnyObject?
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) {
            let selector = #selector(NSWindow.nextEvent(matching:until:inMode:dequeue:))
            let method = class_getInstanceMethod(NSWindow.self, selector)!
            eventHandler = imp_getBlock(method_getImplementation(method)) as AnyObject?
            #expect(eventHandler != nil, "the click handler was never installed")
            // The time limit is for a click that never ends: the test then fails instead of waiting.
            guard let end = window?.nextEvent(matching: [.leftMouseUp, .leftMouseDragged], until: Date(timeIntervalSinceNow: 1),
                                              inMode: .eventTracking, dequeue: true), end.type == .leftMouseUp else { return }
            if bounds.contains(convert(end.locationInWindow, from: nil)) { presses += 1 }
        }
    }

    /// A window the harness did not make, as a sheet is.
    private final class OtherWindow: NSWindow {
        override var canBecomeKey: Bool { true }
        override var isKeyWindow: Bool { true }
    }

    @Test(arguments: [false, true]) func aClickPressesAButtonThatWaitsForItsEnd(inAnotherWindow: Bool) async throws {
        let app = try await InterfaceFixture(agents: ["Ada"])
        let size = CGSize(width: 300, height: 200)
        let view = HostedView(Color.clear, model: app.model, size: size)
        let button = WaitingButton(frame: CGRect(x: 100, y: 80, width: 100, height: 32))
        let other = OtherWindow(contentRect: CGRect(origin: CGPoint(x: -30_000, y: -30_000), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        other.isReleasedWhenClosed = false
        (inAnotherWindow ? other.contentView! : view.hosting).addSubview(button)
        if inAnotherWindow { other.orderBack(nil) }
        await view.settle(0.3)
        let target = inAnotherWindow ? other : view.window
        let middle = button.convert(CGPoint(x: button.bounds.midX, y: button.bounds.midY), to: nil)
        for count in 1...3 {
            autoreleasepool { view.click(middle, in: target) }
            #expect(button.presses == count)
            #expect(button.eventHandler == nil, "the completed click still holds the test window")
        }
        view.click(CGPoint(x: 5, y: 5), in: target)
        #expect(button.presses == 3, "a click beside the button pressed it")
        other.orderOut(nil)
        view.close()
        await app.close()
    }
}
