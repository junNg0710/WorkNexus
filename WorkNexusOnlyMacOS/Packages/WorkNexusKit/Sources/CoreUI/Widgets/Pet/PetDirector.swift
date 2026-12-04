import Foundation
import Observation

/// What the TBChat character is doing: which animation and frame, and where it stands. It idles, waves when poked, jumps
/// when something is celebrated, shows how the app is doing (working / offline / in trouble), and now and then walks to
/// another spot or does a little something. Where a walk ended it stands a moment, rests there (seated, on a sheet that
/// has it seated), gets up again, and only after a while walks on. Every third walk takes it to its corner, near
/// the right end of its room, where it sits down at once.
///
/// Standing, its frames advance with `tick()` (once per `frameDuration`). Walking, one clock drives both its place and
/// its legs: where it is is a function of time (`x(at:)`), read as each frame is drawn, and its legs follow the ground it
/// has covered (`legs`, worked out once when it sets off and played by the sprite's layer) - so it glides, and its feet
/// go as fast as it does.
@MainActor @Observable
public final class PetDirector {
    /// How the app is doing, which sets what the character does when nothing else is going on: `attention` is something
    /// waiting for the user (a ticket for them, say); `offline` keeps it idling, the view dims it.
    public enum Mood: Equatable, Sendable { case calm, busy, offline, trouble, attention }

    /// A walk under way: from where to where, and when.
    public struct Walk: Equatable, Sendable {
        public var from: Double, to: Double
        public var start: Date
        public var duration: TimeInterval

        /// The seconds it takes to get up to its pace, and again to slow down from it.
        public static let ramp: TimeInterval = 0.35

        /// How long a walk of `points` takes at `speed` points a second, with the time to gather pace and to slow down.
        /// A walk too short to get up to that pace speeds up half the way and slows down the other half.
        public static func duration(points: Double, speed: Double) -> TimeInterval {
            let cruise = max(points, 0) / max(speed, 0.001)
            return cruise >= ramp ? cruise + ramp : 2 * (cruise * ramp).squareRoot()
        }

        /// How far along it is at `date`, 0...1: it gathers pace over `ramp` seconds, goes at one pace, and slows down
        /// over as long - no jolt at either end, and no crawl there either, however long the walk.
        public func progress(at date: Date) -> Double {
            let total = max(duration, 0.001), t = min(max(date.timeIntervalSince(start), 0), total)
            let ramp = min(Self.ramp, total / 2)
            let pace = 1 / (total - ramp)                 // the share of the way a second covers at full pace
            if t < ramp { return pace * t * t / (2 * ramp) }
            if t <= total - ramp { return pace * (t - ramp / 2) }
            return 1 - pace * (total - t) * (total - t) / (2 * ramp)
        }

        /// How many seconds into the walk it has come `progress` (0...1) of the way: `progress(at:)` the other way round.
        public func time(atProgress progress: Double) -> TimeInterval {
            let total = max(duration, 0.001), p = min(max(progress, 0), 1)
            let ramp = min(Self.ramp, total / 2), pace = 1 / (total - ramp)
            if p < pace * ramp / 2 { return (2 * ramp * p / pace).squareRoot() }
            if p <= 1 - pace * ramp / 2 { return p / pace + ramp / 2 }
            return total - (2 * ramp * (1 - p) / pace).squareRoot()
        }

        /// Where the character is at `date`.
        public func x(at date: Date) -> Double { from + (to - from) * progress(at: date) }
        public func isOver(at date: Date) -> Bool { date.timeIntervalSince(start) >= duration }
    }

