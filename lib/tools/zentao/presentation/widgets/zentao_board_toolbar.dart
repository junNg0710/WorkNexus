import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/tools/tool_module.dart';
import '../../../../core/widgets/app_segmented_tabs.dart';
import '../../../../core/widgets/app_segmented_tabs_menu.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/domain/usecases/compare_tickets.dart';
import '../../../../shared/board/presentation/widgets/board_sort_button.dart';
import '../../../../shared/board/presentation/widgets/board_toolbar_layout.dart';
import '../../../../shared/board/presentation/widgets/filters_button.dart';
import '../providers/zentao_facet_catalog_provider.dart';
import 'zentao_active_filter_bar.dart';
import 'zentao_board_refresh_button.dart';
import 'zentao_display_button.dart';
import 'zentao_find_field.dart';
import 'zentao_status_filter_option.dart';

/// The line under a ZenTao page's header: what to show ([scopes]: all,
/// related to me…), Filters and the search on the left; the order, what the
/// cards show, Board / List and refresh on the right. A narrow window folds
/// it (see [BoardToolbarLayout]) rather than letting it overflow.
class ZenTaoBoardToolbar extends ConsumerWidget {
  const ZenTaoBoardToolbar({
    super.key,
    required this.bugs,
    required this.scopes,
    required this.modes,
    required this.viewMode,
    this.filtering = true,
  });

  /// The bug board, else the task board.
  final bool bugs;

  /// What to show, the All view first.
  final List<AppSegmentedTab> scopes;
  final List<ToolViewMode> modes;
  final ViewModeId viewMode;

  /// Off on a view that is a filter of its own (Related to me): no Filters
  /// button there.
  final bool filtering;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final board = viewMode == const ViewModeId('board');
    final modeTabs = [
      for (final m in modes)
        AppSegmentedTab(
          label: m.label(l),
          icon: m.icon,
          active: m.id == viewMode,
          onTap: () => ref.read(appNavProvider.notifier).setViewMode(m.id),
        ),
    ];
    final refresh = ZenTaoBoardRefreshButton(bugs: bugs);
    return Padding(
      padding: EdgeInsets.fromLTRB(s.xl3, 0, s.xl3, s.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BoardToolbarLayout(
            gap: s.md,
            searchMaxWidth: context.sizes.boardSearchMax,
            searchBasis: context.sizes.boardSearchBasis,
            scopes: AppSegmentedTabs(tabs: scopes, flat: true),
            scopesMenu: AppSegmentedTabsMenu(tabs: scopes),
            filters: filtering
                ? FiltersButton(
                    flat: true,
                    peopleNote: bugs
                        ? l.filterPeopleAnyBug
                        : l.filterPeopleAnyTask,
                    statusOption: zentaoStatusFilterOption(bugBoard: bugs),
                    // A filter narrows the view on screen (All or Due this
                    // week); Related to me, a filter of its own, has none.
                    catalog: ref.watch(zentaoFacetCatalogProvider(bugs)),
                  )
                : null,
            search: const ZenTaoFindField(),
            // The List view orders and shows by its own column headers.
            refresh: board
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: s.md,
                    children: [
                      BoardSortButton(
                        flat: true,
                        // Bugs carry a severity of their own; tasks don't.
                        fields: bugs
                            ? boardSortFieldsWithSeverity
                            : boardSortFields,
                      ),
                      ZenTaoDisplayButton(bugs: bugs),
                    ],
                  )
                : const SizedBox.shrink(),
            modes: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: s.md,
              children: [
                AppSegmentedTabs(tabs: modeTabs, flat: true),
                refresh,
              ],
            ),
            modesCompact: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: s.md,
              children: [
                AppSegmentedTabs(tabs: modeTabs, iconOnly: true, flat: true),
                refresh,
              ],
            ),
          ),
          // On every view: one without Filters (Related to me) can still
          // carry a module picked in the side panel.
          ZenTaoActiveFilterBar(bugs: bugs),
        ],
      ),
    );
  }
}
