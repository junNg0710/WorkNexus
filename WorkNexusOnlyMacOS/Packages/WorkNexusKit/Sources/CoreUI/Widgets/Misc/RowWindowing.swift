/// Not in the Flutter app.
import CoreGraphics

/// The rows a list scrolled by AppKit (`NativeRowList`, `BottomRowList`) draws around the rows that show.
///
/// Making a row is the one thing a scroll still costs SwiftUI, and several rows made in one frame is a frame lost. So
/// while the list scrolls only the rows about to show are added, a couple at a time; once it rests, rows are added in
/// small lots until some screens each way are drawn - and scrolling over those costs nothing at all.
public enum RowWindowing {
    /// How far around the rows showing a list draws.
    public struct Reach: Sendable {
        /// Drawn before a row has been measured, and the least kept each way at rest.
        public var first = 24
        /// While scrolling: the rows kept drawn beyond those showing, each way, and how many more are added at a time.
        public var near = 2, step = 2
        /// While scrolling: the screens of rows kept drawn ahead, on the side the list moves toward. AppKit scrolls
        /// over drawn rows without the main thread, so this is how long the main thread may be busy before a scroll
        /// has to wait for it.
        public var leadScreens = 0
        /// At rest: the screens of rows drawn each way, and how many rows one lot adds (no more than a frame can make
        /// beside whatever else is animating).
        public var screens = 6, lot = 2

        /// Rows of one small height: a list of chats.
        public static let list = Reach()
        /// Rows that are each a good part of the screen, and dear to make: a chat's messages.
        public static let tall = Reach(first: 10, leadScreens: 1, screens: 3, lot: 1)
        /// Rows of any kind, a handful to a screen: cards of a board, rows of a table (`NativeScroll`).
        public static let stack = Reach(first: 16, leadScreens: 1, screens: 3, lot: 2)
    }

    /// The rows showing between `top` and `bottom` of a content whose rows are all `rowHeight` tall.
    public static func visible(top: CGFloat, bottom: CGFloat, rowHeight: CGFloat, count: Int) -> Range<Int> {
        guard rowHeight > 0, count > 0 else { return 0..<0 }
        let first = min(count, max(0, Int((top / rowHeight).rounded(.down))))
        let last = min(count, max(first, Int((bottom / rowHeight).rounded(.up))))
        return first..<last
    }

    /// The most rows drawn around `visible`: what the list comes to at rest.
    public static func wanted(visible: Range<Int>, count: Int, reach: Reach = .list) -> Range<Int> {
        let far = max(reach.first, visible.count * reach.screens)
        return max(0, visible.lowerBound - far) ..< min(count, visible.upperBound + far)
    }

    /// While scrolling: `drawn`, stretched by a step where the rows showing come near its end, and never past `wanted`.
    /// `toward`: the side the list moves to (below zero the first rows, above zero the last, zero neither).
    public static func scrolling(drawn: Range<Int>, visible: Range<Int>, count: Int, reach: Reach = .list, toward: Int = 0) -> Range<Int> {
        let most = wanted(visible: visible, count: count, reach: reach)
        let lead = max(reach.near, visible.count * reach.leadScreens)
        let low = max(0, visible.lowerBound - (toward < 0 ? lead : reach.near))
        let high = min(count, visible.upperBound + (toward > 0 ? lead : reach.near))
        // Nothing drawn is near what shows (a jump, or a shorter list): start again around it.
        guard drawn.lowerBound < high, drawn.upperBound > low else { return max(0, low - reach.step) ..< min(count, high + reach.step) }
        let from = drawn.lowerBound <= low ? drawn.lowerBound : max(0, low - reach.step)
        let to = drawn.upperBound >= high ? drawn.upperBound : min(count, high + reach.step)
        return max(from, most.lowerBound) ..< min(to, most.upperBound)
    }

    /// At rest: `drawn` with one more lot of rows toward `wanted`, shared between its two ends; `wanted` itself once
    /// it is all drawn (what lies beyond it is let go).
    public static func resting(drawn: Range<Int>, visible: Range<Int>, count: Int, reach: Reach = .list) -> Range<Int> {
        let most = wanted(visible: visible, count: count, reach: reach)
        let base = scrolling(drawn: drawn, visible: visible, count: count, reach: reach)
        let below = max(0, base.lowerBound - most.lowerBound), above = max(0, most.upperBound - base.upperBound)
        guard below + above > 0 else { return most }
        let down = min(below, above > 0 ? reach.lot / 2 : reach.lot), up = min(above, reach.lot - down)
        return base.lowerBound - down ..< base.upperBound + up
    }
}
