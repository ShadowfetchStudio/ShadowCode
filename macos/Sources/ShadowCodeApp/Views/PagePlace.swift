import AppKit
import SwiftUI

// Keeps a room at its end while a reply grows, and keeps the place of someone who reads further up.
//
// macOS 27 follows a growing page by itself (`ConversationView.isCurrentSystem`). There `PagePlace` only notes whether
// the person left the end. On macOS 15 `GrowthFollower` also scrolls. macOS 26 takes the same way and was not tried.
// When macOS 27 is the oldest supported version, everything that `systemDoes` switches off can go: `pushed`, `goBack`,
// `catchUp`, `Wanted`, and what only they use. `isCurrentSystem` also has a use in RoomView.swift (a wait of 50 ms) and
// in MarkdownView.swift (long code blocks).
//
// Two rules came from faults:
// - Scroll only in `onChange`. A scroll in a layout, or from a task in the same update as a new message, can make
//   SwiftUI lay out the page forever.
// - macOS 15 reports the page's move first, and only then that a person made it (`didLiveScrollNotification`).
//
// The limits, and why they are what they are. Those marked * were chosen to fit GitHub's macOS 15.8.
//   1 point          the page is at its end, or two places are the same (SwiftUI rounds to whole points)
//   24 points        still counts as the end when the page settles or a line is a little taller
//   0.1 point        less is no move of the page
//   0.5 point        the window's height changed, or the page bounced past its end; also the change that makes SwiftUI
//                    scroll to the same place again
//   1.5 points *     a smaller move up is rounding or the half point above, not a person
//   1.5 times *      a page moved by a new window height moves by about that height (22 points gave 27)
//   100 ms *         a person's scroll and the page's move belong together
//   300 ms *         a new window height and the page's move belong together
//   500 ms *         after a jump nothing is taken back; older scrolls to an end can still arrive
//   1 s              a scroll or a scroll key is still the person's; following does not start again right after a jump
//   0, 100, 200 ms * tries to reach the end, when macOS 15 lost a scroll
//
// These faults depend on timing. After a change here, run the app tests on macOS 15 more than once: a pass on macOS 27
// says little about it. When a test there fails, it prints what the system reported (`PagePlace.trace`).

/// Whether a person is at the end of a page or reading further up. A class, so that scrolling draws nothing again.
@MainActor final class PagePlace {
    /// The end is in view and stays in view.
    fileprivate var follows = false
    /// The person left the end. Being near it is then not enough.
    fileprivate var left = false
    /// How far the end is below the view.
    private var gap: CGFloat { now?.gap ?? 0 }
    private var now: Reach?
    /// The last change was an older scroll to the end that came after a newer one.
    fileprivate var crossed = false
    /// Where the end was in the last half second, and where the app itself went for it.
    private var ends: [(at: ContinuousClock.Instant, top: CGFloat)] = []
    fileprivate var lastLiveScroll = ContinuousClock.now - .seconds(60)
    private var lastKeyScroll = ContinuousClock.now - .seconds(60)
    private var lastJump = ContinuousClock.now - .seconds(60)
    private var catchUp: Task<Void, Never>?
    private var wayBack: Task<Void, Never>?
    private var jumped = ContinuousClock.now - .seconds(60)

    /// New content must not move the page.
    var isReadingBack: Bool { left && (gap > 24 || ContinuousClock.now - lastJump < .milliseconds(500)) }

    /// The app itself goes somewhere. The way back to where the person was is then not wanted.
    func jump() {
        wayBack?.cancel()
        turn += 1
        before = nil
        jumped = .now
    }

    /// The app itself brings something further up into view.
    func leave() {
        jump()
        catchUp?.cancel()
        follows = false
        left = true
        lastJump = .now
    }

    /// A lazy row can settle on either side of the requested top. Never take back a
    /// newer navigation, wheel/trackpad movement or keyboard scroll.
    func pinDestination(offset: CGFloat, since request: ContinuousClock.Instant) -> CGFloat? {
        guard let now, abs(offset) < now.window,
              request >= jumped, lastLiveScroll < request, lastKeyScroll < request, !Self.scrollKeyIsRecent(),
              ContinuousClock.now - request < .milliseconds(500) else { return nil }
        // Leave room for late layout shifts without disturbing a well-placed row.
        let inset = min(48, now.window / 8)
        guard offset < -1 || offset > inset + 24 else { return nil }
        let destination = min(max(0, now.top + offset - inset), max(0, now.height - now.window))
        return abs(destination - now.top) > 1 ? destination : nil
    }

