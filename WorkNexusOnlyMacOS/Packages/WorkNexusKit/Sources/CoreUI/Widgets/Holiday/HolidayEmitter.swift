/// Not in the Flutter app.
import AppKit
import QuartzCore

/// Turns a `HolidayEffect` into a Core Animation emitter: a strip the width of the window, above its top edge for what
/// falls and below its bottom edge for what rises. Coordinates are a layer's own, y up.
///
/// The strip is a rectangle one point high, not the emitter's `line` shape: from a line the emission angle is counted
/// from the line's own normal, a quarter turn off, and particles told to fall flew along it instead.
public enum HolidayEmitter {
    /// How far outside the window particles are born: they have begun to turn, each its own way, before they show.
    static let margin: CGFloat = 60

    /// The emitter cells of `effect`: one per colour of each kind of particle.
    public static func cells(for effect: HolidayEffect) -> [CAEmitterCell] {
        // Down is -y. A particle sets off along the flow, give or take its spread.
        let heading: CGFloat = effect.flow == .falling ? -.pi / 2 : .pi / 2
        let along: CGFloat = effect.flow == .falling ? -1 : 1
        return effect.particles.flatMap { particle -> [CAEmitterCell] in
            guard let image = HolidayArt.image(particle.shape) else { return [] }
            let tints: [UInt32] = particle.shape.takesTint && !particle.tints.isEmpty ? particle.tints : [0xFFFFFFFF]
            return tints.enumerated().map { index, tint in
                let cell = CAEmitterCell()
                cell.name = "\(particle.shape.rawValue)-\(index)"
                cell.contents = image
                cell.contentsScale = HolidayArt.scale
                cell.minificationFilter = CALayerContentsFilter.trilinear.rawValue
                cell.color = HolidayArt.rgb(tint, particle.opacity)
                cell.alphaSpeed = -Float(particle.fade)
                cell.birthRate = Float(particle.rate / Double(tints.count))
                cell.lifetime = Float(particle.lifetime)
                cell.velocity = particle.speed
                cell.velocityRange = particle.speedRange
                cell.emissionLongitude = heading
                cell.emissionRange = particle.spread
                cell.yAcceleration = along * particle.pull
                cell.scale = particle.size / HolidayArt.points
                cell.scaleRange = particle.sizeRange / HolidayArt.points
                cell.spinRange = particle.spinRange
                return cell
            }
        }
    }

    /// Lays `emitter` out for a window of `size`: where its strip is, how many particles that width asks for, and how
    /// long that height keeps each of them. None of this starts the particles over.
    public static func place(_ emitter: CAEmitterLayer, flow: HolidayEffect.Flow, in size: CGSize) {
        emitter.frame = CGRect(origin: .zero, size: size)
        emitter.emitterShape = .rectangle
        emitter.emitterMode = .surface
        // Wider than the window: a particle heading sideways from just outside it still crosses a corner.
        emitter.emitterSize = CGSize(width: size.width + 2 * margin, height: 1)
        emitter.emitterPosition = CGPoint(x: size.width / 2, y: flow == .falling ? size.height + margin : -margin)
        emitter.birthRate = Float(share(ofWidth: size.width))
        emitter.lifetime = Float(share(ofHeight: size.height))
    }

    /// How many particles a window `width` wide gets, against the reference width.
    public static func share(ofWidth width: CGFloat) -> Double {
        let range = HolidayEffect.widthShare
        return min(max(Double(width / HolidayEffect.referenceSize.width), range.lowerBound), range.upperBound)
    }

    /// How long a window `height` tall keeps a particle, against the reference height.
    public static func share(ofHeight height: CGFloat) -> Double {
        let range = HolidayEffect.heightShare
        return min(max(Double(height / HolidayEffect.referenceSize.height), range.lowerBound), range.upperBound)
    }
}
