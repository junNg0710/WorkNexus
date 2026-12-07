/// Ported from: lib/features/chat/presentation/widgets/message_list_header.dart + scroll_to_latest_button.dart
import CoreUI
import SwiftUI

/// Top of the thread: a spinner while earlier messages load (they load on their own), a retry button after a failed
/// load, or the start marker.
struct MessageListHeaderView: View {
    @Environment(\.appTheme) private var theme
    let reachedStart: Bool
    /// No messages to show: the list's empty state (or a load's spinner) stands in for the marker.
    let isEmpty: Bool
    let failed: Bool
    let onLoadOlder: () -> Void

    var body: some View {
        // An empty chat shows its empty state over the list instead.
        if isEmpty && !failed {
            EmptyView()
        } else if !reachedStart && !failed {
            AppInlineSpinner()
        } else if reachedStart {
            Text(L.beginning).font(theme.typography.caption).foregroundStyle(theme.colors.tx3)
                .frame(maxWidth: .infinity).padding(.bottom, theme.spacing.s12)
        } else {
            AppSmallButton(L.loadOlder, action: onLoadOlder).font(theme.typography.metaStrong)
                .foregroundStyle(theme.colors.tx2).frame(maxWidth: .infinity).padding(.bottom, theme.spacing.s12)
        }
    }
}

/// The button over the bottom of the messages while the user has scrolled up: a round arrow back to the newest message
/// or, when messages arrived since they scrolled away (`unseen`), a pill that says how many, centred like the reader's eye.
struct ScrollToLatestButton: View {
    @Environment(\.appTheme) private var theme
    /// Rises in and sinks out as the user leaves and returns to the bottom.
    let visible: Bool
    let unseen: Int
    let action: () -> Void

    var body: some View {
        let new = unseen > 0
        Group {
            if visible {
                Button(action: action) {
                    HStack(spacing: theme.spacing.s8) {
                        Image(systemName: "arrow.down").font(.system(size: theme.sizes.icon14, weight: .medium))
                        if new { Text(L.newMessages(unseen)).font(theme.typography.body).contentTransition(.numericText()) }
                    }
                    .foregroundStyle(theme.colors.tx)
                    .padding(.horizontal, new ? theme.spacing.s16 : 0)
                    .frame(minWidth: theme.sizes.control36, minHeight: theme.sizes.control36)
                    .background(theme.colors.panel, in: Capsule())
                    .overlay(Capsule().stroke(theme.colors.line, lineWidth: theme.borders.hairline))
                    .shadow(color: theme.colors.scrim.opacity(0.2), radius: theme.spacing.s4, y: 1)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain).pointerStyle(.link)
                .help(new ? L.newMessages(unseen) : L.scrollToLatest)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: theme.motion.base), value: visible)
        .animation(.easeOut(duration: theme.motion.fast), value: unseen)
    }
}
