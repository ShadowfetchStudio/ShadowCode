import AppKit
import ShadowCodeKit
import SwiftUI

/// Decides when a click or a key may answer a request on a page, so that one act answers one
/// request and never one that has just taken another's place.
@MainActor final class ApprovalGate {
    /// Longer than a quick double press, and at least this Mac's double-click time.
    static var settling: Duration { max(pause, .seconds(NSEvent.doubleClickInterval)) }
    static var pause = Duration.milliseconds(750)
    /// Tests set their own time, so that a slow Mac does not turn quick clicks into separate ones.
    static var now: () -> ContinuousClock.Instant = { .now }

    private var ids: [String] = []
    private var clicksFrom = now()
    private var keysFrom = now()
    private var cards: [String: Weak] = [:]
    private struct Weak {
        weak var view: NSView?
        var frame: CGRect
    }

    // Recheck AppKit synchronously in case SwiftUI has yet to deliver a geometry change.
    func samplePositions() {
        for (id, item) in cards {
            guard let view = item.view else { cards[id] = nil; continue }
            let frame = view.convert(view.bounds, to: nil)
            if frame != item.frame {
                cards[id]?.frame = frame
                hold()
            }
        }
    }

    /// The requests on the page, in order.
    func show(_ new: [String]) {
        guard new != ids else { return }
        let now = Self.now()
        if new.first != ids.first { keysFrom = now + Self.settling }
        // Any change can move a card under the pointer.
        clicksFrom = now + Self.settling
        ids = new
        cards = cards.filter { $0.value.view != nil }
    }

    /// Call when buttons appear or move. The next click must come after a pause.
    func hold() { clicksFrom = Self.now() + Self.settling }

    /// Whether this click may answer. A refused click starts the pause again, so a run of quick
    /// clicks ends with the first answer.
    func takesClick() -> Bool {
        samplePositions()
        let ready = Self.now() >= clicksFrom
        hold()
        return ready
    }

    /// The same for ⌘Y and ⌘D.
    func takesKey() -> Bool {
        let ready = Self.now() >= keysFrom
        holdKeys()
        return ready
    }

    func holdKeys() { keysFrom = Self.now() + Self.settling }

    func place(_ view: NSView, for id: String) {
        if cards[id]?.view !== view {
            cards[id] = Weak(view: view, frame: view.convert(view.bounds, to: nil))
            hold()
        } else {
            samplePositions()
        }
    }

    /// All of the card can be seen, or as much as fits.
    func isInView(_ id: String, in window: NSWindow) -> Bool {
        guard let card = cards[id]?.view, card.window === window, !card.isHiddenOrHasHiddenAncestor,
              !card.bounds.isEmpty else { return false }
        // AppKit can return the clipping ancestor's entire rect in card coordinates.
        // A full-width rect with a negative origin may expose only a sliver of this card.
        let visible = card.visibleRect.intersection(card.bounds)
        guard !visible.isEmpty, visible.width >= card.bounds.width - 2 else { return false }
        guard let scroll = card.enclosingScrollView else { return visible.height >= card.bounds.height - 2 }
        var area = scroll.contentView.frame
        // The part under the toolbar is not readable.
        area.origin.y += scroll.isFlipped ? scroll.contentInsets.top : scroll.contentInsets.bottom
        area.size.height -= scroll.contentInsets.top + scroll.contentInsets.bottom
        let seen = card.convert(area, from: scroll).intersection(visible).height
        return seen >= min(card.bounds.height, area.height) - 2
    }
}

extension EnvironmentValues {
    @Entry var approvalGate: ApprovalGate?
    /// An AppKit visibleRect cannot tell that the floating inspector obscures a card.
    @Entry var approvalCovered = false
}

/// Tells the gate where a card is.
struct ApprovalCardPlace: NSViewRepresentable {
    let id: String
    let gate: ApprovalGate?

    func makeNSView(context: Context) -> NSView { PlaceView() }
    func updateNSView(_ view: NSView, context: Context) {
        if let place = view as? PlaceView { place.gate = gate }
        gate?.place(view, for: id)
    }
    static func dismantleNSView(_ view: NSView, coordinator: ()) {
        (view as? PlaceView)?.clearObservers()
    }

    private final class PlaceView: NSView {
        weak var gate: ApprovalGate?
        private var observers: [NSObjectProtocol] = []

        func clearObservers() {
            for observer in observers { NotificationCenter.default.removeObserver(observer) }
            observers.removeAll()
        }

        // Never takes clicks from the card.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            rebindObservers()
            gate?.samplePositions()
        }

        override func viewDidMoveToSuperview() {
            super.viewDidMoveToSuperview()
            rebindObservers()
            gate?.samplePositions()
        }

        override func layout() {
            super.layout()
            gate?.samplePositions()
        }

        override func viewWillDraw() {
            super.viewWillDraw()
            gate?.samplePositions()
        }

