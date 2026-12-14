import CoreDomain
import CoreUI
import SharedKit
import SwiftUI

/// Every keyboard shortcut in use, for the Shortcuts settings: what a key combination would clash with, why it is refused,
/// and each command's name. Not in the Flutter app.
@MainActor
struct ShortcutTable {
    let shell: ShellModel

    private var actions: [AppShortcutAction: KeyShortcut] { shell.settings.appShortcuts.resolved }

    /// What else answers to `keys` where `owner` works; nil when nothing does.
    func clash(_ keys: KeyShortcut, for owner: ShortcutOwner) -> ShortcutOwner? {
        FindShortcutClash()(keys, for: owner, actions: actions, places: shell.railShortcuts, placeOrder: shell.railPlaces.map(\.id))
    }

    /// Why `owner` cannot take `keys`, in the user's words: keys macOS keeps, or the shortcut they already belong to.
    func refusal(_ keys: KeyShortcut, for owner: ShortcutOwner) -> String? {
        switch keys.problem {
        case .needsCommandOrControl: return appString("shortcutNeedsModifier", "Hold ⌘ or ⌃ with it")
        // A command's own keys stay allowed (⌘W closes a mini app's tab).
        case .reserved: if case .action(let a) = owner, keys == a.defaultKeys { break }
                        return appString("shortcutReserved", "macOS or text editing uses these keys")
        case nil: break
        }
        return note(keys, for: owner)
    }

    /// "Already used by …" when `keys` clash with another shortcut; nil otherwise.
    func note(_ keys: KeyShortcut?, for owner: ShortcutOwner) -> String? {
        guard let keys, let other = clash(keys, for: owner) else { return nil }
        return appFormat("shortcutClash", "Already used by %1$@ (%2$@)", name(other), keys.display)
    }

    func name(_ owner: ShortcutOwner) -> String {
        switch owner {
        case .action(let a): Self.name(a)
        case .place(let id): shell.railPlaces.first { $0.id == id }?.name ?? id
        }
    }

    static func name(_ action: AppShortcutAction) -> String {
        switch action {
        case .search: appString("shortcutActionSearch", "Open the search")
        case .newTicket: appString("shortcutActionNewTicket", "New bug or task")
        case .settings: appString("shortcutActionSettings", "Open Settings")
        case .refresh: appString("shortcutActionRefresh", "Refresh the board")
        case .find: appString("shortcutActionFind", "Find in the board, document or page")
        case .privacyMode: appString("chatPrivacyMode", "Privacy mode")
        case .ticketBack: appString("shortcutActionTicketBack", "Back to the previous ticket")
        case .editorSave: appString("shortcutActionEditorSave", "Save in the editor")
        case .pageReload: appString("shortcutActionPageReload", "Reload the page")
        case .pageHardReload: appString("shortcutActionPageHardReload", "Reload ignoring the cache")
        case .pageAddress: appString("shortcutActionPageAddress", "Go to the address bar")
        case .pageInspector: appString("shortcutActionPageInspector", "Open the inspector")
        case .pageBack: appString("shortcutActionPageBack", "Back")
        case .pageForward: appString("shortcutActionPageForward", "Forward")
        case .tabNew: appString("shortcutActionTabNew", "New tab")
        case .tabClose: appString("shortcutActionTabClose", "Close the tab")
        case .tabNext: appString("shortcutActionTabNext", "Next tab")
        case .tabPrevious: appString("shortcutActionTabPrevious", "Previous tab")
        }
    }
}

/// A shortcut in the settings: what it does, its keys (a click to choose others) and, when they clash with another
/// shortcut, which one.
struct ShortcutSettingRow: View {
    @Environment(\.appTheme) private var theme
    let label: String
    let keys: KeyShortcut?
    let owner: ShortcutOwner
    let table: ShortcutTable
    let onChange: (KeyShortcut?) -> Void

    var body: some View {
        SettingsRow(label: label) {
            VStack(alignment: .trailing, spacing: theme.spacing.s2) {
                ShortcutRecorder(shortcut: keys, problem: { table.refusal($0, for: owner) }, onChange: onChange)
                if let clash = table.note(keys, for: owner) {
                    Text(clash).font(theme.typography.caption).foregroundStyle(theme.colors.red)
                }
            }
        }
    }
}

/// The app's commands of one scope, each with its keys, and a way back to the keys they came with.
struct AppShortcutsCard: View {
    let shell: ShellModel
    let scope: AppShortcutAction.Scope
    let title: String
    let subtitle: String

    var body: some View {
        let chosen = shell.settings.appShortcuts, table = ShortcutTable(shell: shell)
        let actions = AppShortcutAction.allCases.filter { $0.scope == scope }
        SettingsCard(title: title, subtitle: subtitle) {
            SettingsRow(label: appString("shortcutsResetAll", "Put every shortcut here back to its own keys")) {
                AppButton(appString("reset", "Reset"), systemImage: "arrow.counterclockwise") {
                    shell.updateSettings { s in actions.forEach { s.appShortcuts.assign($0.defaultKeys, to: $0) } }
                }
            }
            ForEach(actions, id: \.self) { action in
                ShortcutSettingRow(label: ShortcutTable.name(action), keys: chosen.keys(action), owner: .action(action), table: table) { new in
                    shell.updateSettings { $0.appShortcuts.assign(new, to: action) }
                }
            }
        }
    }
}
