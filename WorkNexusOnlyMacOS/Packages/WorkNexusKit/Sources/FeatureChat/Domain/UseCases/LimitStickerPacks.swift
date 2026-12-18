import Foundation

/// Sticker sets that ship with the app but are for the members of one group only: the WorkNexus work stickers are the
/// mobile and tester team's own, so an account that is not in that team's group chat is not shown the set - in the
/// picker, in the suggestions while typing and among the stickers sent lately. The other sets are everybody's.
/// The group is known by its id, as a name can be copied or changed: the same group the panic switch is offered to
/// (`teamGroupGid` in lib/features/panic_switch/domain/panic_switch_constants.dart). Not in the Flutter app.
public struct LimitStickerPacks: Sendable {
    /// A bundled set (its folder) → the id of its group ("VN Mobile+Tester").
    public static let limited: [String: String] = ["WorkNexus": "54cc78e8-3f12-4023-a54e-fd833b4358b4"]

    public init() {}

    /// `stickers` without the limited sets whose group is not among `groupIds` (the group chats the account is in).
    /// Imported sets and the user's own stickers are never limited.
    public func callAsFunction(_ stickers: [ChatSticker], groupIds: [String]) -> [ChatSticker] {
        let hidden = hiddenPacks(groupIds: groupIds)
        return hidden.isEmpty ? stickers : stickers.filter { $0.custom || !hidden.contains($0.pack) }
    }

    public func hiddenPacks(groupIds: [String]) -> Set<String> {
        Set(Self.limited.filter { _, group in !groupIds.contains(group) }.keys)
    }
}
