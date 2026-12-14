import AppKit
import CoreUI
import SwiftUI

/// The find bar of a mini app's page (⌘F), between the bars and the page: what to look for (searched as it is typed),
/// "3 of 19", previous / next and close. Enter goes to the next result, Shift+Enter to the one before, ⌘G / ⇧⌘G do the
/// same from anywhere in the app, Esc closes. The search itself is the tab's `MiniAppFindModel`.
struct MiniAppFindBar: View {
    @Environment(\.appTheme) private var theme
    let find: MiniAppFindModel
    @State private var text = ""

    /// Each letter searches the whole page: wait for a short pause in the typing.
    static let pause: Duration = .milliseconds(150)

    var body: some View {
        if find.isOpen {
            HStack(spacing: theme.spacing.s6) {
                // Made again at each request for the keys, which is how the field takes them (⌘F with the bar open).
                AppSearchField(text: $text, hint: appString("miniAppFindHint", "Find in this page"), autofocus: true,
                               onSubmit: submit, onEscape: find.close)
                    .id(find.focusRequests)
                    .frame(maxWidth: theme.sizes.dialogMd)
                Text(verbatim: Self.count(find.result)).font(theme.typography.paragraph).foregroundStyle(theme.colors.tx2)
                    .lineLimit(1).fixedSize()
                AppIconButton("chevron.up", help: appString("docsFindPrevious", "Previous result")) { find.step(backwards: true) }
                AppIconButton("chevron.down", help: appString("docsFindNext", "Next result")) { find.step() }
                Spacer(minLength: theme.spacing.s6)
                AppIconButton("xmark", help: appString("docsFindClose", "Close search"), action: find.close)
            }
            .padding(.horizontal, theme.spacing.s12).padding(.vertical, theme.spacing.s6)
            .background(theme.colors.panel)
            .overlay(alignment: .bottom) { Rectangle().fill(theme.colors.line).frame(height: theme.borders.hairline) }
            .onAppear { text = find.query }
            .task(id: text) {
                try? await Task.sleep(for: Self.pause)
                if !Task.isCancelled { find.search(text) }
            }
        }
    }

    /// Enter searches at once for a text whose pause is still running, then steps through the results.
    private func submit() {
        if text != find.query { find.search(text) }
        else { find.step(backwards: NSEvent.modifierFlags.contains(.shift)) }
    }

    /// What the bar says beside the field: nothing until something is searched, or when the page cannot count.
    static func count(_ result: MiniAppFindResult) -> String {
        switch result {
        case .none: ""
        case .notFound: appString("docsFindNone", "No results")
        case .found(let index?, let count?): appFormat("docsFindCount", "%1$@ of %2$@", "\(index)", "\(count)")
        case .found: ""
        }
    }
}
