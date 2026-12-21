import Foundation

/// The sticker sets in the order the user dragged them into: those placed, in that order, then sets added since, as
/// they come. Not in the Flutter app.
public struct OrderStickerPacks: Sendable {
    public init() {}

    /// `packs` as they come, ordered by `saved` (sets in it that are gone are dropped).
    public func callAsFunction(_ packs: [String], saved: [String]) -> [String] {
        let present = Set(packs)
        var seen = Set<String>()
        let placed = saved.filter { present.contains($0) && seen.insert($0).inserted }
        return placed + packs.filter { !seen.contains($0) }
    }

    /// `order` with `pack` moved to `index` (clamped to the ends).
    public func moving(_ pack: String, to index: Int, in order: [String]) -> [String] {
        guard let from = order.firstIndex(of: pack) else { return order }
        var out = order
        out.remove(at: from)
        out.insert(pack, at: min(max(0, index), out.count))
        return out
    }
}
