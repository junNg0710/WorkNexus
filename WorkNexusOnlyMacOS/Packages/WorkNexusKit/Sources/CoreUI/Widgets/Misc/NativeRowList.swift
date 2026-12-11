/// Not in the Flutter app.
import AppKit
import SwiftUI

/// A list of rows of one height, scrolled by AppKit instead of by SwiftUI.
///
/// A SwiftUI `ScrollView` takes every frame of a scroll through its view graph, and the window's hosting view is laid
/// out and drawn again each time: on a busy window, most of what the main thread does while a list scrolls. Here an
/// `NSScrollView` moves a hosting view that holds the rows (`QuietHostingView`), and SwiftUI hears of a scroll only when
/// other rows are needed: some screens of rows around those showing are drawn (`RowWindowing`), and scrolling over
/// them costs it nothing. Rows that are drawn update as in any SwiftUI view.
///
/// The rows must all be one height: it is measured from the rows drawn, and places the others.
public struct NativeRowList<Item: Identifiable, Row: View>: View {
    private let items: [Item]
    private let reveal: Item.ID?
    private let row: (Item) -> Row
    @State private var window = RowWindow()

    /// `reveal`: the row brought into view when this changes (the one the keyboard moved to).
    public init(_ items: [Item], reveal: Item.ID? = nil, @ViewBuilder row: @escaping (Item) -> Row) {
        self.items = items
        self.reveal = reveal
        self.row = row
    }

    public var body: some View {
        // An island: an update of the rows asks the window's hosting view for a layout, which must end here.
        LayoutIsland {
            NativeRowScroll(count: items.count, reveal: reveal.map { AnyHashable($0) },
                            revealIndex: reveal.flatMap { id in items.firstIndex { $0.id == id } }, window: window,
                            document: RowDocument(items: items, window: window, row: row))
        }
    }
}

/// The rows drawn, placed where they stand among all the rows.
private struct RowDocument<Item: Identifiable, Row: View>: View {
    let items: [Item]
    let window: RowWindow
    let row: (Item) -> Row

    var body: some View {
        let range = window.range.clamped(to: 0..<items.count)
        VStack(spacing: 0) {
            Color.clear.frame(height: CGFloat(range.lowerBound) * window.rowHeight)
            VStack(spacing: 0) {
                ForEach(items[range]) { row($0) }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { window.measured(rows: range.count, height: $0) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct NativeRowScroll<Document: View>: NSViewRepresentable {
    let count: Int
    let reveal: AnyHashable?
    let revealIndex: Int?
    let window: RowWindow
    let document: Document

    func makeCoordinator() -> NativeRowScroller { NativeRowScroller(window: window) }

    func makeNSView(context: Context) -> NSScrollView { context.coordinator.scrollView }

    func updateNSView(_ view: NSScrollView, context: Context) {
        // The rows live in a hosting view of their own, which the environment does not reach by itself.
        context.coordinator.update(count: count, document: AnyView(document.environment(\.self, context.environment)),
                                   reveal: reveal, revealIndex: revealIndex)
    }

    /// All the room offered. Without this SwiftUI asks the scroll view for a size of its own, through Auto Layout.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        let size = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 480))
        return CGSize(width: size.width.isFinite ? size.width : 320, height: size.height.isFinite ? size.height : 480)
    }
}
