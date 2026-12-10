/// Ported from: tbchat lib/features/im/chat/pinned_message/presentation/widgets/pinned_item/pinned_item_widget.dart
/// + pinned_item.content.dart
import CoreDomain
import CoreUI
import SwiftUI

/// What the pinned bar says of one pin: the picture or file it carries (else a pin), a "Pinned" tag before the message's
/// first line, and who sent it. While the message is loading it reads "…"; gone from the server, "Message unavailable".
struct PinnedBarRow: View {
    @Environment(\.appTheme) private var theme
    let chat: ChatRepository
    let accountId: String
    let users: [Int: ChatUser]
    let message: ChatMessage?
    /// The server answered and has no such message (it was deleted).
    let missing: Bool

    static let leadSide: CGFloat = 32

    var body: some View {
        HStack(spacing: theme.spacing.s8) {
            lead
            VStack(alignment: .leading, spacing: theme.spacing.s2) {
                HStack(spacing: theme.spacing.s6) {
                    PinnedBarTag()
                    Text(line).font(theme.typography.paragraph).foregroundStyle(message == nil ? theme.colors.tx3 : theme.colors.tx)
                        .lineLimit(1).truncationMode(.tail)
                        .chatPrivacyFade()
                }
                if let message {
                    ChatPrivacyText(text: shellString("chatPinnedFrom", "Message from {name}",
                                                      ["name": ChatShellLabels.userName(users, message.senderId)]),
                                    part: .identity, font: theme.typography.meta, color: theme.colors.tx2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxHeight: .infinity)
    }

    @ViewBuilder private var lead: some View {
        if let message, !message.deleted, ReplyMediaThumbView.shows(message.content) {
            ReplyMediaThumbView(chat: chat, accountId: accountId, content: message.content, side: Self.leadSide)
                .chatPrivacyCover(cornerRadius: theme.radii.sm)
        } else {
            Image(systemName: "pin.fill").font(.system(size: theme.sizes.icon14)).foregroundStyle(theme.colors.accent)
                .frame(width: Self.leadSide, height: Self.leadSide)
                .background(theme.colors.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: theme.radii.sm))
        }
    }

    private var line: String {
        if let message { return ChatShellLabels.preview(message) }
        return missing ? shellString("chatPinnedUnavailable", "Message unavailable") : "…"
    }
}

/// The small green "Pinned" tag (tbchat's "Group Pins" tag; a chat here has one set of pins, shared by everyone in it).
private struct PinnedBarTag: View {
    @Environment(\.appTheme) private var theme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.radii.xs)
        Text(shellString("chatPinnedTag", "Pinned")).font(theme.typography.caption).foregroundStyle(theme.colors.green)
            .padding(.horizontal, theme.spacing.s4)
            .background(theme.colors.green.opacity(0.12), in: shape)
            .overlay(shape.stroke(theme.colors.green.opacity(0.35), lineWidth: theme.borders.hairline))
            .fixedSize()
    }
}