    /// Home, End, Page Up, Page Down and the up and down arrows. AppKit reports a live scroll for a trackpad, a wheel and the scroll bar only.
    static var scrollKeyIsRecent: () -> Bool = {
        guard let event = NSApp.currentEvent, event.type == .keyDown, [115, 116, 119, 121, 125, 126].contains(event.keyCode) else { return false }
        return ProcessInfo.processInfo.systemUptime - event.timestamp < 1
    }

    fileprivate struct Reach: Equatable {
        var height, top, end: CGFloat
        var gap: CGFloat { height - end }
        var window: CGFloat { end - top }
    }

    fileprivate func moved(from old: Reach, to new: Reach) {
        guard new.height > 0 else { return }
        now = new
        let sameWindow = abs(new.window - old.window) < 0.5
        // A page that is opening can settle a little by itself, and a bounce at the end goes up too.
        // However slowly a person scrolls up, the next line must not take the page away from them.
        // The page can also get shorter in the same step, when rows turn out smaller than expected.
        // Nor is it the person when the page was further down, and goes up to an end it was at or sent to a moment ago.
        // Any other way up can be a person: macOS 15 says so only after the page has moved.
        let time = ContinuousClock.now
        if old.top != new.top, time - jumped < .milliseconds(500), Self.scrollKeyIsRecent() { lastKeyScroll = time }
        ends.removeAll { time - $0.at > .milliseconds(500) }
        crossed = ends.contains { abs(new.top - $0.top) < 1 && old.top - $0.top > 1 }
            && time - lastLiveScroll > .seconds(1) && !Self.scrollKeyIsRecent()
        // A line that arrives makes the way to the end long. Only a move of more than a point is then someone's.
        if new.gap > 1, new.top < old.top, new.gap > old.gap, sameWindow, old.gap > -0.5, !crossed,
           new.gap > 24 && old.top - new.top > 1.5 || ContinuousClock.now - lastLiveScroll < .seconds(1) || Self.scrollKeyIsRecent() {
            follows = false
            left = true
        } else if new.gap <= 1 || new.gap <= 24 && (!left || new.top > old.top && new.height == old.height) {
            follows = true
            left = false
            if new.top != old.top { ends.append((time, new.top)) }
        } else if !follows, abs(old.gap) <= 1, new.height > old.height, ContinuousClock.now - lastJump > .seconds(1) {
            // The app brought something into view that was already there, so the page never left the end.
            follows = true
            left = false
        }
    }

    /// Where the page was before the window changed, once or several times closely. A scroll by the person starts again.
    private var before: (start: ContinuousClock.Instant, last: ContinuousClock.Instant, reach: Reach)?

    /// Tests read here what the system reported.
    static var trace: ((String) -> Void)?

    /// The place to go back to when a new height of the window moved the page. macOS 15 keeps the end of the view
    /// about where it was, so a row more in the task strip pushed up what someone was reading.
    /// On macOS 15.8 the window got 22 points shorter, and a moment later the page moved by 27. Either can come first.
    fileprivate func pushed(from old: Reach, to new: Reach) -> CGFloat? {
        let time = ContinuousClock.now
        guard time - jumped > .milliseconds(500) else { return nil }
        // A reply that only grows below is no change here, and must not keep an old place alive.
        if abs(new.window - old.window) < 0.5, abs(new.top - old.top) < 0.1 { return nil }
        // On macOS 27 AppKit tells of a person's scroll a moment before the page has moved.
        if let known = before, time - known.last < .milliseconds(300), lastLiveScroll < known.start - .milliseconds(100), !Self.scrollKeyIsRecent() {
            // Only the window keeps the old place alive. Steps someone makes later are theirs.
            if abs(new.window - old.window) >= 0.5 { before?.last = time }
        } else {
            before = (time, time, old)
        }
        guard let from = before?.reach, isReadingBack else { return nil }
        // Shorter pushes up, higher pushes down, and by little more than the window changed.
        let shorter = from.window - new.window, moved = new.top - from.top
        return abs(moved) >= 1 && moved * shorter > 0 && abs(moved) <= abs(shorter) * 1.5 ? from.top : nil
    }

