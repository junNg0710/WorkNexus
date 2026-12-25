/// Not in the Flutter app.
import CoreDomain
import CoreGraphics

/// The pictures a holiday's particles are drawn with (`HolidayArt`). The first group is drawn in white and takes the
/// colour of its particle; the second comes in its own colours.
public enum HolidayShape: String, CaseIterable, Sendable {
    case dot, glow, flake, petal, confetti, sparkle, star, heart, bat
    case peachBlossom, apricotBlossom, envelope, lantern, pumpkin, ghost

    /// Whether the picture is white, to be coloured by its particle.
    public var takesTint: Bool {
        switch self {
        case .dot, .glow, .flake, .petal, .confetti, .sparkle, .star, .heart, .bat: true
        case .peachBlossom, .apricotBlossom, .envelope, .lantern, .pumpkin, .ghost: false
        }
    }
}

/// One kind of particle: its picture and colours, how many come and how long each lasts, and how it moves.
/// Lengths are in points, times in seconds, angles in radians.
public struct HolidayParticle: Equatable, Sendable {
    public var shape: HolidayShape
    /// The colours it comes in (0xAARRGGBB), each as often as the others. Empty for a picture with its own colours.
    public var tints: [UInt32] = []
    /// How many are born a second over a window as wide as `HolidayEffect.referenceSize`.
    public var rate: Double
    /// How long one lasts over a window as tall as `HolidayEffect.referenceSize`.
    public var lifetime: Double
    /// Speed along the flow, and how far either side of it one particle's speed may be.
    public var speed: Double
    public var speedRange: Double = 0
    /// How far either side of straight down (or up) a particle may head.
    public var spread: Double = 0.3
    /// Speed gained each second along the flow.
    public var pull: Double = 0
    public var size: Double
    public var sizeRange: Double = 0
    /// How far either side of still a particle may turn each second.
    public var spinRange: Double = 0
    public var opacity: Double = 0.9
    /// Opacity lost each second: a particle thins out on its way instead of ending at once.
    public var fade: Double = 0.04

    /// How many of this kind are in the air at once, over a window of the reference size.
    public var live: Double { rate * lifetime }
}

/// What a holiday lets fall (or rise) over the window. Kept sparse: it goes over the work, never in its way.
public struct HolidayEffect: Equatable, Sendable {
    public enum Flow: Sendable { case falling, rising }

    public var flow: Flow
    public var particles: [HolidayParticle]

    /// The window the rates and lifetimes are written for. A wider window gets more particles and a taller one keeps
    /// each of them longer, so the window is as full, top to bottom, at any size.
    public static let referenceSize = CGSize(width: 1200, height: 800)
    /// How far the number of particles follows the window's width, and their lifetime its height. A lifetime is never
    /// cut short for a low window: a particle that has thinned out less than it would over the whole height leaves by
    /// the far edge instead of going out in full view.
    public static let widthShare: ClosedRange<Double> = 0.5...2
    public static let heightShare: ClosedRange<Double> = 1...2

    /// The particles in the air at once over a window of the reference size.
    public var live: Double { particles.reduce(0) { $0 + $1.live } }

