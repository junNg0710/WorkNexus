/// Ported from: tbchat lib/features/im/chat/pinned_message/presentation/widgets/pinned_banner_widget.dart
/// + pinned_message_widget.dart (the collapsed banner)
import CoreDomain
import CoreUI
import SwiftUI

/// Under the chat header, while anything is pinned: a card showing one pinned message at a time, the newest first, rolling
/// to the next every few seconds (`PinnedBarCycle`, `PinnedBarCarousel`). A click jumps to the pin shown and flashes it
/// in the list; "+N ⌄" opens every pin beside the chat; × hides the card until the pins change. Nothing pinned, no card.
/// The pins' messages come from the pinned panel's `PinnedMessagesModel` (ones not stored here are fetched once).
struct PinnedMessageBar: View {
    let model: ChatShellModel
    let session: ChatThreadSession
    @State private var pinned: PinnedMessagesModel
    /// The pins the user closed the card for.
    @State private var dismissed: [Int]?

    init(model: ChatShellModel, session: ChatThreadSession) {
        self.model = model; self.session = session
        _pinned = State(initialValue: PinnedMessagesModel(accountId: session.state.accountId, chatGid: session.state.chatGid,
                                                          repository: model.repository))
    }

    var body: some View {
        let ids = PinnedBarCycle.order(session.state.chat.pinnedMessageIds)
        if PinnedBarCycle.shows(ids, dismissed: dismissed) {
            PinnedBarCard(model: model, state: session.state, pinned: pinned, ids: ids, onClose: { dismissed = ids })
                .task(id: ids) { pinned.track(ids) }
                .onDisappear { pinned.stop() }
        }
    }
}

/// The card itself: the rolling pin, then "+N ⌄" and ×.
private struct PinnedBarCard: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @KeptAwake private var awake
    let model: ChatShellModel
    let state: ChatThreadState
    let pinned: PinnedMessagesModel
    let ids: [Int]
    let onClose: () -> Void
    @State private var handle = PinnedBarCarouselHandle()
    @State private var hovered = false

    var body: some View {
        let height = theme.sizes.control36 + theme.spacing.s16
        let shape = RoundedRectangle(cornerRadius: theme.radii.lg)
        HStack(spacing: theme.spacing.s8) {
            PinnedBarCarousel(rows: rows, height: height, running: awake && state.isOnScreen && !reduceMotion, handle: handle)
                // Over the pins (drawn in views of their own): the click and the pointer are the bar's. A button, so the
                // first click on a window in the background jumps too (a tap gesture there only brings the window up).
                .overlay {
                    Button(action: jumpToShown) { Color.clear.contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .onHover { hovered = $0 }
                        .pointerStyle(.link)
                        .accessibilityLabel(shellString("chatViewOriginal", "View original message"))
                }
            theme.colors.line.frame(width: theme.borders.hairline, height: theme.sizes.icon24)
            PinnedBarMorePill(count: ids.count) {
                if state.sidePanel == .pinned { state.closePanel() } else { state.sidePanel = .pinned }
            }
            AppIconButton("xmark", help: shellString("chatAiDismiss", "Dismiss"), action: onClose)
        }
        .padding(.leading, theme.spacing.s12).padding(.trailing, theme.spacing.s6)
        .frame(height: height)
        .background(hovered ? theme.colors.panel2 : theme.colors.card, in: shape)
        .overlay(shape.stroke(theme.colors.line, lineWidth: theme.borders.hairline))
        .padding(.horizontal, theme.spacing.s14).padding(.vertical, theme.spacing.s6)
    }

    private var rows: [AnyView] {
        ids.map { id in
            let message = pinned.messages[id]
            return AnyView(PinnedBarRow(chat: model.repository, accountId: state.accountId, users: state.users, message: message,
                                        missing: message == nil && pinned.answered.contains(id)))
        }
    }

    /// To the pin on screen, flashed in the list. Not while its message is still loading (as tbchat); one the server no
    /// longer has is looked for all the same, and the list says it could not be found.
    private func jumpToShown() {
        let index = handle.shownIndex
        guard ids.indices.contains(index) else { return }
        let id = ids[index]
        guard pinned.messages[id] != nil || pinned.answered.contains(id) else { return }
        state.requestJump(to: id)
    }
}

/// tbchat's yellow "+N ⌄" pill: how many more are pinned; opens (or closes) the pinned panel beside the chat.
private struct PinnedBarMorePill: View {
    @Environment(\.appTheme) private var theme
    let count: Int
    let action: () -> Void

    var body: some View {
        let more = PinnedBarCycle.more(count)
        Button(action: action) {
            HStack(spacing: theme.spacing.s2) {
                if more > 0 { Text(verbatim: "+\(more)") }
                Image(systemName: "chevron.down").font(.system(size: theme.sizes.icon12, weight: .semibold))
            }
            .font(theme.typography.metaStrong).foregroundStyle(theme.colors.amber)
            .padding(.horizontal, more > 0 ? theme.spacing.s10 : theme.spacing.s6)
            .frame(height: theme.sizes.icon24)
            .background(theme.colors.yellow.opacity(0.18), in: Capsule())
            .overlay(Capsule().stroke(theme.colors.amber.opacity(0.45), lineWidth: theme.borders.hairline))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .pointerStyle(.link)
        .help(shellString("chatPinnedMessages", "Pinned messages"))
    }
}
