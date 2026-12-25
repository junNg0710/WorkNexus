// Not in the Flutter app: what each holiday lets go over the window, and the emitter and pictures it is drawn with.
import AppKit
import CoreDomain
import QuartzCore
import XCTest
@testable import CoreUI

final class HolidayEffectTests: XCTestCase {
    private var every: [(name: String, effect: HolidayEffect)] {
        Holiday.allCases.flatMap { h in [("\(h) dark", HolidayEffect.of(h, isDark: true)), ("\(h) light", HolidayEffect.of(h, isDark: false))] }
    }

    // MARK: recipes

    func testWhatFallsAndWhatRises() {
        for isDark in [true, false] {
            XCTAssertEqual(HolidayEffect.of(.christmas, isDark: isDark).flow, .falling)
            XCTAssertEqual(HolidayEffect.of(.newYear, isDark: isDark).flow, .falling)
            XCTAssertEqual(HolidayEffect.of(.lunarNewYear, isDark: isDark).flow, .falling)
            XCTAssertEqual(HolidayEffect.of(.valentine, isDark: isDark).flow, .rising)
            XCTAssertEqual(HolidayEffect.of(.midAutumn, isDark: isDark).flow, .rising)
            XCTAssertEqual(HolidayEffect.of(.halloween, isDark: isDark).flow, .rising)
        }
        XCTAssertEqual(HolidayEffect.of(.christmas, isDark: true).particles.map(\.shape), [.dot, .flake])
        XCTAssertEqual(HolidayEffect.of(.lunarNewYear, isDark: true).particles.map(\.shape), [.petal, .peachBlossom, .apricotBlossom, .envelope])
        XCTAssertEqual(HolidayEffect.of(.halloween, isDark: false).particles.map(\.shape), [.ghost, .pumpkin, .bat, .glow])
    }

    /// The effect goes over the work: it stays a sprinkle, never a curtain.
    func testAnEffectStaysSparse() {
        for (name, effect) in every {
            XCTAssertFalse(effect.particles.isEmpty, name)
            XCTAssertGreaterThan(effect.live, 30, "\(name): enough to be seen at all")
            XCTAssertLessThanOrEqual(effect.live, 120, "\(name): particles in the air over a 1200 x 800 window")
            for p in effect.particles {
                XCTAssertGreaterThan(p.rate, 0); XCTAssertGreaterThan(p.lifetime, 0); XCTAssertGreaterThan(p.speed, 0)
                XCTAssertLessThan(p.speedRange, p.speed, "\(name) \(p.shape): none stands still or goes backwards")
                XCTAssertLessThanOrEqual(p.size + p.sizeRange, 32, "\(name) \(p.shape): no bigger than its picture is sharp")
                XCTAssertGreaterThan(p.size - p.sizeRange, 2, "\(name) \(p.shape)")
                XCTAssertLessThanOrEqual(p.opacity, 1); XCTAssertGreaterThan(p.fade, 0)
            }
        }
        XCTAssertEqual(HolidayEffect.of(.christmas, isDark: true).live, 6.5 * 13 + 1.5 * 14, accuracy: 0.001)
    }

    func testAPictureInWhiteHasItsColoursAndOneInColourHasNone() {
        for (name, effect) in every {
            for p in effect.particles {
                if p.shape.takesTint { XCTAssertFalse(p.tints.isEmpty, "\(name) \(p.shape)") } else { XCTAssertTrue(p.tints.isEmpty, "\(name) \(p.shape)") }
                for tint in p.tints { XCTAssertEqual(tint >> 24, 0xFF, "\(name) \(p.shape): the opacity is the particle's") }
            }
        }
        XCTAssertEqual(HolidayShape.allCases.filter(\.takesTint).count, 9)
        XCTAssertEqual(HolidayShape.allCases.filter { !$0.takesTint }, [.peachBlossom, .apricotBlossom, .envelope, .lantern, .pumpkin, .ghost])
    }

