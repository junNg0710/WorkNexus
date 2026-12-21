import CoreUI
import SwiftUI

/// The tabs over a chat's side panel, one panel at a time: the work it mentions, the AI summary, its pinned messages,
/// what was shared in it and the info. Set by the panel host for those panels only: one opened from them (the members,
/// a reply thread) keeps its own title and back button.
/// Ported from: lib/features/chat/presentation/widgets/chat_side_panel.dart
struct ChatPanelTabs {
    let current: ChatSidePanel
    let pick: (ChatSidePanel) -> Void

    static let order: [ChatSidePanel] = [.work, .assistant, .pinned, .files, .info]

    static func label(_ panel: ChatSidePanel) -> String {
        switch panel {
        case .work: shellString("chatPanelWork", "Work")
        case .assistant: shellString("chatPanelSummary", "Summary")
        case .pinned: shellString("chatPanelPins", "Pins")
        case .files: shellString("chatPanelShared", "Shared")
        default: shellString("chatPanelInfo", "Info")
        }
    }
}

private struct ChatPanelTabsKey: EnvironmentKey {
    static var defaultValue: ChatPanelTabs? { nil }
}
extension EnvironmentValues {
    var chatPanelTabs: ChatPanelTabs? {
        get { self[ChatPanelTabsKey.self] }
        set { self[ChatPanelTabsKey.self] = newValue }
    }
}

/// The tabs in a panel's header: roomy when they fit, closer together when not, scrolled in a narrower panel still.
struct ChatPanelTabStrip: View {
    let tabs: ChatPanelTabs

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ChatPanelTabRow(tabs: tabs, compact: false)
            ChatPanelTabRow(tabs: tabs, compact: true)
            ScrollView(.horizontal, showsIndicators: false) { ChatPanelTabRow(tabs: tabs, compact: true) }
        }
    }
}

private struct ChatPanelTabRow: View {
    @Environment(\.appTheme) private var theme
    let tabs: ChatPanelTabs
    let compact: Bool

    var body: some View {
        HStack(spacing: compact ? theme.spacing.s2 : theme.spacing.s4) {
            ForEach(ChatPanelTabs.order, id: \.self) { panel in
                ChatTabChip(label: ChatPanelTabs.label(panel), selected: panel == tabs.current, compact: compact) { tabs.pick(panel) }
            }
        }
    }
}
