import SwiftUI

/// A running timer that VoiceOver can read. A label alone replaces the digits, so the time is
/// the value. It is refreshed every few seconds, which is often enough for a reader and cheap.
struct SpokenTimer: View {
    let label: String
    let date: Date
    let countsDown: Bool

    init(_ label: String, until date: Date) { self.label = label; self.date = date; countsDown = true }
    init(_ label: String, since date: Date) { self.label = label; self.date = date; countsDown = false }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { _ in
            Group {
                if countsDown {
                    Text(timerInterval: min(.now, date)...date, countsDown: true)
                } else {
                    Text(date, style: .timer)
                }
            }
            .monospacedDigit()
            .accessibilityLabel(label)
            .accessibilityValue(Self.spoken(abs(date.timeIntervalSinceNow)))
        }
    }

    static func spoken(_ seconds: TimeInterval) -> String {
        Duration.seconds(Int(seconds.rounded())).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
    }
}
