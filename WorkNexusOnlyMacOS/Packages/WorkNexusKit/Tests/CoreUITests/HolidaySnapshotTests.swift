// Not in the Flutter app: pictures of the holiday effects, to look at while drawing or tuning one.
import AppKit
import CoreDomain
import XCTest
@testable import CoreUI

/// `WN_HOLIDAY_SNAPSHOTS=<folder> swift test --filter HolidaySnapshotTests` writes, into that folder, every particle
/// picture on a dark and a light ground and every holiday's effect over a dark and a light window. Skipped otherwise.
final class HolidaySnapshotTests: XCTestCase {
    private func folder() throws -> URL {
        guard let path = ProcessInfo.processInfo.environment["WN_HOLIDAY_SNAPSHOTS"], !path.isEmpty else {
            throw XCTSkip("set WN_HOLIDAY_SNAPSHOTS to a folder to write the pictures")
        }
        let url = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func testWriteEveryParticlePicture() throws {
        let out = try folder()
        let shapes = HolidayShape.allCases, cell = 120
        for (name, ground, tint) in [("art-dark", UInt32(0xFF1C1C1C), UInt32(0xFFFFFFFF)), ("art-light", 0xFFFFFFFF, 0xFFE0558B)] {
            let width = cell * 5, height = cell * ((shapes.count + 4) / 5)
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return XCTFail("no context") }
            ctx.setFillColor(HolidayArt.rgb(ground))
            ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            for (i, shape) in shapes.enumerated() {
                guard let image = HolidayArt.image(shape) else { continue }
                let box = CGRect(x: (i % 5) * cell + 12, y: height - (i / 5 + 1) * cell + 12, width: cell - 24, height: cell - 24)
                ctx.saveGState()
                if shape.takesTint {
                    // A particle's colour multiplies its picture: here the picture masks a fill of that colour.
                    ctx.clip(to: box, mask: image)
                    ctx.setFillColor(HolidayArt.rgb(tint))
                    ctx.fill(box)
                    ctx.setBlendMode(.multiply)
                }
                ctx.draw(image, in: box)
                ctx.restoreGState()
            }
            guard let sheet = ctx.makeImage(), let data = NSBitmapImageRep(cgImage: sheet).representation(using: .png, properties: [:]) else { continue }
            try data.write(to: out.appendingPathComponent("\(name).png"))
        }
    }

    func testWriteEveryHolidaysEffect() throws {
        let out = try folder()
        for holiday in Holiday.allCases {
            for (name, isDark, ground) in [("dark", true, UInt32(0xFF151515)), ("light", false, UInt32(0xFFF8F8F8))] {
                let stage = HolidayStage(size: CGSize(width: 1200, height: 800), background: ground)
                guard let picture = stage.picture(of: HolidayEffect.of(holiday, isDark: isDark)) else { throw XCTSkip("no GPU to draw on") }
                picture.write(to: out.appendingPathComponent("\(holiday.rawValue)-\(name).png"))
            }
        }
    }
}
