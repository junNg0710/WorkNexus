// Not in the Flutter app: when a holiday's particles move, and what they look like drawn.
import AppKit
import CoreDomain
import QuartzCore
import XCTest
@testable import CoreUI

@MainActor
final class HolidayEffectViewTests: XCTestCase {
    private typealias Conditions = HolidayEffectView.Conditions
    private let watched = HolidayEffectView.Conditions(windowSeen: true, lowPower: false, appActive: true)
    private let snow = HolidayEffect.of(.christmas, isDark: true)

    private func view(_ conditions: HolidayEffectView.Conditions?, size: CGSize = CGSize(width: 900, height: 600)) -> HolidayEffectView {
        let view = HolidayEffectView(frame: CGRect(origin: .zero, size: size))
        view.conditions = conditions
        return view
    }

    // MARK: when they move

    func testTheyMoveOnlyWhileSomeoneWatches() {
        typealias V = HolidayEffectView
        XCTAssertTrue(V.plays(watched, inBackground: false))
        XCTAssertFalse(V.plays(Conditions(windowSeen: false, lowPower: false, appActive: true), inBackground: false), "hidden, minimised or covered")
        XCTAssertFalse(V.plays(Conditions(windowSeen: false, lowPower: false, appActive: true), inBackground: true))
        XCTAssertFalse(V.plays(Conditions(windowSeen: true, lowPower: true, appActive: true), inBackground: false), "Low Power Mode")
        XCTAssertFalse(V.plays(Conditions(windowSeen: true, lowPower: true, appActive: true), inBackground: true))
        XCTAssertFalse(V.plays(Conditions(windowSeen: true, lowPower: false, appActive: false), inBackground: false), "another app is in front")
        XCTAssertTrue(V.plays(Conditions(windowSeen: true, lowPower: false, appActive: false), inBackground: true), "unless told to go on")
    }

    /// With several screens the window stays in view on its own while another app is worked in on the next one: a
    /// click into that app must not put the particles out.
    func testOnAMacWithSeveralScreensTheParticlesGoOnBesideAnotherApp() {
        typealias V = HolidayEffectView
        typealias Conditions = HolidayEffectView.Conditions
        let beside = Conditions(windowSeen: true, lowPower: false, appActive: false, severalScreens: true)
        XCTAssertTrue(V.plays(beside, inBackground: false))
        XCTAssertFalse(V.plays(Conditions(windowSeen: false, lowPower: false, appActive: false, severalScreens: true), inBackground: false),
                       "covered by the other app on its own screen")
        XCTAssertFalse(V.plays(Conditions(windowSeen: true, lowPower: true, appActive: false, severalScreens: true), inBackground: false),
                       "Low Power Mode")

        // The second screen is unplugged while another app is in front: they rest; plugged in again, they come back.
        let view = HolidayEffectView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
        view.conditions = beside
        view.show(HolidayEffect.of(.christmas, isDark: true))
        XCTAssertTrue(view.playing)
        view.conditions = Conditions(windowSeen: true, lowPower: false, appActive: false)
        XCTAssertFalse(view.playing)
        view.conditions = beside
        XCTAssertTrue(view.playing)
        XCTAssertTrue(view.staged)
    }

    func testNothingShowsBeforeThereIsAnEffect() {
        let view = view(watched)
        XCTAssertFalse(view.playing)
        XCTAssertFalse(view.staged, "no emitter among the window's layers")
        XCTAssertNil(view.emitter.emitterCells)
    }

    func testTheParticlesComeInSoftly() throws {
        let view = view(watched)
        view.show(snow)
        XCTAssertTrue(view.playing)
        XCTAssertTrue(view.emitter.superlayer === view.layer)
        XCTAssertEqual(view.emitter.opacity, 1)
        XCTAssertEqual(view.emitter.emitterCells?.count, HolidayEmitter.cells(for: snow).count)
        let fade = try XCTUnwrap(view.emitter.animation(forKey: HolidayEffectView.fadeKey) as? CABasicAnimation)
        XCTAssertEqual(fade.fromValue as? Float, 0, "an emitter's first frame is as full as its hundredth")
        XCTAssertEqual(fade.toValue as? Float, 1)
        XCTAssertEqual(fade.duration, HolidayEffectView.arrivalDuration)
    }

