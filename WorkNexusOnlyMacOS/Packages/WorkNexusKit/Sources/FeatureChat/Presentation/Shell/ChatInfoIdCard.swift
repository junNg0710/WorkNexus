/// Not in the Flutter app.
import AppKit
import CoreUI
import SwiftUI

/// In the chat's info: the chat's id (its `gid`) and a button that copies it, to name this chat elsewhere, as the chat
/// tools (MCP) do. A long id is cut in the middle; all of it can be selected.
struct ChatInfoIdCard: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.toasts) private var toasts
    let gid: String

    var body: some View {
        ChatPanelCard {
            HStack(spacing: theme.spacing.s12) {
                Image(systemName: "number").font(.system(size: theme.sizes.icon16)).foregroundStyle(theme.colors.tx2)
                    .frame(width: theme.sizes.icon20)
                VStack(alignment: .leading, spacing: theme.spacing.s2) {
                    Text(shellString("chatIdLabel", "Chat ID")).font(theme.typography.meta).foregroundStyle(theme.colors.tx2)
                    Text(verbatim: gid).font(theme.typography.body.monospaced()).foregroundStyle(theme.colors.tx)
                        .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                }
                Spacer(minLength: 0)
                AppIconButton("doc.on.doc", help: shellString("chatIdCopy", "Copy chat ID")) {
                    NSPasteboard.general.clearContents(); NSPasteboard.general.setString(gid, forType: .string)
                    toasts?.show(appString("chatCopied", "Copied"))
                }
            }
        }
    }
}
