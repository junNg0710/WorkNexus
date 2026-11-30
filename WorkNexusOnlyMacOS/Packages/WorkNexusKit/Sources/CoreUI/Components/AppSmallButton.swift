import SwiftUI

/// Not in the Flutter app (its small buttons answer over their `InkWell`'s padding).
/// A plain button with a small label — a glyph, a word: it answers a click `outset` beyond the label each way
/// (`spacing.s6` when nil) and takes no more room than the label.
///
/// A SwiftUI button answers only inside its own bounds, and a content shape larger than its label is ignored. So the
/// label is grown, and the room taken back outside the button. Not for buttons stacked closer than twice the outset:
/// their regions would lie over each other and the later one would take the click.
public struct AppSmallButton<Label: View>: View {
    @Environment(\.appTheme) private var theme
    private let outset: CGFloat?
    private let action: () -> Void
    private let label: Label

    public init(outset: CGFloat? = nil, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.outset = outset; self.action = action; self.label = label()
    }

    public var body: some View {
        let reach = outset ?? theme.spacing.s6
        Button(action: action) { label.padding(reach).contentShape(Rectangle()) }.buttonStyle(.plain).padding(-reach)
    }
}

extension AppSmallButton where Label == Text {
    /// A button of one word or phrase.
    public init(_ title: String, outset: CGFloat? = nil, action: @escaping () -> Void) {
        self.init(outset: outset, action: action) { Text(title) }
    }
}
