import Foundation

/// The reserved file names of the stickers one app sends another as a signal. The chat server gives every upload a new
/// id and carries no sticker identity, so the name is what tells such a picture from any other. Shared with the Flutter
/// app: either app knows the other's.
public enum SignalStickerFile {
    public static let release = "worknexus-thayvo-v1.png"
    public static let demo = "worknexus-thayvo-demo-v1.png"

    /// The same picture's own name in the sticker set: what it carries when picked from the sticker panel. Not a signal.
    public static let picked = "thay_vo.png"

    /// Whether `name` is this picture's, sent as a signal or picked by hand, in any letter case.
    public static func matches(_ name: String) -> Bool { [release, demo, picked].contains(name.lowercased()) }
}
