import XCTest
@testable import FeatureChat

/// The sticker sets stay in the order they were dragged into.
@MainActor
final class StickerPackOrderTests: XCTestCase {
    private var stickersRoot: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("App/Resources/Stickers")
    }

    func testSetsFollowTheOrderPlacedAndNewOnesComeAfter() {
        let order = OrderStickerPacks()
        XCTAssertEqual(order(["a", "b", "c"], saved: []), ["a", "b", "c"])
        // "x" was removed since; "d" was added since and has no place yet.
        XCTAssertEqual(order(["a", "b", "c", "d"], saved: ["c", "x", "a", "c"]), ["c", "a", "b", "d"])
    }

    func testASetMovesToWhereItIsDropped() {
        let order = OrderStickerPacks()
        XCTAssertEqual(order.moving("a", to: 2, in: ["a", "b", "c"]), ["b", "c", "a"])
        XCTAssertEqual(order.moving("c", to: 0, in: ["a", "b", "c"]), ["c", "a", "b"])
        XCTAssertEqual(order.moving("b", to: 9, in: ["a", "b", "c"]), ["a", "c", "b"])
        XCTAssertEqual(order.moving("b", to: -3, in: ["a", "b", "c"]), ["b", "a", "c"])
        XCTAssertEqual(order.moving("z", to: 0, in: ["a", "b"]), ["a", "b"])
    }

    func testTheOrderIsKeptAcrossRuns() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("order_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = StickerStore(LocalStickerRepository(bundleRoot: stickersRoot, directory: dir))
        await store.reload()
        XCTAssertEqual(store.packOrder, [])
        store.reorder(["Pepe", "HyperRabbit"])
        XCTAssertEqual(store.packOrder, ["Pepe", "HyperRabbit"], "shows at once")
        let again = StickerStore(LocalStickerRepository(bundleRoot: stickersRoot, directory: dir))
        for _ in 0..<100 {
            await again.reload()
            if !again.packOrder.isEmpty { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(again.packOrder, ["Pepe", "HyperRabbit"])
    }

    func testImportedSetsComeInTheOrderTheyWereAdded() async throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("added_\(UUID().uuidString)")
        defer { try? fm.removeItem(at: dir) }
        // "b" first, "a" a day later: the newer set comes last whatever its name.
        for (i, id) in ["b", "a"].enumerated() {
            let folder = dir.appendingPathComponent("packs/\(id)", isDirectory: true)
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(#"{"id": "\#(id)", "title": "\#(id)"}"#.utf8).write(to: folder.appendingPathComponent("pack.json"))
            try Data([0x89, 0x50, 0x4E, 0x47]).write(to: folder.appendingPathComponent("1.png"))
            try fm.setAttributes([.creationDate: Date(timeIntervalSince1970: 1_000_000 + Double(i) * 86_400)], ofItemAtPath: folder.path)
        }
        let read = await LocalStickerRepository(bundleRoot: nil, directory: dir).stickers()
        let all = try XCTUnwrap(read.value)
        XCTAssertEqual(all.map(\.pack), ["b", "a"])
    }
}