    /// White snow would not show on a light window.
    func testSnowIsWhiteOnADarkWindowAndBlueOnALightOne() {
        let dark = HolidayEffect.of(.christmas, isDark: true).particles[0].tints, light = HolidayEffect.of(.christmas, isDark: false).particles[0].tints
        XCTAssertTrue(dark.contains(0xFFFFFFFF))
        XCTAssertFalse(light.contains(0xFFFFFFFF))
        for tint in light {
            let (r, b) = (Int((tint >> 16) & 0xFF), Int(tint & 0xFF))
            XCTAssertGreaterThan(b - r, 60, "ice blue")
        }
        for holiday in Holiday.allCases {
            XCTAssertEqual(HolidayEffect.of(holiday, isDark: true).flow, HolidayEffect.of(holiday, isDark: false).flow)
            XCTAssertEqual(HolidayEffect.of(holiday, isDark: true).particles.map(\.shape), HolidayEffect.of(holiday, isDark: false).particles.map(\.shape))
        }
    }

    /// A particle of the usual speed has left the window when its life ends, or has thinned out: none goes out in full view.
    func testNoParticleGoesOutInFullView() {
        let way = Double(HolidayEffect.referenceSize.height + HolidayEmitter.margin)
        for (name, effect) in every {
            for p in effect.particles {
                let travelled = p.speed * p.lifetime + 0.5 * p.pull * p.lifetime * p.lifetime
                let left = p.opacity - p.fade * p.lifetime
                XCTAssertTrue(travelled >= way || left <= 0.3, "\(name) \(p.shape): \(Int(travelled)) pt of \(Int(way)), opacity \(left) at the end")
                XCTAssertGreaterThanOrEqual(p.opacity - p.fade * p.lifetime / 2, 0.45, "\(name) \(p.shape): still there halfway")
            }
            // What falls is led by a particle that crosses the whole window.
            if effect.flow == .falling, let first = effect.particles.first {
                XCTAssertGreaterThanOrEqual(first.speed * first.lifetime + 0.5 * first.pull * first.lifetime * first.lifetime, way, name)
            }
        }
    }

    // MARK: emitter

    func testOneCellForEachColourOfAParticle() throws {
        let effect = HolidayEffect.of(.newYear, isDark: true)
        let cells = HolidayEmitter.cells(for: effect)
        XCTAssertEqual(cells.count, 6 + 2, "six colours of confetti and two of sparkles")
        XCTAssertEqual(Set(cells.compactMap(\.name)).count, cells.count, "each can be told from the others")
        let confetti = cells.filter { $0.name?.hasPrefix("confetti-") == true }
        XCTAssertEqual(Double(confetti.reduce(0) { $0 + $1.birthRate }), effect.particles[0].rate, accuracy: 0.001, "the colours share the particle's rate")
        let first = try XCTUnwrap(confetti.first), p = effect.particles[0]
        XCTAssertEqual(first.name, "confetti-0")
        XCTAssertEqual(Double(first.lifetime), p.lifetime, accuracy: 0.001)
        XCTAssertEqual(Double(first.velocity), p.speed, accuracy: 0.001)
        XCTAssertEqual(Double(first.velocityRange), p.speedRange, accuracy: 0.001)
        XCTAssertEqual(Double(first.emissionRange), p.spread, accuracy: 0.001)
        XCTAssertEqual(Double(first.alphaSpeed), -p.fade, accuracy: 0.0001)
        XCTAssertEqual(Double(first.scale), p.size / Double(HolidayArt.points), accuracy: 0.0001)
        XCTAssertEqual(Double(first.scaleRange), p.sizeRange / Double(HolidayArt.points), accuracy: 0.0001)
        XCTAssertEqual(Double(first.spinRange), p.spinRange, accuracy: 0.001)
        XCTAssertEqual(first.contentsScale, HolidayArt.scale)
        let colour = try XCTUnwrap(first.color?.components)
        XCTAssertEqual(colour.map { Int(($0 * 255).rounded()) }, [0xF5, 0xB3, 0x01, Int((p.opacity * 255).rounded())])
        XCTAssertTrue((first.contents as AnyObject?) === HolidayArt.image(.confetti))
    }