    public private(set) var animation: PetAnimation = .idle
    public private(set) var frame = 0
    /// Where the character stands when it is not walking: 0...1 across the room it has, left to right, and 0 (top) to 1 (bottom).
    public var x = 0.92
    public var y = 1.0
    /// The walk under way; nil while it stands.
    public private(set) var walk: Walk? { didSet { if walk == nil { legs = [] } } }
    /// The frames its legs go through on the walk under way, and when: worked out as it sets off (`steps(of:)`).
    public private(set) var legs: [Step] = []
    /// How fast it walks, in points a second (`walkSpeed` unless whatever holds it says otherwise: the floating pet goes
    /// at the pace that moves its panel a whole point each frame of its screen).
    public var pace = PetDirector.walkSpeed
    /// Resting after a walk: seated (the working row) on a sheet drawn that way, else standing where it is.
    public private(set) var isResting = false
    /// Whether the sheet's working row shows it seated (the view says): what a rest then plays. Most pets run on the
    /// spot there, which is no rest, so they rest standing.
    public var sitsToRest = true
    public var mood: Mood = .calm { didSet { if mood != oldValue { moodChanged() } } }
    /// With reduced motion the character keeps still: its first frame, no walking, no gestures.
    public var reduceMotion = false
    /// How wide the room is, in points (the view says): a walk's time comes from its length on screen, so the character
    /// walks at one pace whatever the window's width.
    public var roomWidth: Double = 800
    /// Whether it walks about on its own now and then.
    public var canWander = true
    /// Whether a calm pet waves or looks things over now and then.
    public var idleGestures = true
    /// The seconds of standing about before it does something of its own (mostly a walk to another spot).
    public var pause: ClosedRange<Double> = PetDirector.flourishAfter { didSet { if pause != oldValue { planFlourish() } } }
    /// Whether it says how things are (`status`) while the pointer rests on it.
    public var statusOnHover = true
    /// The pace of the sheet it is drawn from (the view says).
    public var timing: PetTiming = .steady
    /// Which way it looks (0 = up, clockwise, of `PetSpriteSheet.lookDirections`), for a sheet that can look; nil looks
    /// nowhere in particular. Only shown while it stands idling (`showsGaze`).
    public var gaze: Int?
    /// What it is saying, in a speech bubble, and until when (`say`); nil when it says nothing.
    public private(set) var speech: Speech?
    /// What goes on now, in words: shown while the pointer rests on it, so a reaction can be read after the fact.
    public var status: String?

    /// A frame of a walk's row, and how many seconds into the walk it comes on.
    public struct Step: Equatable, Sendable {
        public var frame: Int
        public var at: TimeInterval
    }

    /// A line in a speech bubble, shown until `until`; `link` is what a click on it opens (a chat, a notification), if
    /// anything - opaque here, the app knows what it means.
    public struct Speech: Equatable, Sendable {
        public var text: String
        public var until: Date
        public var link: String?
    }

    /// Walking pace, in points per second: the one its legs were drawn for (a round of them covers `walkSpeed` times the
    /// row's time, whatever `pace` it goes at).
    public static let walkSpeed = 90.0
    /// `pause`, unless set.
    static let flourishAfter: ClosedRange<Double> = 8...20
    /// The seconds it stands where a walk ended before it sits down.
    static let sitAfter: ClosedRange<Double> = 2...4
    /// The seconds it rests seated before it stands up again.
    static let restFor: ClosedRange<Double> = 10...20
    /// One walk in this many takes it to its corner, where it sits down at once.
    static let cornerEvery = 3
    /// How far from the right end of its room its corner is, in points: near the edge, not up against it.
    static let cornerGap = 40.0
    /// How long a line stays in its speech bubble.
    public static let speechDuration: TimeInterval = 6

    #if DEBUG
    /// `WN_DEMO_PET_WALK=1` (measuring what a walk costs): it walks from one end of its room to the other and back, a
    /// few seconds after each walk, with no rest.
    static let walksOnly = ProcessInfo.processInfo.environment["WN_DEMO_PET_WALK"] == "1"
    #else
    static let walksOnly = false
    #endif

    @ObservationIgnored private var idleFor = 0.0
    @ObservationIgnored private var nextFlourish: Double
    @ObservationIgnored private var gestureCycles = 0
    /// A walk has just ended: what it does next, once it has stood a moment, is sit down.
    @ObservationIgnored private var sitsNext = false
    /// The walks it has set off on since it last went to its corner.
    @ObservationIgnored private var walksSinceCorner = 0
    @ObservationIgnored private let random: () -> Double
    @ObservationIgnored private let now: () -> Date

    public init(random: @escaping () -> Double = { Double.random(in: 0..<1) }, now: @escaping () -> Date = { Date() }) {
        self.random = random; self.now = now
        nextFlourish = Self.flourishAfter.lowerBound + random() * (Self.flourishAfter.upperBound - Self.flourishAfter.lowerBound)
    }

    /// When it next does something of its own, counted from now.
    private func planFlourish() {
        idleFor = 0
        nextFlourish = Self.walksOnly ? 3 : roll(pause)
    }

    private func roll(_ range: ClosedRange<Double>) -> Double { range.lowerBound + random() * (range.upperBound - range.lowerBound) }

    /// Where the character is at `date`, walking or not.
    public func x(at date: Date) -> Double { walk?.x(at: date) ?? x }

