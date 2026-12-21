import CoreDomain
import CoreUI
import SwiftUI

/// Beside the chat: the tasks, bugs and merge requests its messages link, one kind at a time and the one mentioned last
/// first, as the same live cards the messages carry, each with a way to the message that names it.
/// Ported from: lib/features/chat/presentation/widgets/chat_work_panel.dart
struct ChatWorkPanel: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.chatShellLayout) private var layout
    @Environment(\.chatServices) private var services
    let session: ChatThreadSession
    /// The kind picked; until then the first there is any of, so what comes in later never switches it.
    @State private var picked: ChatWorkKind?

    var body: some View {
        ChatSidePanelFrame(title: shellString("chatPanelWork", "Work"), onClose: layout.infoRoom ? nil : { session.state.closePanel() }) {
            if let links = session.work {
                let kind = picked ?? ChatWorkKind.allCases.first { k in links.contains { $0.kind == k } } ?? .task
                let shown = links.filter { $0.kind == kind }
                VStack(spacing: 0) {
                    AppSegmentedTabs(ChatWorkKind.allCases.map { k in
                        AppSegmentedTab(label: Self.label(k), active: k == kind) { picked = k }
                    })
                    .padding(.vertical, theme.spacing.s12)
                    if shown.isEmpty {
                        AppStateView(.empty(links.isEmpty ? shellString("chatWorkEmpty", "No tickets or MRs mentioned here yet. Paste a link in the chat and it shows up.")
                                                          : Self.none(kind)))
                    } else if let services {
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: theme.spacing.s12) {
                                ForEach(shown) { link in ChatWorkCard(session: session, services: services, link: link) }
                            }
                            .padding(theme.spacing.s12)
                        }
                    }
                }
            } else {
                AppStateView(.loading)
            }
        }
        .task { await session.watchWork() }
    }

    static func label(_ kind: ChatWorkKind) -> String {
        switch kind {
        case .task: shellString("chatWorkTasks", "Tasks")
        case .bug: shellString("chatWorkBugs", "Bugs")
        case .mergeRequest: shellString("chatWorkMergeRequests", "MRs")
        }
    }

    private static func none(_ kind: ChatWorkKind) -> String {
        switch kind {
        case .task: shellString("chatWorkNoneTasks", "No tasks mentioned here")
        case .bug: shellString("chatWorkNoneBugs", "No bugs mentioned here")
        case .mergeRequest: shellString("chatWorkNoneMergeRequests", "No merge requests mentioned here")
        }
    }
}

/// One linked item: its live card, then when it was last mentioned and a jump to that message.
private struct ChatWorkCard: View {
    @Environment(\.appTheme) private var theme
    @Environment(\.chatShellLayout) private var layout
    let session: ChatThreadSession
    let services: ChatServices
    let link: ChatWorkLink

    var body: some View {
        VStack(alignment: .leading, spacing: theme.spacing.s4) {
            TicketLinkCard(services: services, openLink: { [services] in ChatLinkOpener.open($0, services: services) }, url: link.url)
            HStack(spacing: theme.spacing.s4) {
                Text(link.at.formatted(date: .abbreviated, time: .shortened))
                if let id = link.messageServerId {
                    Text(verbatim: "|")
                    AppSmallButton(outset: theme.spacing.s4, action: {
                        // Slid over the messages, the panel would hide the one jumped to.
                        if !layout.infoRoom { session.state.closePanel() }
                        session.state.requestJump(to: id)
                    }) {
                        Text(shellString("chatViewInChat", "View in chat")).foregroundStyle(theme.colors.accent).font(theme.typography.metaStrong)
                    }
                }
            }
            .font(theme.typography.meta).foregroundStyle(theme.colors.tx3)
        }
    }
}
