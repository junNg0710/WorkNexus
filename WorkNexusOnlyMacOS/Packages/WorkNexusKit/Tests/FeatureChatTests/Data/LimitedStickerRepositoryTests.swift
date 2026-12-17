import CoreDomain
import CorePersistence
import XCTest
@testable import FeatureChat

private struct AllStickers: StickerRepository {
    var list: [ChatSticker] = []
    var failure: Failure?
    func stickers() async -> Outcome<[ChatSticker]> { failure.map { .failure($0) } ?? .success(list) }
    func bytes(_ sticker: ChatSticker) async -> Outcome<Data> { .success(Data(sticker.name.utf8)) }
    func add(bytes: Data, name: String) async -> Outcome<ChatSticker> { .failure(.unexpected("-")) }
    func remove(_ sticker: ChatSticker) async -> Outcome<Void> { .success(()) }
    func addPack(_ pack: String, title: String, stickers: [StickerFile]) async -> Outcome<Void> { .success(()) }
    func removePack(_ pack: String) async -> Outcome<Void> { .success(()) }
    func lastPack() async -> Outcome<String?> { .success("WorkNexus") }
    func rememberPack(_ pack: String) async -> Outcome<Void> { .success(()) }
    func recentStickers() async -> Outcome<[String]> { .success(["WorkNexus/cam_on.png"]) }
}

private struct Groups: ChatGroupDirectory {
    var names: [String]?
    func groupNames() async -> Outcome<[String]> { names.map { .success($0) } ?? .failure(.storage("no database")) }
}

/// The WorkNexus work stickers are the mobile and tester team's: an account outside that team's group is not offered them.
final class LimitedStickerRepositoryTests: XCTestCase {
    private let all = [
        ChatSticker(id: "p1", pack: "Pepe", name: "001.webp", location: "p1", emoji: "😂"),
        ChatSticker(id: "w1", pack: "WorkNexus", name: "cam_on.png", location: "w1", emoji: "🙏", keywords: ["cam on"]),
        ChatSticker(id: "w2", pack: "WorkNexus", name: "da_fix.png", location: "w2", emoji: "✅"),
        ChatSticker(id: "t1", pack: "tg:cats", packTitle: "Cats", name: "001.webp", location: "t1", custom: true),
        // The user's own set happens to carry the name: theirs, never limited.
        ChatSticker(id: "m1", pack: "WorkNexus", name: "mine.png", location: "m1", custom: true),
    ]

    func testTheSetIsForTheGroupsMembersTheOthersAreEverybodys() {
        let limit = LimitStickerPacks()
        for names in [["VN Mobile+Tester"], ["General", "vn mobile + tester"], ["MOBILE＋TESTER 2026"]] {
            XCTAssertEqual(limit(all, groupNames: names).map(\.id), ["p1", "w1", "w2", "t1", "m1"], "\(names)")
            XCTAssertTrue(limit.hiddenPacks(groupNames: names).isEmpty)
        }
        for names in [[], ["VN Mobile Team"], ["Tester"], ["Mobile", "Tester"]] {
            XCTAssertEqual(limit(all, groupNames: names).map(\.id), ["p1", "t1", "m1"], "\(names)")
            XCTAssertEqual(limit.hiddenPacks(groupNames: names), ["WorkNexus"])
        }
    }

    private func ids(_ repo: StickerRepository) async throws -> [String] { try await repo.stickers().get().map(\.id) }

    func testAnAccountOutsideTheGroupIsNotOfferedTheSet() async throws {
        let outside = LimitedStickerRepository(AllStickers(list: all), groups: Groups(names: ["VN Mobile Team", "General"]))
        let offered = try await outside.stickers().get()
        XCTAssertEqual(offered.map(\.id), ["p1", "t1", "m1"])
        // A sticker of the set a colleague sent is still known for one, and still drawn.
        let names = try await outside.knownNames().get()
        XCTAssertEqual(names, ["001.webp", "cam_on.png", "da_fix.png", "mine.png"])
        let drawn = try await outside.bytes(all[1]).get()
        XCTAssertEqual(drawn, Data("cam_on.png".utf8))
        // What was sent lately is kept as it is: the picker shows the ones it is still offered.
        let recent = try await outside.recentStickers().get()
        XCTAssertEqual(recent, ["WorkNexus/cam_on.png"])
        XCTAssertEqual(RecentStickers().resolve([all[1].recentKey, all[0].recentKey], in: offered).map(\.id), ["p1"])

        let member = LimitedStickerRepository(AllStickers(list: all), groups: Groups(names: ["General", "VN Mobile+Tester"]))
        let whole = try await ids(member)
        XCTAssertEqual(whole, ["p1", "w1", "w2", "t1", "m1"])
    }

    func testWhenTheGroupsCannotBeReadTheSetStaysHiddenAndAFailureIsPassedOn() async throws {
        let unknown = try await ids(LimitedStickerRepository(AllStickers(list: all), groups: Groups(names: nil)))
        XCTAssertEqual(unknown, ["p1", "t1", "m1"])
        let broken = LimitedStickerRepository(AllStickers(failure: .storage("disk")), groups: Groups(names: ["VN Mobile+Tester"]))
        guard case .failure = await broken.stickers() else { return XCTFail("expected the failure") }
    }

    /// The groups are those stored for the chat accounts of this Mac; a direct chat of that name is no group.
    func testTheGroupsAreTheStoredGroupChats() async throws {
        let db = try AppDatabase.inMemory(registrars: [ChatMigrations.registrar])
        let local = ChatLocalDatasource(db: db)
        func chat(_ gid: String, _ type: String, _ name: String, account: String = "acc") -> ColumnValues {
            var v = ColumnValues()
            v.set("accountId", account); v.set("gid", gid); v.set("type", type); v.set("name", name)
            return v
        }
        let directory = LocalChatGroupDirectory(local: local)
        let none = try await directory.groupNames().get()
        XCTAssertEqual(none, [])
        try await local.upsertConversations([chat("g1", "group", "VN Mobile Team"), chat("d1", "one2one", "Mobile+Tester")])
        let repo = LimitedStickerRepository(AllStickers(list: all), groups: directory)
        let before = try await ids(repo)
        XCTAssertEqual(before, ["p1", "t1", "m1"])
        // Joining the group shows the set the next time the stickers are asked for.
        try await local.upsertConversations([chat("g2", "group", "VN Mobile+Tester", account: "other")])
        let groups = try await directory.groupNames().get()
        XCTAssertEqual(Set(groups), ["VN Mobile Team", "VN Mobile+Tester"])
        let after = try await ids(repo)
        XCTAssertEqual(after, ["p1", "w1", "w2", "t1", "m1"])
    }
}
