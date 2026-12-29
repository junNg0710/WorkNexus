/// Not in the Flutter app (Flutter's image cache does this for it).
import CoreUI
import ImageIO
import SwiftUI

/// One picture from its bytes (a sticker that does not move, the first frame of one that does): decoded off the main
/// thread at the size stickers are drawn at most, kept (`StickerPictures`) and drawn by SwiftUI itself. An image view of
/// AppKit's behind every tile made a set slow to show, and each kept its picture decoded at full size for good.
struct StickerStill: View {
    let data: Data
    /// What this view shows, held here so that it stays when the cache lets it go.
    @State private var loaded: Loaded?

    private struct Loaded {
        let data: Data
        /// nil: the bytes are no picture.
        let picture: CGImage?
    }

    init(data: Data) {
        self.data = data
        _loaded = State(initialValue: StickerPictures.cached(data).map { Loaded(data: data, picture: $0) })
    }

    var body: some View {
        let mine = loaded.flatMap { $0.data == data ? $0 : nil }
        Group {
            if let picture = mine?.picture ?? StickerPictures.cached(data) {
                Image(decorative: picture, scale: 1).resizable().interpolation(.high).aspectRatio(contentMode: .fit)
            } else if mine != nil {
                StickerBrokenGlyph()
            } else {
                Color.clear
            }
        }
        .task(id: data) {
            if let loaded, loaded.data == data { return }
            loaded = Loaded(data: data, picture: await StickerPictures.picture(data))
        }
    }
}

/// Sticker pictures decoded for drawing, up to a limit of memory: the ones looked at lately show at once, the rest are
/// decoded again when they are next shown.
enum StickerPictures {
    /// The side of a sticker's square in a chat, whatever size it was sent at: the size the sets are sent at, and the
    /// Flutter app's `AppSizes.chatSticker`.
    static let chatSide: CGFloat = 128
    /// No sticker is drawn larger, on a screen of two pixels a point.
    static let maxPixel = Int(chatSide) * 2
    static let memoryLimit = 48 << 20
    nonisolated(unsafe) private static let cache: NSCache<NSData, CGImage> = {
        let c = NSCache<NSData, CGImage>(); c.totalCostLimit = memoryLimit; return c
    }()

    static func cached(_ data: Data) -> CGImage? { cache.object(forKey: data as NSData) }

    /// The picture of `data`, decoded off the main thread unless it is kept; nil for bytes that are no picture.
    static func picture(_ data: Data) async -> CGImage? {
        if let hit = cached(data) { return hit }
        guard let picture = await Task.detached(priority: .userInitiated, operation: { decode(data) }).value else { return nil }
        cache.setObject(picture, forKey: data as NSData, cost: picture.bytesPerRow * picture.height)
        return picture
    }

    /// The first frame of `data`, no larger than `maxPixel` a side, as plain pixels.
    static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: maxPixel]
        // A file ImageIO makes no thumbnail of may still decode whole.
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) ?? StickerFrames.decoded(source, 0)
    }
}
