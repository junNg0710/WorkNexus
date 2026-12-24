/// Ported from: lib/tools/zentao/presentation/widgets/{zentao_board_toolbar,zentao_board_refresh_button,zentao_active_filter_bar}.dart
import CoreDomain
import CoreTools
import CoreUI
import SharedKit
import SwiftUI

/// The bar under a ZenTao board's header: the shared `BoardToolbar`, with what to show (`scopes`: all, related to me...),
/// the Filters button and the card Sort button.
struct ZentaoBoardToolbar: View {
    @Environment(\.appTheme) private var theme
    let state: ZentaoUIState; let bugs: Bool; let scopes: [AppSegmentedTab]; let modes: [ToolViewMode]
    let viewMode: ViewModeID; let onViewMode: (ViewModeID) -> Void
    /// Off on a view that is a filter of its own (Related to me): no Filters button there.
    let filtering: Bool; let searchScope: String?

    /// What the Sort button offers: bugs carry a severity of their own, tasks don't. Deadline (macOS-only) is the order
    /// the team-leader tools offered before the Sort button came; it leads with the most overdue.
    static func sortFields(bugs: Bool) -> [TicketSortField] {
        var fields = bugs ? TicketSortField.boardFieldsWithSeverity : TicketSortField.boardFields
        fields.insert(.deadline, at: bugs ? 2 : 1)
        return fields
    }

    /// What the Refresh button says on hover: when the board was read, and that it is older than it looks when the
    /// read tried since failed.
    static func readNote(_ read: ZentaoBoardRead?) -> String? {
        guard let read else { return nil }
        let at = read.at.formatted(date: .omitted, time: .shortened)
        return read.failed ? appFormat("boardReadFailed", "ZenTao could not be read again. The board shows what was read at %1$@. Click to try again.", at)
                           : appFormat("boardReadAt", "Refresh. Read from ZenTao at %1$@", at)
    }

    var body: some View {
        let controller = bugs ? state.bugBoard : state.taskBoard
        let option = ZentaoColumnVisual.statusFilterOption(bugBoard: bugs, palette: theme.colors)
        let catalog = state.facetCatalog(bugs: bugs)
        BoardToolbar(controller: controller, scopes: scopes, searchScope: searchScope, modes: modes, viewMode: viewMode,
                     onViewMode: onViewMode, sortFields: Self.sortFields(bugs: bugs)) {
            HStack(spacing: theme.spacing.s6) {
                if filtering {
                    // Picking a filter shows it over every ticket: the All view.
                    FiltersButton(controller: controller, statusOption: option, catalog: catalog,
                                  onPick: scopes.first?.active == false ? scopes.first?.onTap : nil)
                }
                ZentaoSelectButton(state: state, bugs: bugs)
            }
        } refresh: {
            let read = state.boardRead(bugs: bugs)
            BoardRefreshButton(loading: state.team(bugs: bugs)?.isLoading ?? ((bugs ? state.bugSlice.isLoading : state.taskSlice.isLoading) || state.isRefreshing(bugs: bugs)),
                               note: Self.readNote(read), warning: read?.failed ?? false) { state.refreshByHand(bugs: bugs) }
        } below: {
            VStack(alignment: .leading, spacing: 0) {
                ZentaoLeaderBar(state: state, bugs: bugs)
                // On every view: one without Filters (Related to me) can still carry a module picked in the side panel.
                ActiveFilterBar(controller: controller, catalog: catalog, statusOption: option)
            }
        }
    }
}
