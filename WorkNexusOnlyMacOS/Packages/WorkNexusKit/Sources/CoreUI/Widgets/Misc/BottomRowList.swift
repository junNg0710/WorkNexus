/// Not in the Flutter app.
import AppKit
import SwiftUI

/// Where a `BottomRowList` is scrolled.
public struct BottomRowGeometry: Equatable, Sendable {
    /// From the top of the content to the top of what shows.
    public var offset: CGFloat = 0
    public var content: CGFloat = 0
    public var container: CGFloat = 0

    public init() {}
    public init(offset: CGFloat, content: CGFloat, container: CGFloat) {
        self.offset = offset; self.content = content; self.container = container
    }
}

/// What a `BottomRowList` tells its owner. Each comes a turn of the run loop after what it reports, never from inside
/// a layout or an update of the views.
public struct BottomRowEvents {
    /// The rows at least a tenth on screen, and whether the end of the content (the room under the last row) is.
    public var showing: (Set<AnyHashable>, Bool) -> Void = { _, _ in }
    public var geometry: (BottomRowGeometry) -> Void = { _ in }
    /// The reader starts or stops moving the list: a swipe with its glide, the wheel.
    public var scrolling: (Bool) -> Void = { _ in }
    /// The reader took the list in hand: once a swipe, once a turn of the wheel.
    public var hand: () -> Void = {}

    public init() {}
}

/// What the owner of a `BottomRowList` holds to send the list somewhere.
@MainActor
public final class BottomRowController {
    weak var scroller: BottomRowScroller?

    public init() {}

    /// To the end of the content, gliding there in `duration` when the rows on the way are drawn.
    public func scrollToEnd(over duration: TimeInterval? = nil) { scroller?.scrollToEnd(over: duration) }

    /// Brings the row `id` to `anchor` of the room (0 its top, 1 its bottom), by the same point of the row. The row is
    /// kept there for a moment, while the rows around it are drawn and measured.
    public func scroll(to id: AnyHashable, anchor: CGFloat, over duration: TimeInterval? = nil) {
        scroller?.scroll(to: id, anchor: anchor, over: duration)
    }
}

/// A list of rows of any height that holds on to its end, scrolled by AppKit instead of by SwiftUI: a chat's messages.
///
/// As `NativeRowList`, AppKit moves a hosting view that holds the rows and SwiftUI hears of a scroll only when other rows
/// are needed, so a swipe scrolls off the main thread. Here the rows are as tall as they turn out: those drawn are
/// measured, the others counted for a guess (`RowHeights`), and everything is counted from the end of the content. So the
/// list opens at its end and stays there as rows come in or grow; scrolled away, it stays on the rows it shows when rows
/// are added above or measured anywhere.
public struct BottomRowList<Data: RandomAccessCollection, Row: View>: View where Data.Element: Identifiable {
    private let items: Data
    private let controller: BottomRowController
    private let events: BottomRowEvents
    private let topInset: CGFloat, bottomInset: CGFloat
    private let row: (Data.Element) -> Row
    @State private var window = PileWindow()

    /// `topInset`, `bottomInset`: the room above the first row and under the last.
    public init(_ items: Data, controller: BottomRowController, events: BottomRowEvents = BottomRowEvents(),
                topInset: CGFloat = 0, bottomInset: CGFloat = 0, @ViewBuilder row: @escaping (Data.Element) -> Row) {
        self.items = items
        self.controller = controller
        self.events = events
        self.topInset = topInset
        self.bottomInset = bottomInset
        self.row = row
    }

    public var body: some View {
        PileScroll(ids: items.map { AnyHashable($0.id) }, topInset: topInset, bottomInset: bottomInset, window: window,
                   controller: controller, events: events, document: PileDocument(items: Array(items), window: window, row: row))
    }
}

/// The rows drawn, each where it lies above the end of the content.
private struct PileDocument<Item: Identifiable, Row: View>: View {
    let items: [Item]
    let window: PileWindow
    let row: (Item) -> Row
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let range = window.range.clamped(to: 0..<items.count)
        RowPile(heights: window.heights, revision: window.revision, scale: displayScale) {
            ForEach(items[range]) { item in row(item).layoutValue(key: PileRowID.self, value: AnyHashable(item.id)) }
        }
        .modifier(PileHandGate(window: window))
    }
}

/// The rows take no pointer while the reader moves the list: a row left under a still pointer would keep what it shows
/// on hover as it scrolls away. Only this observes it, so a scroll starting or stopping draws no row again.
private struct PileHandGate: ViewModifier {
    let window: PileWindow
    func body(content: Content) -> some View { content.allowsHitTesting(!window.inHand) }
}

private struct PileScroll<Document: View>: NSViewRepresentable {
    let ids: [AnyHashable]
    let topInset: CGFloat, bottomInset: CGFloat
    let window: PileWindow
    let controller: BottomRowController
    let events: BottomRowEvents
    let document: Document

    func makeCoordinator() -> BottomRowScroller { BottomRowScroller(window: window, reach: .tall) }

    func makeNSView(context: Context) -> NSScrollView { context.coordinator.scrollView }

    func updateNSView(_ view: NSScrollView, context: Context) {
        let scroller = context.coordinator
        scroller.events = events
        controller.scroller = scroller
        // The rows live in a hosting view of their own, which the environment does not reach by itself.
        scroller.update(ids: ids, topInset: topInset, bottomInset: bottomInset,
                        document: AnyView(document.environment(\.self, context.environment)))
    }

    /// All the room offered. Without this SwiftUI asks the scroll view for a size of its own, through Auto Layout.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        let size = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 480))
        return CGSize(width: size.width.isFinite ? size.width : 320, height: size.height.isFinite ? size.height : 480)
    }
}
