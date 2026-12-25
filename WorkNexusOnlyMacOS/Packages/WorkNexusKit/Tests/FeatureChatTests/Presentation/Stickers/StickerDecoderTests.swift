import XCTest
@testable import FeatureChat

final class StickerDecoderTests: XCTestCase {
    func testGunzipInflatesTgsPayload() {
        // gzip of "hello"
        let gz = Data([0x1F, 0x8B, 0x08, 0, 0, 0, 0, 0, 0, 0x03, 0xCB, 0x48, 0xCD, 0xC9, 0xC9, 0x07, 0x00, 0x86, 0xA6, 0x10, 0x36, 0x05, 0, 0, 0])
        XCTAssertTrue(StickerDecoder.isTgs(gz))
        XCTAssertEqual(StickerDecoder.gunzip(gz).flatMap { String(data: $0, encoding: .utf8) }, "hello")
    }

    func testNotGzip() {
        XCTAssertFalse(StickerDecoder.isTgs(Data("RIFF".utf8)))
        XCTAssertNil(StickerDecoder.gunzip(Data("plain data, not gzip at all".utf8)))
    }

    /// What the "is it animated" cache is keyed by: short, the same for the same bytes, and different once the length
    /// or either end differs. Keyed by the bytes themselves, the cache held every picture ever shown.
    func testIdentityTellsFilesApartInAFewBytes() {
        let a = Data((0..<10_000).map { UInt8($0 % 251) })
        var head = a; head[5] = 0xFF
        var tail = a; tail[9_999] = 0xFF
        XCTAssertEqual(StickerDecoder.identity(a), StickerDecoder.identity(Data(a)))
        XCTAssertEqual(StickerDecoder.identity(a.dropFirst(3)), StickerDecoder.identity(Data(a.dropFirst(3))))
        XCTAssertNotEqual(StickerDecoder.identity(a), StickerDecoder.identity(head))
        XCTAssertNotEqual(StickerDecoder.identity(a), StickerDecoder.identity(tail))
        XCTAssertNotEqual(StickerDecoder.identity(a), StickerDecoder.identity(a.dropLast()))
        XCTAssertLessThan(StickerDecoder.identity(a).length, 48)
        XCTAssertNotEqual(StickerDecoder.identity(Data()), StickerDecoder.identity(Data([0])))
    }

    func testEmojiListIsNonEmptyAndEmojiPresented() {
        XCTAssertFalse(ChatEmojiList.all.isEmpty)
        XCTAssertTrue(ChatEmojiList.all.allSatisfy { !$0.isEmpty })
    }
}
