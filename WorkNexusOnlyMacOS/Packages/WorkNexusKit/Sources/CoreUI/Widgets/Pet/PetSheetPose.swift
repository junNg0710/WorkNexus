import CoreGraphics

/// What a sheet's working row shows, read off its frames. Not in the Flutter app.
extension PetSpriteSheet {
    /// How much of the figure may change from one frame of the working row to the next for the row to count as settled.
    /// Measured on the installed pets (2026-12): seated ones change 2-4 % of their outline, running ones 9-34 %.
    static let settledChange = 0.06

    /// Whether `atlas`'s working row (`PetAnimation.running`) shows the pet settled in one place - seated at a laptop,
    /// as the TBChat character is - rather than running on the spot, as most pets are drawn. The format does not say,
    /// so the frames do: a settled figure keeps its outline from frame to frame. False for a row with nothing in it.
    public static func sitsAtWork(_ atlas: CGImage) -> Bool {
        let animation = PetAnimation.running, frames = animation.frames
        let w = cellWidth, h = cellHeight, width = frames * w
        guard frames > 1,
              let row = atlas.cropping(to: CGRect(x: 0, y: animation.row * h, width: width, height: h)), row.width == width, row.height == h,
              let ctx = CGContext(data: nil, width: width, height: h, bitsPerComponent: 8, bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue),
              let data = ctx.data else { return false }
        ctx.draw(row, in: CGRect(x: 0, y: 0, width: width, height: h))
        let alpha = data.bindMemory(to: UInt8.self, capacity: ctx.bytesPerRow * h), stride = ctx.bytesPerRow
        var change = 0.0
        for frame in 0..<frames {
            let next = (frame + 1) % frames
            var either = 0, differs = 0
            for y in 0..<h {
                let line = y * stride
                for x in 0..<w {
                    let a = alpha[line + frame * w + x] > 127, b = alpha[line + next * w + x] > 127
                    if a || b { either += 1; if a != b { differs += 1 } }
                }
            }
            guard either > 0 else { return false }
            change += Double(differs) / Double(either)
        }
        return change / Double(frames) < settledChange
    }
}
