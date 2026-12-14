/// Not in the Flutter app.
import AppKit
import SwiftUI

/// A clip view that says when it is moving its document for a scroll (see `QuietHostingView`).
public final class QuietClipView: NSClipView {
    /// True for as long as the document is being moved.
    public private(set) var isMoving = false
    /// Runs after each move, once `isMoving` is false again.
    public var onMoved: () -> Void = {}

    override public func scroll(to newOrigin: NSPoint) { move { super.scroll(to: newOrigin) } }

    /// A scroll that is animated sets the origin without `scroll(to:)`.
    override public func setBoundsOrigin(_ newOrigin: NSPoint) { move { super.setBoundsOrigin(newOrigin) } }

    private func move(_ work: () -> Void) {
        let nested = isMoving
        isMoving = true
        work()
        isMoving = nested
        if !nested { onMoved() }
    }
}

/// SwiftUI content for an AppKit scroll view to scroll, at no cost to SwiftUI.
///
/// A hosting view watches where it lies in its window and asks for a layout whenever that changes: as a scroll view's
/// document, on every frame of a scroll. The request also climbs to the window's own hosting view (as "a subview's
/// constraints changed"), which then lays out and draws the whole window again - measured on a chat, most of what the
/// main thread does in a frame of scrolling, for a movement that changes nothing SwiftUI draws.
///
/// So what it asks for while the clip view moves the document is dropped: a layout, and an update of its constraints
/// (the request that climbs). Anything else that changes the content still asks and is drawn, and brings SwiftUI up to
/// date on where the content lies; after a scroll with nothing else happening the owner calls `settle()` for that (a
/// hover or a pop-up needs it).
///
/// Only what the move itself asks for may be dropped. Dropping every update of the constraints (to keep the window's
/// hosting view out of it altogether) stops animations in the content: the fill of a row just picked never arrived, and
/// the view asked for a layout on every frame from then on.
///
/// It also lets AppKit scroll it without the main thread ("responsive scrolling"), which is what a list on the Mac feels
/// light by: the content follows the fingers whatever the app is busy with. Two things a hosting view does not do by
/// itself: say it may be scrolled so (`isCompatibleWithResponsiveScrolling`), and say what is ready to be scrolled over
/// (`prepareContent(in:)`). Tried with the main thread held for two seconds: the list went on scrolling.
public final class QuietHostingView<Content: View>: NSHostingView<Content> {
    /// The clip view is the superview, or the one above it (the content of a `BottomRowList` holds its hosting view).
    private var movedByScroll: Bool {
        ((superview as? QuietClipView) ?? (superview?.superview as? QuietClipView))?.isMoving ?? false
    }

    /// Runs after each layout: the rows are measured and placed by then.
    public var onLaidOut: () -> Void = {}

    /// The part of the content that is drawn, for an owner that draws only some of it; nil when all of it is.
    public var drawn: (() -> NSRect)?

    /// A hosting view says no only because it takes scroll-wheel events itself. Saying yes, it gets those that start a
    /// scroll and AppKit keeps the rest - nothing in content that is only scrolled over has a use for them.
    override public class var isCompatibleWithResponsiveScrolling: Bool { true }

    /// All that is drawn is ready: SwiftUI keeps its layers whether they show or not. Left to AppKit, what is ready
    /// grows by a few points on each frame of a scroll, on the main thread - so the scroll waits for it after all.
    override public func prepareContent(in rect: NSRect) { preparedContentRect = ready }

    private var ready: NSRect {
        // What shows is ready by definition (and out of a window, "what shows" is boundless).
        let content = (drawn?() ?? bounds).intersection(bounds), showing = visibleRect.intersection(bounds)
        return showing.isEmpty ? content : content.union(showing)
    }

    /// Other rows drawn, or the content resized: what is ready changed with it.
    override public func layout() {
        super.layout()
        if preparedContentRect != ready { preparedContentRect = ready }
        onLaidOut()
    }

    override public var needsLayout: Bool {
        get { super.needsLayout }
        set {
            if newValue, movedByScroll { return }
            super.needsLayout = newValue
        }
    }

    override public var needsUpdateConstraints: Bool {
        get { super.needsUpdateConstraints }
        set {
            if newValue, movedByScroll { return }
            super.needsUpdateConstraints = newValue
        }
    }

    /// A list in a place kept off screen still lies under the pointer for AppKit (see `NSView.isSeen`): its rows lit up
    /// as the pointer moved over what covers them, and a chat's then answered a right-click on a mini app's page. The
    /// pointer may leave such a list, not come onto it.
    override public func mouseEntered(with event: NSEvent) { if isSeen { super.mouseEntered(with: event) } }
    override public func mouseMoved(with event: NSEvent) { if isSeen { super.mouseMoved(with: event) } }

    /// The window's title bar is nothing to this content: scrolled under it, the rows must not make room for it.
    override public var safeAreaInsets: NSEdgeInsets { NSEdgeInsets() }

    /// Lets SwiftUI take in where the content lies now, once a scroll has come to rest.
    public func settle() { needsLayout = true }
}