    /// Where the page has to go. `GrowthFollower` scrolls there when it sees a new one.
    /// Without a place, that is the end.
    fileprivate struct Wanted: Equatable { var back: CGFloat? = nil, turn: Int }
    private var turn = 0
    private var home: CGFloat = 0
    private var askedFor: CGFloat?
    private var nudge: CGFloat = 0.5

    /// The person or the app can have gone elsewhere since. The page can also have grown again: going to the end it had
    /// would then go up, and look like the person leaving.
    fileprivate func destination(_ wanted: Wanted) -> CGFloat? {
        guard wanted.turn == turn, let now else { return nil }
        if let back = wanted.back { return isReadingBack ? back : nil }
        // A place, not the edge: a position that already is the edge doesn't scroll again. Nor does the same place,
        // so every other time it is half a point less, which is not seen.
        guard follows, gap > 1 else { return nil }
        let end = now.height - now.window - (turn % 2 == 0 ? 0 : 0.5)
        ends.append((.now, end))
        Self.trace?("to the end \(end)")
        return end
    }

    // Both wait for the layout to end, and neither scrolls by itself. A scroll in a layout, or one from outside
    // `onChange` in the same update as a new message, can make SwiftUI lay out the page forever.

    fileprivate func goBack(to top: CGFloat, _ want: @escaping (Wanted) -> Void) {
        let asked = ContinuousClock.now
        wayBack?.cancel()
        wayBack = Task {
            guard !Task.isCancelled, isReadingBack, lastLiveScroll < asked else { return }
            // The same place as last time would not scroll again. Half a point up or down is not seen.
            if let last = askedFor, abs(top - last) <= 1 { nudge = -nudge; askedFor = home + nudge } else { home = top; askedFor = top }
            turn += 1
            want(Wanted(back: askedFor ?? top, turn: turn))
        }
    }

    fileprivate func catchUp(_ want: @escaping (Wanted) -> Void) {
        catchUp?.cancel()
        catchUp = Task {
            let asked = ContinuousClock.now
            // Once more a little later, when the page did not get there. macOS 15 can lose a scroll in a busy moment.
            for wait in [0, 100, 200] {
                if wait > 0 { try? await Task.sleep(for: .milliseconds(wait)) }
                // Leaving the end cancels this, or the next change of the page does with its own.
                guard !Task.isCancelled, follows, gap > 1, wait == 0 || lastLiveScroll < asked && !Self.scrollKeyIsRecent() else { return }
                turn += 1
                want(Wanted(turn: turn))
                Self.trace?("catch up")
            }
        }
    }
}

/// Keeps the end of a page in view while the page grows, once it was in view and until the person scrolls up.
private struct GrowthFollower: ViewModifier {
    @Binding var position: ScrollPosition
    let place: PagePlace
    let systemDoes: Bool
    @State private var wanted: PagePlace.Wanted?

    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: PagePlace.Reach.self) {
            PagePlace.Reach(height: $0.contentSize.height, top: $0.visibleRect.minY, end: $0.visibleRect.maxY)
        } action: { old, new in
            place.moved(from: old, to: new)
            if !systemDoes, place.follows, new.gap > 1, new.height > old.height || place.crossed || abs(new.window - old.window) >= 0.5 {
                place.catchUp { wanted = $0 }
            } else if !systemDoes, let top = place.pushed(from: old, to: new) {
                place.goBack(to: top) { wanted = $0 }
                PagePlace.trace?("back to \(top)")
            }
            PagePlace.trace?("top \(old.top) → \(new.top), end \(old.end) → \(new.end), height \(old.height) → \(new.height), back \(place.isReadingBack)")
        }
        .onChange(of: wanted) { if let top = wanted.flatMap(place.destination) { position.scrollTo(y: top) } }
        // Sent for a trackpad, a wheel and the scroll bar, and not for what the app does.
        .onReceive(NotificationCenter.default.publisher(for: NSScrollView.didLiveScrollNotification)) { _ in place.lastLiveScroll = .now }
    }
}

extension View {
    /// `defaultScrollAnchor` does this on macOS 27, and not on macOS 15 for a reply that grows. Then only `place` is kept.
    func followsGrowth(_ position: Binding<ScrollPosition>, place: PagePlace, systemDoes: Bool = ConversationView.isCurrentSystem) -> some View {
        modifier(GrowthFollower(position: position, place: place, systemDoes: systemDoes))
    }
}
