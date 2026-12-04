import AppKit
import SwiftUI

/// The character standing in a room. The sprite is one layer showing a cell of the sheet (`PetSpriteLayer`): a new frame
/// only moves the cell, nothing is cut or scaled again. While it walks about its room its place is read from the
/// director as each frame is drawn (`TimelineView(.animation)`), so it glides; a step only moves the sprite
/// (`PetSprite`), it builds nothing again, and its legs are played by the layer itself (`PetWalkLegs`). A pet whose
/// holder moves it (the floating one) asks for no frames at all while it walks. Standing still nothing runs but the slow
/// frame clock - and that stops too while the window cannot be seen. Only the character itself takes the pointer (a click pokes it, a drag
/// moves it), so what is under the rest of the room stays usable. Not in the Flutter app.
public struct PetView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let director: PetDirector
    let sheet: PetSpriteSheet
    /// How wide the character is drawn; its height keeps the sheet's cell proportions.
    var width: CGFloat = PetView.defaultWidth
    /// How wide the pet is drawn in the window.
    public static let defaultWidth: CGFloat = 84
    /// How often at most the place of a pet walking about its room is redrawn. Each time is a pass of SwiftUI over the
    /// pet's room, so no more often than this until a faster rate is measured to cost no frames.
    public static let walkFrameInterval: TimeInterval = {
        #if DEBUG
        // `WN_DEMO_PET_RATE=<frames a second>` (measuring what a walk costs at another rate).
        if let rate = ProcessInfo.processInfo.environment["WN_DEMO_PET_RATE"].flatMap(Double.init), rate > 0 { return 1 / rate }
        #endif
        return 1.0 / 30
    }()
    /// Whether a sheet that can look turns its head toward the pointer while it idles.
    var followsCursor = false
    /// Whether the frame clock stops while the app's window cannot be seen (not for a pet that floats on its own).
    var pausesWithApp = true
    /// Whether a drag moves it about its room (off when whatever holds it moves instead, like the floating pet's panel).
    var movable = true
    /// Whether it draws its speech bubble over itself (off when whatever holds it draws the bubble, like the floating pet's panel).
    var showsBubble = true
    var onTap: (() -> Void)?
    var onMoved: ((Double, Double) -> Void)?
    /// Opens what the pet is saying (a message, a notification: `PetDirector.link`) when it or its bubble is clicked.
    var onOpenLink: ((String) -> Void)?
    @State private var gazeTracker = PetGazeTracker()

    public init(director: PetDirector, sheet: PetSpriteSheet, width: CGFloat = PetView.defaultWidth, followsCursor: Bool = false,
                pausesWithApp: Bool = true, movable: Bool = true, showsBubble: Bool = true, onTap: (() -> Void)? = nil,
                onOpenLink: ((String) -> Void)? = nil, onMoved: ((Double, Double) -> Void)? = nil) {
        self.director = director; self.sheet = sheet; self.width = width; self.followsCursor = followsCursor
        self.pausesWithApp = pausesWithApp; self.movable = movable; self.showsBubble = showsBubble; self.onTap = onTap
        self.onOpenLink = onOpenLink; self.onMoved = onMoved
    }

    /// The room's coordinate space, which a drag of the sprite is measured in.
    static let roomSpace = "petRoom"

    private var height: CGFloat { width * CGFloat(PetSpriteSheet.cellHeight) / CGFloat(PetSpriteSheet.cellWidth) }

    public var body: some View {
        GeometryReader { geo in
            let freeW = max(geo.size.width - width, 1), freeH = max(geo.size.height - height, 1)
            // Paused while it stands, and for a pet that does not move about inside (the floating one, whose panel
            // walks): the timeline then asks for no frames at all.
            TimelineView(.animation(minimumInterval: PetView.walkFrameInterval, paused: director.walk == nil || !movable)) { timeline in
                let left = movable ? CGFloat(director.x(at: timeline.date)) * freeW : 0
                #if DEBUG
                let _ = PetWalkProbe.timelineFrames += 1
                #endif
                PetSprite(director: director, sheet: sheet, cell: cell, legs: legs, size: CGSize(width: width, height: height),
                          free: CGSize(width: freeW, height: freeH),
                          bubbleShift: Self.bubbleShift(petLeft: left, petWidth: width, roomWidth: geo.size.width),
                          movable: movable, showsBubble: showsBubble, tracker: gazeTracker, onTap: onTap, onMoved: onMoved,
                          onOpenLink: onOpenLink)
                    .equatable()
                    .offset(x: left, y: CGFloat(director.y) * freeH)
            }
            // Only its own room: a pet that does not move about inside (the floating one) walks a strip its panel says.
            .onChange(of: geo.size.width, initial: true) { _, w in if movable { director.roomWidth = Double(max(w - width, 1)) } }
        }
        .coordinateSpace(name: Self.roomSpace)
        .onChange(of: sheet.timing, initial: true) { _, t in director.timing = t }
        .onChange(of: sheet.sitsAtWork, initial: true) { _, seated in director.sitsToRest = seated }
        .task(id: TaskKey(reduceMotion: reduceMotion, follows: followsCursor && sheet.canLook, pauses: pausesWithApp)) {
            director.reduceMotion = reduceMotion
            let follows = followsCursor && sheet.canLook
            if !follows { director.gaze = nil }
            while !Task.isCancelled {
                // Nothing to animate for a window nobody can see (hidden to the tray, minimised, covered).
                guard !pausesWithApp || AppVisibility.isOnScreen else { try? await Task.sleep(for: .seconds(1)); continue }
                try? await Task.sleep(for: .seconds(director.tickInterval))
                if follows { director.gaze = gazeTracker.direction() }
                director.tick()
            }
        }
    }

    private struct TaskKey: Equatable { var reduceMotion, follows, pauses: Bool }

    private var cell: CGRect {
        if director.showsGaze, let g = director.gaze, let rect = sheet.lookUnitRect(g) { return rect }
        return sheet.unitRect(director.animation, director.frame)
    }

    /// The legs of the walk under way, for the sprite's layer to play.
    private var legs: PetWalkLegs? {
        guard let walk = director.walk, director.legs.count > 1 else { return nil }
        let animation = director.animation
        return PetWalkLegs(start: walk.start, duration: walk.duration, times: director.legs.map(\.at),
                           cells: director.legs.map { sheet.unitRect(animation, $0.frame) })
    }

    /// How far the bubble moves sideways from above the pet's middle to stay inside the room (the tail moves back the
    /// other way, so it still points at the pet).
    static func bubbleShift(petLeft: CGFloat, petWidth: CGFloat, roomWidth: CGFloat) -> CGFloat {
        let w = PetSpeechBubble.maxWidth
        let centred = petLeft + petWidth / 2 - w / 2
        let clamped = min(max(centred, 0), max(roomWidth - w, 0))
        return clamped - centred
    }
}

/// Which way the pointer is from the sprite on screen, read once per frame (no event monitor, so nothing runs between frames).
@MainActor
final class PetGazeTracker {
    weak var view: NSView?
    /// Beyond this distance (points) the pet stops paying attention; within `tooClose` the pointer is on the pet itself.
    static let reach = 700.0, tooClose = 24.0

    func direction(pointer: NSPoint = NSEvent.mouseLocation) -> Int? {
        guard let view, let window = view.window, window.isVisible else { return nil }
        let frame = window.convertToScreen(view.convert(view.bounds, to: nil))
        return Self.direction(from: NSPoint(x: frame.midX, y: frame.midY), to: pointer)
    }

    /// Screen coordinates count up from the bottom; the sheet's directions count clockwise from up.
    static func direction(from center: NSPoint, to pointer: NSPoint) -> Int? {
        let dx = Double(pointer.x - center.x), dy = Double(center.y - pointer.y)
        let distance = (dx * dx + dy * dy).squareRoot()
        guard distance > tooClose, distance < reach else { return nil }
        return PetSpriteSheet.lookDirection(dx: dx, dy: dy)
    }

}
