/// Ported from: tbchat lib/features/im/chat/pinned_message/presentation/widgets/pinned_banner_widget.dart (the carousel)
/// and repaint_only_slide.dart
import AppKit
import SwiftUI

/// The pinned bar's rolling pin: the one shown slides up and out as the next slides up in from below, every
/// `PinnedBarCycle.rollEvery` seconds.
///
/// The slide is Core Animation on two hosting views, one per pin: animated in SwiftUI, every frame of it would have the
/// whole window worked out and drawn again (the typing dots cost 258 ms of the main thread a second that way, see
/// `TypingDotsLayers`). Here the window server moves the layers; the main thread sets the slide up and swaps one pin in
/// once it is over, in a hosting view of its own, and the window's own views are not asked again.
struct PinnedBarCarousel: NSViewRepresentable {
    /// One view per pin, in the bar's order (`PinnedBarCycle.order`).
    let rows: [AnyView]
    let height: CGFloat
    /// False while the chat is off screen (kept behind another one) or motion is reduced: the pin shown stays.
    let running: Bool
    let handle: PinnedBarCarouselHandle

    func makeNSView(context: Context) -> PinnedBarCarouselView {
        let view = PinnedBarCarouselView()
        handle.view = view
        return view
    }

    func updateNSView(_ view: PinnedBarCarouselView, context: Context) {
        let environment = context.environment
        handle.view = view
        view.update(rows: rows.map { AnyView($0.environment(\.self, environment)) }, running: running)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: PinnedBarCarouselView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 0, height: height)
    }
}

/// What the bar asks of its carousel: which pin is on screen now (a click jumps to that one).
@MainActor final class PinnedBarCarouselHandle {
    weak var view: PinnedBarCarouselView?
    var shownIndex: Int { view?.cycle.index ?? 0 }
}

/// Two hosting views the size of this one: the front shows the pin `cycle.index`, the back (transparent at rest) holds the
/// next. A roll slides both up by one height, then the back becomes the front and the old front takes the pin after.
final class PinnedBarCarouselView: NSView {
    static let slideKey = "pinnedRoll"

    private(set) var cycle = PinnedBarCycle()
    private let hosts = [NSHostingView(rootView: AnyView(EmptyView())), NSHostingView(rootView: AnyView(EmptyView()))]
    private var front = 0
    private var back: Int { 1 - front }
    private var rows: [AnyView] = []
    private var running = false
    private var timer: Timer?
    /// The slide under way, numbered: a slide called off (the pins changed) must not finish when its animation ends.
    private var slide: Int?
    private var slides = 0
    private var hovering = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        for host in hosts {
            host.sizingOptions = []
            host.safeAreaRegions = []
            host.wantsLayer = true
            addSubview(host)
        }
        hosts[back].alphaValue = 0
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    // Clicks and the pointer go to the bar around (it jumps to the pin shown); the pins are only drawn here.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func update(rows: [AnyView], running: Bool) {
        if rows.count != cycle.count {
            callOffSlide()
            cycle.update(count: rows.count)
        }
        self.rows = rows
        hosts[front].rootView = row(cycle.index)
        hosts[back].rootView = row(cycle.next)
        self.running = running
        schedule()
    }

    private func row(_ index: Int?) -> AnyView {
        guard let index, rows.indices.contains(index) else { return AnyView(EmptyView()) }
        return rows[index]
    }

    // MARK: rolling

    private func schedule() {
        let wanted = running && cycle.rolls && window != nil
        if !wanted { timer?.invalidate(); timer = nil; return }
        guard timer == nil else { return }
        let timer = Timer(timeInterval: PinnedBarCycle.rollEvery, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .default)
        self.timer = timer
    }

    /// A roll, unless nobody can see it or the pointer rests on the bar (the pin about to be clicked stays put).
    private func tick() {
        guard slide == nil, !hovering, !isHiddenOrHasHiddenAncestor,
              let window, window.occlusionState.contains(.visible) else { return }
        roll()
    }

    /// Slides the next pin in (at once when nothing can be animated: no layers yet, no height).
    func roll() {
        guard slide == nil, cycle.rolls else { return }
        let incoming = hosts[back], outgoing = hosts[front]
        guard let inLayer = incoming.layer, let outLayer = outgoing.layer, bounds.height > 0 else { finishSlide(); return }
        slides += 1
        let number = slides
        slide = number
        // Up on screen: the layers' y grows upward unless their superlayer's geometry is flipped.
        let up = (layer?.contentsAreFlipped() ?? false) ? -bounds.height : bounds.height
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak self] in
            MainActor.assumeIsolated { if self?.slide == number { self?.finishSlide() } }
        }
        incoming.alphaValue = 1
        outLayer.add(Self.slideAnimation(from: 0, to: up), forKey: Self.slideKey)
        inLayer.add(Self.slideAnimation(from: -up, to: 0), forKey: Self.slideKey)
        CATransaction.commit()
    }

    /// tbchat's banner slides at an even pace (its animation has no curve).
    private static func slideAnimation(from: CGFloat, to: CGFloat) -> CABasicAnimation {
        let a = CABasicAnimation(keyPath: "transform.translation.y")
        a.fromValue = from
        a.toValue = to
        a.duration = PinnedBarCycle.slideDuration
        a.timingFunction = CAMediaTimingFunction(name: .linear)
        a.fillMode = .both
        a.isRemovedOnCompletion = false
        return a
    }

    /// The pin slid in is the front now; the old front, out of sight, takes the pin after it.
    private func finishSlide() {
        slide = nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        hosts[front].alphaValue = 0
        for host in hosts { host.layer?.removeAnimation(forKey: Self.slideKey) }
        CATransaction.commit()
        cycle.advance()
        front = back
        hosts[back].rootView = row(cycle.next)
    }

    /// The pins changed mid-slide: back to rest, the front on screen as it was.
    private func callOffSlide() {
        guard slide != nil else { return }
        slide = nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for host in hosts { host.layer?.removeAnimation(forKey: Self.slideKey) }
        hosts[front].alphaValue = 1
        hosts[back].alphaValue = 0
        CATransaction.commit()
    }

    // MARK: window, size, pointer

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // Out of a window a layer loses its animations (the slide ends there); the timer stops until it is back in one.
        if window == nil { callOffSlide() }
        schedule()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        fitHosts()
    }

    override func layout() {
        super.layout()
        fitHosts()
    }

    private func fitHosts() {
        for host in hosts where host.frame != bounds { host.frame = bounds }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }
}
