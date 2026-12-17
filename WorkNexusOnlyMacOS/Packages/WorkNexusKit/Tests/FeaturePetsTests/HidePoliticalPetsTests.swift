import CoreDomain
import Foundation
import XCTest
@testable import FeaturePets

/// A catalogue that answers each page asked for from memory.
private final class PagedCatalog: PetCatalogRepository, @unchecked Sendable {
    var pages: [Int: PetCatalogPage] = [:]
    private(set) var asked: [Int] = []
    func browse(_ query: PetQuery) async -> Outcome<PetCatalogPage> {
        asked.append(query.page)
        return pages[query.page].map { .success($0) } ?? .failure(.network("no page \(query.page)"))
    }
}

/// The pets on this Mac, from memory.
private struct InstalledLibrary: PetLibraryRepository {
    var pets: [InstalledPet] = []
    var failure: Failure?
    func list() async -> Outcome<[InstalledPet]> { failure.map { .failure($0) } ?? .success(pets) }
    func install(_ pet: CatalogPet) async -> Outcome<InstalledPet> { .failure(.unexpected("no")) }
    func remove(id: String) async -> Outcome<Void> { .success(()) }
}

private struct NoCatalog: PetCatalogRepository {
    func browse(_ q: PetQuery) async -> Outcome<PetCatalogPage> { .failure(.unexpected("no")) }
}

/// Pets that depict a politician are not offered. The cases are pets the catalogue really lists (2026-12).
final class HidePoliticalPetsTests: XCTestCase {
    private let hide = HidePoliticalPets()

    private func pet(_ id: String, _ name: String, _ description: String = "", tags: [String] = [], owner: String = "someone") -> CatalogPet {
        CatalogPet(id: id, displayName: name, description: description, kind: nil, tags: tags, ownerHandle: owner, likeCount: 0,
                   downloadCount: 0, spriteVersion: 1, spritesheetURL: URL(string: "https://codex-pets.net/\(id).webp")!,
                   posterURL: nil, previewURL: nil)
    }

    func testAPoliticianIsHiddenByNameInAnyOfItsWords() {
        let hidden = [
            pet("xi-jinping", "Xi Jinping", "A tiny Codex pet caricature inspired by Xi Jinping", tags: ["celeb"], owner: "anthony"),
            pet("deng-xiaoping", "Deng Xiaoping", "A caricature in a dark Zhongshan suit"),
            pet("maozedong618", "毛泽东", "A compact desktop pet based on the provided historical portrait", owner: "wade618"),
            // Named after someone else: only the id and the creator's handle say who it is.
            pet("maozedong", "Kaname Rana", "Kaname Rana is a whimsical creature", owner: "maozedong"),
            pet("kaname", "Kaname Rana", "A whimsical creature", owner: "maozedong"),
            pet("runzhi", "润之", "一只以毛泽东主席经典形象为灵感、穿灰色中山装的温和 Q 版人形宠物。"),
            pet("trump-groove", "Trump Groove", "A high-energy chibi caricature"),
            pet("the-don", "The Don", "A playful miniature caricature of President Donald Trump for Codex."),
            pet("confused-biden", "Confused Biden", "A small pixel-art caricature pet"),
            pet("putin", "Putin", "A pixel-art Vladimir Putin riding a bay horse."),
            pet("laichingte", "Liar Cheater", "A robot"),
            pet("uncle", "Bác", "Chủ tịch Hồ Chí Minh"),
        ]
        for p in hidden { XCTAssertTrue(hide.hides(p), p.id) }
    }

