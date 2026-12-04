/// Not in the Flutter app.
import Foundation

/// The app's commands that answer to keys the user may change (Settings ▸ Shortcuts), with the keys each has when none
/// were chosen. The rail's places have their own (`RailShortcuts`).
public enum AppShortcutAction: String, CaseIterable, Codable, Sendable {
    case search, newTicket, settings, refresh, find, privacyMode, ticketBack, editorSave
    case pageReload, pageHardReload, pageAddress, pageInspector, pageBack, pageForward, tabNew, tabClose, tabNext, tabPrevious

    /// Where the keys work. The app's work everywhere in its window; a mini app's while its page is on screen, where they
    /// come before the app's (⌘R reloads the page there and refreshes the board elsewhere: not a clash).
    public enum Scope: Sendable { case app, miniApp }

    public var scope: Scope {
        switch self {
        case .search, .newTicket, .settings, .refresh, .find, .privacyMode, .ticketBack, .editorSave: .app
        default: .miniApp
        }
    }

    /// The keys it has until the user chooses others.
    public var defaultKeys: KeyShortcut {
        switch self {
        case .search: Self.command(40, "K")
        case .newTicket: Self.command(45, "N")
        case .settings: Self.command(43, ",")
        case .refresh, .pageReload: Self.command(15, "R")
        case .find: Self.command(3, "F")
        case .privacyMode: Self.command(4, "H", shift: true)
        case .ticketBack, .pageBack: Self.command(33, "[")
        case .editorSave: Self.command(1, "S")
        case .pageHardReload: Self.command(15, "R", shift: true)
        case .pageAddress: Self.command(37, "L")
        case .pageInspector: Self.command(34, "I", shift: true)
        case .pageForward: Self.command(30, "]")
        case .tabNew: Self.command(17, "T")
        case .tabClose: Self.command(13, "W")
        case .tabNext: Self.command(30, "]", shift: true)
        case .tabPrevious: Self.command(33, "[", shift: true)
        }
    }

    private static func command(_ keyCode: Int, _ label: String, shift: Bool = false) -> KeyShortcut {
        KeyShortcut(keyCode: keyCode, label: label, modifiers: shift ? [.command, .shift] : .command)
    }
}

/// The keys the user chose for the app's commands; a command not chosen for keeps its own (`defaultKeys`), and one whose
/// shortcut was removed has none.
public struct AppShortcuts: Codable, Equatable, Sendable {
    /// The keys chosen for a command, by its raw value.
    public var custom: [String: KeyShortcut] = [:]
    /// The commands whose shortcut was removed.
    public var off: Set<String> = []

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        var s = AppShortcuts()
        s.custom = c.value(.custom, default: s.custom)
        s.off = c.value(.off, default: s.off)
        self = s
    }

    /// The keys `action` answers to now; nil when it has none.
    public func keys(_ action: AppShortcutAction) -> KeyShortcut? {
        off.contains(action.rawValue) ? nil : custom[action.rawValue] ?? action.defaultKeys
    }

    /// Every command that has keys, with them.
    public var resolved: [AppShortcutAction: KeyShortcut] {
        Dictionary(uniqueKeysWithValues: AppShortcutAction.allCases.compactMap { a in keys(a).map { (a, $0) } })
    }

    /// Gives `action` these keys (nil: none). Its own keys are stored as no choice, so they follow the app's.
    public mutating func assign(_ keys: KeyShortcut?, to action: AppShortcutAction) {
        let id = action.rawValue
        guard let keys else { custom[id] = nil; off.insert(id); return }
        off.remove(id)
        custom[id] = keys == action.defaultKeys ? nil : keys
    }
}
