import CoreDomain
import CoreGraphics
import Foundation
import ImageIO
import XCTest
@testable import FeaturePets

/// The library reads a pet's sheet when it is first shown and keeps only the last two: every pet tried on is not held
/// in memory for good.
@MainActor
final class PetLibraryModelTests: XCTestCase {
    private struct NoCatalog: PetCatalogRepository {
        func browse(_ q: PetQuery) async -> Outcome<PetCatalogPage> { .failure(.unexpected("no")) }
    }

    private struct Library: PetLibraryRepository {
        let pets: [InstalledPet]
        func list() async -> Outcome<[InstalledPet]> { .success(pets) }
        func install(_ pet: CatalogPet) async -> Outcome<InstalledPet> { .failure(.unexpected("no")) }
        func remove(id: String) async -> Outcome<Void> { .success(()) }
    }

    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("pets-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    /// An empty sheet of the right size, on disk.
    private func sheetFile(_ name: String) throws -> URL {
        let ctx = try XCTUnwrap(CGContext(data: nil, width: 1536, height: 1872, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let url = folder.appendingPathComponent("\(name).png")
        let out = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(out, try XCTUnwrap(ctx.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(out))
        return url
    }

    /// Asks for `id`'s sheet until it has been read.
    private func shown(_ id: String, in model: PetLibraryModel) async -> Bool {
        for _ in 0..<500 {
            if model.sheet(for: id) != nil { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return false
    }

    func testOnlyThePetShownAndTheOneBeforeItKeepTheirSheets() async throws {
        let pets = try ["a", "b", "c"].map {
            InstalledPet(id: $0, displayName: $0, description: "", ownerHandle: nil, source: nil, spriteVersion: 1,
                         spritesheetURL: try sheetFile($0), posterURL: nil)
        }
        let model = PetLibraryModel(services: PetsFeature.Services(catalog: NoCatalog(), library: Library(pets: pets)))
        await model.refresh()
        XCTAssertNil(model.sheet(for: nil), "the TBChat character has no sheet here")
        XCTAssertNil(model.sheet(for: "a"), "not read yet")
        for id in ["a", "b"] {
            let read = await shown(id, in: model)
            XCTAssertTrue(read, id)
        }
        XCTAssertNotNil(model.sheet(for: "a"), "the one before is still there to go back to")
        let read = await shown("c", in: model)
        XCTAssertTrue(read)
        // "a" was asked for last before "c": it stays, "b" goes.
        XCTAssertNotNil(model.sheet(for: "c"))
        XCTAssertNotNil(model.sheet(for: "a"))
        XCTAssertNil(model.sheet(for: "b"), "dropped: it is read again when it is next shown")
    }
}
