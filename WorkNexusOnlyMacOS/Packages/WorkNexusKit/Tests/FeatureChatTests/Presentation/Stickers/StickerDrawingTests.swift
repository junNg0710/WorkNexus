import AppKit
import CoreUI
import Observation
import SwiftUI
import XCTest
@testable import FeatureChat

/// How sticker pictures are decoded and kept: off the main thread, no larger than they are drawn, up to a limit of memory.
final class StickerDrawingTests: XCTestCase {
    private var rabbit: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("App/Resources/Stickers/HyperRabbit/001.webp")
    }

    private func png(_ width: Int, _ height: Int) -> Data {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                   isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        return rep.representation(using: .png, properties: [:])!
    }

    /// Collects what a player shows; answers false once it has `limit` frames.
    @MainActor private final class Shown {
        var frames: [CGImage] = []
    }

    func testThePlayerHandsOverDecodedFramesInTheScreensColoursAndGoesAround() async throws {
        let data = try Data(contentsOf: rabbit)
        let count = CGImageSourceGetCount(CGImageSourceCreateWithData(data as CFData, nil)!)
        XCTAssertGreaterThan(count, 2)
        let shown = await Shown()
        let space = CGColorSpace(name: CGColorSpace.displayP3)!
        await StickerFrames.play(data, space: space) { frame in
            shown.frames.append(frame)
            return shown.frames.count < count + 2
        }
        let frames = await shown.frames
        XCTAssertEqual(frames.count, count + 2, "it stops when told to, after going around once")
        XCTAssertTrue(frames.allSatisfy { $0.colorSpace == space }, "drawn for the screen: nothing left to convert when it is committed")
        XCTAssertTrue(frames.allSatisfy { $0.width == frames[0].width && $0.height == frames[0].height })
        func bytes(_ image: CGImage) -> Data? { image.dataProvider?.data as Data? }
        XCTAssertNotEqual(bytes(frames[0]), bytes(frames[1]), "one frame after the other")
        XCTAssertEqual(bytes(frames[0]), bytes(frames[count]), "around again from the first")
    }

    func testAPictureOfOneFrameIsNotPlayed() async {
        let shown = await Shown()
        await StickerFrames.play(png(8, 8)) { frame in shown.frames.append(frame); return true }
        await StickerFrames.play(Data("not an image".utf8)) { frame in shown.frames.append(frame); return true }
        let none = await shown.frames.isEmpty
        XCTAssertTrue(none)
    }

    func testAFrameSaysHowLongItShowsAndOneThatSaysNothingGetsTheUsualTime() throws {
        let source = CGImageSourceCreateWithData(try Data(contentsOf: rabbit) as CFData, nil)!
        let delay = StickerFrames.delay(source, 0)
        XCTAssertGreaterThanOrEqual(delay, StickerFrames.shortestDelay)
        XCTAssertLessThan(delay, 1)
        let still = CGImageSourceCreateWithData(png(4, 4) as CFData, nil)!
        XCTAssertEqual(StickerFrames.delay(still, 0), StickerFrames.defaultDelay)
    }

    func testAPictureIsDecodedNoLargerThanStickersAreDrawn() throws {
        let large = try XCTUnwrap(StickerPictures.decode(png(1000, 500)))
        XCTAssertEqual(large.width, StickerPictures.maxPixel)
        XCTAssertEqual(large.height, StickerPictures.maxPixel / 2, "its shape is kept")
        let small = try XCTUnwrap(StickerPictures.decode(png(40, 20)))
        XCTAssertEqual([small.width, small.height], [40, 20], "a small one is not blown up")
        XCTAssertNil(StickerPictures.decode(Data("not an image".utf8)))
        XCTAssertNotNil(StickerPictures.decode(try Data(contentsOf: rabbit)), "of an animated one, its first frame")
    }

    func testADecodedPictureIsKeptAndFoundAgain() async throws {
        let data = png(64, 48)
        XCTAssertNil(StickerPictures.cached(data))
        let decoded = await StickerPictures.picture(data)
        let first = try XCTUnwrap(decoded)
        XCTAssertTrue(StickerPictures.cached(data) === first)
        let again = await StickerPictures.picture(data)
        XCTAssertTrue(again === first, "not decoded a second time")
        let none = await StickerPictures.picture(Data("not an image".utf8))
        XCTAssertNil(none)
    }

    /// Whatever size it was sent at, small ones and large ones: the Flutter app's square (`AppSizes.chatSticker`).
    @MainActor func testAStickerTakesTheSameSquareInAChatAsInTheFlutterApp() {
        for (width, height) in [(128, 128), (128, 104), (256, 256), (64, 64)] {
            let image = ImageContent(fileId: 2, name: StickerFileName.of("001.webp"), size: 1, time: 1, width: width, height: height)
            let message = Make.message("s", content: .image(image), serverId: 5)
            let view = ChatImageBody(message: message, image: image, state: ChatThreadState(accountId: "a", chat: Make.chat("g")))
            XCTAssertEqual(NSHostingView(rootView: view).fittingSize, CGSize(width: 128, height: 128), "sent at \(width)×\(height)")
        }
    }
}

/// The picker's store is kept between openings, so the sets show at once when it is opened again.
@MainActor
final class KeptStickerStoreTests: XCTestCase {
    private var stickersRoot: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("App/Resources/Stickers")
    }
    private func repository() -> LocalStickerRepository {
        LocalStickerRepository(bundleRoot: stickersRoot, directory: FileManager.default.temporaryDirectory.appendingPathComponent("kept_\(UUID().uuidString)"))
    }

    func testOneStoreForARepositoryAndAnotherForAnother() {
        let a = repository(), b = repository()
        XCTAssertTrue(StickerStore.kept(for: a) === StickerStore.kept(for: a))
        XCTAssertFalse(StickerStore.kept(for: a) === StickerStore.kept(for: b))
    }

    func testOpenedAgainItShowsItsSetsAtOnceAndReadingAgainChangesNothing() async {
        let repo = repository()
        let store = StickerStore.kept(for: repo)
        await store.reload()
        guard case .ready(let all) = store.phase, !all.isEmpty else { return XCTFail("the bundled sets did not load") }
        store.remember("Pepe")

        let again = StickerStore.kept(for: repo)
        guard case .ready(let shown) = again.phase else { return XCTFail("opened again, it must not start from a spinner") }
        XCTAssertEqual(shown, all)
        let changed = Flag()
        withObservationTracking { _ = (again.phase, again.lastPack, again.recentKeys, again.packOrder) } onChange: { changed.raise() }
        await again.reload()
        XCTAssertFalse(changed.raised, "nothing changed on disk: nothing is drawn again")
        XCTAssertEqual(again.lastPack, "Pepe", "the set picked last is not lost to a read that ran before its write")
    }
}

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    var raised: Bool { lock.withLock { value } }
    func raise() { lock.withLock { value = true } }
}
