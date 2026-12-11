/// Not in the Flutter app.
import AppKit
import ObjectiveC

/// A swipe on the trackpad scrolls the lists that ask for it (`BoostedScrollView`) farther than the system would: the
/// same swipe covers `scale` times the distance, under the fingers and in the glide after them.
///
/// AppKit scrolls these lists off the main thread and reads the trackpad there itself, so only the first events of a
/// swipe ever reach the scroll view. The rest are scaled where AppKit takes them in - a class of its own, not in its
/// headers. Should a later macOS change that class, the lists scroll at the system's speed again (`isReady`).
public enum TrackpadScrollBoost {
    /// How many times the system's distance a swipe scrolls. `defaults write com.worknexus.macos trackpad.scroll
    /// -float 1.5` changes it (read at launch).
    public static let scale: Double = {
        let set = UserDefaults.standard.double(forKey: "trackpad.scroll")
        return set > 0 ? set : 2
    }()

    /// Whether the swipes AppKit reads off the main thread are scaled too. Without that nothing is.
    public static let isReady: Bool = scale != 1 && hook()

    /// `event` scrolling `scale` times as far up and down. Sideways it is left as it came: the lists that ask for this
    /// scroll up and down, and what a swipe sideways over one of them moves (a board under its columns) is not theirs.
    public static func boosted(_ event: NSEvent, by scale: Double = scale) -> NSEvent {
        guard scale != 1, event.type == .scrollWheel, let copy = event.cgEvent?.copy() else { return event }
        // Read first, and the distance in points set last: setting the one in lines resets the others.
        let across = (copy.getIntegerValueField(.scrollWheelEventDeltaAxis2), copy.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2),
                      copy.getIntegerValueField(.scrollWheelEventPointDeltaAxis2))
        let lines = Double(copy.getIntegerValueField(.scrollWheelEventDeltaAxis1)), fixed = copy.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
        let points = Double(copy.getIntegerValueField(.scrollWheelEventPointDeltaAxis1))
        copy.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: Int64((lines * scale).rounded()))
        copy.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: across.0)
        copy.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: fixed * scale)
        copy.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: across.1)
        copy.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: Int64((points * scale).rounded()))
        copy.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: across.2)
        return NSEvent(cgEvent: copy) ?? event
    }

    /// Set while a `BoostedScrollView` hands a swipe to AppKit: what starts reading the trackpad meanwhile reads for it.
    nonisolated(unsafe) static var handing = false
    nonisolated(unsafe) private static var mark: UInt8 = 0

    /// Has AppKit's reader of the trackpad scale what it reads for a `BoostedScrollView`. False if it is not the class
    /// this was written against.
    private static func hook() -> Bool {
        let start = NSSelectorFromString("startMonitoring"), take = NSSelectorFromString("_monitorEvent:")
        guard let reader = NSClassFromString("_NSScrollingConcurrentScrollWheelEventMonitor"),
              let starts = class_getInstanceMethod(reader, start), let takes = class_getInstanceMethod(reader, take),
              encoding(starts) == "v16@0:8", encoding(takes) == "v24@0:8@16" else { return false }
        typealias Start = @convention(c) (AnyObject, Selector) -> Void
        typealias Take = @convention(c) (AnyObject, Selector, AnyObject) -> Void
        let started = unsafeBitCast(method_getImplementation(starts), to: Start.self)
        let took = unsafeBitCast(method_getImplementation(takes), to: Take.self)
        let newStart: @convention(block) (AnyObject) -> Void = { reader in
            if Thread.isMainThread, handing { objc_setAssociatedObject(reader, &mark, true, .OBJC_ASSOCIATION_RETAIN) }
            started(reader, start)
        }
        let newTake: @convention(block) (AnyObject, AnyObject) -> Void = { reader, event in
            guard objc_getAssociatedObject(reader, &mark) != nil, let event = event as? NSEvent else { took(reader, take, event); return }
            took(reader, take, boosted(event))
        }
        method_setImplementation(starts, imp_implementationWithBlock(newStart))
        method_setImplementation(takes, imp_implementationWithBlock(newTake))
        return true
    }

    private static func encoding(_ method: Method) -> String { method_getTypeEncoding(method).map { String(cString: $0) } ?? "" }
}

/// A scroll view a swipe on the trackpad scrolls `TrackpadScrollBoost.scale` times as far. It scrolls up and down only:
/// inside something that scrolls sideways (a column of a board), a scroll sideways is handed on to that - which AppKit
/// does not do for a scroll view inside another.
public final class BoostedScrollView: NSScrollView {
    /// A scroll view that takes the wheel itself is scrolled on the main thread unless it says this.
    override public class var isCompatibleWithResponsiveScrolling: Bool { true }

    /// The swipe under way began sideways: all of it, and the glide after it, is handed on.
    private var passing = false

    override public func scrollWheel(with event: NSEvent) {
        if passes(event) { nextResponder?.scrollWheel(with: event); return }
        // A wheel that turns in notches sends no phases; how far it goes is a setting of its own (`SmoothWheelScroll`).
        guard TrackpadScrollBoost.isReady, event.phase != [] || event.momentumPhase != [] else { super.scrollWheel(with: event); return }
        TrackpadScrollBoost.handing = true
        defer { TrackpadScrollBoost.handing = false }
        super.scrollWheel(with: TrackpadScrollBoost.boosted(event))
    }

    private func passes(_ event: NSEvent) -> Bool {
        let sideways = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
        // A wheel: each notch by itself.
        if event.phase == [], event.momentumPhase == [] { return sideways && scrollsSidewaysAround }
        if event.phase.contains(.mayBegin) { passing = false }
        if event.phase.contains(.began) { passing = sideways && scrollsSidewaysAround }
        return passing
    }

    /// Whether this lies in a scroll view with somewhere to go sideways.
    private var scrollsSidewaysAround: Bool {
        var view = superview
        while let current = view {
            if let around = current as? NSScrollView, let document = around.documentView,
               document.frame.width > around.contentView.bounds.width + 0.5 { return true }
            view = current.superview
        }
        return false
    }
}