        private func rebindObservers() {
            clearObservers()
            guard window != nil else { return }
            let center = NotificationCenter.default
            var cursor: NSView? = self
            var depth = 0
            while let view = cursor, depth < 8 {
                view.postsFrameChangedNotifications = true
                observers.append(center.addObserver(forName: NSView.frameDidChangeNotification, object: view, queue: nil) { [weak self] _ in
                    MainActor.assumeIsolated { self?.gate?.samplePositions() }
                })
                if view is NSTableRowView || view is NSScrollView { break }
                cursor = view.superview
                depth += 1
            }
            if let clip = enclosingScrollView?.contentView {
                clip.postsBoundsChangedNotifications = true
                observers.append(center.addObserver(forName: NSView.boundsDidChangeNotification, object: clip, queue: nil) { [weak self] _ in
                    MainActor.assumeIsolated { self?.gate?.samplePositions() }
                })
            }
        }
    }
}

/// ⌘Y and ⌘D for the first waiting request on a page. It belongs to the page, not to the card:
/// a card in a lazy list has no view of its own while it is scrolled away.
struct ApprovalKeys: View {
    @Environment(AppModel.self) private var model
    @Environment(\.approvalCovered) private var covered
    let approvals: [ApprovalRequest]
    let gate: ApprovalGate
    /// Scrolls the page to a request.
    let reveal: (String) -> Void

    var body: some View {
        let first = approvals.first
        // Approve is off for a change outside the project. The engine refuses every other request
        // that can only be denied, and says why.
        let outside = first?.diffs.contains { !$0.insideWorkspace } == true
        ApprovalKeyReader(ids: approvals.map(\.id), gate: gate, covered: covered,
                          approve: outside ? nil : { answer(true) }, deny: { answer(false) }) { id in
            if covered { model.inspectorVisible = false }
            reveal(id)
            let hint = outside
                ? "Request shown. This change is outside the project folder and can only be denied. Press ⌘D to deny."
                : "Request shown. Press again to answer it."
            model.announcer.announceLatest(hint, key: "approval-shown")
        }
        .accessibilityHidden(true)
    }

    private func answer(_ allow: Bool) {
        if let first = approvals.first { model.decide(first, allow: allow) }
    }
}

/// SwiftUI's own shortcuts also run for key repeats, so holding ⌘Y approved each card as it
/// moved to the top. Here one press answers one request: repeats are swallowed, and a card must
/// have been on top for a moment before a key can answer it. A request that is scrolled away is
/// only brought into view.
struct ApprovalKeyReader: NSViewRepresentable {
    /// The waiting requests; the keys answer the first.
    var ids: [String]
    let gate: ApprovalGate
    let covered: Bool
    var approve: (() -> Void)?
    var deny: () -> Void
    var reveal: (String) -> Void

    func makeNSView(context: Context) -> KeyView { KeyView() }

    func updateNSView(_ view: KeyView, context: Context) {
        gate.show(ids)
        if view.covered != covered {
            // A double-click on the close control must not reach the newly
            // revealed card. A quick second key must not answer it either.
            gate.hold()
            gate.holdKeys()
            view.covered = covered
        }
        view.first = ids.first
        view.gate = gate
        view.approve = approve
        view.deny = deny
        view.reveal = reveal
    }

    final class KeyView: NSView {
        var covered = false
        var first: String?
        weak var gate: ApprovalGate?
        var approve: (() -> Void)?
        var deny: (() -> Void)?
        var reveal: ((String) -> Void)?

        // Never takes clicks from the card.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard let first, let gate, let window, window.attachedSheet == nil,
                  event.windowNumber <= 0 || event.windowNumber == window.windowNumber, event.type == .keyDown,
                  event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command,
                  let key = event.characters?.lowercased(), key == "y" || key == "d" else { return super.performKeyEquivalent(with: event) }
            guard !event.isARepeat else { return true }
            guard !covered && gate.isInView(first, in: window) else {
                gate.holdKeys()
                reveal?(first)
                return true
            }
            guard let action = key == "y" ? approve : deny else { return super.performKeyEquivalent(with: event) }
            // The answer is saved before the card goes away. Until then this press is used up.
            if gate.takesKey() { action() }
            return true
        }
    }
}

/// Escape while a system alert is open whose Cancel button already has Return.
struct EscapeKey: NSViewRepresentable {
    let active: Bool
    let action: @MainActor () -> Void

    func makeCoordinator() -> Monitor { Monitor() }
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.action = action
        context.coordinator.set(active)
    }
    static func dismantleNSView(_ view: NSView, coordinator: Monitor) { coordinator.set(false) }

    @MainActor final class Monitor {
        var action: (@MainActor () -> Void)?
        private var token: Any?

        func set(_ active: Bool) {
            if active, token == nil {
                token = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                    guard event.keyCode == 53 else { return event }
                    MainActor.assumeIsolated { self?.action?() }
                    return nil
                }
            } else if !active, let token {
                NSEvent.removeMonitor(token)
                self.token = nil
            }
        }
    }
}
