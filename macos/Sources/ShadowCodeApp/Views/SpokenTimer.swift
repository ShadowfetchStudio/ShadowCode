import SwiftUI

/// A running timer that VoiceOver can read. A label alone replaces the digits, so the time is
/// the value. It is refreshed every few seconds, which is often enough for a reader and cheap.
struct SpokenTimer: View {
    let label: String
    let date: Date
    let countsDown: Bool
    private var end: ContinuousClock.Instant?

    init(_ label: String, until date: Date) { self.label = label; self.date = date; countsDown = true }
    init(_ label: String, since date: Date) { self.label = label; self.date = date; countsDown = false }

    init(_ label: String, until end: ContinuousClock.Instant) {
        self.init(label, until: Date.now)
        self.end = end
    }

    func seconds(now: Date, instant: ContinuousClock.Instant) -> TimeInterval {
        if let end {
            let remaining = instant.duration(to: end).components
            return max(0, Double(remaining.seconds) + Double(remaining.attoseconds) / 1e18)
        }
        return max(0, countsDown ? date.timeIntervalSince(now) : now.timeIntervalSince(date))
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: end == nil ? 5 : 1)) { _ in
            let now = Date.now
            let value = seconds(now: now, instant: .now)
            Group {
                if countsDown {
                    Text(timerInterval: now...now.addingTimeInterval(value), countsDown: true)
                } else {
                    Text(date, style: .timer)
                }
            }
            .monospacedDigit()
            .accessibilityLabel(label)
            .accessibilityValue(Self.spoken(value))
        }
    }

    static func spoken(_ seconds: TimeInterval) -> String {
        Duration.seconds(Int(seconds.rounded())).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
    }
}