    func testAPetThatNamesNobodyIsHiddenByWhatItSaysItIs() {
        let hidden = [
            pet("leader-avatar", "大人物", "A mature, dignified East Asian leader-inspired 3D toy avatar in a navy suit", owner: "jj"),
            pet("lula", "Lula", "A tiny chibi pixel-pet inspired by Brazilian president Lula, holding a flag"),
            pet("javi", "Javi", "A tiny pixel-art-adjacent political firebrand pet"),
            pet("boss", "Boss", "某国总统的 Q 版形象"),
            pet("bac-ho", "Bac Ho", "A tiny chibi elder statesman pet with wispy white hair and a long pointed beard"),
            pet("vlad", "Vlad", "An original satirical statesman cosplayer with a reserved expression and formal navy suit."),
            pet("the-real-tronald-dump", "The Real Tronald Dump", "Tronald Dump is a fictional comedy caricature"),
            pet("kimlet-move-wave", "Kimlet Move Wave", "A Kimlet variant with ordinary idle waving"),
            pet("jaemyunglee", "Jamchilla", "Jamchilla is the kind of guy who loves tearing things apart"),
            pet("king-charles", "King Charles", "A tiny royal Codex pet caricature inspired by King Charles III"),
            // Made from a portrait, with words that name nobody: known by its id alone.
            pet("mini-mahi", "Mini Mahi", "A tiny friendly Codex human companion based directly on the attached portrait"),
            pet("pm", "PM", "The Prime Minister, with a red box"),
        ]
        for p in hidden { XCTAssertTrue(hide.hides(p), p.id) }
    }

    func testOtherPetsStay() {
        let kept = [
            pet("jin-mao", "金毛", "A sleepy golden puppy companion"),
            pet("mao-lujiang", "毛炉匠", "A cute original red fuzzy goat blacksmith"),
            pet("maomao-kusuriya", "Maomao", "A clever chibi apothecary pet"),
            pet("xiaoba", "小八", "Chiikawa-style pet"),
            pet("xi-lian", "Xi Lian", "An ice maiden"),
            pet("lula", "Lula", "A grey tabby called Lula"),
            pet("trumpet-cat", "Trumpet", "A cat that plays the trumpet"),
            pet("monika", "Monika", "A confident, warm chibi literature-club president with emerald eyes"),
            // "president" in a creator's handle says nothing about the pet.
            pet("pope-amodei", "Pope Amodei", "A tiny sarcastic desktop pontiff", owner: "presidentlin"),
            pet("kim", "Kim", "A red panda"),
            pet("dante", "Dante", "A sweet, timid tricolor Cavalier King Charles Spaniel companion"),
            pet("napoleon", "Napoleon", "A tiny pixel-art Napoleon Dynamite digital pet wearing the Vote for Pedro shirt."),
            pet("penguin-chick", "Emperor Penguin Chick", "A Codex pet version of Emperor Penguin Chick."),
            pet("abe", "Abe", "A capybara"),
            pet("steve", "Steve", "A tiny blocky miner companion"),
            pet("mini-sama", "Mini Sama", "A funny pixel-sprite Sama-inspired pet"),
        ]
        for p in kept { XCTAssertFalse(hide.hides(p), p.id) }
        XCTAssertEqual(hide(kept + [pet("putin", "Putin")]).map(\.id), kept.map(\.id))
    }

    func testWordsAreFoldedAndSetApart() {
        XCTAssertEqual(HidePoliticalPets.words("Xi-Jinping_618 Hồ Chí Minh, Đ"), "xi jinping 618 ho chi minh d")
        XCTAssertEqual(HidePoliticalPets.words("  "), "")
    }

    func testTheCatalogueLeavesThemOutAndSkipsAPageLeftEmpty() async throws {
        let catalog = PagedCatalog()
        catalog.pages[1] = PetCatalogPage(pets: [pet("cat", "Cat"), pet("trump", "Trump")], page: 1, totalPages: 4, total: 8)
        catalog.pages[2] = PetCatalogPage(pets: [pet("putin", "Putin"), pet("xi-jinping", "Xi Jinping")], page: 2, totalPages: 4, total: 8)
        catalog.pages[3] = PetCatalogPage(pets: [pet("dog", "Dog")], page: 3, totalPages: 4, total: 8)
        let browse = BrowsePets(catalog)

        let first = try unwrap(await browse(PetQuery()))
        XCTAssertEqual(first.pets.map(\.id), ["cat"])
        XCTAssertEqual(first.page, 1)
        // Page 2 holds nothing to show: page 3 is handed over in its place.
        let second = try unwrap(await browse(PetQuery(page: 2)))
        XCTAssertEqual(second.pets.map(\.id), ["dog"])
        XCTAssertEqual(second.page, 3)
        XCTAssertEqual(catalog.asked, [1, 2, 3])
    }

