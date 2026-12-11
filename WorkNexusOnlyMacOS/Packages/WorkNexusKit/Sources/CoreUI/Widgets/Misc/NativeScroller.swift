/// Not in the Flutter app.
import AppKit
import SwiftUI

/// The AppKit side of a `NativeScroll`: its scroll view, the size of the content and which rows are drawn.
@MainActor
final class NativeScroller: NSObject {
    let scrollView: NSScrollView = BoostedScrollView()
    private let clip = QuietClipView()
    private let content = PileContent(fromStart: true)
    private let host = QuietHostingView(rootView: AnyView(EmptyView()))
    private let window: PileWindow
    private let reach: RowWindowing.Reach
    private var heights: RowHeights { window.heights }

    /// The row at the top of what shows and how far it lay from the start: put back there when a row above it turns
    /// out another height (rows are measured as they are drawn - scrolling back up after a jump down the list).
    private var pivot: (id: AnyHashable, above: CGFloat)?
    /// The list was last seen at its start: it stays there instead, whatever is added above.
    private var atStart = true
    private var lastMove: TimeInterval = 0
    /// Where the list was at its last move, and the side it moved to: below zero the first rows, above zero the last.
    private var lastOrigin: CGFloat = 0, heading = 0
    private var filling = false, unsettled = false, reconciling = false, waiting = false
    /// How far the list scrolled when it was last put in its place (see `reconcile`).
    private var lastFarthest: CGFloat = -1

    /// The list is at rest when nothing has moved for this long.
    private static let rest: TimeInterval = 0.15
    /// Between two lots of rows added at rest: a frame or two, left to whatever else is animating.
    private static let lotPause: TimeInterval = 0.02

