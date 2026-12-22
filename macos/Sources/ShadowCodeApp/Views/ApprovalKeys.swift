import AppKit
import ShadowCodeKit
import SwiftUI

/// ⌘Y and ⌘D for the first waiting request on a page. It belongs to the page, not to the card:
/// a card in a lazy list has no view of its own while it is scrolled away.
struct ApprovalKeys: View {
    @Environment(AppModel.self) private var model
    let first: ApprovalRequest?

    var body: some View {
        // Approve is off for a change outside the project. The engine refuses every other request
        // that can only be denied, and says why.
        let outside = first?.diffs.contains { !$0.insideWorkspace } == true
        ApprovalKeyReader(approvalID: first?.id, approve: outside ? nil : { answer(true) }, deny: { answer(false) })
            .accessibilityHidden(true)
    }

    private func answer(_ allow: Bool) {
        if let first { model.decide(first, allow: allow) }
    }
}

/// SwiftUI's own shortcuts also run for key repeats, so holding ⌘Y approved each card as it
/// moved to the top. Here one press answers one request: repeats are swallowed, and a card must
/// have been on top for a moment before a key can answer it.
struct ApprovalKeyReader: NSViewRepresentable {
    /// The request the keys answer; nil when none is waiting.
    var approvalID: String?
    var approve: (() -> Void)?
    var deny: () -> Void

    /// Longer than a quick double press.
    static let settling: Duration = .milliseconds(750)

    func makeNSView(context: Context) -> KeyView { KeyView() }

    func updateNSView(_ view: KeyView, context: Context) {
        view.approve = approve
        view.deny = deny
        view.approvalID = approvalID
    }

    final class KeyView: NSView {
        var approve: (() -> Void)?
        var deny: (() -> Void)?
        var approvalID: String? {
            didSet { if approvalID != oldValue { readyAt = .now + ApprovalKeyReader.settling } }
        }
        private var readyAt = ContinuousClock.now

        // Never takes clicks from the card.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard approvalID != nil, event.type == .keyDown,
                  event.modifierFlags.intersection([.command, .shift, .option, .control]) == .command,
                  let action = action(for: event.characters?.lowercased()) else { return super.performKeyEquivalent(with: event) }
            guard !event.isARepeat, ContinuousClock.now >= readyAt else { return true }
            // The answer is saved before the card goes away. Until then this press is used up.
            readyAt = .now + ApprovalKeyReader.settling
            action()
            return true
        }

        private func action(for key: String?) -> (() -> Void)? {
            switch key {
            case "y": approve
            case "d": deny
            default: nil
            }
        }
    }
}
