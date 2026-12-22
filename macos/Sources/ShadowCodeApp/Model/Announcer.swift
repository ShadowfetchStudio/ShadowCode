import AppKit
import Foundation

/// Speaks short messages through VoiceOver while ShadowCode is the front app. It never moves
/// focus. (When ShadowCode is in the background, `TaskNotifier` does this job.)
///
/// Use `announce` for things that happened and `announceLatest` for something the person is
/// moving through, such as a highlighted suggestion. Never pass streaming text.
@MainActor
public final class Announcer {
    struct Spoken: Equatable {
        var text: String
        var urgent: Bool
    }

    /// Replaced in tests.
    var speak: @MainActor (Spoken) -> Void = Announcer.post
    var isFront: @MainActor () -> Bool = { NSApp?.isActive ?? false }
    /// Events this close together are spoken as one message, so they don't cut each other off.
    var gathering: Duration = .milliseconds(300)
    /// Holding an arrow key speaks only where it stops.
    var settling: Duration = .milliseconds(120)

    private var waiting: [Spoken] = []
    private var flush: Task<Void, Never>?
    private var latest: [String: Task<Void, Never>] = [:]

    public init() {}

    /// Something happened: a request arrived, a reply finished, a check passed.
    public func announce(_ text: String, urgent: Bool = false) {
        guard isFront(), !text.isEmpty else { return }
        waiting.append(Spoken(text: text, urgent: urgent))
        guard flush == nil else { return }
        flush = Task { [weak self, gathering] in
            try? await Task.sleep(for: gathering)
            self?.speakWaiting()
        }
    }

    /// The current state of one thing. A newer message with the same `key` replaces an unspoken one;
    /// nil cancels it.
    public func announceLatest(_ text: String?, key: String) {
        latest.removeValue(forKey: key)?.cancel()
        guard let text, !text.isEmpty, isFront() else { return }
        latest[key] = Task { [weak self, settling] in
            try? await Task.sleep(for: settling)
            guard let self, !Task.isCancelled else { return }
            latest[key] = nil
            if isFront() { speak(Spoken(text: text, urgent: false)) }
        }
    }

    private func speakWaiting() {
        flush = nil
        // Requests first: they are timed.
        let ordered = waiting.filter(\.urgent) + waiting.filter { !$0.urgent }
        waiting = []
        guard isFront(), !ordered.isEmpty else { return }
        var parts = ordered.prefix(3).map(\.text)
        if ordered.count > 3 { parts.append("And \(ordered.count - 3) more.") }
        speak(Spoken(text: parts.joined(separator: " "), urgent: ordered[0].urgent))
    }

    private static func post(_ spoken: Spoken) {
        guard let app = NSApp else { return }
        let priority: NSAccessibilityPriorityLevel = spoken.urgent ? .high : .medium
        NSAccessibility.post(element: app.keyWindow ?? app.mainWindow ?? app, notification: .announcementRequested,
                             userInfo: [.announcement: spoken.text, .priority: priority.rawValue])
    }
}