    init(window: PileWindow, reach: RowWindowing.Reach) {
        self.window = window
        self.reach = reach
        super.init()
        // The rows not reached yet count for the average of those measured: the scroller's knob says how far there is.
        window.heights.guessFollows = true
        clip.drawsBackground = false
        scrollView.contentView = clip
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.horizontalScrollElasticity = .none
        scrollView.automaticallyAdjustsContentInsets = false
        host.sizingOptions = []
        content.addSubview(host)
        scrollView.documentView = content
        content.drawn = { [weak self] in self?.drawnRect ?? .zero }
        clip.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(clipResized), name: NSView.frameDidChangeNotification, object: clip)
        clip.onMoved = { [weak self] in self?.moved() }
        host.onLaidOut = { [weak self] in self?.reconcile() }
        window.onRows = { [weak self] in self?.reconcileLater() }
    }

    /// `transaction`: the one the owner is updated in, so that what it animates is animated in the content too.
    func update(topInset: CGFloat, bottomInset: CGFloat, showsIndicators: Bool, document: AnyView, transaction: Transaction) {
        if topInset != heights.topInset || bottomInset != heights.bottomInset {
            heights.setInsets(top: topInset, bottom: bottomInset)
            window.rowsChanged()
        }
        if scrollView.hasVerticalScroller != showsIndicators { scrollView.hasVerticalScroller = showsIndicators }
        withTransaction(transaction) { host.rootView = document }
        reconcile()
    }

    @objc private func clipResized() { reconcile() }

    // MARK: Where things lie

    /// The rows showing, by where the list is scrolled.
    private var visible: Range<Int> { heights.rows(fromStart: clip.bounds.minY, to: clip.bounds.maxY) }

    /// Where the rows that are drawn lie, with the room above the first and under the last.
    private var drawnRect: NSRect {
        let rows = window.drawn(of: heights.count)
        guard let last = rows.last else { return content.bounds }
        let top = rows.lowerBound == 0 ? 0 : heights.above(rows.lowerBound)
        let bottom = last == heights.count - 1 ? heights.total : heights.above(last) + heights.height(last)
        return NSRect(x: 0, y: top, width: content.bounds.width, height: bottom - top)
    }

    /// The farthest the list scrolls from its start.
    private var farthest: CGFloat { max(0, heights.total - clip.bounds.height) }

    // MARK: After a scroll, after a layout

    private func moved() {
        guard !reconciling else { return }
        let origin = clip.bounds.minY
        if origin != lastOrigin { heading = origin > lastOrigin ? 1 : -1 }
        lastOrigin = origin
        notePlace()
        drawRows(moved: true)
    }

    /// The rows are known only once the content has been drawn (see `PileWindow.rows`): never from inside that.
    private func reconcileLater() {
        guard !waiting else { return }
        waiting = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                self?.waiting = false
                self?.reconcile()
            }
        }
    }

    /// The rows changed or were measured: the content takes their height, and the list stays on what it showed.
    private func reconcile() {
        guard !reconciling else { return }
        reconciling = true
        // Where the list was: AppKit moves it by itself when the content gets shorter than where it is scrolled to.
        let was = clip.bounds.minY
        var origin = was
        let size = NSSize(width: clip.bounds.width, height: heights.total)
        if content.frame.size != size { content.setFrameSize(size) }
        // Taller than the content, in steps: its height then changes rarely, and SwiftUI lays out again as rarely.
        let room = NSRect(x: 0, y: 0, width: size.width, height: PileContent.hostHeight(for: size.height, now: host.frame.height))
        if host.frame != room { host.frame = room }
        if !atStart, let pivot, let index = heights.index(of: pivot.id) { origin += heights.above(index) - pivot.above }
        // Only when something here moved it, or changed how far it goes. A list pulled past an end lies outside of
        // that for as long as it is held there, and AppKit brings it back: put back at the end after each layout (one a
        // frame while it scrolls), it jumped there and out again - the page flickered at both ends.
        let far = farthest
        if far != lastFarthest || abs(origin - was) >= 0.5 || abs(clip.bounds.minY - was) >= 0.5 { set(origin: origin) }
        lastFarthest = far
        reconciling = false
        notePlace()
        drawRows(moved: false)
        content.noteReady()
    }

    private func notePlace() {
        atStart = clip.bounds.minY < 1
        let rows = visible
        pivot = rows.isEmpty ? nil : (heights.ids[rows.lowerBound], heights.above(rows.lowerBound))
    }

    private func set(origin y: CGFloat) {
        let y = min(max(0, y), farthest)
        guard abs(y - clip.bounds.minY) >= 0.5 else { return }
        clip.scroll(to: NSPoint(x: 0, y: y))
        scrollView.reflectScrolledClipView(clip)
    }

    // MARK: Rows drawn

    /// The rows about to show, now; the rows around them once the list is at rest.
    private func drawRows(moved: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        if moved { lastMove = now; unsettled = true }
        holdEnd()
        window.draw(RowWindowing.scrolling(drawn: window.range, visible: visible, count: heights.count, reach: reach,
                                           toward: now - lastMove < Self.rest ? heading : 0))
        fillLater()
    }

    /// The last row waits for the list to get to it (see `PileWindow.endHeld`). Left as it is while the rows are not
    /// known yet.
    private func holdEnd() {
        guard heights.count > 1 else { return }
        window.holdEnd(visible.upperBound + reach.near < heights.count - 1)
    }

    private func fillLater() {
        guard !filling else { return }
        filling = true
        let still = ProcessInfo.processInfo.systemUptime - lastMove
        DispatchQueue.main.asyncAfter(deadline: .now() + max(Self.lotPause, Self.rest - still)) { [weak self] in
            MainActor.assumeIsolated { self?.fill() }
        }
    }

    /// At rest: lets SwiftUI know where the content lies, then adds the rows around those showing, a lot at a time.
    private func fill() {
        filling = false
        guard ProcessInfo.processInfo.systemUptime - lastMove >= Self.rest else { fillLater(); return }
        if unsettled { unsettled = false; host.settle() }
        let next = RowWindowing.resting(drawn: window.range, visible: visible, count: heights.count, reach: reach)
        guard next != window.range else { return }
        window.draw(next)
        fillLater()
    }
}