    public var frameDuration: TimeInterval { timing.duration(animation, frame: frame) }

    /// How long until `tick()` is next due: a frame's time - or, walking (its frames then come from `legs`), what is
    /// left of the walk, so that it ends the moment it gets there.
    public var tickInterval: TimeInterval {
        guard let walk, !reduceMotion else { return frameDuration }
        return min(max(walk.duration - now().timeIntervalSince(walk.start), 0.01), 0.25)
    }

    /// The frames the legs go through on `walk`, and when each comes on. They go with the ground it covers, not with a
    /// clock of their own: slowly while it gathers pace, at the sheet's own pace at `walkSpeed`, slowly again as it stops.
    func steps(of walk: Walk, animation: PetAnimation) -> [Step] {
        let frames = animation.frames, cycle = timing.cycle(animation)
        let points = abs(walk.to - walk.from) * max(roomWidth, 1)
        let stride = Self.walkSpeed * cycle                        // the ground one round of its legs covers
        guard frames > 1, cycle > 0, points > 0 else { return [Step(frame: 0, at: 0)] }
        // Each frame's share of a round, as the ground it covers. Half the first frame is behind it when it sets off,
        // so its first step comes as soon as it moves.
        let shares = (0..<frames).map { timing.duration(animation, frame: $0) / cycle * stride }
        var steps = [Step(frame: 0, at: 0)], frame = 0, covered = shares[0] / 2
        while covered < points, steps.count < 4096 {
            frame = (frame + 1) % frames
            steps.append(Step(frame: frame, at: walk.time(atProgress: covered / points)))
            covered += shares[frame]
        }
        return steps
    }

    /// Whether it is looking somewhere rather than playing its idle frames.
    public var showsGaze: Bool { gaze != nil && animation == .idle && walk == nil && !reduceMotion }
    public var isWalking: Bool { animation == .runningLeft || animation == .runningRight }

    // MARK: Things that happen to it

    /// Poked (a click): waves.
    public func poke() { guard !reduceMotion else { return }; gesture(.waving, cycles: 1) }

    /// Something to celebrate (a bug resolved): jumps for joy.
    public func celebrate() { guard !reduceMotion else { return }; gesture(.jumping, cycles: 2) }

    /// Something new for the user (a chat message): waves at them, twice.
    public func notify() { guard !reduceMotion else { return }; gesture(.waving, cycles: 2) }

    /// A piece of work finished (a sync done): looks it over once.
    public func done() { guard !reduceMotion, !animation.isGesture else { return }; gesture(.review, cycles: 1) }

    /// Says `text` in a speech bubble for `seconds` (a newer line replaces it). Said even with reduced motion: it is
    /// how the user learns what a reaction was about.
    public func say(_ text: String, for seconds: TimeInterval = PetDirector.speechDuration, link: String? = nil) {
        speech = Speech(text: text, until: now().addingTimeInterval(seconds), link: link)
    }

    /// Stops saying what it says (the user opened it).
    public func hush() { speech = nil }

    /// The bubble's line: what it is saying, or - while the pointer rests on it - what goes on now. A line that opens
    /// something stays while the pointer is on the pet, so it can be clicked.
    public func bubble(hovering: Bool) -> String? {
        if speech?.link != nil { return speech?.text }
        return hovering && statusOnHover ? (status ?? speech?.text) : speech?.text
    }

    /// What a click on the pet or its bubble opens now, if anything.
    public var link: String? { speech?.link }

    /// Dragged to a spot: stays there.
    public func place(x: Double, y: Double) {
        self.x = min(max(x, 0), 1); self.y = min(max(y, 0), 1)
        walk = nil
        if isWalking { setBase() }
    }

    // MARK: Frames

    /// Moves on one frame; at the end of a cycle decides what comes next.
    public func tick() {
        if let s = speech, now() >= s.until { speech = nil }
        guard !reduceMotion else { frame = 0; return }
        // Walking, its frames come from the ground covered (`legs`); here only the walk's end: the character is at its
        // target and goes back to what it was doing.
        if let w = walk {
            if w.isOver(at: now()) { x = w.to; walk = nil; setBase(); planRest() }
            return
        }
        let dt = frameDuration
        frame += 1
        if isStandingAbout { idleFor += dt }
        if frame >= animation.frames { frame = 0; cycleEnded() }
    }

