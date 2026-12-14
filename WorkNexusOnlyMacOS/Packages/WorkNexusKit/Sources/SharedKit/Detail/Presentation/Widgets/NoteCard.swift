import CoreUI
import SwiftUI

/// The box of a comment or of an activity's note. With `copy`, a copy button shows in its corner while the pointer is on
/// the box: all of the text at one click, folded or not.
struct NoteCard<Content: View>: View {
    @Environment(\.appTheme) private var theme
    @State private var hovering = false
    let copy: (() -> String)?
    let content: Content

    init(copy: (() -> String)? = nil, @ViewBuilder _ content: () -> Content) { self.copy = copy; self.content = content() }

    var body: some View {
        content.padding(.horizontal, theme.spacing.s12).padding(.vertical, theme.spacing.s8).frame(maxWidth: .infinity, alignment: .leading)
            .background(theme.colors.panel2, in: RoundedRectangle(cornerRadius: theme.radii.md))
            .overlay(RoundedRectangle(cornerRadius: theme.radii.md).stroke(theme.colors.line, lineWidth: theme.borders.hairline))
            .overlay(alignment: .topTrailing) {
                if let copy, hovering {
                    CopyTextButton(help: appString("chatCopy", "Copy text"), copiedHelp: appString("chatCopied", "Copied"), text: copy)
                        .padding(theme.spacing.s2)
                }
            }
            .onHover { hovering = $0 }
    }
}
