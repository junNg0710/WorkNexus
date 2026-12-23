/// Not in the Flutter app.
import Foundation

/// The messages the user hid on this Mac, per account: each shows as a bar with an eye button until shown again. Only
/// here - nobody else's view of the chat changes - and only the last `limit` hidden.
public struct ChatHiddenMessages {
    public static let limit = 2000
    private let defaults: UserDefaults
    private let key: String

    public init(accountId: String, defaults: UserDefaults = .standard) {
        self.defaults = defaults; key = "chat.hiddenMessages.\(accountId)"
    }

    public var all: Set<String> { Set(defaults.stringArray(forKey: key) ?? []) }

    public func hide(_ gid: String) {
        var list = (defaults.stringArray(forKey: key) ?? []).filter { $0 != gid }
        list.append(gid)
        defaults.set(Array(list.suffix(Self.limit)), forKey: key)
    }

    public func show(_ gid: String) {
        let list = defaults.stringArray(forKey: key) ?? []
        guard list.contains(gid) else { return }
        defaults.set(list.filter { $0 != gid }, forKey: key)
    }
}