    /// Snow is white on a dark window and ice blue on a light one, where white would not show; the other colours are
    /// a step deeper on a light window for the same reason.
    ///
    /// What falls is given the time to cross the window; what rises thins out on its way up and is nearly gone at the top.
    public static func of(_ holiday: Holiday, isDark: Bool) -> HolidayEffect {
        switch holiday {
        case .christmas:
            let snow: [UInt32] = isDark ? [0xFFFFFFFF, 0xFFE3F2FD] : [0xFF8DB6E8, 0xFF7AA7DE]
            return HolidayEffect(flow: .falling, particles: [
                HolidayParticle(shape: .dot, tints: snow, rate: 6.5, lifetime: 13, speed: 55, speedRange: 20, pull: 4,
                                size: 5.5, sizeRange: 2.5, opacity: 0.9, fade: 0.035),
                HolidayParticle(shape: .flake, tints: snow, rate: 1.5, lifetime: 14, speed: 44, speedRange: 12, pull: 3,
                                size: 16, sizeRange: 5, spinRange: 0.7, opacity: 0.92, fade: 0.04),
            ])
        case .newYear:
            let paper: [UInt32] = [0xFFF5B301, 0xFFEF5350, 0xFF42A5F5, 0xFF66BB6A, 0xFFAB47BC, 0xFFFF7043]
            let gold: [UInt32] = isDark ? [0xFFFFE082, 0xFFFFFFFF] : [0xFFF5B301, 0xFFE59A0B]
            return HolidayEffect(flow: .falling, particles: [
                HolidayParticle(shape: .confetti, tints: paper, rate: 5, lifetime: 11, speed: 72, speedRange: 26, spread: 0.35,
                                pull: 8, size: 11, sizeRange: 3.5, spinRange: 3.2, opacity: 0.92, fade: 0.04),
                HolidayParticle(shape: .sparkle, tints: gold, rate: 1.5, lifetime: 9, speed: 48, speedRange: 16,
                                size: 14, sizeRange: 5, spinRange: 1, opacity: 0.95, fade: 0.08),
            ])
        case .lunarNewYear:
            let petals: [UInt32] = isDark ? [0xFFF8A5C2, 0xFFF48FB1, 0xFFFFD54F, 0xFFFBC02D]
                                          : [0xFFEC6A9C, 0xFFE0558B, 0xFFF5A300, 0xFFE89200]
            return HolidayEffect(flow: .falling, particles: [
                HolidayParticle(shape: .petal, tints: petals, rate: 4.5, lifetime: 13, speed: 50, speedRange: 18, spread: 0.45,
                                pull: 5, size: 12, sizeRange: 3.5, spinRange: 1.7, opacity: 0.95, fade: 0.035),
                HolidayParticle(shape: .peachBlossom, rate: 0.6, lifetime: 14, speed: 42, speedRange: 10, pull: 4,
                                size: 21, sizeRange: 5, spinRange: 0.8, opacity: 0.95, fade: 0.04),
                HolidayParticle(shape: .apricotBlossom, rate: 0.6, lifetime: 14, speed: 42, speedRange: 10, pull: 4,
                                size: 21, sizeRange: 5, spinRange: 0.8, opacity: 0.95, fade: 0.04),
                HolidayParticle(shape: .envelope, rate: 0.16, lifetime: 13, speed: 56, speedRange: 10, pull: 5,
                                size: 24, sizeRange: 3, spinRange: 0.5, opacity: 0.95, fade: 0.04),
            ])
        case .valentine:
            let hearts: [UInt32] = isDark ? [0xFFFF6F9C, 0xFFF06292, 0xFFFF8FB1] : [0xFFE91E63, 0xFFEC407A, 0xFFD81B60]
            return HolidayEffect(flow: .rising, particles: [
                HolidayParticle(shape: .heart, tints: hearts, rate: 2.6, lifetime: 14, speed: 60, speedRange: 20,
                                size: 15, sizeRange: 5, spinRange: 0.1, opacity: 0.88, fade: 0.045),
                HolidayParticle(shape: .glow, tints: hearts, rate: 1.5, lifetime: 10, speed: 46, speedRange: 16, spread: 0.5,
                                size: 8, sizeRange: 3, opacity: 0.85, fade: 0.07),
            ])
        case .midAutumn:
            let lights: [UInt32] = isDark ? [0xFFFFC857, 0xFFFFA726] : [0xFFF59E0B, 0xFFEF8C00]
            return HolidayEffect(flow: .rising, particles: [
                HolidayParticle(shape: .lantern, rate: 0.55, lifetime: 20, speed: 42, speedRange: 10, spread: 0.2,
                                size: 26, sizeRange: 5, spinRange: 0.06, opacity: 0.95, fade: 0.035),
                HolidayParticle(shape: .glow, tints: lights, rate: 3, lifetime: 13, speed: 44, speedRange: 18, spread: 0.5,
                                size: 9, sizeRange: 4, opacity: 0.9, fade: 0.055),
                HolidayParticle(shape: .star, tints: lights, rate: 0.8, lifetime: 14, speed: 46, speedRange: 12,
                                size: 12, sizeRange: 3, spinRange: 0.5, opacity: 0.9, fade: 0.05),
            ])
        case .halloween:
            let embers: [UInt32] = isDark ? [0xFFFF8F00, 0xFFB388FF] : [0xFFEF6C00, 0xFF7E57C2]
            return HolidayEffect(flow: .rising, particles: [
                HolidayParticle(shape: .ghost, rate: 0.4, lifetime: 19, speed: 44, speedRange: 10, spread: 0.2,
                                size: 25, sizeRange: 5, spinRange: 0.06, opacity: 0.92, fade: 0.035),
                HolidayParticle(shape: .pumpkin, rate: 0.32, lifetime: 20, speed: 40, speedRange: 8, spread: 0.2,
                                size: 23, sizeRange: 4, spinRange: 0.1, opacity: 0.95, fade: 0.035),
                HolidayParticle(shape: .bat, tints: isDark ? [0xFF9575CD] : [0xFF4A2A7A], rate: 0.7, lifetime: 12, speed: 72,
                                speedRange: 25, spread: 0.6, size: 21, sizeRange: 5, spinRange: 0.1, opacity: 0.88, fade: 0.055),
                HolidayParticle(shape: .glow, tints: embers, rate: 2.6, lifetime: 11, speed: 46, speedRange: 15, spread: 0.5,
                                size: 8, sizeRange: 3, opacity: 0.9, fade: 0.07),
            ])
        }
    }
}
