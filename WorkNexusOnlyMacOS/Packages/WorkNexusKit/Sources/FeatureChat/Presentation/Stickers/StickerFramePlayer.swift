/// Not in the Flutter app (Flutter's own image widget plays animated pictures).
import AppKit
import ImageIO
import SwiftUI

/// Plays an animated GIF / WebP / PNG frame by frame with ImageIO, scaled to fit; still on its first frame when not `animated`.
/// It plays only while it is in a window, so a sticker scrolled away (or in a closed panel) costs nothing.
struct FrameAnimatedImage: NSViewRepresentable {
    let data: Data
    var animated: Bool

    func makeNSView(context: Context) -> FramePlayerView {
        let v = FramePlayerView()
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        v.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return v
    }

    func updateNSView(_ v: FramePlayerView, context: Context) { v.show(data, animated: animated) }
}

final class FramePlayerView: NSView {
    private var data: Data?
    private var animated = false
    /// Bumped whenever what plays changes: a frame decoded for an earlier generation is not shown, and its player stops.
    private var generation = 0
    private(set) var isPlaying = false
    private var player: Task<Void, Never>?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.contentsGravity = .resizeAspect
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func show(_ data: Data, animated: Bool) {
        guard data != self.data || animated != self.animated else { return }
        let pausing = data == self.data && !animated
        self.data = data; self.animated = animated
        // Paused, it keeps the frame it is on: going back to the first one decoded it again, for every animated picture
        // on screen at the moment a scroll starts.
        if pausing { stop() } else { restart() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        restart()
    }

    private func stop() {
        generation += 1
        isPlaying = false
        player?.cancel()
        player = nil
    }

    private func restart() {
        stop()
        guard let data else { layer?.contents = nil; return }
        if let source = CGImageSourceCreateWithData(data as CFData, nil) { layer?.contents = CGImageSourceCreateImageAtIndex(source, 0, nil) }
        guard animated, window != nil else { return }
        let mine = generation
        isPlaying = true
        let put: @MainActor @Sendable (CGImage) -> Bool = { [weak self] frame in
            guard let self, self.generation == mine else { return false }
            self.layer?.contents = frame
            return true
        }
        // Drawn for the screen it is on: see `StickerFrames.decoded`.
        let space = window?.colorSpace?.cgColorSpace
        player = Task.detached(priority: .utility) { await StickerFrames.play(data, space: space, show: put) }
    }

    /// On another screen now: its frames are drawn for that one.
    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        if isPlaying { restart() }
    }
}

/// The frames of an animated picture, decoded off the main thread. The system's own player
/// (`CGAnimateImageDataWithBlock`) decodes every frame on the main thread: a panel of animated stickers took a quarter
/// of it for as long as it was open.
enum StickerFrames {
    /// A frame that says no time, or next to none, is shown this long (what browsers do).
    static let defaultDelay = 0.1, shortestDelay = 0.011

    /// Hands the frames of `data` to `show`, one after the other and around again, each when it is due and already
    /// decoded, in the colours of `space` (the screen's). Ends when `show` answers false, when the task is cancelled, or
    /// for bytes that hold no animation.
    static func play(_ data: Data, space: CGColorSpace? = nil, show: @MainActor @Sendable (CGImage) -> Bool) async {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return }
        let count = CGImageSourceGetCount(source)
        guard count > 1 else { return }
        let clock = ContinuousClock()
        var due = clock.now, index = 0
        while !Task.isCancelled {
            // Decoded before it is due, so that decoding does not make the frame late.
            guard let frame = decoded(source, index, space: space) else { return }
            if clock.now < due { try? await clock.sleep(until: due) } else { due = clock.now }
            guard !Task.isCancelled, await show(frame) else { return }
            due += .seconds(delay(source, index))
            index = (index + 1) % count
        }
    }

    /// Frame `index` as plain pixels in the colours of `space` (sRGB when nil). Handed to a layer as it comes, a picture
    /// is decoded when it is first drawn and turned into the screen's colours when it is committed - both on the main
    /// thread, for every frame of every sticker playing. Drawn here for the screen it is shown on, neither is left to do.
    static func decoded(_ source: CGImageSource, _ index: Int, space: CGColorSpace? = nil) -> CGImage? {
        guard let image = CGImageSourceCreateImageAtIndex(source, index, nil) else { return nil }
        guard let space = space ?? CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return image }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context.makeImage() ?? image
    }

    /// How long frame `index` is shown, in seconds.
    static func delay(_ source: CGImageSource, _ index: Int) -> Double {
        let all = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let pairs: [(CFString, CFString, CFString)] = [
            (kCGImagePropertyWebPDictionary, kCGImagePropertyWebPUnclampedDelayTime, kCGImagePropertyWebPDelayTime),
            (kCGImagePropertyGIFDictionary, kCGImagePropertyGIFUnclampedDelayTime, kCGImagePropertyGIFDelayTime),
            (kCGImagePropertyPNGDictionary, kCGImagePropertyAPNGUnclampedDelayTime, kCGImagePropertyAPNGDelayTime),
        ]
        for (dictionary, unclamped, clamped) in pairs {
            guard let format = all?[dictionary] as? [CFString: Any] else { continue }
            if let seconds = (format[unclamped] ?? format[clamped]) as? Double { return seconds < shortestDelay ? defaultDelay : seconds }
        }
        return defaultDelay
    }
}
