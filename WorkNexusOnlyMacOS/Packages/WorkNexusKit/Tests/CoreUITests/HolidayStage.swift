// Not in the Flutter app: a way to look at what a Core Animation emitter draws, with no window and no screen.
import AppKit
import Metal
import QuartzCore
@testable import CoreUI

/// Draws a holiday's particles as the window server would, into a picture: a layer tree handed to a `CARenderer`.
/// An emitter's particles exist only where layers are composited, so `CALayer.render(in:)` shows none of them.
struct HolidayStage {
    struct Picture {
        let width: Int, height: Int
        /// BGRA, top row first.
        let bytes: [UInt8]

        func pixel(_ x: Int, _ y: Int) -> (r: Int, g: Int, b: Int) {
            let i = (y * width + x) * 4
            return (Int(bytes[i + 2]), Int(bytes[i + 1]), Int(bytes[i]))
        }

        /// The points (x, y from the top) whose colour is further than `threshold` from `background`.
        func marks(against background: (r: Int, g: Int, b: Int), threshold: Int = 28) -> [(x: Int, y: Int)] {
            var out: [(Int, Int)] = []
            for y in 0..<height {
                for x in 0..<width {
                    let p = pixel(x, y)
                    if abs(p.r - background.r) + abs(p.g - background.g) + abs(p.b - background.b) > threshold { out.append((x, y)) }
                }
            }
            return out
        }

        var image: CGImage? {
            guard let provider = CGDataProvider(data: Data(bytes) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
            return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
                           bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                           provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        }

        func write(to url: URL) {
            guard let image, let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { return }
            try? data.write(to: url)
        }
    }

    let size: CGSize
    let background: UInt32

    var backgroundRGB: (r: Int, g: Int, b: Int) { (Int((background >> 16) & 0xFF), Int((background >> 8) & 0xFF), Int(background & 0xFF)) }

    /// `effect` over a window of `size`, as full as it gets. nil without a GPU to draw on.
    func picture(of effect: HolidayEffect, seed: UInt32 = 7) -> Picture? {
        let emitter = CAEmitterLayer()
        emitter.emitterCells = HolidayEmitter.cells(for: effect)
        emitter.seed = seed
        HolidayEmitter.place(emitter, flow: effect.flow, in: size)
        return picture(of: [emitter])
    }

    /// `layers` over the background, in a root layer whose coordinates are y up as a view's are.
    ///
    /// An emitter is drawn as if it had been running all along: the first picture already holds every particle born in
    /// the last lifetime, each where its age puts it.
    func picture(of layers: [CALayer]) -> Picture? {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        let width = Int(size.width), height = Int(size.height)
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        let root = CALayer()
        root.frame = CGRect(origin: .zero, size: size)
        root.backgroundColor = HolidayArt.rgb(background)
        layers.forEach(root.addSublayer)
        let renderer = CARenderer(mtlTexture: texture, options: [kCARendererMetalCommandQueue: queue])
        renderer.layer = root
        renderer.bounds = root.bounds
        CATransaction.flush()
        renderer.beginFrame(atTime: 1000, timeStamp: nil)
        renderer.addUpdate(renderer.bounds)
        renderer.render()
        renderer.endFrame()
        // The renderer drew through `queue`: an empty buffer behind its work is done when the picture is.
        guard let done = queue.makeCommandBuffer() else { return nil }
        done.commit()
        done.waitUntilCompleted()
        var rows = [UInt8](repeating: 0, count: width * height * 4)
        texture.getBytes(&rows, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        // The renderer's first row is the layer's bottom one.
        var bytes = [UInt8](repeating: 0, count: rows.count)
        for y in 0..<height {
            let from = (height - 1 - y) * width * 4
            bytes.replaceSubrange((y * width * 4)..<((y + 1) * width * 4), with: rows[from..<(from + width * 4)])
        }
        return Picture(width: width, height: height, bytes: bytes)
    }
}
