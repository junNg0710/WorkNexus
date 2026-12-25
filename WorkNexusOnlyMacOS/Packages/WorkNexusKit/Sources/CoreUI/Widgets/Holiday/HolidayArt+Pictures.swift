/// Not in the Flutter app.
import CoreGraphics
import Foundation

/// The pictures that come in their own colours: blossoms, a red envelope, a lantern, a pumpkin and a ghost.
extension HolidayArt {
    /// Five petals round a heart, with stamens: a peach blossom in pink, an apricot blossom in yellow.
    static func blossom(_ ctx: CGContext, petal: UInt32, edge: UInt32, heart: UInt32, stamen: UInt32) {
        let one = CGMutablePath()
        one.move(to: CGPoint(x: 0, y: 3))
        one.addCurve(to: CGPoint(x: 0, y: 46), control1: CGPoint(x: -27, y: 14), control2: CGPoint(x: -23, y: 47))
        one.addCurve(to: CGPoint(x: 0, y: 3), control1: CGPoint(x: 23, y: 47), control2: CGPoint(x: 27, y: 14))
        for i in 0..<5 {
            ctx.saveGState()
            ctx.translateBy(x: 50, y: 50)
            ctx.rotate(by: CGFloat(i) * 2 * .pi / 5)
            fill(ctx, one, from: CGPoint(x: 0, y: 3), to: CGPoint(x: 0, y: 46), stops: [(0, rgb(heart)), (0.35, rgb(petal)), (1, rgb(edge))])
            // A thin line where two petals meet.
            ctx.setStrokeColor(rgb(heart, 0.35))
            ctx.setLineWidth(1.2)
            ctx.addPath(one)
            ctx.strokePath()
            ctx.restoreGState()
        }
        let centre = CGPoint(x: 50, y: 50)
        ctx.setStrokeColor(rgb(stamen))
        ctx.setFillColor(rgb(stamen))
        ctx.setLineWidth(1.6)
        for i in 0..<8 {
            let a = CGFloat(i) * .pi / 4 + 0.3
            let tip = point(centre, 16, a)
            ctx.move(to: point(centre, 5, a))
            ctx.addLine(to: tip)
            ctx.strokePath()
            ctx.fillEllipse(in: CGRect(x: tip.x - 2.4, y: tip.y - 2.4, width: 4.8, height: 4.8))
        }
        ctx.setFillColor(rgb(heart))
        ctx.fillEllipse(in: CGRect(x: 44, y: 44, width: 12, height: 12))
    }

    /// A red envelope of lucky money: gold round its edge and flap, and an old coin with its square hole.
    static func envelope(_ ctx: CGContext) {
        let body = CGPath(roundedRect: CGRect(x: 25, y: 8, width: 50, height: 84), cornerWidth: 7, cornerHeight: 7, transform: nil)
        let gold = rgb(0xFFF7C948)
        fill(ctx, body, from: CGPoint(x: 50, y: 92), to: CGPoint(x: 50, y: 8), stops: [(0, rgb(0xFFEA4335)), (1, rgb(0xFFC2261C))])
        ctx.setStrokeColor(gold)
        ctx.setLineWidth(2.6)
        ctx.addPath(body)
        ctx.strokePath()
        ctx.move(to: CGPoint(x: 25, y: 74))
        ctx.addQuadCurve(to: CGPoint(x: 75, y: 74), control: CGPoint(x: 50, y: 54))
        ctx.strokePath()
        ctx.setFillColor(gold)
        ctx.fillEllipse(in: CGRect(x: 37, y: 26, width: 26, height: 26))
        ctx.setStrokeColor(rgb(0xFFD99A0B))
        ctx.setLineWidth(1.4)
        ctx.strokeEllipse(in: CGRect(x: 37, y: 26, width: 26, height: 26))
        ctx.setFillColor(rgb(0xFFC2261C))
        ctx.fill(CGRect(x: 45.5, y: 34.5, width: 9, height: 9))
    }

