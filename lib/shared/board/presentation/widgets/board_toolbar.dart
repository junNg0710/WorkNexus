import 'package:flutter/material.dart';

import '../../../../core/domain/value_objects/ticket_sort.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/tools/tool_module.dart';
import '../../../../core/widgets/app_segmented_tabs.dart';
import '../../../../core/widgets/app_segmented_tabs_menu.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/compare_tickets.dart';
import 'board_sort_button.dart';
import 'board_toolbar_layout.dart';
import 'contextual_search_field.dart';

/// The bar over a board, one row of controls at one height: the quick
/// [filters] (and the board's [filtersButton], if it has one) and, on the
/// Kanban view, the card [sortFields] on the left, then the ticket search; [refresh] and the view [modes] on the right. A narrow window folds it
/// (see [BoardToolbarLayout]) rather than letting it overflow.
class BoardToolbar extends StatelessWidget {
  const BoardToolbar({
    super.key,
    this.filters = const [],
    this.filtersButton,
    this.sortFields = boardSortFields,
    this.searchScope,
    required this.refresh,
    this.display,
    required this.modes,
    required this.viewMode,
    required this.onViewMode,
    this.below,
  });

  /// Left out when empty.
  final List<AppSegmentedTab> filters;

  /// The advanced filters, after the quick ones.
  final Widget? filtersButton;

  /// What the Kanban view's Sort button offers; the List view sorts by its
  /// own column headers, so it gets none.
  final List<TicketSortField> sortFields;

  /// What the board is scoped to, named in the search's placeholder.
  final String? searchScope;

  final Widget refresh;

  /// What the cards show, beside Sort on the Kanban view; none when null.
  final Widget? display;
  final List<ToolViewMode> modes;
  final ViewModeId viewMode;
  final ValueChanged<ViewModeId> onViewMode;

  /// A row under the controls, inside the bar (the filters in effect), so
  /// the bar's divider stays under everything that filters the board.
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final modeTabs = [
      for (final m in modes)
        AppSegmentedTab(
          label: m.label(l),
          icon: m.icon,
          active: m.id == viewMode,
          onTap: () => onViewMode(m.id),
        ),
    ];
    final sortButton = viewMode == _kanban && sortFields.isNotEmpty
        ? BoardSortButton(fields: sortFields)
        : null;
    final filtersButton = this.filtersButton;
    final display = viewMode == _kanban ? this.display : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border(bottom: context.hairlineSide),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: s.xl, vertical: s.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BoardToolbarLayout(
              gap: s.sm,
              scopes: filters.isEmpty ? null : AppSegmentedTabs(tabs: filters),
              scopesMenu: filters.isEmpty
                  ? null
                  : AppSegmentedTabsMenu(tabs: filters),
              filters: sortButton == null && display == null
                  ? filtersButton
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: s.sm,
                      children: [?filtersButton, ?sortButton, ?display],
                    ),
              search: ContextualSearchField(scope: searchScope),
              refresh: refresh,
              modes: AppSegmentedTabs(tabs: modeTabs),
              modesCompact: AppSegmentedTabs(tabs: modeTabs, iconOnly: true),
            ),
            ?below,
          ],
        ),
      ),
    );
  }
}

/// The view mode id every board section gives its Kanban view.
const _kanban = ViewModeId('board');
