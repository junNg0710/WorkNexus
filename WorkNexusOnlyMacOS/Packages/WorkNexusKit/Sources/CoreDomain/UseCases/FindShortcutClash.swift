/// Not in the Flutter app.
import Foundation

/// What a keyboard shortcut belongs to: one of the app's commands or a place of the rail (by its id).
public enum ShortcutOwner: Hashable, Sendable {
    case action(AppShortcutAction)
    case place(String)

    /// The rail's places open from anywhere in the window, as the app's commands do.
    public var scope: AppShortcutAction.Scope {
        switch self {
        case .action(let a): a.scope
        case .place: .app
        }
    }
}

/// Which other shortcut already answers to the keys `owner` would take, so the user is told what they clash with.
/// Only shortcuts that work in the same place clash: a mini app's keys come before the app's while its page is on screen.
public struct FindShortcutClash: Sendable {
    public init() {}

    /// `actions` and `places` are the keys in use now; `placeOrder` the rail's places from the top, for a stable answer.
    public func callAsFunction(_ keys: KeyShortcut, for owner: ShortcutOwner, actions: [AppShortcutAction: KeyShortcut],
                               places: [String: KeyShortcut], placeOrder: [String]) -> ShortcutOwner? {
        for action in AppShortcutAction.allCases where action.scope == owner.scope && owner != .action(action) {
            if actions[action] == keys { return .action(action) }
        }
        guard owner.scope == .app else { return nil }
        for place in placeOrder where owner != .place(place) && places[place] == keys { return .place(place) }
        return nil
    }
}