    func testASearchForOneOfThemFindsNothingAndAFailureIsPassedOn() async throws {
        let catalog = PagedCatalog()
        catalog.pages[1] = PetCatalogPage(pets: [pet("trump", "Trump"), pet("the-don", "The Don", "President Donald Trump")], page: 1, totalPages: 1, total: 2)
        let page = try unwrap(await BrowsePets(catalog)(PetQuery(text: "trump")))
        XCTAssertTrue(page.pets.isEmpty)
        XCTAssertFalse(page.hasMore)
        XCTAssertEqual(catalog.asked, [1])

        // Empty pages are not followed for ever, and a failure on the way is the answer.
        let endless = PagedCatalog()
        for n in 1...9 { endless.pages[n] = PetCatalogPage(pets: [pet("putin", "Putin")], page: n, totalPages: 9, total: 9) }
        let empty = try unwrap(await BrowsePets(endless)(PetQuery()))
        XCTAssertTrue(empty.pets.isEmpty)
        XCTAssertEqual(endless.asked, [1, 2, 3, 4])
        let broken = PagedCatalog()
        broken.pages[1] = PetCatalogPage(pets: [pet("putin", "Putin")], page: 1, totalPages: 2, total: 2)
        guard case .failure = await BrowsePets(broken)(PetQuery()) else { return XCTFail("expected the failure of page 2") }
    }

    private func installed(_ id: String, _ name: String, _ description: String = "", owner: String? = "someone") -> InstalledPet {
        InstalledPet(id: id, displayName: name, description: description, ownerHandle: owner, source: "codex-pets.net", spriteVersion: 1,
                     spritesheetURL: URL(fileURLWithPath: "/tmp/\(id)/spritesheet.webp"), posterURL: nil)
    }

    func testAnInstalledOneIsNotListed() async throws {
        let library = InstalledLibrary(pets: [
            installed("messi", "messi", "A tiny striker"),
            installed("trump", "Trump", "A small smooth-edged digital pet caricature inspired by Donald Trump."),
            installed("kimlet-hover-clap", "Kimlet Hover Clap", "A chibi digital pet inspired by Kim Jong Un"),
            installed("kaname", "Kaname Rana", "A whimsical creature", owner: "maozedong"),
            installed("dario", "Dario", "A tiny researcher", owner: nil),
        ])
        let listed = try unwrap(await ListInstalledPets(library)())
        XCTAssertEqual(listed.map(\.id), ["messi", "dario"])

        guard case .failure = await ListInstalledPets(InstalledLibrary(failure: .unexpected("disk")))() else { return XCTFail("expected the failure") }
    }

    /// The pet in use was one of them: it has no sheet, so the TBChat character stands in, and the gallery marks that one.
    @MainActor
    func testAnInstalledOneInUseGivesWayToTheBuiltInPet() async {
        let library = InstalledLibrary(pets: [installed("messi", "messi"), installed("trump", "Trump")])
        let model = PetLibraryModel(services: PetsFeature.Services(catalog: NoCatalog(), library: library))
        await model.refresh()
        XCTAssertEqual(model.installed.map(\.id), ["messi"])
        XCTAssertFalse(model.isInstalled("trump"))
        XCTAssertNil(model.sheet(for: "trump"))
        XCTAssertNil(model.shownId("trump"))
        XCTAssertEqual(model.shownId("messi"), "messi")
        XCTAssertNil(model.shownId(nil))
    }
}
