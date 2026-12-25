/// Ported from: lib/features/chat/presentation/widgets/chat_sticker_image.dart (+ animated sticker rendering)
import AppKit
import Compression
import ImageIO
import CoreUI
import Lottie
import SwiftUI

/// Draws a sticker/image from its bytes: a Telegram `.tgs` (gzipped Lottie JSON) as a looping animation, an animated GIF /
/// WebP / PNG through `FrameAnimatedImage` (it plays when `animated`), anything else as one picture (`StickerStill`), which
/// shows a broken-image glyph for bytes that are no image.
struct StickerBytesView: View {
    /// False in a chat kept open behind another one and while the message list scrolls: nothing plays there.
    @KeptAwake private var animationsRun
    /// The animation has run here. Until it has, a paused one shows a frame from its middle: many start from nothing,
    /// and a sticker scrolled into view would be a blank square until the list stops.
    @State private var hasPlayed = false
    let data: Data
    var animated = true

    /// Where a Lottie sticker that does not play is held.
    static let stillProgress: CGFloat = 0.4

    var body: some View {
        if StickerDecoder.isTgs(data) {
            if let animation = StickerDecoder.lottie(data) {
                if animated {
                    LottieView(animation: animation)
                        .playbackMode(animationsRun ? .playing(.toProgress(1, loopMode: .loop))
                                      : .paused(at: hasPlayed ? .currentFrame : .progress(StickerBytesView.stillProgress)))
                        .resizable()
                        .onChange(of: animationsRun, initial: true) { _, runs in if runs { hasPlayed = true } }
                } else {
                    LottieView(animation: animation).playbackMode(.paused(at: .progress(StickerBytesView.stillProgress))).resizable()
                }
            } else {
                StickerBrokenGlyph()
            }
        } else if animated, StickerDecoder.isAnimated(data) {
            // `NSImage` sees the frames of a GIF only: an animated WebP showed its first frame for ever.
            FrameAnimatedImage(data: data, animated: animationsRun)
        } else {
            // One that never plays here (a set's button, a suggestion) is its first frame.
            StickerStill(data: data)
        }
    }
}

struct StickerBrokenGlyph: View {
    @Environment(\.appTheme) private var theme
    var body: some View { Image(systemName: "photo.badge.exclamationmark").foregroundStyle(theme.colors.tx3) }
}

enum StickerDecoder {
    static func isTgs(_ data: Data) -> Bool { data.count > 2 && data[data.startIndex] == 0x1F && data[data.startIndex + 1] == 0x8B }

    /// The animation of a `.tgs` sticker; nil when its bytes are not one. Parsed once: the JSON of an animated sticker
    /// parsed again on every redraw of its row.
    static func lottie(_ data: Data) -> LottieAnimation? {
        let key = data as NSData
        if let hit = lottieCache.object(forKey: key) { return hit.animation }
        guard let json = gunzip(data), let a = try? LottieAnimation.from(data: json) else { return nil }
        lottieCache.setObject(LottieBox(a), forKey: key, cost: data.count)
        return a
    }

    /// Keyed by a short stand-in for the bytes (`identity`), and bounded. Keyed by the bytes themselves and without a
    /// limit, it kept every picture and sticker ever shown in memory, whatever the attachment loader's own limit.
    private static let animatedCache: NSCache<NSString, NSNumber> = { let c = NSCache<NSString, NSNumber>(); c.countLimit = 2000; return c }()
    private final class LottieBox { let animation: LottieAnimation; init(_ a: LottieAnimation) { animation = a } }
    nonisolated(unsafe) private static let lottieCache: NSCache<NSData, LottieBox> = { let c = NSCache<NSData, LottieBox>(); c.totalCostLimit = 32 << 20; return c }()

    /// Whether the image holds more than one frame (an animated GIF, WebP or PNG), as ImageIO reads it.
    static func isAnimated(_ data: Data) -> Bool {
        let key = identity(data)
        if let hit = animatedCache.object(forKey: key) { return hit.boolValue }
        let frames = CGImageSourceCreateWithData(data as CFData, nil).map(CGImageSourceGetCount) ?? 0
        animatedCache.setObject(NSNumber(value: frames > 1), forKey: key)
        return frames > 1
    }

    /// The bytes' length and a hash of both their ends: enough to tell one image file from another, and a few bytes.
    static func identity(_ data: Data) -> NSString {
        var h = Hasher()
        h.combine(data.count)
        data.prefix(4096).withUnsafeBytes { h.combine(bytes: $0) }
        data.suffix(4096).withUnsafeBytes { h.combine(bytes: $0) }
        return "\(data.count)|\(h.finalize())" as NSString
    }

    /// Inflates a gzip stream: skips the header, inflates the raw deflate body (Apple's `COMPRESSION_ZLIB` takes no zlib header).
    static func gunzip(_ data: Data) -> Data? {
        let b = [UInt8](data)
        guard b.count > 18, b[0] == 0x1F, b[1] == 0x8B, b[2] == 8 else { return nil }
        let flags = b[3]
        var i = 10
        if flags & 4 != 0 { guard i + 2 <= b.count else { return nil }; i += 2 + Int(b[i]) + Int(b[i + 1]) << 8 }
        if flags & 8 != 0 { while i < b.count, b[i] != 0 { i += 1 }; i += 1 }
        if flags & 16 != 0 { while i < b.count, b[i] != 0 { i += 1 }; i += 1 }
        if flags & 2 != 0 { i += 2 }
        guard i < b.count - 8 else { return nil }
        let body = Data(b[i..<(b.count - 8)])
        return try? (body as NSData).decompressed(using: .zlib) as Data
    }
}
