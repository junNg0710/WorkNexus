/// Not in the Flutter app.
import AppKit
import Observation
import SwiftUI

/// Which rows a `NativeRowList` draws, and how tall one row is.
@MainActor @Observable
final class RowWindow {
    private(set) var range: Range<Int> = 0..<RowWindowing.Reach.list.first
    /// 0 until some rows have been measured.
    private(set) var rowHeight: CGFloat = 0
    @ObservationIgnored var onRowHeight: () -> Void = {}

    func draw(_ rows: Range<Int>) { if rows != range { range = rows } }

    /// `rows` rows are drawn and are `height` tall together.
    func measured(rows: Int, height: CGFloat) {
        guard rows > 0, height > 0 else { return }
        let one = height / CGFloat(rows)
        guard abs(one - rowHeight) > 0.5 else { return }
        rowHeight = one
        onRowHeight()
    }
}

/// The AppKit side of a `NativeRowList`: its scroll view, the size of the content and which rows are drawn.
@MainActor
final class NativeRowScroller: NSObject {
    let scrollView: NSScrollView = BoostedScrollView()
    private let clip = QuietClipView()
    private let host = QuietHostingView(rootView: AnyView(EmptyView()))
    private let window: RowWindow
    private var count = 0
    private var lastReveal: AnyHashable?
    private var lastMove: TimeInterval = 0
    /// A step of `fill` is scheduled; the list has scrolled since SwiftUI last heard where the content lies.
    private var filling = false, unsettled = false
    /// The list is at rest when nothing has moved or changed for this long.
    private static let rest: TimeInterval = 0.15
    /// Between two lots of rows added at rest: a frame or two, left to whatever else is animating.
    private static let lotPause: TimeInterval = 0.02

    init(window: RowWindow) {
        self.window = window
        super.init()
        clip.drawsBackground = false
        scrollView.contentView = clip
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.horizontalScrollElasticity = .none
        scrollView.automaticallyAdjustsContentInsets = false
        host.sizingOptions = []
        scrollView.documentView = host
        clip.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(clipResized), name: NSView.frameDidChangeNotification, object: clip)
        clip.onMoved = { [weak self] in self?.drawRows(moved: true) }
        host.drawn = { [weak self] in self?.drawnRect ?? .zero }
        window.onRowHeight = { [weak self] in self?.fit() }
    }

    /// `reveal` names the row at `revealIndex`: the row is brought into view when the name changes.
    func update(count: Int, document: AnyView, reveal: AnyHashable?, revealIndex: Int?) {
        self.count = count
        host.rootView = document
        fit()
        guard reveal != lastReveal else { return }
        lastReveal = reveal
        if let revealIndex { show(row: revealIndex) }
    }

    @objc private func clipResized() { fit() }

    /// Sizes the content: as wide as the scroll view, as tall as all its rows.
    private func fit() {
        // Until a row has been measured: the room there is, for the first rows to be laid out in.
        let height = window.rowHeight > 0 ? CGFloat(count) * window.rowHeight : clip.bounds.height
        let size = NSSize(width: clip.bounds.width, height: height)
        if host.frame.size != size { host.setFrameSize(size) }
        // Not a move: the list is updated while it rests too, and that must not put off the rows drawn at rest.
        drawRows(moved: false)
    }

    /// Where the rows that are drawn lie in the content: AppKit scrolls over these without the main thread.
    private var drawnRect: NSRect {
        guard window.rowHeight > 0 else { return host.bounds }
        let rows = window.range.clamped(to: 0..<max(count, 0))
        return NSRect(x: 0, y: CGFloat(rows.lowerBound) * window.rowHeight, width: host.bounds.width, height: CGFloat(rows.count) * window.rowHeight)
    }

    private var visible: Range<Int> {
        RowWindowing.visible(top: clip.bounds.minY, bottom: clip.bounds.maxY, rowHeight: window.rowHeight, count: count)
    }

    /// The rows about to show, now; the rows around them once the list is at rest.
    private func drawRows(moved: Bool) {
        guard window.rowHeight > 0 else { return }
        window.draw(RowWindowing.scrolling(drawn: window.range, visible: visible, count: count))
        if moved { lastMove = ProcessInfo.processInfo.systemUptime; unsettled = true }
        fillLater()
    }

    /// One step of `fill` is always on its way while there is something left to draw.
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
        guard window.rowHeight > 0 else { return }
        guard ProcessInfo.processInfo.systemUptime - lastMove >= Self.rest else { fillLater(); return }
        if unsettled { unsettled = false; host.settle() }
        let next = RowWindowing.resting(drawn: window.range, visible: visible, count: count)
        guard next != window.range else { return }
        window.draw(next)
        fillLater()
    }

    /// Scrolls no further than it takes for row `index` to show whole.
    private func show(row index: Int) {
        let height = window.rowHeight, bounds = clip.bounds
        guard height > 0 else { return }
        let top = CGFloat(index) * height, bottom = top + height
        let y = top < bounds.minY ? top : bottom > bounds.maxY ? bottom - bounds.height : bounds.minY
        guard y != bounds.minY else { return }
        clip.scroll(to: NSPoint(x: bounds.minX, y: y))
        scrollView.reflectScrolledClipView(clip)
    }
}