    func testTheyRestWhileAnotherAppIsInFrontAndComeBack() throws {
        let view = view(watched)
        view.show(snow)
        view.conditions?.appActive = false
        XCTAssertFalse(view.playing)
        XCTAssertEqual(view.emitter.opacity, 0, "they fade away")
        let leave = try XCTUnwrap(view.emitter.animation(forKey: HolidayEffectView.fadeKey) as? CABasicAnimation)
        XCTAssertEqual(leave.toValue as? Float, 0)
        XCTAssertEqual(leave.duration, HolidayEffectView.leaveDuration)
        XCTAssertTrue(view.staged, "still fading")
        view.rest()
        XCTAssertFalse(view.staged, "and then nothing is left for the window server to move or draw")
        XCTAssertNil(view.emitter.animation(forKey: HolidayEffectView.fadeKey))
        XCTAssertNotNil(view.emitter.emitterCells, "the particles are kept for when the app is back")
        view.conditions?.appActive = true
        XCTAssertTrue(view.playing)
        XCTAssertTrue(view.emitter.superlayer === view.layer)
        XCTAssertEqual(view.emitter.opacity, 1)
        let back = try XCTUnwrap(view.emitter.animation(forKey: HolidayEffectView.fadeKey) as? CABasicAnimation)
        XCTAssertEqual(back.fromValue as? Float, 0, "they come in softly again")
    }

    func testCalledBackWhileFadingTheyStay() {
        let view = view(watched)
        view.show(snow)
        view.conditions?.appActive = false
        view.conditions?.appActive = true
        view.rest()     // the end of the fade that was cut short
        XCTAssertTrue(view.playing)
        XCTAssertTrue(view.staged)
        XCTAssertEqual(view.emitter.opacity, 1)
    }

    func testToldToGoOnTheyKeepMovingBehindOtherApps() {
        let view = view(Conditions(windowSeen: true, lowPower: false, appActive: false))
        view.show(snow)
        XCTAssertFalse(view.playing)
        XCTAssertFalse(view.staged)
        view.playsInBackground = true
        XCTAssertTrue(view.playing)
        XCTAssertTrue(view.staged)
        view.playsInBackground = false
        XCTAssertFalse(view.playing)
    }

    func testTheyRestWhenTheWindowCannotBeSeenAndInLowPowerMode() {
        let view = view(watched)
        view.playsInBackground = true
        view.show(snow)
        XCTAssertTrue(view.playing)
        view.conditions?.windowSeen = false
        XCTAssertFalse(view.playing)
        view.conditions?.windowSeen = true
        XCTAssertTrue(view.playing)
        view.conditions?.lowPower = true
        XCTAssertFalse(view.playing)
    }

    /// Outside a window there is nobody to watch: the view asks the window, the app and the system itself.
    func testWithoutAWindowNothingMoves() {
        let view = view(nil)
        view.playsInBackground = true
        view.show(snow)
        XCTAssertFalse(view.playing)
        XCTAssertFalse(view.staged)
    }