    private func cycleEnded() {
        if animation.isGesture {
            gestureCycles -= 1
            if gestureCycles <= 0 { setBase() }
            return
        }
        // Whatever its mood, it walks to another spot now and then; only a calm pet also waves or looks things over
        // (in another mood a gesture would read as news).
        guard isStandingAbout, idleFor >= nextFlourish else { return }
        if isResting { standUp(); return }
        if sitsNext { sitDown(); return }
        planFlourish()
        if canWander, Self.walksOnly || random() < 0.75 { wander() }
        else if idleGestures, mood == .calm { gesture(random() < 0.5 ? .review : .waving, cycles: 1) }
    }

    /// At the end of a walk, whatever its mood: in its corner (near the right end of its room) it sits down at once; anywhere
    /// else it means to after a moment.
    private func planRest() {
        guard !Self.walksOnly else { return }
        if x >= corner { sitDown(); return }
        sitsNext = true
        idleFor = 0
        nextFlourish = roll(Self.sitAfter)
    }

    private func sitDown() {
        sitsNext = false
        isResting = true
        start(sitsToRest ? .running : baseAnimation)
        nextFlourish = roll(Self.restFor)
    }

    /// Up again: back to what its mood has it do, a walk or a gesture only after a while.
    private func standUp() {
        isResting = false
        start(baseAnimation)
        planFlourish()
    }

    /// Playing its mood's own animation (or resting): no gesture, no walk.
    private var isStandingAbout: Bool { !animation.isGesture && !isWalking }

    /// Its corner: a little way in from the right end of its room (the right half of a room too small for that).
    var corner: Double { max(1 - Self.cornerGap / max(roomWidth, 1), 0.5) }

    /// Walks to somewhere else along the bottom.
    private func wander() {
        var target = random()
        // At least a short way, so it is seen to go somewhere.
        if abs(target - x) < 0.15 { target = x > 0.5 ? max(x - 0.3, 0) : min(x + 0.3, 1) }
        // Every third walk goes to its corner (unless it is there, or all but there, already).
        walksSinceCorner += 1
        if walksSinceCorner >= Self.cornerEvery, x < corner - 0.15 { target = corner }
        target = min(target, corner)                       // no walk of its own ends up against the edge
        if target >= corner { walksSinceCorner = 0 }
        if Self.walksOnly { target = x > 0.5 ? 0 : 1 }
        let points = abs(target - x) * max(roomWidth, 1)
        let walk = Walk(from: x, to: target, start: now(), duration: Walk.duration(points: points, speed: max(pace, 1)))
        start(target > x ? .runningRight : .runningLeft)
        legs = steps(of: walk, animation: animation)
        self.walk = walk
    }

    private func gesture(_ a: PetAnimation, cycles: Int) {
        stopWalking()
        isResting = false
        gestureCycles = cycles
        start(a)
    }

    private func moodChanged() {
        guard !reduceMotion else { return }
        if mood == .trouble { gesture(.failed, cycles: 2) }
        else if !animation.isGesture { setBase() }   // a gesture under way ends first, then settles into the new mood
    }

    /// A walk cut short leaves the character where it had got to.
    private func stopWalking() {
        if let w = walk { x = w.x(at: now()); walk = nil }
    }

    private func setBase() {
        stopWalking()
        isResting = false; sitsNext = false
        start(baseAnimation)
    }

    /// What its mood has it do when nothing else goes on.
    private var baseAnimation: PetAnimation {
        switch mood {
        case .calm, .trouble, .offline: .idle
        case .busy: .running
        case .attention: .waiting
        }
    }

    private func start(_ a: PetAnimation) {
        animation = a
        frame = 0
        if !a.isGesture, a != .runningLeft, a != .runningRight { idleFor = 0 }
    }
}

#if DEBUG
/// DEBUG builds only: what a walk made the main thread do since launch, for `PetWalkBench` to print.
public enum PetWalkProbe {
    /// Frames of a floating walk, and how many of them moved the panel.
    nonisolated(unsafe) public static var steps = 0, moves = 0
    /// The main thread's CPU time those frames took, in ms.
    nonisolated(unsafe) public static var stepCPU = 0.0
    /// Times the pet's timeline drew a frame, and times the sprite under it was built again.
    nonisolated(unsafe) public static var timelineFrames = 0, spriteBodies = 0

    public static func threadCPU() -> Double {
        var t = timespec(); clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t)
        return Double(t.tv_sec) * 1000 + Double(t.tv_nsec) / 1_000_000
    }
}
#endif
