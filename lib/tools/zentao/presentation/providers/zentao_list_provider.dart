import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/board/domain/entities/paged_view_state.dart';
import '../../../../shared/board/presentation/providers/board_sort_provider.dart';
import '../../domain/usecases/build_zentao_list_bands.dart';
import 'zentao_board_providers.dart';
import 'zentao_bug_streams.dart';
import 'zentao_list_providers.dart';
import 'zentao_task_streams.dart';

/// Whether a column's view has pages it has not loaded: more to come, or
/// not started yet (Closed waits until it is opened). A view with nothing
/// to page (no product picked) has none.
bool _more(PagedViewState s) => s.hasMore;

/// The bug page's list (`bugs`), else the task page's: the board's columns,
/// filtered as the board shows them, laid out as bands.
final zentaoListProvider = Provider.autoDispose.family<ZenTaoList<Enum>, bool>((
  ref,
  bugs,
) {
  final columns = bugs
      ? [
          for (final col in ref.watch(zentaoBugBoardProvider).columns)
            ZenTaoListColumnRows<Enum>(
              column: col.column,
              tickets: col.tickets,
              more: _more(ref.watch(zentaoBugColumnStreamProvider(col.column))),
            ),
        ]
      : [
          for (final col in ref.watch(zentaoTaskBoardProvider).columns)
            ZenTaoListColumnRows<Enum>(
              column: col.column,
              tickets: col.tickets,
              more: _more(
                ref.watch(zentaoTaskColumnStreamProvider(col.column)),
              ),
            ),
        ];
  return const BuildZenTaoListBands()(
    ZenTaoListQuery(
      columns: columns,
      group: ref.watch(zentaoListGroupProvider(bugs)).group,
      sort: ref.watch(boardSortProvider),
    ),
  );
});
