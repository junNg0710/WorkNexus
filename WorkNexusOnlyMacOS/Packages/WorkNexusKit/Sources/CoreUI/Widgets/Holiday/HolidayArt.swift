/// Not in the Flutter app.
import CoreGraphics
import Foundation

/// The pictures of the holiday particles, drawn once each and kept. They are drawn here in Core Graphics rather than
/// shipped as files: nothing is added to the app's size and a picture stays sharp at any particle size.
///
/// Every picture is drawn in a square 100 units a side, y up. The plain shapes are white: a particle gives them its
/// colour (`HolidayShape.takesTint`), and a shade of grey in one becomes a deeper shade of that colour.
public enum HolidayArt {
    /// Pixels a side of every picture, and how many of them make a point (`CAEmitterCell.contentsScale`).
    public static let pixels = 96
    public static let scale: CGFloat = 3
    /// A picture's side in points, before a particle sizes it.
    public static var points: CGFloat { CGFloat(pixels) / scale }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var kept: [HolidayShape: CGImage] = [:]

    public static func image(_ shape: HolidayShape) -> CGImage? {
        lock.lock(); defer { lock.unlock() }
        if let image = kept[shape] { return image }
        let image = draw(shape)
        kept[shape] = image
        return image
    }

    static func draw(_ shape: HolidayShape) -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.scaleBy(x: CGFloat(pixels) / 100, y: CGFloat(pixels) / 100)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        switch shape {
        case .dot: radial(ctx, at: CGPoint(x: 50, y: 50), radius: 50, stops: [(0, grey(1)), (0.45, grey(1, 0.95)), (1, grey(1, 0))])
        case .glow: radial(ctx, at: CGPoint(x: 50, y: 50), radius: 50,
                           stops: [(0, grey(1)), (0.18, grey(1, 0.95)), (0.4, grey(1, 0.35)), (1, grey(1, 0))])
        case .flake: flake(ctx)
        case .petal: petal(ctx)
        case .confetti: confetti(ctx)
        case .sparkle: sparkle(ctx)
        case .star: star(ctx)
        case .heart: heart(ctx)
        case .bat: bat(ctx)
        case .peachBlossom: blossom(ctx, petal: 0xFFF58FB4, edge: 0xFFFFD3E2, heart: 0xFFD63A73, stamen: 0xFFFFE082)
        case .apricotBlossom: blossom(ctx, petal: 0xFFF7B500, edge: 0xFFFFE066, heart: 0xFFE07A00, stamen: 0xFFC43D0F)
        case .envelope: envelope(ctx)
        case .lantern: lantern(ctx)
        case .pumpkin: pumpkin(ctx)
        case .ghost: ghost(ctx)
        }
        return ctx.makeImage()
    }

    // MARK: colours and fills

    static func grey(_ white: CGFloat, _ alpha: CGFloat = 1) -> CGColor { CGColor(srgbRed: white, green: white, blue: white, alpha: alpha) }

    static func rgb(_ argb: UInt32, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat((argb >> 16) & 0xFF) / 255, green: CGFloat((argb >> 8) & 0xFF) / 255,
                blue: CGFloat(argb & 0xFF) / 255, alpha: alpha * CGFloat((argb >> 24) & 0xFF) / 255)
    }

    private static func gradient(_ stops: [(CGFloat, CGColor)]) -> CGGradient? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGGradient(colorsSpace: space, colors: stops.map(\.1) as CFArray, locations: stops.map(\.0))
    }

    static func radial(_ ctx: CGContext, at centre: CGPoint, radius: CGFloat, stops: [(CGFloat, CGColor)]) {
        guard let g = gradient(stops) else { return }
        ctx.drawRadialGradient(g, startCenter: centre, startRadius: 0, endCenter: centre, endRadius: radius, options: [])
    }

    /// Fills `path` with colours running from `from` to `to`.
    static func fill(_ ctx: CGContext, _ path: CGPath, from: CGPoint, to: CGPoint, stops: [(CGFloat, CGColor)]) {
        guard let g = gradient(stops) else { return }
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }

    static func point(_ centre: CGPoint, _ radius: CGFloat, _ angle: CGFloat) -> CGPoint {
        CGPoint(x: centre.x + radius * cos(angle), y: centre.y + radius * sin(angle))
    }

    // MARK: the plain shapes (white, coloured by their particle)

    /// Six arms, each with two pairs of side branches.
    private static func flake(_ ctx: CGContext) {
        let centre = CGPoint(x: 50, y: 50), arm: CGFloat = 43
        let path = CGMutablePath()
        for i in 0..<6 {
            let a = CGFloat(i) * .pi / 3
            path.move(to: centre)
            path.addLine(to: point(centre, arm, a))
            for (along, length) in [(CGFloat(0.5), CGFloat(13)), (0.76, 9)] {
                let from = point(centre, arm * along, a)
                for side in [CGFloat(-1), 1] {
                    path.move(to: from)
                    path.addLine(to: point(from, length, a + side * .pi / 3))
                }
            }
        }
        ctx.setShadow(offset: .zero, blur: 3, color: grey(1, 0.6))
        ctx.setStrokeColor(grey(1))
        ctx.setLineWidth(5.5)
        ctx.addPath(path)
        ctx.strokePath()
    }

    /// A blossom's petal, tip up with the small notch a peach petal has; deeper towards its base.
    private static func petal(_ ctx: CGContext) {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 50, y: 6))
        path.addCurve(to: CGPoint(x: 41, y: 93), control1: CGPoint(x: 10, y: 30), control2: CGPoint(x: 14, y: 84))
        path.addQuadCurve(to: CGPoint(x: 50, y: 86), control: CGPoint(x: 47, y: 93))
        path.addQuadCurve(to: CGPoint(x: 59, y: 93), control: CGPoint(x: 53, y: 93))
        path.addCurve(to: CGPoint(x: 50, y: 6), control1: CGPoint(x: 86, y: 84), control2: CGPoint(x: 90, y: 30))
        fill(ctx, path, from: CGPoint(x: 50, y: 6), to: CGPoint(x: 50, y: 94), stops: [(0, grey(0.72)), (0.5, grey(0.96)), (1, grey(1))])
    }

    /// A slip of paper, shaded as if it were bent along its length.
    private static func confetti(_ ctx: CGContext) {
        let path = CGPath(roundedRect: CGRect(x: 10, y: 31, width: 80, height: 38), cornerWidth: 8, cornerHeight: 8, transform: nil)
        fill(ctx, path, from: CGPoint(x: 10, y: 69), to: CGPoint(x: 90, y: 31), stops: [(0, grey(1)), (0.55, grey(0.9)), (1, grey(0.74))])
    }

    /// Four points with a thin waist, in a soft halo.
    private static func sparkle(_ ctx: CGContext) {
        let c = CGPoint(x: 50, y: 50), r: CGFloat = 44, waist: CGFloat = 8
        let path = CGMutablePath()
        path.move(to: CGPoint(x: c.x, y: c.y + r))
        path.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + waist, y: c.y + waist))
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x + waist, y: c.y - waist))
        path.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - waist, y: c.y - waist))
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x - waist, y: c.y + waist))
        ctx.setShadow(offset: .zero, blur: 4, color: grey(1, 0.7))
        ctx.setFillColor(grey(1))
        ctx.addPath(path)
        ctx.fillPath()
    }

    /// Five points, one up, its corners rounded.
    private static func star(_ ctx: CGContext) {
        let c = CGPoint(x: 50, y: 48)
        let path = CGMutablePath()
        for i in 0..<10 {
            let p = point(c, i.isMultiple(of: 2) ? 44 : 19, .pi / 2 + CGFloat(i) * .pi / 5)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        ctx.setFillColor(grey(1))
        ctx.setStrokeColor(grey(1))
        ctx.setLineWidth(5)
        ctx.addPath(path)
        ctx.drawPath(using: .fillStroke)
    }

    static func heartPath() -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 50, y: 12))
        path.addCurve(to: CGPoint(x: 6, y: 62), control1: CGPoint(x: 22, y: 30), control2: CGPoint(x: 6, y: 44))
        path.addCurve(to: CGPoint(x: 50, y: 78), control1: CGPoint(x: 6, y: 86), control2: CGPoint(x: 38, y: 94))
        path.addCurve(to: CGPoint(x: 94, y: 62), control1: CGPoint(x: 62, y: 94), control2: CGPoint(x: 94, y: 86))
        path.addCurve(to: CGPoint(x: 50, y: 12), control1: CGPoint(x: 94, y: 44), control2: CGPoint(x: 78, y: 30))
        return path
    }

    /// Lighter at its top left, as if lit from there.
    private static func heart(_ ctx: CGContext) {
        fill(ctx, heartPath(), from: CGPoint(x: 24, y: 86), to: CGPoint(x: 70, y: 16), stops: [(0, grey(1)), (0.5, grey(0.92)), (1, grey(0.76))])
    }

    /// A bat with its wings out: a wing arches up to its tip and comes back to the body in three scallops.
    private static func bat(_ ctx: CGContext) {
        ctx.setFillColor(grey(1))
        // Each part is filled on its own: the two wings run opposite ways round, and in one path they would cut
        // each other out where they meet the body.
        for side in [CGFloat(1), -1] {
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: 50 + side * x, y: y) }
            let wing = CGMutablePath()
            wing.move(to: p(3, 60))
            wing.addCurve(to: p(47, 64), control1: p(16, 78), control2: p(38, 78))
            wing.addCurve(to: p(33, 46), control1: p(43, 54), control2: p(39, 49))
            wing.addCurve(to: p(19, 40), control1: p(30, 52), control2: p(23, 50))
            wing.addCurve(to: p(4, 34), control1: p(16, 46), control2: p(9, 44))
            wing.closeSubpath()
            ctx.addPath(wing)
            ctx.fillPath()
            let ear = CGMutablePath()
            ear.move(to: p(1, 68))
            ear.addLine(to: p(8, 80))
            ear.addLine(to: p(10, 64))
            ear.closeSubpath()
            ctx.addPath(ear)
            ctx.fillPath()
        }
        ctx.fillEllipse(in: CGRect(x: 41, y: 32, width: 18, height: 30))
        ctx.fillEllipse(in: CGRect(x: 40, y: 55, width: 20, height: 18))
    }
}
