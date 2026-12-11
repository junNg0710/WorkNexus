/// Not in the Flutter app.
import SwiftUI

/// Names the row a view of a `RowPile` draws.
struct PileRowID: LayoutValueKey {
    static let defaultValue: AnyHashable? = nil
}

/// Places the rows drawn of a `BottomRowList` where `heights` says they lie, counted from the end of the content, and
/// tells it how tall each turned out (a `NativeScroll` has them counted from the start). A stack would do, between two spacers for the rows not drawn - but then a row that
/// turns out taller than its guess pushes down every row under it for a frame, until the scroll is put right.
struct RowPile: Layout {
    let heights: RowHeights
    /// Changes when the rows did, or what lies under the drawn ones: SwiftUI then places them again.
    let revision: Int
    /// Points to a pixel: rows are placed on whole pixels, as a stack places them.
    let scale: CGFloat
    /// A `NativeScroll` counts from the start of the content instead, and leaves `spacing` under each row (counted as
    /// part of the row).
    var fromStart = false
    var spacing: CGFloat = 0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let offered = ProposedViewSize(width: bounds.width, height: nil)
        // All measured first: a row lies above everything under it.
        for subview in subviews {
            guard let id = subview[PileRowID.self] else { continue }
            heights.measure(id, height: subview.sizeThatFits(offered).height + spacing)
        }
        for subview in subviews {
            guard let id = subview[PileRowID.self], let index = heights.index(of: id) else { continue }
            let height = heights.height(index)
            let top = fromStart ? bounds.minY + heights.above(index) : bounds.maxY - heights.below(index) - height
            // In the middle, as a stack puts a row narrower than itself.
            subview.place(at: CGPoint(x: bounds.midX, y: (top * scale).rounded() / scale), anchor: .top,
                          proposal: ProposedViewSize(width: bounds.width, height: height - spacing))
        }
    }
}
