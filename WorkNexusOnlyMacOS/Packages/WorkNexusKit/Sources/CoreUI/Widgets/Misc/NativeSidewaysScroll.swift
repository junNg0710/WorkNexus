/// Not in the Flutter app.
import AppKit
import SwiftUI

/// A horizontal scroll view scrolled by AppKit: it shows what `ScrollView(.horizontal) { content }` shows, the content
/// as wide as it wants to be and as tall as the room.
///
/// It is there for the lists inside it (`NativeScroll`: the columns of a board, the rows of a table). AppKit scrolls a
/// list off the main thread only if every scroll view around it could be scrolled so too, and SwiftUI's own cannot -
/// under one, a column is scrolled on the main thread whatever it is made of. This one can, and is.
///
/// As with `NativeScroll`, the content lives in a hosting view of its own: the environment reaches it, preferences do
/// not leave it.
public struct NativeSidewaysScroll<Content: View>: View {
    private let showsIndicators: Bool
    private let content: Content
    @State private var width = SidewaysWidth()

    public init(showsIndicators: Bool = true, @ViewBuilder content: () -> Content) {
        self.showsIndicators = showsIndicators
        self.content = content()
    }

    public var body: some View {
        // An island: an update of the content asks the window's hosting view for a layout, which must end here.
        LayoutIsland {
            SidewaysHost(showsIndicators: showsIndicators, width: width, document: SidewaysMeasure(width: width) { content })
        }
    }
}

/// How wide the content of a `NativeSidewaysScroll` wants to be, as its layout found it.
final class SidewaysWidth {
    var wanted: CGFloat = 0
}

/// Gives the content the width it asks for at the room's height, from the leading edge, and notes that width.
private struct SidewaysMeasure: Layout {
    let width: SidewaysWidth

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var wanted: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: nil, height: bounds.height))
            wanted = max(wanted, size.width)
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(width: size.width, height: bounds.height))
        }
        width.wanted = wanted
    }
}

private struct SidewaysHost<Document: View>: NSViewRepresentable {
    let showsIndicators: Bool
    let width: SidewaysWidth
    let document: Document

    func makeCoordinator() -> SidewaysScroller { SidewaysScroller(width: width) }

    func makeNSView(context: Context) -> NSScrollView { context.coordinator.scrollView }

    func updateNSView(_ view: NSScrollView, context: Context) {
        // The content lives in a hosting view of its own, which the environment does not reach by itself.
        context.coordinator.update(showsIndicators: showsIndicators, document: AnyView(document.environment(\.self, context.environment)),
                                   transaction: context.transaction)
    }

    /// All the room offered. Without this SwiftUI asks the scroll view for a size of its own, through Auto Layout.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        let size = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 480, height: 320))
        return CGSize(width: size.width.isFinite ? size.width : 480, height: size.height.isFinite ? size.height : 320)
    }
}

/// The AppKit side of a `NativeSidewaysScroll`: its scroll view, and the size of the content.
@MainActor
final class SidewaysScroller: NSObject {
    /// A scroll view of AppKit's own: one that takes the wheel itself would have to say it may still be scrolled off
    /// the main thread (see `BoostedScrollView`).
    let scrollView = NSScrollView()
    private let clip = QuietClipView()
    private let host = QuietHostingView(rootView: AnyView(EmptyView()))
    private let width: SidewaysWidth
    private var resizing = false

    init(width: SidewaysWidth) {
        self.width = width
        super.init()
        clip.drawsBackground = false
        scrollView.contentView = clip
        scrollView.drawsBackground = false
        scrollView.hasHorizontalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.verticalScrollElasticity = .none
        scrollView.automaticallyAdjustsContentInsets = false
        host.sizingOptions = []
        scrollView.documentView = host
        clip.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(clipResized), name: NSView.frameDidChangeNotification, object: clip)
        host.onLaidOut = { [weak self] in self?.resize() }
    }

    /// `transaction`: the one the owner is updated in, so that what it animates is animated in the content too.
    func update(showsIndicators: Bool, document: AnyView, transaction: Transaction) {
        if scrollView.hasHorizontalScroller != showsIndicators { scrollView.hasHorizontalScroller = showsIndicators }
        withTransaction(transaction) { host.rootView = document }
        resize()
    }

    @objc private func clipResized() { resize() }

    /// The content is as wide as it wants to be, the room at least, and as tall as the room.
    private func resize() {
        guard !resizing else { return }
        resizing = true
        let size = NSSize(width: max(width.wanted.rounded(.up), clip.bounds.width), height: clip.bounds.height)
        if host.frame.size != size { host.setFrameSize(size) }
        resizing = false
    }
}
