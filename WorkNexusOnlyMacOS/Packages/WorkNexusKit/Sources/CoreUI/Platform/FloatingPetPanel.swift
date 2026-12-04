import AppKit
import QuartzCore
import SwiftUI

/// The pet floating on the desktop: a small borderless, see-through panel above other apps' windows, on every Space and
/// beside full-screen apps, that never takes the keyboard or brings the app forward by itself. Where it was dragged to
/// is remembered (and brought back onto a screen if that screen is gone).
///
/// The pet's panel is always just as big as the pet and never changes size: a panel that grew and shrank for the speech
/// bubble drew its content one frame late in the new frame, so the pet jumped aside (and was cut in half) each time the
/// bubble came or went. The bubble has a panel of its own right above the pet's, always the same size, that the pointer
/// goes through. Near a screen edge the bubble's panel is kept on the screen and its tail is drawn `tailShift` points off
/// its middle, so it still points at the pet.
///
/// Now and then the pet strolls: across the whole width of the app's window when it stands over it, else along a strip
/// around the place it was put (`strollSpan`); kept on its screen. Its director decides the walk, the panel follows it
/// frame by frame (`follow`), from wherever the pet stands to the walk's end. A step of a walk only moves the panel
/// (`move`): nothing in it is laid out or drawn again. A window stands on whole points, so the pet walks at the pace
/// that is a whole point each frame of its screen (`pace`): every frame moves it as far as the one before, where another
/// pace had it stand still on some frames and jump on others. A bubble that says something the
/// user can open (a message, a notification) takes the click; any other lets the pointer through. Not in the Flutter app.
@MainActor
public final class FloatingPetPanel {
    public static let shared = FloatingPetPanel()

