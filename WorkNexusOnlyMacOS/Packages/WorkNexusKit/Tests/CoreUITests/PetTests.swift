import AppKit
import CoreDomain
import SwiftUI
import XCTest
@testable import CoreUI

/// The TBChat character: its sprite sheet, and what it does.
@MainActor
final class PetTests: XCTestCase {
    private func blankAtlas() -> CGImage {
        let w = PetSpriteSheet.columns * PetSpriteSheet.cellWidth, h = PetSpriteSheet.rows * PetSpriteSheet.cellHeight
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return ctx.makeImage()!
    }

    func testTheSheetIsCutIntoTheFramesOfEachAnimation() throws {
        let sheet = try XCTUnwrap(PetSpriteSheet(atlas: blankAtlas()))
        for a in PetAnimation.allCases {
            XCTAssertEqual(sheet.frame(a, 0)?.width, 192)
            XCTAssertEqual(sheet.frame(a, 0)?.height, 208)
            // Frames wrap around, backwards too.
            XCTAssertNotNil(sheet.frame(a, a.frames + 3)); XCTAssertNotNil(sheet.frame(a, -1))
        }
        XCTAssertEqual(PetAnimation.allCases.reduce(0) { $0 + $1.frames }, 57)   // the 57 frames of the character
        XCTAssertEqual(Set(PetAnimation.allCases.map(\.row)).count, 9)
        let tooSmall = CGContext(data: nil, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
        XCTAssertNil(PetSpriteSheet(atlas: tooSmall))
    }

    /// The sheet that ships with the app has a character in the cell of every frame and nothing in the unused cells.
    func testTheShippedSheetHasAFigureInEveryFrame() throws {
        let atlas = try shippedAtlas()
        XCTAssertEqual(atlas.width, 1536); XCTAssertEqual(atlas.height, 1872)
        let sheet = try XCTUnwrap(PetSpriteSheet(atlas: atlas))
        for a in PetAnimation.allCases { for i in 0..<a.frames {
            XCTAssertGreaterThan(opaquePixels(try XCTUnwrap(sheet.frame(a, i))), 800, "\(a) frame \(i) is empty")
        } }
        // The cell after the last frame of a short row is empty.
        let rep = NSBitmapImageRep(cgImage: atlas)
        let unusedX = 7 * 192 + 96, row = PetAnimation.waving.row * 208 + 100
        XCTAssertEqual(rep.colorAt(x: unusedX, y: row)?.alphaComponent ?? 1, 0, accuracy: 0.01)
    }

    private func shippedAtlas() throws -> CGImage {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("App/Resources/Pet/tbchat-pet.png")
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(file as CFURL, nil), "sheet missing at \(file.path)")
        return try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    /// A sheet whose working row has a figure that moves `shift` points from one frame to the next.
    private func atlas(workingRowShift shift: Int) -> CGImage {
        let w = PetSpriteSheet.columns * PetSpriteSheet.cellWidth, h = PetSpriteSheet.rows * PetSpriteSheet.cellHeight
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        let bottom = h - (PetAnimation.running.row + 1) * PetSpriteSheet.cellHeight      // a context counts from the bottom
        for frame in 0..<PetAnimation.running.frames {
            ctx.fill(CGRect(x: frame * PetSpriteSheet.cellWidth + 40 + (frame % 2) * shift, y: bottom + 20, width: 80, height: 120))
        }
        return ctx.makeImage()!
    }

    /// The format does not say whether a pet sits at its work or runs on the spot, so the frames do: a figure that keeps
    /// its outline through the working row is settled there. The TBChat character is; a row with nothing in it is not.
    func testASheetTellsWhetherItsWorkingRowIsSettled() throws {
        XCTAssertTrue(PetSpriteSheet.sitsAtWork(try shippedAtlas()), "seated at its laptop")
        XCTAssertTrue(PetSpriteSheet.sitsAtWork(atlas(workingRowShift: 1)))
        XCTAssertFalse(PetSpriteSheet.sitsAtWork(atlas(workingRowShift: 30)), "running on the spot")
        XCTAssertFalse(PetSpriteSheet.sitsAtWork(blankAtlas()))
        XCTAssertEqual(PetSpriteSheet(atlas: blankAtlas())?.sitsAtWork, false)
        // Read from a file, it is measured unless the caller knows.
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("pet-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: file) }
        let out = try XCTUnwrap(CGImageDestinationCreateWithURL(file as CFURL, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(out, atlas(workingRowShift: 1), nil)
        XCTAssertTrue(CGImageDestinationFinalize(out))
        XCTAssertEqual(PetSpriteSheet(contentsOf: file)?.sitsAtWork, true)
        XCTAssertEqual(PetSpriteSheet(contentsOf: file, sitsAtWork: false)?.sitsAtWork, false)
    }

    private func opaquePixels(_ image: CGImage) -> Int {
        let rep = NSBitmapImageRep(cgImage: image)
        var n = 0
        for x in stride(from: 0, to: rep.pixelsWide, by: 3) { for y in stride(from: 0, to: rep.pixelsHigh, by: 3) {
            if (rep.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.5 { n += 1 }
        } }
        return n
    }

    // MARK: What it does

    /// A clock the test moves: every `tick` is one sprite frame later.
    private final class Clock { var date = Date(timeIntervalSince1970: 1_000_000) }
    private let clock = Clock()

    private func director(_ rolls: [Double] = []) -> PetDirector {
        var queue = rolls
        let clock = clock
        return PetDirector(random: { queue.isEmpty ? 0.5 : queue.removeFirst() }, now: { clock.date })
    }

    /// Ticks until `done`, at most `limit` frames.
    private func tick(_ d: PetDirector, limit: Int = 4000, until done: () -> Bool) {
        for _ in 0..<limit where !done() { clock.date += d.frameDuration; d.tick() }
    }

    func testItIdlesAndLoopsItsFrames() {
        let d = director()
        XCTAssertEqual(d.animation, .idle)
        for _ in 0..<PetAnimation.idle.frames { d.tick() }
        XCTAssertEqual(d.frame, 0)
        XCTAssertEqual(d.animation, .idle)
    }

    func testAPokeWavesOnceAndGoesBackToIdling() {
        let d = director()
        d.poke()
        XCTAssertEqual(d.animation, .waving)
        for _ in 0..<PetAnimation.waving.frames { d.tick() }
        XCTAssertEqual(d.animation, .idle)
    }

    func testCelebratingJumpsTwice() {
        let d = director()
        d.celebrate()
        XCTAssertEqual(d.animation, .jumping)
        for _ in 0..<PetAnimation.jumping.frames { d.tick() }
        XCTAssertEqual(d.animation, .jumping)             // the second jump
        for _ in 0..<PetAnimation.jumping.frames { d.tick() }
        XCTAssertEqual(d.animation, .idle)
    }

    func testTheMoodSetsWhatItDoesWhenNothingElseGoesOn() {
        let d = director()
        d.mood = .busy;    XCTAssertEqual(d.animation, .running)
        d.mood = .offline; XCTAssertEqual(d.animation, .idle)       // dimmed by the view, not animated
        d.mood = .attention; XCTAssertEqual(d.animation, .waiting)
        d.mood = .calm;    XCTAssertEqual(d.animation, .idle)
        d.mood = .trouble; XCTAssertEqual(d.animation, .failed)
        tick(d) { d.animation != .failed }
        XCTAssertEqual(d.animation, .idle)                // it shows the trouble twice, then settles
        // A gesture under way is finished before the new mood shows.
        d.poke(); d.mood = .busy
        XCTAssertEqual(d.animation, .waving)
        for _ in 0..<PetAnimation.waving.frames { d.tick() }
        XCTAssertEqual(d.animation, .running)
    }

    func testAfterAWhileIdlingItWalksSomewhereElseAndStopsThere() {
        // Rolls: the first wait, the next wait (set when it acts), then "walk" and where to.
        let d = director([0.0, 0.5, 0.1, 0.1])
        d.roomWidth = 900
        d.place(x: 0.9, y: 1)
        tick(d) { d.isWalking }
        XCTAssertEqual(d.animation, .runningLeft)         // the target is to its left
        let walk = try! XCTUnwrap(d.walk)
        XCTAssertEqual(walk.to, 0.1, accuracy: 0.001)
        // 0.8 of a 900 pt room at 90 pt/s: 8 s of walking whatever the window's width, and the time to gather pace and stop.
        XCTAssertEqual(walk.duration, 8 + PetDirector.Walk.ramp, accuracy: 0.01)
        tick(d) { !d.isWalking }
        XCTAssertEqual(d.animation, .idle)
        XCTAssertNil(d.walk)
        XCTAssertEqual(d.x, 0.1, accuracy: 0.001)
    }

    /// A calm pet that has walked somewhere stands a moment, sits down for a rest, stands up, and walks on only later.
    func testAfterAWalkItSitsDownForARestThenStandsUpAndWalksOnLater() {
        let d = director([0.0, 0.5, 0.1, 0.1])
        d.roomWidth = 900
        d.place(x: 0.9, y: 1)
        tick(d) { d.isWalking }
        tick(d) { !d.isWalking }
        XCTAssertEqual(d.animation, .idle)
        XCTAssertFalse(d.isResting)
        var start = clock.date
        tick(d) { d.isResting }
        XCTAssertEqual(d.animation, .running, "seated: the working row")
        XCTAssertLessThanOrEqual(clock.date.timeIntervalSince(start), 4 + 2)   // 2-4 s of standing, to the end of an idle cycle
        start = clock.date
        tick(d) { !d.isResting }
        XCTAssertEqual(d.animation, .idle)
        XCTAssertGreaterThanOrEqual(clock.date.timeIntervalSince(start), 10)
        XCTAssertLessThanOrEqual(clock.date.timeIntervalSince(start), 20 + 2)
        XCTAssertEqual(d.x, 0.1, accuracy: 0.001, "it rested where the walk ended")
        // Up again, it stands about a while before it walks on.
        start = clock.date
        tick(d) { d.isWalking || d.animation.isGesture }
        XCTAssertGreaterThanOrEqual(clock.date.timeIntervalSince(start), 8)
    }

    /// A rest gives way to anything that happens: a poke, or the app getting busy.
    func testARestEndsWhenItIsPokedOrTheMoodChanges() {
        let d = director([0.0, 0.5, 0.1, 0.1])
        d.roomWidth = 900
        d.place(x: 0.9, y: 1)
        tick(d) { d.isResting }
        d.poke()
        XCTAssertFalse(d.isResting)
        XCTAssertEqual(d.animation, .waving)
        tick(d) { !d.animation.isGesture }
        XCTAssertEqual(d.animation, .idle, "it stays standing after the wave")

        let busy = director([0.0, 0.5, 0.1, 0.1])
        busy.roomWidth = 900
        busy.place(x: 0.9, y: 1)
        tick(busy) { busy.isResting }
        busy.mood = .attention
        XCTAssertFalse(busy.isResting)
        XCTAssertEqual(busy.animation, .waiting)
        // In another mood it rests after a walk all the same (with unread notifications waiting it never sat down at
        // all), and stands up into what that mood has it do.
        busy.place(x: 0.9, y: 1)
        tick(busy) { busy.isWalking }
        tick(busy) { !busy.isWalking }
        XCTAssertEqual(busy.animation, .waiting)
        tick(busy) { busy.isResting }
        XCTAssertEqual(busy.animation, .running)
        tick(busy) { !busy.isResting }
        XCTAssertEqual(busy.animation, .waiting)
    }

    /// A pet whose sheet has no seated frames (its working row runs on the spot) rests standing: as long, where the walk
    /// ended, in what its mood has it do.
    func testAPetWithNoSeatedFramesRestsStanding() {
        let d = director([0.0, 0.5, 0.1, 0.1])
        d.sitsToRest = false
        d.roomWidth = 900
        d.place(x: 0.9, y: 1)
        tick(d) { d.isResting }
        XCTAssertEqual(d.animation, .idle)
        let start = clock.date
        var ran = false
        tick(d) { ran = ran || d.animation == .running; return !d.isResting }
        XCTAssertFalse(ran)
        XCTAssertGreaterThanOrEqual(clock.date.timeIntervalSince(start), 10)
        XCTAssertEqual(d.x, 0.1, accuracy: 0.001)
        tick(d) { d.isWalking }
        XCTAssertTrue(d.isWalking, "and it walks on")
    }

    /// A downloaded pet's legs go by its own sheet's timings: at full pace each frame shows as long as its format says.
    func testADownloadedPetsLegsGoByItsOwnTimings() {
        let d = director([0.0, 0.5, 0.1, 0.1])
        d.timing = .codex
        d.roomWidth = 900
        d.place(x: 0.9, y: 1)
        tick(d) { d.isWalking }
        let walk = try! XCTUnwrap(d.walk), timing = PetTiming.codex, a = PetAnimation.runningLeft, ramp = PetDirector.Walk.ramp
        let atPace = d.legs.filter { $0.at > ramp + 0.3 && $0.at < walk.duration - ramp - 0.3 }
        XCTAssertGreaterThan(atPace.count, 2 * a.frames)
        for (one, next) in zip(atPace, atPace.dropFirst()) {
            XCTAssertEqual(next.frame, (one.frame + 1) % a.frames)
            XCTAssertEqual(next.at - one.at, timing.duration(a, frame: one.frame), accuracy: 1e-6)
        }
        XCTAssertEqual(Double(d.legs.count), 720 / (PetDirector.walkSpeed * timing.cycle(a)) * Double(a.frames), accuracy: 2)
    }

    /// Its place while walking is a smooth function of time: it never jumps, never goes back, gathers pace at the start,
    /// slows down into the end, and is exactly at the target when the walk is over.
    func testAWalkGlidesFromStartToTarget() {
        let start = Date(timeIntervalSince1970: 0)
        let walk = PetDirector.Walk(from: 0.2, to: 0.8, start: start, duration: 4)
        XCTAssertEqual(walk.x(at: start), 0.2)
        XCTAssertEqual(walk.x(at: start + 2), 0.5, accuracy: 0.0001)
        XCTAssertEqual(walk.x(at: start + 4), 0.8, accuracy: 0.0001)
        XCTAssertEqual(walk.x(at: start + 99), 0.8)                       // and stays there
        XCTAssertEqual(walk.x(at: start - 1), 0.2)
        var last = 0.2, biggest = 0.0
        for i in 1...480 {                                               // 120 frames a second
            let x = walk.x(at: start + Double(i) / 120)
            XCTAssertGreaterThanOrEqual(x, last)
            biggest = max(biggest, x - last); last = x
        }
        XCTAssertLessThan(biggest, 0.002, "no frame moves it more than a hair")
        // It starts and ends slowly: the first and last tenth of a second cover less ground than one in the middle.
        let early = walk.x(at: start + 0.1) - 0.2, middle = walk.x(at: start + 2.05) - walk.x(at: start + 1.95)
        XCTAssertLessThan(early, middle / 4)
        XCTAssertFalse(walk.isOver(at: start + 3.9)); XCTAssertTrue(walk.isOver(at: start + 4))
    }

    /// Between gathering pace and slowing down it goes at one pace, the same on a short walk as on a long one; a walk
    /// too short to get up to that pace is still at its target on time, and never went faster.
    func testAWalkGoesAtOnePaceBetweenItsEnds() {
        let start = Date(timeIntervalSince1970: 0), speed = PetDirector.walkSpeed, ramp = PetDirector.Walk.ramp
        for points in [60.0, 300, 1800] {
            let walk = PetDirector.Walk(from: 0, to: 1, start: start, duration: PetDirector.Walk.duration(points: points, speed: speed))
            XCTAssertEqual(walk.duration, points / speed + ramp, accuracy: 1e-9)
            // Points a second, measured over a hundredth of a second: full pace all the way between the two ramps.
            func pace(_ t: Double) -> Double { (walk.x(at: start + t + 0.005) - walk.x(at: start + t - 0.005)) * points / 0.01 }
            XCTAssertEqual(pace(ramp + 0.01), speed, accuracy: 0.01)
            XCTAssertEqual(pace(walk.duration / 2), speed, accuracy: 0.01)
            XCTAssertEqual(pace(walk.duration - ramp - 0.01), speed, accuracy: 0.01)
            XCTAssertEqual(pace(ramp / 2), speed / 2, accuracy: 0.01, "half way up the ramp, half the pace")
            XCTAssertEqual(walk.x(at: start + walk.duration), 1, accuracy: 1e-9)
        }
        let short = PetDirector.Walk(from: 0.5, to: 0.4, start: start, duration: PetDirector.Walk.duration(points: 10, speed: speed))
        XCTAssertLessThan(short.duration, 2 * ramp)
        XCTAssertEqual(short.x(at: start + short.duration / 2), 0.45, accuracy: 1e-6)   // a date is no finer than that
        XCTAssertEqual(short.x(at: start + short.duration), 0.4, accuracy: 1e-6)
        var last = 0.5, fastest = 0.0
        for i in 1...Int(short.duration * 1000) {
            let x = short.x(at: start + Double(i) / 1000)
            XCTAssertLessThanOrEqual(x, last)
            fastest = max(fastest, (last - x) * 100 * 1000); last = x       // a tenth of the room is 10 points
        }
        XCTAssertLessThan(fastest, speed)
    }

    /// Walking, its legs follow the ground it has covered: slow while it gathers pace, at the sheet's own pace at full
    /// speed, one frame after the other - worked out once as it sets off, for the sprite's layer to play.
    func testItsLegsKeepUpWithTheGroundItCovers() {
        let d = director([0.0, 0.5, 0.1, 0.1])
        d.roomWidth = 900
        d.place(x: 0.9, y: 1)
        XCTAssertTrue(d.legs.isEmpty)
        tick(d) { d.isWalking }
        let walk = try! XCTUnwrap(d.walk), frames = PetAnimation.runningLeft.frames, each = PetAnimation.runningLeft.frameDuration
        XCTAssertEqual(d.legs.first, PetDirector.Step(frame: 0, at: 0))
        for (a, b) in zip(d.legs, d.legs.dropFirst()) {
            XCTAssertEqual(b.frame, (a.frame + 1) % frames, "one frame on, never back")
            XCTAssertGreaterThan(b.at, a.at)
        }
        XCTAssertLessThan(try XCTUnwrap(d.legs.last).at, walk.duration)
        // 720 points at a round of the legs every 64.8: a little over eleven rounds.
        XCTAssertEqual(Double(d.legs.count), 720 / (PetDirector.walkSpeed * each * Double(frames)) * Double(frames), accuracy: 2)
        // At full pace a frame shows as long as the sheet says.
        let ramp = PetDirector.Walk.ramp
        let atPace = d.legs.filter { $0.at > ramp + each && $0.at < walk.duration - ramp - each }
        for (a, b) in zip(atPace, atPace.dropFirst()) { XCTAssertEqual(b.at - a.at, each, accuracy: 1e-6) }
        // Gathering pace it covers half the ground, so its legs go half as often; the first step comes early.
        XCTAssertEqual(Double(d.legs.filter { $0.at > 0 && $0.at <= ramp }.count), ramp / each / 2, accuracy: 1)
        XCTAssertEqual(Double(d.legs.filter { $0.at >= walk.duration - ramp }.count), ramp / each / 2, accuracy: 1)
        XCTAssertLessThan(d.legs[1].at, 0.2)
        // Its frame clock leaves the legs alone on the way, and is due again just as the walk ends.
        clock.date = walk.start + walk.duration - 0.1
        d.tick()
        XCTAssertNotNil(d.walk)
        XCTAssertEqual(d.frame, 0)
        XCTAssertEqual(d.tickInterval, 0.1, accuracy: 1e-6)
        clock.date = walk.start + walk.duration
        d.tick()
        XCTAssertNil(d.walk)
        XCTAssertTrue(d.legs.isEmpty)
    }

    /// A pet told to go at another pace (the floating one, a whole point each frame of its screen) takes that long over
    /// a walk, and its legs still go with the ground: faster, the same number of steps.
    func testAtAnotherPaceItsLegsStillGoWithTheGround() {
        func walked(pace: Double) -> (duration: TimeInterval, steps: Int) {
            let d = director([0.0, 0.5, 0.1, 0.1])
            d.roomWidth = 900; d.pace = pace
            d.place(x: 0.9, y: 1)
            tick(d) { d.isWalking }
            return (d.walk?.duration ?? 0, d.legs.count)
        }
        let usual = walked(pace: PetDirector.walkSpeed), fast = walked(pace: 120)
        XCTAssertEqual(fast.duration, 720 / 120 + PetDirector.Walk.ramp, accuracy: 0.01)
        XCTAssertEqual(fast.steps, usual.steps)
    }

    /// When it has come how far, and how far it has come when: the same walk read both ways.
    func testAWalkCanBeReadByTimeOrByGround() {
        let start = Date(timeIntervalSince1970: 0)
        for duration in [0.3, 0.7, 4.0, 21.5] {
            let walk = PetDirector.Walk(from: 0, to: 1, start: start, duration: duration)
            for i in 0...200 {
                let p = Double(i) / 200
                XCTAssertEqual(walk.progress(at: start + walk.time(atProgress: p)), p, accuracy: 1e-6)
            }
            XCTAssertEqual(walk.time(atProgress: 0), 0); XCTAssertEqual(walk.time(atProgress: 1), duration, accuracy: 1e-9)
        }
    }

    /// The legs as the layer plays them: a cell from its time to the next one's, begun when the walk began.
    func testTheLayerPlaysTheLegsOnTime() throws {
        let start = Date(timeIntervalSince1970: 0)
        let cells = (0..<4).map { CGRect(x: Double($0) / 8, y: 0.25, width: 0.125, height: 0.125) }
        let legs = PetWalkLegs(start: start, duration: 2, times: [0, 0.5, 1, 1.5], cells: cells)
        let layer = CALayer()
        let play = try XCTUnwrap(PetSpriteLayer.animation(legs, elapsed: 0.4, layer: layer))
        XCTAssertEqual(play.calculationMode, .discrete)
        XCTAssertEqual(play.keyTimes?.map(\.doubleValue), [0, 0.25, 0.5, 0.75, 1])
        XCTAssertEqual(play.values?.count, 4)
        XCTAssertEqual((play.values?.first as? NSValue)?.rectValue, PetSpriteLayer.layerRect(cells[0]))
        XCTAssertEqual(play.duration, 2)
        XCTAssertEqual(play.beginTime, layer.convertTime(CACurrentMediaTime(), from: nil) - 0.4, accuracy: 0.05)
        // A walk that is over already (the view came late) plays nothing.
        XCTAssertNil(PetSpriteLayer.animation(legs, elapsed: 2.5, layer: layer))
    }

    /// Sets off on its next walk and gets there; where the walk went.
    private func walkOn(_ d: PetDirector) -> Double {
        tick(d) { d.isWalking }
        let to = d.walk?.to ?? -1
        tick(d) { !d.isWalking }
        return to
    }

    /// Every third walk goes to its corner, a little way in from the right end of its room, and there it sits down at
    /// once - whatever its mood - before it stands up and walks on.
    func testEveryThirdWalkGoesToItsCornerAndThereItSitsDownAtOnce() {
        for mood in [PetDirector.Mood.calm, .attention] {
            let d = director()
            d.mood = mood
            d.roomWidth = 900
            d.place(x: 0.2, y: 1)
            for n in 1...6 {
                let to = walkOn(d)
                guard n % PetDirector.cornerEvery == 0 else {
                    XCTAssertLessThan(to, d.corner, "walk \(n)")
                    XCTAssertFalse(d.isResting, "elsewhere it stands a moment first")
                    continue
                }
                XCTAssertEqual(to, d.corner, "walk \(n)")
                XCTAssertEqual(d.x, d.corner)
                XCTAssertEqual((1 - d.x) * d.roomWidth, PetDirector.cornerGap, accuracy: 0.001, "near the edge, not up against it")
                XCTAssertTrue(d.isResting, "seated as soon as it got there")
                XCTAssertEqual(d.animation, .running)
                let start = clock.date
                tick(d) { !d.isResting }
                XCTAssertGreaterThanOrEqual(clock.date.timeIntervalSince(start), 10)
                XCTAssertEqual(d.animation, mood == .calm ? .idle : .waiting, "up again, back to what its mood has it do")
            }
        }
    }

    /// All but in its corner when that walk is due (dragged there, say), it walks off first and goes there the time after.
    func testAllButInItsCornerItGoesThereOnTheWalkAfter() {
        let d = director()
        d.roomWidth = 900
        d.place(x: 0.2, y: 1)
        XCTAssertLessThan(walkOn(d), d.corner)
        XCTAssertLessThan(walkOn(d), d.corner)
        d.place(x: 0.9, y: 1)
        XCTAssertLessThan(walkOn(d), 0.8)
        XCTAssertEqual(walkOn(d), d.corner)
        XCTAssertLessThan(walkOn(d), d.corner, "and the count starts over")
    }

    /// No walk of its own ends up against the right edge: one that would stops in its corner, and counts as a visit.
    func testNoWalkEndsPastItsCorner() {
        // Rolls: the first wait, the next wait, "walk", where to (all the way right).
        let d = director([0.0, 0.5, 0.1, 0.999])
        d.roomWidth = 900
        d.place(x: 0.2, y: 1)
        XCTAssertEqual(walkOn(d), d.corner)
        XCTAssertTrue(d.isResting)
        // A room too small to leave that much free keeps its corner in its right half.
        d.roomWidth = 60
        XCTAssertEqual(d.corner, 0.5)
    }

    func testPlacingOrPokingItMidWalkLeavesItWhereItHadGotTo() {
        let d = director([0.0, 0.5, 0.1, 0.1])
        d.roomWidth = 900
        d.place(x: 0.9, y: 1)
        tick(d) { d.isWalking }
        clock.date += (d.walk?.duration ?? 0) / 2                         // half way
        let midway = d.x(at: clock.date)
        XCTAssertEqual(midway, 0.5, accuracy: 0.01)
        d.poke()
        XCTAssertEqual(d.animation, .waving)
        XCTAssertNil(d.walk)
        XCTAssertEqual(d.x, midway, accuracy: 0.0001, "it does not jump back to where it set off, nor ahead to its target")
        d.place(x: 4, y: -2)
        XCTAssertEqual(d.x, 1); XCTAssertEqual(d.y, 0)
    }

    func testTheSheetCellOfAFrame() throws {
        let sheet = try XCTUnwrap(PetSpriteSheet(atlas: blankAtlas()))
        let first = sheet.unitRect(.idle, 0)
        XCTAssertEqual(first, CGRect(x: 0, y: 0, width: 1.0 / 8, height: 1.0 / 9))
        let waving = sheet.unitRect(.waving, 2)
        XCTAssertEqual(waving.minX, 2.0 / 8, accuracy: 1e-9); XCTAssertEqual(waving.minY, 3.0 / 9, accuracy: 1e-9)
        XCTAssertEqual(sheet.unitRect(.waving, 4), sheet.unitRect(.waving, 0))   // frames wrap
        // A layer counts rows from the bottom.
        XCTAssertEqual(PetSpriteLayer.layerRect(first).minY, 8.0 / 9, accuracy: 1e-9)
    }

    func testANotificationWavesTwiceAndAFinishedJobIsLookedOver() {
        let d = director()
        d.notify()
        XCTAssertEqual(d.animation, .waving)
        for _ in 0..<PetAnimation.waving.frames { d.tick() }
        XCTAssertEqual(d.animation, .waving)
        for _ in 0..<PetAnimation.waving.frames { d.tick() }
        XCTAssertEqual(d.animation, .idle)
        d.done()
        XCTAssertEqual(d.animation, .review)
        d.notify(); d.done()                              // a finished job does not cut a wave short
        XCTAssertEqual(d.animation, .waving)
    }

    func testItDoesNotWanderInARoomAsSmallAsItself() {
        let d = director([0.0, 0.5, 0.1, 0.1])
        d.canWander = false
        tick(d, limit: 2000) { d.isWalking }
        XCTAssertFalse(d.isWalking)
    }

    func testCodexTimingHoldsTheLastFrameLonger() {
        XCTAssertEqual(PetTiming.codex.duration(.idle, frame: 0), 0.28, accuracy: 1e-9)
        XCTAssertEqual(PetTiming.codex.duration(.idle, frame: 5), 0.32, accuracy: 1e-9)
        XCTAssertEqual(PetTiming.codex.duration(.idle, frame: 6), 0.28, accuracy: 1e-9)   // wraps
        for a in PetAnimation.allCases { XCTAssertEqual(PetTiming.codexMilliseconds(a).count, a.frames, "\(a)") }
        XCTAssertEqual(PetTiming.steady.duration(.running, frame: 3), PetAnimation.running.frameDuration)
        let d = director()
        d.timing = .codex
        XCTAssertEqual(d.frameDuration, 0.28, accuracy: 1e-9)
        d.tick()
        XCTAssertEqual(d.frameDuration, 0.11, accuracy: 1e-9)
    }

    private func atlas(rows: Int) -> CGImage {
        CGContext(data: nil, width: 8 * 192, height: rows * 208, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
    }

    func testAV2SheetCanLookInSixteenDirections() throws {
        let v1 = try XCTUnwrap(PetSpriteSheet(atlas: atlas(rows: 9)))
        XCTAssertEqual(v1.version, .v1); XCTAssertFalse(v1.canLook)
        XCTAssertNil(v1.lookUnitRect(0)); XCTAssertNil(v1.neutralLookUnitRect)
        let v2 = try XCTUnwrap(PetSpriteSheet(atlas: atlas(rows: 11)))
        XCTAssertEqual(v2.version, .v2); XCTAssertTrue(v2.canLook)
        XCTAssertEqual(v2.unitRect(.idle, 0), CGRect(x: 0, y: 0, width: 1.0 / 8, height: 1.0 / 11))
        let up = try XCTUnwrap(v2.lookUnitRect(0)), left = try XCTUnwrap(v2.lookUnitRect(12))
        XCTAssertEqual(up.minY, 9.0 / 11, accuracy: 1e-9); XCTAssertEqual(up.minX, 0)
        XCTAssertEqual(left.minY, 10.0 / 11, accuracy: 1e-9); XCTAssertEqual(left.minX, 4.0 / 8, accuracy: 1e-9)
        XCTAssertEqual(v2.lookUnitRect(16), up)                                             // wraps
        XCTAssertEqual(try XCTUnwrap(v2.neutralLookUnitRect).minX, 6.0 / 8, accuracy: 1e-9)
    }

    func testTheDirectionToThePointerCountsClockwiseFromUp() {
        XCTAssertEqual(PetSpriteSheet.lookDirection(dx: 0, dy: -10), 0)     // up
        XCTAssertEqual(PetSpriteSheet.lookDirection(dx: 10, dy: 0), 4)      // right
        XCTAssertEqual(PetSpriteSheet.lookDirection(dx: 0, dy: 10), 8)      // down
        XCTAssertEqual(PetSpriteSheet.lookDirection(dx: -10, dy: 0), 12)    // left
        XCTAssertEqual(PetSpriteSheet.lookDirection(dx: 10, dy: -10), 2)    // up-right
        // On screen y counts up: a pointer above the pet is "up"; too far or right on it, it looks nowhere.
        XCTAssertEqual(PetGazeTracker.direction(from: .zero, to: NSPoint(x: 0, y: 100)), 0)
        XCTAssertNil(PetGazeTracker.direction(from: .zero, to: NSPoint(x: 5, y: 5)))
        XCTAssertNil(PetGazeTracker.direction(from: .zero, to: NSPoint(x: 5000, y: 0)))
        let d = director()
        d.gaze = 4
        XCTAssertTrue(d.showsGaze)
        d.poke()
        XCTAssertFalse(d.showsGaze)                                         // a gesture plays its own frames
    }

    func testWhatItSaysStaysAWhileAndThePointerShowsTheState() {
        let d = director()
        d.status = "All quiet"
        XCTAssertNil(d.bubble(hovering: false))
        XCTAssertEqual(d.bubble(hovering: true), "All quiet")
        d.say("New chat message", for: 2)
        XCTAssertEqual(d.bubble(hovering: false), "New chat message")
        XCTAssertEqual(d.bubble(hovering: true), "All quiet")          // the pointer asks for the whole picture
        clock.date += 1; d.tick()
        XCTAssertNotNil(d.speech)
        clock.date += 1.5; d.tick()
        XCTAssertNil(d.speech)                                          // said its line, then quiet again
        d.reduceMotion = true
        d.say("Sync failed")
        XCTAssertEqual(d.bubble(hovering: false), "Sync failed")        // still says it, standing still
    }

    func testItWalksAboutInAnyMoodButOnlyGesturesWhenCalm() {
        // Waiting for the user: after a while it still walks to another spot, then goes back to waiting.
        let d = director([0.0, 0.5, 0.1, 0.1])
        d.roomWidth = 900
        d.place(x: 0.9, y: 1)
        d.mood = .attention
        XCTAssertEqual(d.animation, .waiting)
        tick(d) { d.isWalking }
        XCTAssertTrue(d.isWalking)
        tick(d) { !d.isWalking }
        XCTAssertEqual(d.animation, .waiting)
        // Without room to walk, a pet that is not calm keeps its mood instead of waving out of the blue.
        let still = director([0.0, 0.5, 0.9, 0.1])
        still.canWander = false
        still.mood = .busy
        var gestured = false
        tick(still, limit: 600) { gestured = still.animation.isGesture; return gestured }
        XCTAssertFalse(gestured)
        XCTAssertEqual(still.animation, .running)
    }

    func testALineThatOpensSomethingStaysClickable() {
        let d = PetDirector()
        d.status = "All quiet"
        d.say("Lan: ok em")
        XCTAssertNil(d.link)
        XCTAssertEqual(d.bubble(hovering: true), "All quiet", "pointing at it sums things up")
        d.say("Lan: ok em", link: "chat:zt:g1")
        XCTAssertEqual(d.link, "chat:zt:g1")
        XCTAssertEqual(d.bubble(hovering: true), "Lan: ok em", "a line to open stays while the pointer is on the pet")
        d.hush()
        XCTAssertNil(d.link); XCTAssertNil(d.bubble(hovering: false))
    }

    func testTheBubbleTakesThePointerOnlyWhenItOpensSomething() {
        let d = PetDirector()
        d.place(x: 0.5, y: 1)
        let room = CGSize(width: 800, height: 600)
        let sprite = PetView.spriteRect(director: d, room: room, width: 84)
        XCTAssertEqual(PetView.pointerRect(director: d, room: room, width: 84), sprite)
        d.say("New task", link: "{}")
        let both = PetView.pointerRect(director: d, room: room, width: 84)
        XCTAssertTrue(both.contains(sprite))
        XCTAssertEqual(both.minY, sprite.minY - PetSpeechBubble.areaHeight)
        XCTAssertEqual(both.width, PetSpeechBubble.maxWidth)
    }

    func testItWandersWithinHalfAMinute() {
        let d = director()
        d.roomWidth = 900
        let start = clock.date
        tick(d) { d.isWalking || d.animation.isGesture }
        XCTAssertTrue(d.isWalking)
        XCTAssertLessThanOrEqual(clock.date.timeIntervalSince(start), 21)   // 8-20 s of standing about, then a walk
    }

    func testTheBubbleStaysInsideTheRoom() {
        // In the middle of a wide room: right above the pet.
        XCTAssertEqual(PetView.bubbleShift(petLeft: 400, petWidth: 84, roomWidth: 1000), 0)
        // Against the right edge: moved left so its right side meets the edge.
        let shift = PetView.bubbleShift(petLeft: 916, petWidth: 84, roomWidth: 1000)
        XCTAssertEqual(916 + 42 - PetSpeechBubble.maxWidth / 2 + shift + PetSpeechBubble.maxWidth, 1000, accuracy: 0.001)
        // Against the left edge: moved right.
        XCTAssertGreaterThan(PetView.bubbleShift(petLeft: 0, petWidth: 84, roomWidth: 1000), 0)
    }

    func testThePointerIsTakenOnlyOverThePet() {
        let d = director()
        d.place(x: 0.5, y: 1)
        let rect = PetView.spriteRect(director: d, room: CGSize(width: 1084, height: 591), width: 84)
        XCTAssertEqual(rect, CGRect(x: 500, y: 500, width: 84, height: 91))   // the middle of the bottom
        XCTAssertFalse(PetStageHostingView<Color>.takesPointer(at: NSPoint(x: 100, y: 100), petRect: rect))   // content under it
        XCTAssertTrue(PetStageHostingView<Color>.takesPointer(at: NSPoint(x: 540, y: 540), petRect: rect))     // the pet itself
        XCTAssertFalse(PetStageHostingView<Color>.takesPointer(at: NSPoint(x: 540, y: 540), petRect: nil))     // no pet shown
        let host = PetStageHostingView(rootView: Color.clear)
        host.frame = NSRect(x: 0, y: 0, width: 1084, height: 591)
        host.petRect = { _ in rect }
        XCTAssertNil(host.hitTest(NSPoint(x: 100, y: 100)))
    }

    func testReducedMotionKeepsItStill() {
        let d = director()
        d.reduceMotion = true
        d.poke(); d.celebrate(); d.mood = .busy
        XCTAssertEqual(d.animation, .idle)
        d.tick()
        XCTAssertEqual(d.frame, 0)
    }
}

/// Renders the character in a room, in a few moods (`/tmp/wn-pet-render/pet.png`).
@MainActor
final class PetRenderTests: XCTestCase {
    func testTheCharacterIsDrawnInItsRoom() async throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("App/Resources/Pet/tbchat-pet.png")
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(file as CFURL, nil))
        let sheet = try XCTUnwrap(PetSpriteSheet(atlas: try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))))
        func room(_ configure: (PetDirector) -> Void) -> some View {
            let d = PetDirector(); configure(d); d.x = 0.5
            return PetView(director: d, sheet: sheet).frame(width: 220, height: 160).background(Color(white: 0.93))
        }
        let view = HStack(spacing: 8) {
            room { _ in }
            room { $0.poke() }
            room { $0.mood = .busy }
            room { $0.mood = .trouble }
            room { $0.mood = .offline }
        }.padding(8)
        let host = NSHostingView(rootView: view)
        host.frame = NSRect(x: 0, y: 0, width: 1156, height: 176)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(400))
        let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: rep)
        try FileManager.default.createDirectory(atPath: "/tmp/wn-pet-render", withIntermediateDirectories: true)
        let png = try XCTUnwrap(rep.representation(using: .png, properties: [:]))
        try png.write(to: URL(fileURLWithPath: "/tmp/wn-pet-render/pet.png"))
        XCTAssertGreaterThan(png.count, 5_000)
    }
}
