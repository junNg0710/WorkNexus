/// Not in the Flutter app.
import AppKit
import CoreDomain
import SwiftUI

public extension EnvironmentValues {
    /// The keys of the app's commands as the user set them (Settings ▸ Shortcuts), for the views that carry one: the
    /// ticket's back key, the editor's save, a board's refresh, a mini app's browser keys. Set once over the window.
    var appShortcuts: [AppShortcutAction: KeyShortcut] {
        get { self[AppShortcutsKey.self] }
        set { self[AppShortcutsKey.self] = newValue }
    }
}

private struct AppShortcutsKey: EnvironmentKey { static let defaultValue = AppShortcuts().resolved }

public extension KeyShortcut {
    /// The same keys as SwiftUI takes them for a menu item or a button; nil for a key it has no name for.
    var keyboardShortcut: KeyboardShortcut? {
        guard let key = Self.equivalent(keyCode) else { return nil }
        var mods: EventModifiers = []
        if modifiers.contains(.command) { mods.insert(.command) }
        if modifiers.contains(.shift) { mods.insert(.shift) }
        if modifiers.contains(.option) { mods.insert(.option) }
        if modifiers.contains(.control) { mods.insert(.control) }
        return KeyboardShortcut(key, modifiers: mods)
    }

    /// What a key types on a US keyboard, which is how menus name it; the keys that type nothing by their own names.
    private static func equivalent(_ keyCode: Int) -> KeyEquivalent? {
        if let typed = typed[keyCode] { return KeyEquivalent(typed) }
        if let f = functionKeyCodes.firstIndex(of: keyCode), let scalar = UnicodeScalar(NSF1FunctionKey + f) {
            return KeyEquivalent(Character(scalar))
        }
        return named[keyCode]
    }

    private static let typed: [Int: Character] = [
        0: "a", 1: "s", 2: "d", 3: "f", 4: "h", 5: "g", 6: "z", 7: "x", 8: "c", 9: "v", 11: "b", 12: "q", 13: "w", 14: "e",
        15: "r", 16: "y", 17: "t", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-",
        28: "8", 29: "0", 30: "]", 31: "o", 32: "u", 33: "[", 34: "i", 35: "p", 37: "l", 38: "j", 39: "'", 40: "k", 41: ";",
        42: "\\", 43: ",", 44: "/", 45: "n", 46: "m", 47: ".", 50: "`",
    ]

    private static let named: [Int: KeyEquivalent] = [
        36: .return, 48: .tab, 49: .space, 51: .delete, 53: .escape, 117: .deleteForward, 123: .leftArrow, 124: .rightArrow,
        125: .downArrow, 126: .upArrow, 115: .home, 119: .end, 116: .pageUp, 121: .pageDown,
    ]
}