    func testAPictureInItsOwnColoursIsOneCellLeftAsDrawn() throws {
        let effect = HolidayEffect.of(.lunarNewYear, isDark: false)
        let cells = HolidayEmitter.cells(for: effect)
        XCTAssertEqual(cells.count, 4 + 3, "four colours of petals, then two blossoms and the envelope")
        let envelope = try XCTUnwrap(cells.first { $0.name == "envelope-0" }), p = effect.particles[3]
        XCTAssertEqual(Double(envelope.birthRate), p.rate, accuracy: 0.0001)
        let colour = try XCTUnwrap(envelope.color?.components)
        XCTAssertEqual(colour.map { Int(($0 * 255).rounded()) }, [255, 255, 255, Int((p.opacity * 255).rounded())], "white leaves the picture's colours alone")
    }

    /// Down is -y in a layer: a quarter turn below the x axis. A wrong heading sends everything sideways.
    func testWhatFallsHeadsDownAndWhatRisesHeadsUp() {
        for (name, effect) in every {
            for (cell, pull) in zip(HolidayEmitter.cells(for: effect), effect.particles.flatMap { p in Array(repeating: p.pull, count: max(p.shape.takesTint ? p.tints.count : 1, 1)) }) {
                if effect.flow == .falling {
                    XCTAssertEqual(cell.emissionLongitude, -.pi / 2, accuracy: 0.0001, name)
                    XCTAssertEqual(cell.yAcceleration, -pull, accuracy: 0.0001, name)
                } else {
                    XCTAssertEqual(cell.emissionLongitude, .pi / 2, accuracy: 0.0001, name)
                    XCTAssertEqual(cell.yAcceleration, pull, accuracy: 0.0001, name)
                }
                XCTAssertEqual(cell.xAcceleration, 0); XCTAssertEqual(cell.emissionLatitude, 0)
            }
        }
    }

    /// From the emitter's `line` shape the heading is counted from the line's normal: told to fall, the particles flew
    /// along the top edge and filled a band of the window only. The strip is a rectangle one point high.
    func testTheStripIsARectangleAlongTheEdgeTheParticlesComeFrom() {
        let emitter = CAEmitterLayer(), size = CGSize(width: 1000, height: 700)
        HolidayEmitter.place(emitter, flow: .falling, in: size)
        XCTAssertEqual(emitter.emitterShape, .rectangle)
        XCTAssertEqual(emitter.emitterMode, .surface)
        XCTAssertEqual(emitter.frame, CGRect(origin: .zero, size: size))
        XCTAssertEqual(emitter.emitterSize, CGSize(width: 1000 + 2 * HolidayEmitter.margin, height: 1))
        XCTAssertEqual(emitter.emitterPosition, CGPoint(x: 500, y: 700 + HolidayEmitter.margin), "above the top edge (y up)")
        HolidayEmitter.place(emitter, flow: .rising, in: size)
        XCTAssertEqual(emitter.emitterShape, .rectangle)
        XCTAssertEqual(emitter.emitterPosition, CGPoint(x: 500, y: -HolidayEmitter.margin), "below the bottom edge")
    }

