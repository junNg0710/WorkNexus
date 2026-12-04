import CoreDomain
import CoreUI
import SharedKit
import SwiftUI

/// The keyboard shortcuts settings: every shortcut the app has, each with keys the user may change - the app's commands,
/// a mini app's browser keys, and the keys that open each place of the rail (⌘1 … ⌘0, then ⌥⌘1 … ⌥⌘0 from the top
/// unless the user chose others). Keys already in use are refused, saying what they belong to. Not in the Flutter app.
struct ShortcutsSettingsPage: View {
    let root: CompositionRoot

    var body: some View {
        let shell = root.shell
        SettingsPage(title: appString("shortcutsSettings", "Shortcuts")) {
            AppShortcutsCard(shell: shell, scope: .app,
                             title: appString("shortcutsAppTitle", "App commands"),
                             subtitle: appString("shortcutsAppHint", "They work wherever you are in the window. Click a shortcut, then press the new keys; Delete removes it."))
            AppShortcutsCard(shell: shell, scope: .miniApp,
                             title: appString("shortcutsMiniAppTitle", "Mini apps"),
                             subtitle: appString("shortcutsMiniAppHint", "While a mini app's page is on screen these come before the app's commands. F5, F6, F12, ⌥← / ⌥→ and ⌃Tab always work too."))
            RailShortcutsCard(shell: shell)
        }
    }
}

/// The keys that open the places of the rail: a switch for the lot, a way back to the keys of their position, and each
/// place's keys.
private struct RailShortcutsCard: View {
    let shell: ShellModel

    var body: some View {
        let choices = shell.settings.railShortcuts, places = shell.railPlaces, keys = shell.railShortcuts
        let table = ShortcutTable(shell: shell)
        SettingsCard(title: appString("shortcutsRailTitle", "Places on the rail"),
                     subtitle: appString("shortcutsRailHint", "⌘1 to ⌘9 and ⌘0 open the first ten places from the top, ⌥⌘1 to ⌥⌘0 the next ten. Hold ⌘ to see the keys on the rail. Click a shortcut to choose other keys for that place.")) {
            SettingsToggleRow(label: appString("shortcutsRailEnabled", "Open places with the keyboard"), isOn: choices.enabled) { on in
                shell.updateSettings { $0.railShortcuts.enabled = on }
            }
            if choices.enabled {
                SettingsRow(label: appString("shortcutsResetHint", "Put every shortcut back to the keys of its position")) {
                    AppButton(appString("reset", "Reset"), systemImage: "arrow.counterclockwise") {
                        shell.updateSettings { $0.railShortcuts = RailShortcuts() }
                    }
                }
                ForEach(Array(places.enumerated()), id: \.element.id) { index, place in
                    ShortcutSettingRow(label: "\(index + 1). \(place.name)", keys: keys[place.id], owner: .place(place.id), table: table) { new in
                        shell.updateSettings { $0.railShortcuts.assign(new, to: place.id, places: places.map(\.id)) }
                    }
                }
            }
        }
    }
}
