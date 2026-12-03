/// Not in the Flutter app.
import CoreUI
import SwiftUI

/// The title bar's search: looks like a field and opens the app's search (`SpotlightSearch`), as ⌘K does.
struct SpotlightButton: View {
    @Environment(\.appTheme) private var theme
    let model: ShellModel

    var body: some View {
        let c = theme.colors
        Button { model.spotlightOpen = true } label: {
            HStack(spacing: theme.spacing.s6) {
                Image(systemName: "magnifyingglass").foregroundStyle(c.tx3)
                Text(appString("spotlightButton", "Search bugs, tasks, chats…")).font(theme.typography.body).foregroundStyle(c.tx3).lineLimit(1)
                Spacer(minLength: theme.spacing.s6)
                Text(verbatim: "⌘K").font(theme.typography.caption).foregroundStyle(c.tx3)
            }
            .padding(.horizontal, theme.spacing.s12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(appString("spotlightHelp", "Search bugs, tasks, chats and messages (⌘K)"))
        // The tickets it looks through are the detail panel's: loaded once, kept up to date.
        .task { model.detail.start() }
    }
}
