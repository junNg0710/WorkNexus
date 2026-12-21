/// Ported from: lib/features/chat/presentation/providers/sticker_providers.dart (`chatStickersProvider`, `StickerController`)
import CoreDomain
import Foundation
import Observation

/// The user's stickers (bundled + imported + their own), loaded through the `StickerRepository`.
@MainActor @Observable
final class StickerStore {
    enum Phase { case loading, ready([ChatSticker]), failed(String) }
    private(set) var phase = Phase.loading
    private(set) var lastPack: String?
    /// The stickers sent lately (`ChatSticker.recentKey`), newest first.
    private(set) var recentKeys: [String] = []
    /// The sticker sets in the order the user dragged them into.
    private(set) var packOrder: [String] = []
    private let repository: StickerRepository
    @ObservationIgnored private var saving: Task<Void, Never>?
    @ObservationIgnored private var savingOrder: Task<Void, Never>?
    @ObservationIgnored private var remembering: Task<Void, Never>?
    /// The "set" the bar shows the recently sent stickers under (no real set has this id).
    static let recentPack = "#recent"

    init(_ repository: StickerRepository) { self.repository = repository }

    private static var kept: [ObjectIdentifier: StickerStore] = [:]

    /// The store of `repository`, kept between openings of the picker, so that a picker opened again shows its sets at
    /// once and `reload` only brings what changed. A new store each time meant a spinner first, then the whole panel
    /// built a second time.
    static func kept(for repository: StickerRepository) -> StickerStore {
        // Only an object can be told from another; the app's repositories are.
        guard type(of: repository) is AnyClass else { return StickerStore(repository) }
        let id = ObjectIdentifier(repository as AnyObject)
        if let store = kept[id] { return store }
        let store = StickerStore(repository)
        kept[id] = store
        return store
    }

    /// Reads everything again. What did not change is left as it is: nothing observing it is drawn again.
    func reload() async {
        // What is still being written is the newer.
        await remembering?.value; await saving?.value; await savingOrder?.value
        switch await repository.stickers() {
        case .success(let all): if case .ready(let shown) = phase, shown == all {} else { phase = .ready(all) }
        case .failure(let f): phase = .failed(f.message)
        }
        let last = (await repository.lastPack()).value ?? nil
        if last != lastPack { lastPack = last }
        let recent = (await repository.recentStickers()).value ?? []
        if recent != recentKeys { recentKeys = recent }
        let order = (await repository.packOrder()).value ?? []
        if order != packOrder { packOrder = order }
    }

    /// The sets were dragged into `order`: it shows at once and is kept.
    func reorder(_ order: [String]) {
        guard order != packOrder else { return }
        packOrder = order
        let earlier = savingOrder
        savingOrder = Task { [repository] in
            await earlier?.value
            _ = await repository.rememberPackOrder(order)
        }
    }

    /// A sticker was sent: it leads the recent ones from now on.
    func noteSent(_ sticker: ChatSticker) {
        let next = RecentStickers().adding(sticker, to: recentKeys)
        guard next != recentKeys else { return }
        recentKeys = next
        // One write after the other: two stickers sent in a row must not leave the older list on disk.
        let earlier = saving
        saving = Task { [repository] in
            await earlier?.value
            _ = await repository.rememberRecentStickers(next)
        }
    }

    /// The recently sent stickers that still exist, newest first.
    func recents(in all: [ChatSticker]) -> [ChatSticker] { RecentStickers().resolve(recentKeys, in: all) }

    func remember(_ pack: String) {
        guard lastPack != pack else { return }
        lastPack = pack
        let earlier = remembering
        remembering = Task { [repository] in
            await earlier?.value
            _ = await repository.rememberPack(pack)
        }
    }

    func removePack(_ pack: String) async -> Outcome<Void> { await changed(await repository.removePack(pack)) }
    func remove(_ sticker: ChatSticker) async -> Outcome<Void> { await changed(await repository.remove(sticker)) }

    func add(bytes: Data, name: String) async -> Outcome<Void> {
        switch await repository.add(bytes: bytes, name: name) {
        case .success: await reload(); return .success(())
        case .failure(let f): return .failure(f)
        }
    }

    private func changed(_ r: Outcome<Void>) async -> Outcome<Void> {
        if case .success = r { await reload() }
        return r
    }
}
