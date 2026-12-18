/// Not in the Flutter app.
import AppKit
import SwiftUI

/// The AppKit side of a `BottomRowList`: its scroll view, the size of the content, which rows are drawn, and where the
/// list is scrolled when rows change under the reader.
@MainActor
final class BottomRowScroller: NSObject {
    let scrollView: NSScrollView = BoostedScrollView()
    private let clip = QuietClipView()
    private let content = PileContent()
    private let host = QuietHostingView(rootView: AnyView(EmptyView()))
    private let window: PileWindow
    private let reach: RowWindowing.Reach
    private var heights: RowHeights { window.heights }
    var events = BottomRowEvents()

    /// The rows that show and how far each lay from the end: the list is put back by them when rows under them change.
    private var pivots: [(id: AnyHashable, below: CGFloat)] = []
    /// The list was last seen at its end: it stays there instead, whatever is added.
    private var atEnd = true
    /// A row the list was sent to, kept at its place while the rows around it are measured.
    private var hold: (id: AnyHashable, anchor: CGFloat, until: TimeInterval)?
    private var lastMove: TimeInterval = 0
    /// Where the list was at its last move, and the side it moved to: below zero the first rows, above zero the last.
    private var lastOrigin: CGFloat = 0, heading = 0
    private var filling = false, unsettled = false
    private var told: (geometry: BottomRowGeometry, showing: Set<AnyHashable>, end: Bool)?
    private var reconciling = false, telling = false
    /// Inside a swipe and its glide, which AppKit announces; inside the glide of a notched wheel; the reader's hand is
    /// on the list (either of those, or a wheel left to AppKit).
    private var swiping = false, gliding = false, inHand = false
    private var handOff: DispatchWorkItem?
    /// Rows came in after the last one; until when the rows that showed still slide up to make room for them.
    private var arrived = false, slideUntil: TimeInterval = 0
    /// How far the rows last slid (a window that is not on screen drops the animation itself).
    private(set) var lastSlide: CGFloat?

    private static let rest: TimeInterval = 0.15
    private static let lotPause: TimeInterval = 0.02
    /// How long a row jumped to is held in place: rows drawn for the first time around it settle within this.
    private static let holdTime: TimeInterval = 0.6
    private static let slideTime: TimeInterval = 0.25

