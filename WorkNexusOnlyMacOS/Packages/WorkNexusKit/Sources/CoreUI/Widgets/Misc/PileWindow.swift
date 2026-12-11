/// Not in the Flutter app.
import AppKit
import Observation

/// Which rows a `BottomRowList` or a `NativeScroll` draws, and how tall its rows are.
@MainActor @Observable
final class PileWindow {
    private(set) var range: Range<Int>
    /// Changes when the rows did: the drawn ones are placed again.
    private(set) var revision = 0
    @ObservationIgnored let heights = RowHeights()

    /// The reader is moving the list: its rows take no pointer meanwhile.
    private(set) var inHand = false

    /// The rows turned out to be others than `heights` knew (see `rows(_:)`).
    @ObservationIgnored var onRows: () -> Void = {}

    /// The last row is left undrawn until the list gets to it. What stands at the end of a list often loads more on
    /// appearing (a column's next page), and must appear when a lazy stack would show it: not screens ahead.
    private(set) var endHeld: Bool

    init(drawing range: Range<Int> = 0..<0, endHeld: Bool = false) {
        self.range = range
        self.endHeld = endHeld
    }

    func holdEnd(_ on: Bool) { if on != endHeld { endHeld = on } }

    /// The rows drawn, of `count` there are.
    func drawn(of count: Int) -> Range<Int> { range.clamped(to: 0 ..< (endHeld && count > 1 ? count - 1 : count)) }

    func draw(_ rows: Range<Int>) { if rows != range { range = rows } }
    func rowsChanged() { revision += 1 }
    func hand(_ on: Bool) { if on != inHand { inHand = on } }

    /// The heights, for the rows `ids` - which a `NativeScroll` learns only as its content is drawn. Nothing observed
    /// changes here: this is called from inside that drawing.
    func rows(_ ids: [AnyHashable]) -> RowHeights {
        if ids != heights.ids {
            heights.setRows(ids)
            onRows()
        }
        return heights
    }
}

/// The content of a `BottomRowList`: as tall as all its rows, and not flipped - AppKit counts a scroll of it from its
/// lower edge, so the list stays where it is, counted from its end, when rows are added or grow above.
final class PileContent: NSView {
    /// A `NativeScroll` counts from the start of the content: flipped, as AppKit then counts a scroll of it.
    private let fromStart: Bool

    init(fromStart: Bool = false) {
        self.fromStart = fromStart
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not made from a nib") }

    override var isFlipped: Bool { fromStart }

    /// Where the rows that are drawn lie: AppKit scrolls over these without the main thread (see `QuietHostingView`).
    var drawn: () -> NSRect = { .zero }

    override func prepareContent(in rect: NSRect) { preparedContentRect = ready }

    func noteReady() { if preparedContentRect != ready { preparedContentRect = ready } }

    private var ready: NSRect {
        let rows = drawn().intersection(bounds), showing = visibleRect.intersection(bounds)
        return showing.isEmpty ? rows : rows.union(showing)
    }

    /// How tall the hosting view is for a content `total` tall: at least that, in steps of `hostStep`. The rows hang
    /// from its lower edge, which is the content's. Were it exactly as tall as the content, each row measured above
    /// (the content changes height with every one while scrolling up) would move every row drawn inside it, and have
    /// SwiftUI lay the whole of it out twice.
    static func hostHeight(for total: CGFloat, now: CGFloat) -> CGFloat {
        if now >= total, now - total < 2 * hostStep { return now }
        return ((total / hostStep).rounded(.down) + 1) * hostStep
    }

    static let hostStep: CGFloat = 4096
}