    func testTheSameEffectIsNotSetUpTwiceAndAnotherTakesItsPlace() throws {
        let view = view(watched)
        view.show(snow)
        let cells = try XCTUnwrap(view.emitter.emitterCells)
        view.emitter.removeAnimation(forKey: HolidayEffectView.fadeKey)
        view.show(HolidayEffect.of(.christmas, isDark: true))
        XCTAssertTrue(view.emitter.emitterCells?.first === cells.first, "the particles are not started over")
        XCTAssertNil(view.emitter.animation(forKey: HolidayEffectView.fadeKey))
        // The light window's snow is another colour: new particles, which come in softly as the first did.
        view.show(HolidayEffect.of(.christmas, isDark: false))
        XCTAssertFalse(view.emitter.emitterCells?.first === cells.first)
        let fade = try XCTUnwrap(view.emitter.animation(forKey: HolidayEffectView.fadeKey) as? CABasicAnimation)
        XCTAssertEqual(fade.fromValue as? Float, 0)
        XCTAssertTrue(view.playing)
        view.show(nil)
        XCTAssertFalse(view.playing)
        XCTAssertNil(view.emitter.emitterCells)
        view.rest()
        XCTAssertFalse(view.staged)
    }

    func testTheEmitterFollowsTheViewsSize() {
        let view = view(watched, size: CGSize(width: 900, height: 600))
        view.show(HolidayEffect.of(.valentine, isDark: true))
        XCTAssertEqual(view.emitter.frame, CGRect(x: 0, y: 0, width: 900, height: 600))
        XCTAssertEqual(view.emitter.emitterPosition, CGPoint(x: 450, y: -HolidayEmitter.margin), "hearts rise from under the window")
        view.setFrameSize(CGSize(width: 1500, height: 1000))
        view.layout()
        XCTAssertEqual(view.emitter.frame, CGRect(x: 0, y: 0, width: 1500, height: 1000))
        XCTAssertEqual(view.emitter.emitterSize.width, 1500 + 2 * HolidayEmitter.margin)
        XCTAssertEqual(view.emitter.birthRate, 1.25); XCTAssertEqual(view.emitter.lifetime, 1.25)
        XCTAssertTrue(view.layer?.masksToBounds == true, "nothing shows outside the window's content")
    }

    /// The particles are over everything in the window: a click must reach what is under them.
    func testItNeverTakesThePointer() {
        let view = view(watched)
        view.show(snow)
        XCTAssertNil(view.hitTest(CGPoint(x: 450, y: 300)))
        XCTAssertNil(view.hitTest(.zero))
        let host = NSView(frame: CGRect(x: 0, y: 0, width: 900, height: 600)), under = NSView(frame: CGRect(x: 0, y: 0, width: 900, height: 600))
        host.addSubview(under); host.addSubview(view)
        XCTAssertTrue(host.hitTest(CGPoint(x: 450, y: 300)) === under)
    }

    // MARK: what the overlay shows

    func testTheOverlayShowsTheHolidaysEffectUnlessToldNotTo() throws {
        typealias Overlay = HolidayEffectOverlay
        var s = AppSettings()
        s.variant = .dark; s.themeFollowsSystem = false
        let dark = AppTheme(settings: s, holiday: .christmas)
        let usual = try XCTUnwrap(Overlay.shown(theme: dark, effects: AppSettings().holidayEffects, reduceMotion: false))
        XCTAssertEqual(usual.effect, HolidayEffect.of(.christmas, isDark: true))
        XCTAssertFalse(usual.inBackground, "by default they rest while another app is in front")
        XCTAssertNil(Overlay.shown(theme: AppTheme(settings: s, holiday: nil), effects: .always, reduceMotion: false), "an ordinary day")
        XCTAssertNil(Overlay.shown(theme: dark, effects: .always, reduceMotion: true), "Reduce Motion")
        XCTAssertNil(Overlay.shown(theme: dark, effects: .off, reduceMotion: false))
        XCTAssertEqual(Overlay.shown(theme: dark, effects: .always, reduceMotion: false)?.inBackground, true)
        s.variant = .light
        XCTAssertEqual(Overlay.shown(theme: AppTheme(settings: s, holiday: .christmas), effects: .whenActive, reduceMotion: false)?.effect,
                       HolidayEffect.of(.christmas, isDark: false), "the light window's snow")
        // The Hacker theme keeps its colours and still gets the snow.
        s.variant = .hacker
        XCTAssertEqual(Overlay.shown(theme: AppTheme(settings: s, holiday: .christmas), effects: .whenActive, reduceMotion: false)?.effect,
                       HolidayEffect.of(.christmas, isDark: true))
    }

