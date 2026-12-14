import AppKit
import CoreDomain
import CoreUI
import Foundation

/// What a browser key does to a mini app's page or tabs.
enum MiniAppShortcut: Equatable {
    case reload, hardReload, back, forward, home, focusAddress, devTools
    case newTab, closeTab, nextTab, previousTab
    /// Find in the page: open the bar, go to the next result, to the one before.
    case find, findNext, findPrevious
}

/// Ported from: lib/features/mini_apps/presentation/util/mini_app_shortcuts.dart
/// The browser's usual keys for a mini app, as the user set them (Settings ▸ Shortcuts; `AppShortcutAction`'s mini app
/// commands: ⌘R reload, ⇧⌘R reload from the origin, ⌘L the address, ⇧⌘I the inspector, ⌘[ / ⌘] back and forward, ⌘T a
/// new tab, ⌘W close it, ⇧⌘] / ⇧⌘[ the next and previous tab, and the app's own "find" key, ⌘F, for the page's find
/// bar, unless chosen otherwise). These always work too: F5 / ⌃F5, F6, F12, ⌥← / ⌥→, ⌥Home, ⌃Tab / ⌃⇧Tab and ⌘G / ⇧⌘G
/// (the next and previous result). Esc is left to the page, which often uses it.
/// A pure mapping so it can be tested; `MiniAppKeyMonitor` feeds it the key events.
func miniAppShortcut(keyCode: UInt16, characters: String, modifiers: NSEvent.ModifierFlags,
                     bindings: [AppShortcutAction: KeyShortcut] = AppShortcuts().resolved) -> MiniAppShortcut? {
    let pressed = KeyShortcut(keyCode: Int(keyCode), label: characters, modifiers: KeyShortcut.Modifiers(modifiers))
    for (action, shortcut) in miniAppActions {
        if bindings[action] == pressed { return shortcut }
    }
    let mods = modifiers.intersection([.command, .control, .option, .shift])
    switch (mods, keyCode) {
    case ([], 96): return .reload                       // F5
    case ([.control], 96): return .hardReload
    case ([], 97): return .focusAddress                 // F6
    case ([], 111): return .devTools                    // F12
    case ([.option], 123): return .back
    case ([.option], 124): return .forward
    case ([.option], 115): return .home
    case ([.control], 48): return .nextTab              // Tab
    case ([.control, .shift], 48): return .previousTab
    case ([.command], 5): return .findNext              // G
    case ([.command, .shift], 5): return .findPrevious
    default: return nil
    }
}

/// The commands of Settings ▸ Shortcuts that are a mini app's, and what each does to its page or tabs.
private let miniAppActions: [(AppShortcutAction, MiniAppShortcut)] = [
    (.pageReload, .reload), (.pageHardReload, .hardReload), (.pageAddress, .focusAddress), (.pageInspector, .devTools),
    (.pageBack, .back), (.pageForward, .forward), (.tabNew, .newTab), (.tabClose, .closeTab), (.tabNext, .nextTab),
    (.tabPrevious, .previousTab), (.find, .find),
]
