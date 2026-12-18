/// Ported from: lib/features/chat/domain/value_objects/sticker_file_name.dart
import Foundation

/// The file name a sticker is sent under. The chat server has no sticker message, so a sticker travels as an ordinary
/// image; its marked name is what tells it from a shared photo, on every client and whatever its size.
public enum StickerFileName {
    /// Put before a sticker's own file name when it is sent.
    public static let prefix = "wn-sticker_"

    /// `name` marked as a sticker's: once, however often it passes through (a received sticker kept and sent again).
    public static func of(_ name: String) -> String { isMarked(name) ? name : prefix + name }

    /// Whether `name` carries the sticker mark, in any letter case.
    public static func isMarked(_ name: String) -> Bool { name.prefix(prefix.count).lowercased() == prefix }

    /// `name` as shown to people: without the sticker mark.
    public static func shown(_ name: String) -> String { isMarked(name) ? String(name.dropFirst(prefix.count)) : name }
}