    private var panel: PetPanel?
    private var bubblePanel: PetPanel?
    private var host: NSHostingView<AnyView>?
    private var bubbleHost: NSHostingView<AnyView>?
    /// Draws the bubble for a line, with its tail that many points off its middle.
    private var makeBubble: ((String, CGFloat) -> AnyView)?
    private var bubbleText: String?
    private var dragStart: (mouse: NSPoint, anchor: NSPoint)?
    private var petSize = CGSize.zero
    /// Where the pet stands on the desktop: its bottom centre.
    private var anchor = NSPoint.zero
    /// Where it was put (shown, or dragged to): the middle of the strip it strolls along.
    private var home = NSPoint.zero
    private var walk: PetDirector.Walk?
    /// Where the walk under way set off from and goes to (the pet's middle).
    private var walkFrom: CGFloat = 0, walkTo: CGFloat = 0
    /// The screen the walk under way is on: looked up once, when it sets off.
    private var walkScreen: CGRect?
    private var ticker: DisplayTicker?
    /// What a click on the bubble does; nil: the bubble lets the pointer through.
    private var bubbleTap: (() -> Void)?
    /// What the bubble shows now, so it is drawn again only when that changes (not on every step of a walk).
    private var shownBubble: (text: String, tailShift: CGFloat, clickable: Bool)?
    private let defaults: UserDefaults
    static let xKey = "pet.floating.centerX", yKey = "pet.floating.bottomY"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // A screen plugged in or out, or its size or Dock changed: the pet may now stand off it, or under the Dock.
        screensObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                                                 object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.keepOnScreen() }
        }
    }

    private var screensObserver: NSObjectProtocol?

    /// Moves a shown pet back inside the usable part of the nearest screen (no walk under way), where it then strolls.
    private func keepOnScreen() {
        guard isShown, petSize != .zero else { return }
        let origin = NSPoint(x: anchor.x - petSize.width / 2, y: anchor.y)
        let inside = Self.onScreen(origin: origin, size: petSize, screens: NSScreen.screens.map(\.visibleFrame))
        guard inside != origin else { return }
        walk = nil; stopTicker()
        anchor = NSPoint(x: inside.x + petSize.width / 2, y: inside.y)
        home = anchor
        layout()
    }

    public var isShown: Bool { panel?.isVisible == true }
    /// Whether the pet (and what it says) stays on the desktop when the app is hidden: a click on the pet, ⌘H.
    public var staysWhenAppHides = true { didSet { for p in [panel, bubblePanel] { p?.canHide = !staysWhenAppHides } } }

    /// Shows `content` in the panel (or swaps it in when the panel is up), for a pet `petSize` points big; `bubble` draws
    /// what it says above it.
    public func show(_ content: AnyView, petSize: CGSize, bubble: @escaping (String, CGFloat) -> AnyView) {
        let resized = isShown && petSize != self.petSize
        self.petSize = petSize
        makeBubble = bubble
        let panel = self.panel ?? makePanel()
        self.panel = panel
        if let host { host.rootView = content } else {
            let h = NSHostingView(rootView: content)
            panel.contentView = h
            host = h
        }
        if !panel.isVisible {
            let saved = savedAnchor.map { NSPoint(x: $0.x - petSize.width / 2, y: $0.y) }
            let origin = Self.onScreen(origin: saved, size: petSize, screens: NSScreen.screens.map(\.visibleFrame))
            anchor = NSPoint(x: origin.x + petSize.width / 2, y: origin.y)
            home = anchor
        }
        layout()
        if !panel.isVisible { panel.orderFrontRegardless(); layout() }
        // Made bigger (the size setting), standing on the same spot: kept wholly on the screen.
        if resized { keepOnScreen() }
    }

    /// Shows what the pet says above it, or takes the bubble away (nil). With `onTap` a click on the bubble does it.
    public func setBubble(_ text: String?, onTap: (() -> Void)? = nil) {
        guard text != bubbleText || (onTap == nil) != (bubbleTap == nil) else { bubbleTap = onTap; return }
        bubbleText = text; bubbleTap = onTap
        layout()
    }

    /// How wide the strip is that the pet strolls along, around the place it was put.
    static let strollSpan: CGFloat = 360

    /// The strip a pet `petWidth` wide strolls along around `home` (kept inside `screen`): where its middle is at the left
    /// end, and how many points it can go from there.
    /// Over the app's `window` (sideways), the strip is the window's width instead.
    static func strip(home: CGFloat, petWidth: CGFloat, span: CGFloat, screen: CGRect?, window: CGRect? = nil) -> (start: CGFloat, travel: CGFloat) {
        if let window, window.minX <= home, home <= window.maxX {
            let left = max(window.minX, screen?.minX ?? window.minX), right = min(window.maxX, screen?.maxX ?? window.maxX)
            if right - left >= petWidth * 2 { return (left + petWidth / 2, right - left - petWidth) }
        }
        var minX = home - span / 2
        if let screen, screen.width >= span { minX = min(max(minX, screen.minX), screen.maxX - span) }
        return (minX + petWidth / 2, max(span - petWidth, 1))
    }

    /// Whether it strolls the whole width of its screen, rather than a strip around where it was put.
    public var roamsScreen = false

    private var currentStrip: (start: CGFloat, travel: CGFloat) {
        let screen = Self.screen(at: home)
        if roamsScreen, let screen { return Self.strip(home: home.x, petWidth: petSize.width, span: screen.width, screen: screen) }
        return Self.strip(home: home.x, petWidth: petSize.width, span: Self.strollSpan, screen: screen, window: Self.appWindowFrame())
    }

    /// The app's main window on screen (the biggest ordinary one), if it is up.
    static func appWindowFrame() -> CGRect? {
        NSApp?.windows.filter { $0.isVisible && !$0.isMiniaturized && !($0 is NSPanel) && $0.level == .normal && $0.frame.width >= 400 }
            .max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }?.frame
    }

    /// Where along its strip the pet stands (0 at the left end, 1 at the right) and how long the strip is, in points: what
    /// its director needs to plan a walk.
    public var stroll: (x: Double, points: Double) {
        let s = currentStrip
        return (min(max(Double((anchor.x - s.start) / s.travel), 0), 1), Double(s.travel))
    }

    /// Moves the panel along with the pet's walk until it is over (nil: it stands, wherever it got to). The walk goes
    /// from where the pet stands now - the window may have moved since it was planned - to its end along the strip.
    public func follow(_ walk: PetDirector.Walk?) {
        // Hidden (the pet is back in the window, where its director goes on walking): nothing to move.
        guard isShown else { self.walk = nil; stopTicker(); return }
        if walk == nil, let done = self.walk, done.isOver(at: Date()), dragStart == nil { anchor.x = walkTo; layout() }
        self.walk = walk
        guard let walk, dragStart == nil, let view = panel?.contentView else { stopTicker(); return }
        let s = currentStrip
        walkFrom = anchor.x; walkTo = s.start + CGFloat(walk.to) * s.travel
        walkScreen = Self.screen(at: anchor)
        if ticker == nil { ticker = DisplayTicker(view: view, rate: Self.pace(refresh: refreshRate)) { [weak self] shown in self?.step(at: shown) } }
    }

    /// The frames a second of the screen the pet is on.
    private var refreshRate: Double { Double(panel?.screen?.maximumFramesPerSecond ?? NSScreen.main?.maximumFramesPerSecond ?? 60) }

    /// How fast the pet walks on the screen it is on, in points a second (and so in steps a second): see `pace(refresh:)`.
    public var pace: Double { Self.pace(refresh: refreshRate) }

    /// The pace nearest the pet's own (`PetDirector.walkSpeed`) that is a whole point each step, on a screen of `hz`
    /// frames a second: a point every frame, or every second or third frame of a faster screen.
    static func pace(refresh hz: Double) -> Double {
        guard hz > 0 else { return PetDirector.walkSpeed }
        return hz / max((hz / PetDirector.walkSpeed).rounded(), 1)
    }

    /// A frame of the walk: the pet where it is when that frame is shown (`date`), not when this happens to run - so a
    /// step that comes late still lands where it should.
    private func step(at date: Date) {
        guard let walk, dragStart == nil else { stopTicker(); return }
        #if DEBUG
        let cpu = PetWalkProbe.threadCPU()
        defer { PetWalkProbe.steps += 1; PetWalkProbe.stepCPU += PetWalkProbe.threadCPU() - cpu }
        #endif
        anchor.x = walkFrom + (walkTo - walkFrom) * CGFloat(walk.progress(at: date))
        move()
        if walk.isOver(at: date) { self.walk = nil; stopTicker() }
    }

    /// Where the panel of a pet `petWidth` wide standing at `anchor` goes: on whole points, where a window stands anyway.
    static func origin(anchor: NSPoint, petWidth: CGFloat) -> NSPoint {
        NSPoint(x: (anchor.x - petWidth / 2).rounded(), y: anchor.y.rounded())
    }

    /// A step of a walk: the panel goes to the pet's place when that is another point of the screen, and what it says
    /// goes along. Nothing is laid out or drawn again for being moved.
    private func move() {
        guard let panel else { return }
        let origin = Self.origin(anchor: anchor, petWidth: petSize.width)
        if panel.frame.origin != origin {
            panel.setFrameOrigin(origin)
            #if DEBUG
            PetWalkProbe.moves += 1
            #endif
        }
        if bubbleText != nil { placeBubble(above: origin.y + petSize.height, screen: walkScreen) }
    }

    private func stopTicker() { ticker?.stop(); ticker = nil }

    private static func screen(at point: NSPoint) -> CGRect? {
        NSScreen.screens.first { $0.frame.contains(point) }?.visibleFrame ?? NSScreen.main?.visibleFrame
    }

    /// The bubble's panel: room for the widest bubble and its tail.
    static let bubbleSize = CGSize(width: PetSpeechBubble.maxWidth + 12, height: PetSpeechBubble.areaHeight)

    /// The bubble panel's frame above a pet whose head is at `anchor`: centred on it, kept inside `screen` sideways; and
    /// how far the pet then is from the frame's middle (where the tail goes).
    static func frame(anchor: NSPoint, size: CGSize, screen: CGRect?) -> (frame: CGRect, tailShift: CGFloat) {
        var x = anchor.x - size.width / 2
        if let screen, screen.width >= size.width { x = min(max(x, screen.minX), screen.maxX - size.width) }
        x = x.rounded()        // a window stands on whole points
        return (CGRect(x: x, y: anchor.y.rounded(), width: size.width, height: size.height), anchor.x - (x + size.width / 2))
    }

    /// The pet's panel at the anchor; the bubble's panel above it while there is something to say.
    private func layout() {
        guard let panel else { return }
        let petFrame = CGRect(origin: Self.origin(anchor: anchor, petWidth: petSize.width), size: petSize)
        if panel.frame != petFrame { panel.setFrame(petFrame, display: true) }
        placeBubble(above: petFrame.maxY, screen: Self.screen(at: anchor))
    }

    /// The bubble's panel over a pet whose head is `top` points up `screen`, while there is something to say.
    private func placeBubble(above top: CGFloat, screen: CGRect?) {
        guard let panel, let text = bubbleText, let makeBubble, panel.isVisible else { bubblePanel?.orderOut(nil); return }
        let placed = Self.frame(anchor: NSPoint(x: anchor.x, y: top), size: Self.bubbleSize, screen: screen)
        let bubble = bubblePanel ?? makeBubblePanel()
        let clickable = bubbleTap != nil
        bubble.ignoresMouseEvents = !clickable
        if shownBubble?.text != text || shownBubble?.tailShift != placed.tailShift || shownBubble?.clickable != clickable {
            shownBubble = (text, placed.tailShift, clickable)
            let view = clickable ? AnyView(makeBubble(text, placed.tailShift).pointerStyle(.link)
                                            .onTapGesture { [weak self] in self?.bubbleTap?() }) : makeBubble(text, placed.tailShift)
            if let bubbleHost { bubbleHost.rootView = view } else {
                let h = NSHostingView(rootView: view)
                bubble.contentView = h
                bubbleHost = h
            }
            bubbleHost?.layoutSubtreeIfNeeded()
        }
        if bubble.frame.size != placed.frame.size { bubble.setFrame(placed.frame, display: false) }
        else if bubble.frame.origin != placed.frame.origin { bubble.setFrameOrigin(placed.frame.origin) }
        if !bubble.isVisible { bubble.orderFrontRegardless() }
    }

    public func hide() {
        stopTicker(); walk = nil
        panel?.orderOut(nil); bubblePanel?.orderOut(nil); bubbleText = nil; bubbleTap = nil
        // What it held goes too: left in the hidden panel it still watched the director, and put the pet in the window
        // back on the panel's strip after every walk.
        host?.rootView = AnyView(EmptyView())
    }

    /// Follows a drag of the pet: the panel moves with the pointer; at the end its place is remembered.
    public func drag(ended: Bool) {
        guard panel != nil else { return }
        let mouse = NSEvent.mouseLocation
        let start = dragStart ?? (mouse, anchor)
        dragStart = start
        anchor = NSPoint(x: start.anchor.x + mouse.x - start.mouse.x, y: start.anchor.y + mouse.y - start.mouse.y)
        layout()
        if ended {
            dragStart = nil
            home = anchor
            defaults.set(Double(anchor.x), forKey: Self.xKey); defaults.set(Double(anchor.y), forKey: Self.yKey)
        }
    }

    private var savedAnchor: NSPoint? {
        if defaults.object(forKey: Self.xKey) != nil {
            return NSPoint(x: defaults.double(forKey: Self.xKey), y: defaults.double(forKey: Self.yKey))
        }
        // 1.8.0 kept the panel's bottom-left corner, with the panel as wide as the pet.
        guard defaults.object(forKey: Self.legacyXKey) != nil else { return nil }
        return NSPoint(x: defaults.double(forKey: Self.legacyXKey) + petSize.width / 2, y: defaults.double(forKey: Self.legacyYKey))
    }
    static let legacyXKey = "pet.floating.x", legacyYKey = "pet.floating.y"

    /// `origin` moved just enough for a panel of `size` to be wholly inside the usable part of the screen it is most on
    /// (the nearest one when it is on none, after a screen was unplugged); with no `origin`, the bottom-right corner of the
    /// first screen. `screens` are visible frames (no Dock or menu bar), so the pet never ends up under the Dock.
    static func onScreen(origin: NSPoint?, size: CGSize, screens: [CGRect]) -> NSPoint {
        if let origin, !screens.isEmpty {
            let frame = CGRect(origin: origin, size: size)
            func overlap(_ s: CGRect) -> CGFloat { let i = s.intersection(frame); return i.isNull ? 0 : i.width * i.height }
            func distance(_ s: CGRect) -> CGFloat { hypot(max(s.minX - frame.midX, 0, frame.midX - s.maxX), max(s.minY - frame.midY, 0, frame.midY - s.maxY)) }
            let screen = screens.max { overlap($0) < overlap($1) }.flatMap { overlap($0) > 0 ? $0 : nil }
                ?? screens.min { distance($0) < distance($1) }!
            return NSPoint(x: min(max(origin.x, screen.minX), screen.maxX - size.width),
                           y: min(max(origin.y, screen.minY), screen.maxY - size.height))
        }
        guard let screen = screens.first else { return origin ?? .zero }
        let margin: CGFloat = 24
        return NSPoint(x: screen.maxX - size.width - margin, y: screen.minY + margin)
    }

    private func makeBubblePanel() -> PetPanel {
        let p = makePanel()
        p.ignoresMouseEvents = true          // what is under the bubble stays usable
        bubblePanel = p
        return p
    }

    private func makePanel() -> PetPanel {
        let p = PetPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .floating
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.hidesOnDeactivate = false
        p.canHide = !staysWhenAppHides
        p.isReleasedWhenClosed = false
        p.becomesKeyOnlyIfNeeded = true
        p.animationBehavior = .none
        return p
    }
}

/// A panel that never becomes the key or main window (typing stays where it was).
final class PetPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Calls `tick` `rate` times a second, in step with the display that `view` is on, with the time the frame being made
/// will be shown, until stopped.
@MainActor
final class DisplayTicker: NSObject {
    private var link: CADisplayLink?
    private let tick: (Date) -> Void

    init(view: NSView, rate: Double, tick: @escaping (Date) -> Void) {
        self.tick = tick
        super.init()
        link = view.displayLink(target: self, selector: #selector(fire(_:)))
        link?.preferredFrameRateRange = CAFrameRateRange(minimum: Float(rate), maximum: Float(rate), preferred: Float(rate))
        link?.add(to: .main, forMode: .common)
    }

    @objc private func fire(_ link: CADisplayLink) {
        tick(Date(timeIntervalSinceNow: link.targetTimestamp - CACurrentMediaTime()))
    }

    func stop() { link?.invalidate(); link = nil }
}