    func testAWiderWindowGetsMoreParticlesAndATallerOneKeepsThemLonger() {
        let emitter = CAEmitterLayer()
        HolidayEmitter.place(emitter, flow: .falling, in: HolidayEffect.referenceSize)
        XCTAssertEqual(emitter.birthRate, 1); XCTAssertEqual(emitter.lifetime, 1)
        HolidayEmitter.place(emitter, flow: .falling, in: CGSize(width: 1800, height: 1200))
        XCTAssertEqual(emitter.birthRate, 1.5); XCTAssertEqual(emitter.lifetime, 1.5)
        HolidayEmitter.place(emitter, flow: .falling, in: CGSize(width: 5000, height: 3000))
        XCTAssertEqual(emitter.birthRate, 2, "no more than twice"); XCTAssertEqual(emitter.lifetime, 2)
        // The smallest window of the app: fewer particles, each with its whole life - it leaves by the far edge.
        HolidayEmitter.place(emitter, flow: .rising, in: CGSize(width: 680, height: 480))
        XCTAssertEqual(Double(emitter.birthRate), 680.0 / 1200, accuracy: 0.0001); XCTAssertEqual(emitter.lifetime, 1)
        XCTAssertEqual(HolidayEmitter.share(ofWidth: 300), 0.5)
        XCTAssertEqual(HolidayEmitter.share(ofHeight: 100), 1)
    }

    // MARK: pictures

    /// The bytes of a picture: RGBA, premultiplied, `pixels` a side.
    private func bytes(_ shape: HolidayShape) throws -> (data: [UInt8], row: Int) {
        let image = try XCTUnwrap(HolidayArt.draw(shape))
        XCTAssertEqual(image.width, HolidayArt.pixels); XCTAssertEqual(image.height, HolidayArt.pixels)
        let data = try XCTUnwrap(image.dataProvider?.data as Data?)
        return ([UInt8](data), image.bytesPerRow)
    }

    func testEveryPictureHasABodyAndKeepsClearOfItsEdges() throws {
        for shape in HolidayShape.allCases {
            let (data, row) = try bytes(shape)
            var solid = 0, edge = 0
            for y in 0..<HolidayArt.pixels {
                for x in 0..<HolidayArt.pixels {
                    let alpha = data[y * row + x * 4 + 3]
                    if alpha > 127 { solid += 1 }
                    if x == 0 || y == 0 || x == HolidayArt.pixels - 1 || y == HolidayArt.pixels - 1 { edge = max(edge, Int(alpha)) }
                }
            }
            let share = Double(solid) / Double(HolidayArt.pixels * HolidayArt.pixels)
            XCTAssertGreaterThan(share, 0.03, "\(shape): more than a speck (\(share))")
            XCTAssertLessThan(edge, 40, "\(shape): cut off at the picture's edge")
        }
    }

    /// A particle's colour multiplies its picture: grey takes it whole, a colour of its own would muddy it.
    func testAPictureThatTakesATintIsGreyAndTheOthersAreInColour() throws {
        for shape in HolidayShape.allCases {
            let (data, row) = try bytes(shape)
            var widest = 0
            for y in 0..<HolidayArt.pixels {
                for x in 0..<HolidayArt.pixels {
                    let i = y * row + x * 4
                    let (r, g, b) = (Int(data[i]), Int(data[i + 1]), Int(data[i + 2]))
                    widest = max(widest, max(r, g, b) - min(r, g, b))
                }
            }
            if shape.takesTint { XCTAssertLessThanOrEqual(widest, 2, "\(shape)") } else { XCTAssertGreaterThan(widest, 60, "\(shape)") }
        }
    }

    func testAPictureIsDrawnOnce() {
        for shape in HolidayShape.allCases {
            let first = HolidayArt.image(shape)
            XCTAssertNotNil(first, "\(shape)")
            XCTAssertTrue(first === HolidayArt.image(shape), "\(shape)")
        }
        XCTAssertEqual(HolidayArt.points, 32)
    }

    func testAColourIsReadFromItsNumber() {
        XCTAssertEqual(HolidayArt.rgb(0xFF336699).components?.map { Int(($0 * 255).rounded()) }, [0x33, 0x66, 0x99, 255])
        XCTAssertEqual(HolidayArt.rgb(0x80FFFFFF, 0.5).components?.map { Int(($0 * 255).rounded()) }, [255, 255, 255, 64])
        XCTAssertEqual(HolidayArt.grey(0.5, 0.25).components?.map { Int(($0 * 255).rounded()) }, [128, 128, 128, 64])
    }
}
