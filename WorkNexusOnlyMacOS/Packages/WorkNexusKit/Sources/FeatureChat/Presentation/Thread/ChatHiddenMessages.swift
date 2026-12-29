/// Not in the Flutter app.
import Foundation

/// The messages the user hid on this Mac, per account: each shows as a bar with an eye button until shown again. Only
/// here - nobody else's view of the chat changes - and only the last `limit` hidden. A message that arrives hidden
/// (`ArrivesHidden`) is kept the other way round: once shown, it is remembered as shown.
public struct ChatHiddenMessages {
    public static let limit = 2000
    private let defaults: UserDefaults
    private let key: String
    private let shownKey: String

    public init(accountId: String, defaults: UserDefaults = .standard) {
        self.defaults = defaults; key = "chat.hiddenMessages.\(accountId)"; shownKey = "chat.shownMessages.\(accountId)"
    }

    public var all: Set<String> { Set(defaults.stringArray(forKey: key) ?? []) }
    /// The messages that arrived hidden and were shown.
    public var shown: Set<String> { Set(defaults.stringArray(forKey: shownKey) ?? []) }

    public func hide(_ gid: String) { add(gid, to: key); remove(gid, from: shownKey) }

    public func show(_ gid: String, arrivedHidden: Bool = false) {
        remove(gid, from: key)
        if arrivedHidden { add(gid, to: shownKey) }
    }

    private func add(_ gid: String, to key: String) {
        var list = (defaults.stringArray(forKey: key) ?? []).filter { $0 != gid }
        list.append(gid)
        defaults.set(Array(list.suffix(Self.limit)), forKey: key)
    }

    private func remove(_ gid: String, from key: String) {
        let list = defaults.stringArray(forKey: key) ?? []
        guard list.contains(gid) else { return }
        defaults.set(list.filter { $0 != gid }, forKey: key)
    }
}
