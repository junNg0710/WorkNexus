import CoreDomain
import Foundation

/// The group chats stored on this Mac that their account is still in, of every chat account (`ChatGroupDirectory`).
struct LocalChatGroupDirectory: ChatGroupDirectory {
    let local: ChatLocalDatasource

    func groupIds() async -> Outcome<[String]> {
        do { return .success(try await local.joinedGroupChatIds()) }
        catch { return .failure(.storage("Could not read the group chats: \(error.localizedDescription)")) }
    }
}

/// The stickers the account is offered: `inner`'s, without the sets that are for the members of a group it is not in
/// (`LimitStickerPacks`). Asked each time, so a set shows once the account joins its group and goes when it leaves. When the groups cannot be
/// read, the limited sets stay hidden. Everything else is `inner`'s own. Not in the Flutter app.
final class LimitedStickerRepository: StickerRepository, @unchecked Sendable {
    private let inner: StickerRepository
    private let groups: ChatGroupDirectory
    private let limit = LimitStickerPacks()

    init(_ inner: StickerRepository, groups: ChatGroupDirectory) { self.inner = inner; self.groups = groups }

    func stickers() async -> Outcome<[ChatSticker]> {
        switch await inner.stickers() {
        case .failure(let failure): return .failure(failure)
        case .success(let all): return .success(limit(all, groupIds: (await groups.groupIds()).value ?? []))
        }
    }

    /// Every sticker's name, hidden sets too: one a colleague sent is still a sticker, not a photo.
    func knownNames() async -> Outcome<Set<String>> { await inner.knownNames() }

    func bytes(_ sticker: ChatSticker) async -> Outcome<Data> { await inner.bytes(sticker) }
    func add(bytes: Data, name: String) async -> Outcome<ChatSticker> { await inner.add(bytes: bytes, name: name) }
    func remove(_ sticker: ChatSticker) async -> Outcome<Void> { await inner.remove(sticker) }
    func addPack(_ pack: String, title: String, stickers: [StickerFile]) async -> Outcome<Void> { await inner.addPack(pack, title: title, stickers: stickers) }
    func removePack(_ pack: String) async -> Outcome<Void> { await inner.removePack(pack) }
    func lastPack() async -> Outcome<String?> { await inner.lastPack() }
    func rememberPack(_ pack: String) async -> Outcome<Void> { await inner.rememberPack(pack) }
    func recentStickers() async -> Outcome<[String]> { await inner.recentStickers() }
    func rememberRecentStickers(_ keys: [String]) async -> Outcome<Void> { await inner.rememberRecentStickers(keys) }
    func packOrder() async -> Outcome<[String]> { await inner.packOrder() }
    func rememberPackOrder(_ packs: [String]) async -> Outcome<Void> { await inner.rememberPackOrder(packs) }
}
