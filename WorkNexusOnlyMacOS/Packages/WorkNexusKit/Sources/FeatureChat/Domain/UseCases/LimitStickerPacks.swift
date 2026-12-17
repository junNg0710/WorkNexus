import Foundation

/// Sticker sets that ship with the app but are for the members of one group only: the WorkNexus work stickers are the
/// mobile and tester team's own, so an account that is in none of that team's group chats is not shown the set - in the
/// picker, in the suggestions while typing and among the stickers sent lately. The other sets are everybody's.
/// The group is known by its name (`VN Mobile+Tester`), which is all the chat list tells. Not in the Flutter app.
public struct LimitStickerPacks: Sendable {
    /// A bundled set (its folder) → what the name of its group holds, folded (`folded`).
    public static let limited: [String: String] = ["WorkNexus": "mobile+tester"]

    public init() {}

    /// `stickers` without the limited sets whose group is not among `groupNames` (the group chats the account is in).
    /// Imported sets and the user's own stickers are never limited.
    public func callAsFunction(_ stickers: [ChatSticker], groupNames: [String]) -> [ChatSticker] {
        let hidden = hiddenPacks(groupNames: groupNames)
        return hidden.isEmpty ? stickers : stickers.filter { $0.custom || !hidden.contains($0.pack) }
    }

    public func hiddenPacks(groupNames: [String]) -> Set<String> {
        let names = groupNames.map(Self.folded)
        return Set(Self.limited.filter { _, group in !names.contains { $0.contains(group) } }.keys)
    }

    /// Lower case, no spaces, a full-width plus as a plain one: `VN Mobile + Tester` → `vnmobile+tester`.
    static func folded(_ name: String) -> String {
        name.folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .filter { !$0.isWhitespace }
    }
}
