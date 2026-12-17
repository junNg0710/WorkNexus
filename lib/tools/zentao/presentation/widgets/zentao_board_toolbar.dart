import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/tools/tool_module.dart';
import '../../../../core/widgets/app_segmented_tabs.dart';
import '../../../../shared/board/domain/usecases/compare_tickets.dart';
import '../../../../shared/board/presentation/widgets/board_toolbar.dart';
import '../../../../shared/board/presentation/widgets/filters_button.dart';
import '../providers/zentao_facet_catalog_provider.dart';
import 'zentao_active_filter_bar.dart';
import 'zentao_board_refresh_button.dart';
import 'zentao_display_button.dart';
import 'zentao_status_filter_option.dart';

/// The bar under a ZenTao board's header: the shared [BoardToolbar], with
/// what to show ([scopes]: all, related to me…) and the Filters button.
class ZenTaoBoardToolbar extends ConsumerWidget {
  const ZenTaoBoardToolbar({
    super.key,
    required this.bugs,
    required this.scopes,
    required this.modes,
    required this.viewMode,
    this.filtering = true,
    this.searchScope,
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

  /// The picked product / execution, named in the search's placeholder.
  final String? searchScope;

  @override
  Widget build(BuildContext context, WidgetRef ref) => BoardToolbar(
    filters: scopes,
    searchScope: searchScope,
    filtersButton: filtering
        ? FiltersButton(
            statusOption: zentaoStatusFilterOption(bugBoard: bugs),
            catalog: ref.watch(zentaoFacetCatalogProvider(bugs)),
            // Picking a filter shows it over every ticket: the All view.
            onPick: scopes.first.active ? null : scopes.first.onTap,
          )
        : null,
    // Bugs carry a severity of their own; tasks don't.
    sortFields: bugs ? boardSortFieldsWithSeverity : boardSortFields,
    refresh: ZenTaoBoardRefreshButton(bugs: bugs),
    display: const ZenTaoDisplayButton(),
    modes: modes,
    viewMode: viewMode,
    onViewMode: (id) => ref.read(appNavProvider.notifier).setViewMode(id),
    // On every view: one without Filters (Related to me) can still carry a
    // module picked in the side panel.
    below: ZenTaoActiveFilterBar(bugs: bugs),
  );
}