    /// A paper lantern lit from inside, with its caps, ribs and tassel.
    static func lantern(_ ctx: CGContext) {
        let cap = rgb(0xFFD9A21B)
        ctx.setStrokeColor(rgb(0xFF8D5A16))
        ctx.setLineWidth(2.4)
        ctx.move(to: CGPoint(x: 50, y: 97))
        ctx.addLine(to: CGPoint(x: 50, y: 88))
        ctx.strokePath()
        // The tassel, behind the body.
        ctx.move(to: CGPoint(x: 50, y: 26))
        ctx.addLine(to: CGPoint(x: 50, y: 14))
        ctx.strokePath()
        ctx.setStrokeColor(rgb(0xFFE8403A))
        for x in [CGFloat(45), 50, 55] {
            ctx.move(to: CGPoint(x: 50, y: 14))
            ctx.addLine(to: CGPoint(x: x, y: 3))
        }
        ctx.strokePath()
        let body = CGRect(x: 19, y: 28, width: 62, height: 56)
        ctx.saveGState()
        ctx.addEllipse(in: body)
        ctx.clip()
        radial(ctx, at: CGPoint(x: 50, y: 58), radius: 36, stops: [(0, rgb(0xFFFFE9A8)), (0.45, rgb(0xFFFFA63A)), (1, rgb(0xFFE4540A))])
        ctx.restoreGState()
        ctx.setStrokeColor(rgb(0xFFB84300, 0.38))
        ctx.setLineWidth(1.4)
        ctx.strokeEllipse(in: CGRect(x: 33, y: 28, width: 34, height: 56))
        ctx.move(to: CGPoint(x: 50, y: 28))
        ctx.addLine(to: CGPoint(x: 50, y: 84))
        ctx.strokePath()
        ctx.setFillColor(cap)
        ctx.addPath(CGPath(roundedRect: CGRect(x: 37, y: 81, width: 26, height: 7), cornerWidth: 2, cornerHeight: 2, transform: nil))
        ctx.addPath(CGPath(roundedRect: CGRect(x: 39, y: 24, width: 22, height: 7), cornerWidth: 2, cornerHeight: 2, transform: nil))
        ctx.fillPath()
    }

    /// A carved pumpkin: three lobes, a stem, and a face cut out of it.
    static func pumpkin(_ ctx: CGContext) {
        let stem = CGMutablePath()
        stem.move(to: CGPoint(x: 45, y: 72))
        stem.addQuadCurve(to: CGPoint(x: 52, y: 92), control: CGPoint(x: 44, y: 86))
        stem.addLine(to: CGPoint(x: 60, y: 89))
        stem.addQuadCurve(to: CGPoint(x: 56, y: 72), control: CGPoint(x: 54, y: 82))
        stem.closeSubpath()
        ctx.setFillColor(rgb(0xFF5F7F2A))
        ctx.addPath(stem)
        ctx.fillPath()
        let rind = rgb(0xFFB84300, 0.7)
        for lobe in [CGRect(x: 6, y: 14, width: 48, height: 60), CGRect(x: 46, y: 14, width: 48, height: 60),
                     CGRect(x: 27, y: 12, width: 46, height: 64)] {
            fill(ctx, CGPath(ellipseIn: lobe, transform: nil), from: CGPoint(x: lobe.midX, y: lobe.maxY), to: CGPoint(x: lobe.midX, y: lobe.minY),
                 stops: [(0, rgb(0xFFFFAE3B)), (0.5, rgb(0xFFF57F0A)), (1, rgb(0xFFDD5A00))])
            ctx.setStrokeColor(rind)
            ctx.setLineWidth(1.4)
            ctx.strokeEllipse(in: lobe)
        }
        let face = CGMutablePath()
        for side in [CGFloat(1), -1] {
            face.move(to: CGPoint(x: 50 + side * 8, y: 50))
            face.addLine(to: CGPoint(x: 50 + side * 22, y: 50))
            face.addLine(to: CGPoint(x: 50 + side * 15, y: 62))
            face.closeSubpath()
        }
        face.move(to: CGPoint(x: 27, y: 39))
        for (x, y) in [(35, 34), (42, 39), (50, 34), (58, 39), (65, 34), (73, 39)] { face.addLine(to: CGPoint(x: x, y: y)) }
        face.addQuadCurve(to: CGPoint(x: 27, y: 39), control: CGPoint(x: 50, y: 13))
        face.closeSubpath()
        ctx.setFillColor(rgb(0xFF4A1F00))
        ctx.addPath(face)
        ctx.fillPath()
    }

    /// A sheet with a round head, a hem in four arches and a startled face. Its hem is a shade of lavender and it is
    /// outlined, so it shows on a white window as on a dark one.
    static func ghost(_ ctx: CGContext) {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 22, y: 13))
        for x in [CGFloat(36), 50, 64, 78] { path.addQuadCurve(to: CGPoint(x: x, y: 13), control: CGPoint(x: x - 7, y: 27)) }
        path.addLine(to: CGPoint(x: 78, y: 58))
        path.addArc(center: CGPoint(x: 50, y: 58), radius: 28, startAngle: 0, endAngle: .pi, clockwise: false)
        path.closeSubpath()
        fill(ctx, path, from: CGPoint(x: 50, y: 86), to: CGPoint(x: 50, y: 13), stops: [(0, grey(1)), (0.55, rgb(0xFFF1EEFF)), (1, rgb(0xFFCFC7F2))])
        ctx.setStrokeColor(rgb(0xFF7E78B8))
        ctx.setLineWidth(4)
        ctx.addPath(path)
        ctx.strokePath()
        ctx.setFillColor(rgb(0xFF37474F))
        ctx.fillEllipse(in: CGRect(x: 36, y: 54, width: 9, height: 12))
        ctx.fillEllipse(in: CGRect(x: 55, y: 54, width: 9, height: 12))
        ctx.fillEllipse(in: CGRect(x: 46, y: 38, width: 8, height: 9))
    }
}
