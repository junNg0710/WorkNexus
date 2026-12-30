import CoreTools
import CoreUI
import SwiftUI

/// Ported from: app/shell/title_bar — 52pt on macOS; the traffic lights live inside it (hidden-title-bar window).
/// The breadcrumb on the left, the button of the app's search (`SpotlightSearch`, ⌘K) and the quick-settings gear on the
/// right.
struct TitleBar: View {
    @Environment(\.appTheme) private var theme
    let model: ShellModel

    var body: some View {
        HStack(spacing: theme.spacing.s12) {
            WorkspaceBreadcrumb(model: model)
            Spacer(minLength: theme.spacing.s12)
            AppGlassContainer(spacing: theme.spacing.s8) {
                HStack(spacing: theme.spacing.s8) {
                    if model.showsGlobalSearch {
                        SpotlightButton(model: model)
                            .frame(width: theme.sizes.dialogSm - theme.spacing.s40 - theme.spacing.s20, height: theme.sizes.control36)
                            .appGlass(in: Capsule(), fallback: theme.colors.panel2)
                            .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .trailing)))
                    }
                    QuickSettingsButton(model: model)
                        .frame(width: theme.sizes.control36, height: theme.sizes.control36)
                        .appGlass(in: Circle(), interactive: true, fallback: theme.colors.panel2)
                }
            }
        }
        .animation(.easeOut(duration: theme.motion.base), value: model.showsGlobalSearch)
        .padding(.horizontal, theme.spacing.s8).frame(height: theme.sizes.titleBar - theme.spacing.s8)
        .background(WindowDragArea())
        // Over the banner and the page under it: the search's results hang below the bar, and were drawn under them.
        .zIndex(1)
    }
}
