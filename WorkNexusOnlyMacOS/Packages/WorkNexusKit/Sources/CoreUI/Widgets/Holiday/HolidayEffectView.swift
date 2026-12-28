/// Not in the Flutter app.
import AppKit
import CoreDomain
import SwiftUI

/// What the holiday of the theme lets fall over the window: snow at Christmas, blossom at the Lunar New Year, …
/// Nothing on an ordinary day, with the effects turned off, or when the system asks for reduced motion. It never takes
/// the pointer.
///
/// When they play (`AppSettings.holidayEffects`) is handed in, not read from the theme: a theme that changes has the
/// whole window drawn again (half a second with a long chat open), which a switch in the settings must not cost.
public struct HolidayEffectOverlay: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let effects: HolidayEffects

    public init(effects: HolidayEffects) { self.effects = effects }

    public var body: some View {
        if let show = Self.shown(theme: theme, effects: effects, reduceMotion: reduceMotion) {
            HolidayEffectLayers(effect: show.effect, inBackground: show.inBackground)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// What goes over the window under `theme`, and whether it goes on while another app is in front. nil for nothing.
    static func shown(theme: AppTheme, effects: HolidayEffects, reduceMotion: Bool) -> (effect: HolidayEffect, inBackground: Bool)? {
        guard let holiday = theme.holiday, effects != .off, !reduceMotion else { return nil }
        return (HolidayEffect.of(holiday, isDark: theme.colors.isDark), effects == .always)
    }
}

private struct HolidayEffectLayers: NSViewRepresentable {
    let effect: HolidayEffect
    let inBackground: Bool

    func makeNSView(context: Context) -> HolidayEffectView { HolidayEffectView() }

    func updateNSView(_ view: HolidayEffectView, context: Context) {
        view.playsInBackground = inBackground
        view.show(effect)
    }
}

/// The particles of a holiday as one Core Animation emitter layer.
///
/// The window server moves and draws the particles: the main thread sets the emitter up once and is not asked again, so
/// nothing in the window is laid out or drawn for them (measured: the main thread's time and its late frames are the
/// same with them and without). Drawn by SwiftUI (a `Canvas` under a `TimelineView`) the whole window would be worked
/// out again on every screen frame for as long as the holiday lasts.
///
/// They are not free either: while they move, the part of the screen the window shows is put together again on every
/// frame - about a tenth of one core of the window server and as much of the graphics card for a 1512-point window in
/// full view at 120 frames a second, next to nothing for one behind other windows (in a window of their own they cost
/// the same). So they rest whenever nobody watches: while the window is hidden, minimised or covered, in Low Power
/// Mode, and, unless told to go on (`playsInBackground`), while another app is in front on a Mac with one screen.
/// With several screens the window stays in view on its own screen while another app is worked in on the next one:
/// there they go on for as long as the window is seen. At rest the emitter is not among the window's layers at all:
/// nothing is left for the window server to move or draw.
public final class HolidayEffectView: NSView {
    /// What decides whether the particles move, apart from the user's own choice.
    struct Conditions: Equatable {
        var windowSeen: Bool
        var lowPower: Bool
        var appActive: Bool
        /// The Mac has more than one screen: a window that is not in front is still looked at.
        var severalScreens = false
    }

    let emitter = CAEmitterLayer()
    private(set) var effect: HolidayEffect?
    /// Whether the particles are moving now.
    private(set) var playing = false
    /// Whether they go on while another app is in front (`HolidayEffects.always`).
    public var playsInBackground = false { didSet { if playsInBackground != oldValue { refresh() } } }
    /// Stands in for the window, the app and the system in a unit test (nil: asked of them).
    var conditions: Conditions? { didSet { refresh() } }
    private var observers: [NSObjectProtocol] = []

    public override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        emitter.opacity = 0
        layer?.masksToBounds = true
    }

    /// Whether the emitter is among the window's layers: only then does the window server move and draw its particles.
    var staged: Bool { emitter.superlayer != nil }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// Clicks, hovers and drags go to what is under the particles.
    public override func hitTest(_ point: NSPoint) -> NSView? { nil }

    public func show(_ effect: HolidayEffect?) {
        guard effect != self.effect else { return }
        self.effect = effect
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        emitter.emitterCells = effect.map(HolidayEmitter.cells)
        CATransaction.commit()
        place()
        // Other particles are there all at once, as full as after a minute: they come in softly like the first ones.
        if playing, effect != nil { fade(in: true, from: 0) }
        refresh()
    }

    public override func layout() {
        super.layout()
        place()
    }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        if let window {
            let center = NotificationCenter.default
            let watch = { [weak self] (name: Notification.Name, object: Any?) in
                center.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.refresh() } }
            }
            observers = [
                watch(NSWindow.didChangeOcclusionStateNotification, window),
                watch(.NSProcessInfoPowerStateDidChange, nil),
                watch(NSApplication.didBecomeActiveNotification, nil),
                watch(NSApplication.didResignActiveNotification, nil),
                watch(NSApplication.didChangeScreenParametersNotification, nil),
            ]
        }
        refresh()
    }

    private func place() {
        guard let effect, bounds.width > 0, bounds.height > 0 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        HolidayEmitter.place(emitter, flow: effect.flow, in: bounds.size)
        CATransaction.commit()
    }

    /// Whether the particles move: someone can see the window, the Mac is not saving power, and the app is the one in
    /// front, or the window has a screen to itself beside the app in front, or they were asked to go on behind the
    /// others.
    static func plays(_ now: Conditions, inBackground: Bool) -> Bool {
        now.windowSeen && !now.lowPower && (now.appActive || now.severalScreens || inBackground)
    }

    private var now: Conditions {
        conditions ?? Conditions(windowSeen: window?.occlusionState.contains(.visible) ?? false,
                                 lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled, appActive: NSApplication.shared.isActive,
                                 severalScreens: NSScreen.screens.count > 1)
    }

    private func refresh() {
        let plays = effect != nil && Self.plays(now, inBackground: playsInBackground)
        guard plays != playing else { return }
        playing = plays
        fade(in: plays)
    }

    /// Brings the particles in, or lets them go and then takes the emitter out, so that nothing is left to draw. It
    /// goes on from how much of them shows now, unless told where to start (`from`).
    private func fade(in arriving: Bool, from start: Float? = nil) {
        let from = start ?? (staged ? (emitter.presentation()?.opacity ?? emitter.opacity) : 0)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if arriving, !staged { layer?.addSublayer(emitter) }
        emitter.opacity = arriving ? 1 : 0
        CATransaction.commit()
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = from
        fade.toValue = arriving ? 1 : 0
        fade.duration = arriving ? Self.arrivalDuration : Self.leaveDuration
        CATransaction.begin()
        if !arriving { CATransaction.setCompletionBlock { [weak self] in MainActor.assumeIsolated { self?.rest() } } }
        emitter.add(fade, forKey: Self.fadeKey)
        CATransaction.commit()
    }

    /// The particles have gone (unless they were called back meanwhile): the emitter is taken out of the window's layers.
    func rest() {
        guard !playing, staged else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        emitter.removeAnimation(forKey: Self.fadeKey)
        emitter.removeFromSuperlayer()
        CATransaction.commit()
    }

    static let fadeKey = "holiday-fade"
    static let arrivalDuration: CFTimeInterval = 1.2
    static let leaveDuration: CFTimeInterval = 0.6
}
