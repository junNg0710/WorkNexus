import CoreUI
import SwiftUI

/// The button of the quick settings and their popover: in the title bar and, while that is folded away, in the tab strip of
/// the mini app on screen. Only one of the two is up at a time, as both open the same popover (`ShellModel.quickSettingsOpen`).
public struct QuickSettingsButton: View {
    @Environment(\.appTheme) private var theme
    let model: ShellModel
    public init(model: ShellModel) { self.model = model }

    public var body: some View {
        @Bindable var model = model
        AppIconButton("slider.horizontal.3", help: appString("quickSettings", "Quick settings")) { model.quickSettingsOpen.toggle() }
            .popover(isPresented: $model.quickSettingsOpen, arrowEdge: .bottom) {
                model.host.quickSettings().environment(\.appTheme, theme)
            }
    }
}
