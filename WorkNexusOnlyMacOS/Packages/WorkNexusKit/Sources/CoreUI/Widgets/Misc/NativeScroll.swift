/// Not in the Flutter app.
import AppKit
import SwiftUI

/// A vertical scroll view scrolled by AppKit instead of by SwiftUI, for content of any kind: it shows what
/// `ScrollView { LazyVStack(spacing: spacing) { content }.padding(insets) }` shows.
///
/// As `NativeRowList` and `BottomRowList`, AppKit moves a hosting view that holds the content, so a swipe scrolls off
/// the main thread and SwiftUI hears of a scroll only when other rows are needed. The rows are the views `content` is
/// made of (each view of a `ForEach`, each view listed): those near what shows are drawn and measured, the others
/// counted for a guess (`RowHeights`), as a lazy stack has it. The last view is drawn only as the list gets to it: one
/// that loads more when it appears still does so there, not screens ahead. Content that is one view (a page in a
/// `VStack`) is one row, drawn whole.
///
/// The content lives in a hosting view of its own: the environment reaches it, preferences do not leave it, and a
/// `ScrollViewReader` around it finds nothing to scroll.
public struct NativeScroll<Content: View>: View {
    private let spacing: CGFloat
    private let insets: EdgeInsets
    private let showsIndicators: Bool
    private let reach: RowWindowing.Reach
    private let content: Content
    @State private var window: PileWindow

    /// `spacing`: the room between two rows; `insets`: the room around them all.
    public init(spacing: CGFloat = 0, insets: EdgeInsets = EdgeInsets(), showsIndicators: Bool = true,
                reach: RowWindowing.Reach = .stack, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.insets = insets
        self.showsIndicators = showsIndicators
        self.reach = reach
        self.content = content()
        _window = State(initialValue: PileWindow(drawing: 0..<reach.first, endHeld: true))
    }

    public var body: some View {
        // An island: an update of the rows asks the window's hosting view for a layout, which must end here.
        LayoutIsland {
            // The room under each row is counted with the row, the last one's too: taken off the room under them all.
            NativeScrollHost(topInset: insets.top, bottomInset: max(0, insets.bottom - spacing), showsIndicators: showsIndicators,
                             reach: reach, window: window,
                             document: StackDocument(content: content, window: window, spacing: spacing,
                                                     leading: insets.leading, trailing: insets.trailing))
        }
    }
}

/// The rows drawn, each where it lies under the start of the content.
private struct StackDocument<Content: View>: View {
    let content: Content
    let window: PileWindow
    let spacing: CGFloat
    let leading: CGFloat, trailing: CGFloat
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Group(subviews: content) { rows in
            let ids = rows.map { AnyHashable($0.id) }
            let range = window.drawn(of: rows.count)
            // Which rows there are is part of what the pile is laid out by: rows that came or went above those drawn
            // move them, though the drawn ones are the same views.
            RowPile(heights: window.rows(ids), revision: window.revision &+ ids.hashValue, scale: displayScale,
                    fromStart: true, spacing: spacing) {
                ForEach(rows[range]) { row in row.layoutValue(key: PileRowID.self, value: AnyHashable(row.id)) }
            }
        }
        .padding(EdgeInsets(top: 0, leading: leading, bottom: 0, trailing: trailing))
    }
}

private struct NativeScrollHost<Document: View>: NSViewRepresentable {
    let topInset: CGFloat, bottomInset: CGFloat
    let showsIndicators: Bool
    let reach: RowWindowing.Reach
    let window: PileWindow
    let document: Document

    func makeCoordinator() -> NativeScroller { NativeScroller(window: window, reach: reach) }

    func makeNSView(context: Context) -> NSScrollView { context.coordinator.scrollView }

    func updateNSView(_ view: NSScrollView, context: Context) {
        // The rows live in a hosting view of their own, which the environment does not reach by itself.
        context.coordinator.update(topInset: topInset, bottomInset: bottomInset, showsIndicators: showsIndicators,
                                   document: AnyView(document.environment(\.self, context.environment)),
                                   transaction: context.transaction)
    }

    /// All the room offered. Without this SwiftUI asks the scroll view for a size of its own, through Auto Layout.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        let size = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 320, height: 480))
        return CGSize(width: size.width.isFinite ? size.width : 320, height: size.height.isFinite ? size.height : 480)
    }
}
