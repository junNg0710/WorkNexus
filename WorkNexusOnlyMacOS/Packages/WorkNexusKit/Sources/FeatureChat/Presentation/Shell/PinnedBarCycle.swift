/// Ported from: tbchat lib/features/im/chat/pinned_message/presentation/widgets/pinned_banner_widget.dart (the rolling)
import Foundation

/// Which pinned message the bar under the chat header shows, and the one it rolls to next. As in tbchat: the newest pin
/// first, the next one every `rollEvery` seconds (round and round), back to the newest whenever the number of pins changes.
struct PinnedBarCycle: Equatable {
    /// How long one pin stays before the next slides up (tbchat `rollingDuration`).
    static let rollEvery: TimeInterval = 3
    /// How long the slide takes (tbchat's banner animation).
    static let slideDuration: TimeInterval = 0.3
    /// The "+N" beside the pin counts at most this many others.
    static let moreCap = 99

    private(set) var count = 0
    private(set) var index = 0

    /// More than one pin: the bar rolls.
    var rolls: Bool { count > 1 }

    /// The pin that slides in next; nil with one pin or none.
    var next: Int? { rolls ? (index + 1) % count : nil }

    /// Takes the number of pins now. A different number starts again at the newest pin (a pin added or removed); the same
    /// number keeps the place (only what the pins say changed).
    mutating func update(count: Int) {
        let count = max(count, 0)
        guard count != self.count else { return }
        self.count = count
        index = 0
    }

    /// The next pin is shown (after the newest-but-last comes the newest again).
    mutating func advance() {
        guard rolls else { return }
        index = (index + 1) % count
    }

    /// The bar's order of `pinnedMessageIds` (pinned order, oldest first): the newest pin first, as the pinned panel.
    static func order(_ pinnedMessageIds: [Int]) -> [Int] { pinnedMessageIds.reversed() }

    /// The number on the "+N" pill: the pins besides the one shown, at most `moreCap`.
    static func more(_ count: Int) -> Int { min(max(count - 1, 0), moreCap) }

    /// Whether the bar shows: something is pinned and it is not the set the user closed the bar for (it comes back as soon
    /// as the pins change).
    static func shows(_ ids: [Int], dismissed: [Int]?) -> Bool { !ids.isEmpty && ids != dismissed }
}