    // MARK: drawn

    /// How many marked points of `picture` are in each third of its height, top first, and in each half of its width.
    private func spread(_ picture: HolidayStage.Picture, against background: (r: Int, g: Int, b: Int)) -> (thirds: [Int], halves: [Int]) {
        var thirds = [0, 0, 0], halves = [0, 0]
        for mark in picture.marks(against: background) {
            thirds[min(mark.y * 3 / picture.height, 2)] += 1
            halves[min(mark.x * 2 / picture.width, 1)] += 1
        }
        return (thirds, halves)
    }

    func testTheStageReadsALayerTheRightWayUp() throws {
        let stage = HolidayStage(size: CGSize(width: 200, height: 120), background: 0xFF151515)
        let corner = CALayer()
        corner.backgroundColor = HolidayArt.rgb(0xFFFF0000)
        corner.frame = CGRect(x: 0, y: 90, width: 40, height: 30)   // y up: the window's top left
        guard let picture = stage.picture(of: [corner]) else { throw XCTSkip("no GPU to draw on") }
        XCTAssertGreaterThan(picture.pixel(10, 10).r, 200)
        XCTAssertLessThan(picture.pixel(10, 110).r, 60)
        XCTAssertLessThan(picture.pixel(150, 10).r, 60)
        XCTAssertEqual(picture.marks(against: stage.backgroundRGB).count, 40 * 30)
    }

    /// The whole window, not a band under the edge the particles come from (what the `line` emitter shape gave).
    func testWhatFallsReachesTheBottomOfTheWindow() throws {
        for holiday in [Holiday.christmas, .newYear, .lunarNewYear] {
            let stage = HolidayStage(size: HolidayEffect.referenceSize, background: 0xFF151515)
            guard let picture = stage.picture(of: HolidayEffect.of(holiday, isDark: true)) else { throw XCTSkip("no GPU to draw on") }
            let (thirds, halves) = spread(picture, against: stage.backgroundRGB)
            for (name, count) in zip(["top", "middle", "bottom"], thirds) { XCTAssertGreaterThan(count, 150, "\(holiday): the \(name) third (\(thirds))") }
            for (name, count) in zip(["left", "right"], halves) { XCTAssertGreaterThan(count, 300, "\(holiday): the \(name) half (\(halves))") }
        }
    }

    func testWhatRisesComesFromTheBottomAndThinsOutOnItsWay() throws {
        for holiday in [Holiday.valentine, .midAutumn, .halloween] {
            let stage = HolidayStage(size: HolidayEffect.referenceSize, background: 0xFF151515)
            guard let picture = stage.picture(of: HolidayEffect.of(holiday, isDark: true)) else { throw XCTSkip("no GPU to draw on") }
            let (thirds, halves) = spread(picture, against: stage.backgroundRGB)
            XCTAssertGreaterThan(thirds[2], 300, "\(holiday): the bottom third (\(thirds))")
            XCTAssertGreaterThan(thirds[1], 150, "\(holiday): the middle third (\(thirds))")
            XCTAssertGreaterThan(thirds[2], thirds[0], "\(holiday): fewer and fainter at the top (\(thirds))")
            for (name, count) in zip(["left", "right"], halves) { XCTAssertGreaterThan(count, 300, "\(holiday): the \(name) half (\(halves))") }
        }
    }

    func testOnALightWindowTheParticlesStillShow() throws {
        for holiday in Holiday.allCases {
            let stage = HolidayStage(size: HolidayEffect.referenceSize, background: 0xFFF8F8F8)
            guard let picture = stage.picture(of: HolidayEffect.of(holiday, isDark: false)) else { throw XCTSkip("no GPU to draw on") }
            XCTAssertGreaterThan(picture.marks(against: stage.backgroundRGB).count, 1500, "\(holiday)")
        }
    }
}