    init(window: PileWindow, reach: RowWindowing.Reach) {
        self.window = window
        self.reach = reach
        super.init()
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
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(clipResized), name: NSView.frameDidChangeNotification, object: clip)
        center.addObserver(self, selector: #selector(liveScrollBegan), name: NSScrollView.willStartLiveScrollNotification, object: scrollView)
        center.addObserver(self, selector: #selector(liveScrollEnded), name: NSScrollView.didEndLiveScrollNotification, object: scrollView)
        center.addObserver(self, selector: #selector(liveScrolled), name: NSScrollView.didLiveScrollNotification, object: scrollView)
        // A notched mouse wheel glides instead of jumping a few lines at a time (a trackpad already does).
        SmoothWheelScroll.shared.adopt(scrollView, onTurn: { [weak self] in self?.events.hand() }, onMoving: { [weak self] in self?.glide($0) })
        clip.onMoved = { [weak self] in self?.moved() }
        host.onLaidOut = { [weak self] in self?.reconcile() }
    }

    func update(ids: [AnyHashable], topInset: CGFloat, bottomInset: CGFloat, document: AnyView) {
        heights.setInsets(top: topInset, bottom: bottomInset)
        let old = heights.ids
        if ids != old {
            if let last = old.last, ids.last != last, ids.contains(last) { arrived = true }
            let drawn = window.range
            heights.setRows(ids)
            window.draw(kept(drawn, of: old))
            window.rowsChanged()
        }
        host.rootView = document
        reconcile()
    }

    /// The drawn rows that are still in the list, where they are now; the last rows of a list drawn for the first time.
    private func kept(_ drawn: Range<Int>, of old: [AnyHashable]) -> Range<Int> {
        let places = old[drawn.clamped(to: 0..<old.count)].compactMap { heights.index(of: $0) }
        guard let low = places.min(), let high = places.max() else { return max(0, heights.count - reach.first) ..< heights.count }
        return low ..< high + 1
    }

    @objc private func clipResized() { reconcile() }

    @objc private func liveScrollBegan() {
        swiping = true
        hold = nil
        events.hand()
        hand(true)
    }

    @objc private func liveScrollEnded() {
        swiping = false
        // What is told when the list stops is told of where it stopped.
        tell()
        hand(false)
    }

    /// The wheel's glide (`SmoothWheelScroll`) starts or stops moving the list.
    private func glide(_ on: Bool) {
        gliding = on
        if on { hold = nil } else { tell() }
        hand(on)
    }

    /// The reader scrolled. A wheel left to AppKit (the glide is off) is not announced as a swipe is: the list counts
    /// as in hand until it has been still for a moment.
    @objc private func liveScrolled() {
        guard !swiping, !gliding else { return }
        hold = nil
        if !inHand { events.hand() }
        hand(true)
        let off = DispatchWorkItem { [weak self] in self?.hand(false) }
        handOff = off
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.rest, execute: off)
    }

    private func hand(_ on: Bool) {
        handOff?.cancel()
        handOff = nil
        guard on != inHand else { return }
        inHand = on
        window.hand(on)
        events.scrolling(on)
    }

    // MARK: Where things lie

    /// The rows showing, by where the list is scrolled (the clip view counts from the end of the content, as the heights do).
    private var visible: Range<Int> { heights.rows(from: clip.bounds.minY, to: clip.bounds.maxY) }

    private var drawnRect: NSRect {
        let rows = window.range.clamped(to: 0..<heights.count)
        guard let last = rows.last else { return .zero }
        let low = heights.below(last), high = heights.below(rows.lowerBound) + heights.height(rows.lowerBound)
        return NSRect(x: 0, y: low, width: content.bounds.width, height: high - low)
    }

    /// The farthest the list scrolls from its end.
    private var farthest: CGFloat { max(0, heights.total - clip.bounds.height) }

    // MARK: After a scroll, after a layout

    private func moved() {
        guard !reconciling else { return }
        // The content is counted from its end: farther from it is toward the first rows.
        let origin = clip.bounds.minY
        if origin != lastOrigin { heading = origin > lastOrigin ? -1 : 1 }
        lastOrigin = origin
        notePlace()
        drawRows(moved: true)
        tellLater()
    }

    /// The rows changed or were measured: the content takes their height, and the list stays on what it showed.
    private func reconcile() {
        guard !reconciling else { return }
        reconciling = true
        let size = NSSize(width: clip.bounds.width, height: heights.total)
        if content.frame.size != size { content.setFrameSize(size) }
        let room = NSRect(x: 0, y: 0, width: size.width, height: PileContent.hostHeight(for: size.height, now: host.frame.height))
        if host.frame != room { host.frame = room }
        if let hold, ProcessInfo.processInfo.systemUptime < hold.until, let y = origin(showing: hold.id, at: hold.anchor) {
            set(origin: y)
        } else if !atEnd, let delta = shift {
            if abs(delta) >= 0.5 { set(origin: clip.bounds.minY + delta) }
        } else if clip.bounds.minY > farthest {
            set(origin: farthest)
        }
        if atEnd, hold == nil, arrived || ProcessInfo.processInfo.systemUptime < slideUntil, let delta = shift,
           abs(delta) >= 0.5, abs(delta) < clip.bounds.height {
            slide(by: delta)
        }
        arrived = false
        reconciling = false
        notePlace()
        drawRows(moved: false)
        content.noteReady()
        tellLater()
    }

    private func notePlace() {
        atEnd = clip.bounds.minY < 1
        pivots = visible.map { (heights.ids[$0], heights.below($0)) }
    }

    /// How far the rows that showed have moved from the end: as most of them moved (the topmost such, on a tie). A few
    /// rows that move on their own are not followed: rows added above come in under a chat's "loading" row, and its day
    /// line goes up to where that day now starts - kept in place, either took the reader up into the page just added.
    private var shift: CGFloat? {
        let moved = pivots.compactMap { pivot in heights.index(of: pivot.id).map { heights.below($0) - pivot.below } }
        var best: (delta: CGFloat, rows: Int)?
        for delta in moved where best.map({ abs($0.delta - delta) >= 0.5 }) ?? true {
            let rows = moved.filter { abs($0 - delta) < 0.5 }.count
            if rows > best?.rows ?? 0 { best = (delta, rows) }
        }
        return best?.delta
    }

    /// At its end, the list stays there as rows come in under the last; the rows that showed then go up by the room the
    /// new ones take. They slide there instead of jumping: Core Animation moves them, off the main thread, from where
    /// they were - the list already is where it ends. A row measured meanwhile slides by what it grew as well.
    private func slide(by delta: CGFloat) {
        guard !inHand, let layer = content.layer else { return }
        let slide = CABasicAnimation(keyPath: "transform.translation.y")
        slide.fromValue = -delta
        slide.toValue = 0
        slide.isAdditive = true
        slide.duration = Self.slideTime
        slide.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.add(slide, forKey: nil)
        lastSlide = delta
        slideUntil = ProcessInfo.processInfo.systemUptime + Self.slideTime
    }

    private func set(origin y: CGFloat) {
        let y = min(max(0, y), farthest)
        guard abs(y - clip.bounds.minY) >= 0.5 else { return }
        clip.scroll(to: NSPoint(x: 0, y: y))
        scrollView.reflectScrolledClipView(clip)
    }

    // MARK: Rows drawn

    private func drawRows(moved: Bool) {
        let now = ProcessInfo.processInfo.systemUptime
        if moved { lastMove = now; unsettled = true }
        window.draw(RowWindowing.scrolling(drawn: window.range, visible: visible, count: heights.count, reach: reach,
                                           toward: now - lastMove < Self.rest ? heading : 0))
        fillLater()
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

    // MARK: Going somewhere

    func scrollToEnd(over duration: TimeInterval?) {
        hold = nil
        go(to: 0, over: duration)
    }

    /// Brings the row `id` to `anchor` of the room (0 its top, 1 its bottom), by the same point of the row.
    func scroll(to id: AnyHashable, anchor: CGFloat, over duration: TimeInterval?) {
        guard let y = origin(showing: id, at: anchor) else { return }
        hold = (id, anchor, ProcessInfo.processInfo.systemUptime + Self.holdTime + (duration ?? 0))
        go(to: y, over: duration)
    }

    private func origin(showing id: AnyHashable, at anchor: CGFloat) -> CGFloat? {
        guard let index = heights.index(of: id) else { return nil }
        return heights.below(index) + (heights.height(index) - clip.bounds.height) * (1 - anchor)
    }

    /// Glides only over rows that are drawn: the rows of a longer trip would come in as it passed, or not at all.
    private func go(to y: CGFloat, over duration: TimeInterval?) {
        let y = min(max(0, y), farthest), from = clip.bounds.minY
        let path = heights.rows(from: min(y, from), to: max(y, from) + clip.bounds.height)
        guard let duration, duration > 0, window.range.lowerBound <= path.lowerBound, window.range.upperBound >= path.upperBound else {
            set(origin: y)
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            // Through the stand-in AppKit animates with, as an `NSClipView`: called as the clip view's own class, the
            // setter would run on the stand-in itself.
            let animated: NSClipView = clip.animator()
            animated.setBoundsOrigin(NSPoint(x: 0, y: y))
        }
        scrollView.reflectScrolledClipView(clip)
    }

    // MARK: What the owner hears

    private func tellLater() {
        guard !telling else { return }
        telling = true
        DispatchQueue.main.async { [weak self] in MainActor.assumeIsolated { self?.tell() } }
    }

    private func tell() {
        telling = false
        let bounds = clip.bounds
        let geometry = BottomRowGeometry(offset: heights.total - bounds.maxY, content: heights.total, container: bounds.height)
        var showing = Set<AnyHashable>()
        for index in visible {
            let low = heights.below(index), height = heights.height(index)
            let seen = min(low + height, bounds.maxY) - max(low, bounds.minY)
            if seen >= height * Self.seenShare { showing.insert(heights.ids[index]) }
        }
        let end = bounds.minY <= heights.bottomInset * (1 - Self.seenShare)
        let before = told
        told = (geometry, showing, end)
        if before?.showing != showing || before?.end != end { events.showing(showing, end) }
        if before?.geometry != geometry { events.geometry(geometry) }
    }

    /// The share of a row that has to show for it to count as on screen.
    private static let seenShare: CGFloat = 0.1
}
