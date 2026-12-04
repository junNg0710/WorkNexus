import AppKit
import SwiftUI

/// The cells a walk's legs go through and when each comes on, from `start`: the sprite's layer plays them by itself, so
/// a walk asks nothing of the main thread for its frames.
struct PetWalkLegs: Equatable {
    var start: Date
    var duration: TimeInterval
    /// Seconds into the walk each cell comes on (the first at 0), and the cells of the sheet (`PetSpriteSheet.unitRect`).
    var times: [TimeInterval]
    var cells: [CGRect]
}

/// One cell of the sprite sheet on a layer. Changing the frame changes `contentsRect` only (no implicit animation between
/// cells); a walk's legs are one Core Animation of the same, cell after cell on time.
struct PetSpriteLayer: NSViewRepresentable {
    let atlas: CGImage
    let cell: CGRect
    var legs: PetWalkLegs?
    var tracker: PetGazeTracker?

    final class Coordinator { var legs: PetWalkLegs? }
    func makeCoordinator() -> Coordinator { Coordinator() }
    static let legsKey = "petWalkLegs"

    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        v.wantsLayer = true
        v.layer?.contentsGravity = .resize
        v.layer?.minificationFilter = .trilinear
        v.layer?.magnificationFilter = .linear
        tracker?.view = v
        return v
    }

    func updateNSView(_ v: NSView, context: Context) {
        let rect = Self.layerRect(cell)
        let sameAtlas = (v.layer?.contents as AnyObject?) === atlas
        if !sameAtlas || v.layer?.contentsRect != rect {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            if !sameAtlas { v.layer?.contents = atlas }   // another pet chosen
            v.layer?.contentsRect = rect
            CATransaction.commit()
        }
        if context.coordinator.legs != legs {
            context.coordinator.legs = legs
            v.layer?.removeAnimation(forKey: Self.legsKey)
            if let legs, let layer = v.layer, let play = Self.animation(legs, elapsed: Date().timeIntervalSince(legs.start), layer: layer) {
                layer.add(play, forKey: Self.legsKey)
            }
        }
        tracker?.view = v
    }

    /// The legs as an animation of the layer's cell, begun `elapsed` seconds ago; nil when the walk is over already.
    static func animation(_ legs: PetWalkLegs, elapsed: TimeInterval, layer: CALayer) -> CAKeyframeAnimation? {
        guard legs.duration > 0, elapsed < legs.duration, legs.cells.count == legs.times.count, legs.cells.count > 1 else { return nil }
        let play = CAKeyframeAnimation(keyPath: "contentsRect")
        play.calculationMode = .discrete
        play.values = legs.cells.map { NSValue(rect: layerRect($0)) }
        // A discrete animation shows each value from its time to the next one's: one time more than there are values.
        play.keyTimes = (legs.times.map { min(max($0 / legs.duration, 0), 1) } + [1]).map { NSNumber(value: $0) }
        play.duration = legs.duration
        play.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) - max(elapsed, 0)
        return play
    }

    /// The atlas' rows count from the top; a layer's unit space from the bottom.
    static func layerRect(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: 1 - r.maxY, width: r.width, height: r.height) }
}
