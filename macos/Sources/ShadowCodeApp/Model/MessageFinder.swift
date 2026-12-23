import Foundation
import Observation
import ShadowCodeKit

/// Find in the conversation. The messages are read once per change of the query or of the
/// conversation, away from the main thread.
@MainActor @Observable
final class MessageFinder {
    /// IDs of the messages that match `needle`, in order.
    private(set) var matches: [String] = []
    private(set) var index = 0
    /// What `matches` belongs to; nil before the first search.
    private(set) var needle: String?
    /// Counted for tests.
    @ObservationIgnored private(set) var scans = 0
    /// The pause in typing after which a search starts.
    @ObservationIgnored var pause = Duration.milliseconds(120)
    @ObservationIgnored private var ticket = 0

    var currentID: String? { matches.indices.contains(index) ? matches[index] : nil }

    static func needle(_ query: String) -> String { query.trimmingCharacters(in: .whitespaces) }

    /// Returns false when a newer search took over.
    @discardableResult
    func search(_ query: String, in messages: [Message]) async -> Bool {
        ticket &+= 1
        let request = ticket
        let wanted = Self.needle(query)
        guard !wanted.isEmpty else {
            (matches, index, needle) = ([], 0, "")
            return true
        }
        scans += 1
        let found = await Task.detached(priority: .userInitiated) {
            messages.filter { $0.body.localizedCaseInsensitiveContains(wanted) }.map(\.id)
        }.value
        guard request == ticket else { return false }
        // The conversation changed: stay on the same message while it still matches.
        let kept = wanted == needle ? currentID.flatMap { found.firstIndex(of: $0) } : 0
        (matches, index, needle) = (found, kept ?? min(index, max(found.count - 1, 0)), wanted)
        return true
    }

    func step(_ delta: Int) {
        guard !matches.isEmpty else { return }
        index = (index + delta + matches.count) % matches.count
    }
}
