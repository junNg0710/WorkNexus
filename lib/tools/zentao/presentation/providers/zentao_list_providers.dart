import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/board/presentation/providers/board_sort_provider.dart';
import '../../domain/usecases/regroup_zentao_list_for_sort.dart';
import '../../domain/value_objects/zentao_list_column.dart';
import '../../domain/value_objects/zentao_list_group.dart';

// What a page's list shows is kept for the session, one per page (the bug
// page, else the task page): the settings table would need new columns.

/// How the page's list groups its rows: by status at first. Ordering by
/// status sets status grouping aside until another order is picked.
class ZenTaoListGroupNotifier extends Notifier<ZenTaoListGrouping> {
  ZenTaoListGroupNotifier(this.bugs);

  final bool bugs;

  @override
  ZenTaoListGrouping build() {
    const regroup = RegroupZenTaoListForSort();
    ref.listen(
      boardSortProvider.select((s) => s.field),
      (_, field) => state = regroup(state, field),
    );
    // The order is shared: one set to status elsewhere (the other page's
    // list) before this list was first shown sets its status grouping aside
    // too. Later changes come through the listener.
    return regroup((
      group: ZenTaoListGroup.status,
      loose: false,
    ), ref.read(boardSortProvider).field);
  }

  void pick(ZenTaoListGroup group) => state = (group: group, loose: false);
}

final zentaoListGroupProvider =
    NotifierProvider.family<ZenTaoListGroupNotifier, ZenTaoListGrouping, bool>(
      ZenTaoListGroupNotifier.new,
    );

/// The columns the reader turned on or off against what the list's width
/// shows: true on, false off.
class ZenTaoListColumnsNotifier extends Notifier<Map<ZenTaoListColumn, bool>> {
  ZenTaoListColumnsNotifier(this.bugs);

  final bool bugs;

  @override
  Map<ZenTaoListColumn, bool> build() => const {};

  void flip(ZenTaoListColumn column, {required bool shown}) =>
      state = {...state, column: !shown};
}

final zentaoListColumnsProvider =
    NotifierProvider.family<
      ZenTaoListColumnsNotifier,
      Map<ZenTaoListColumn, bool>,
      bool
    >(ZenTaoListColumnsNotifier.new);

/// The bands the reader folded or opened against how they start, by band
/// key: true folded, false open. The list keeps its own, apart from the
/// board's columns.
class ZenTaoListFoldNotifier extends Notifier<Map<String, bool>> {
  ZenTaoListFoldNotifier(this.bugs);

  final bool bugs;

  @override
  Map<String, bool> build() => const {};

  void flip(String band, {required bool folded}) =>
      state = {...state, band: !folded};
}

final zentaoListFoldProvider =
    NotifierProvider.family<ZenTaoListFoldNotifier, Map<String, bool>, bool>(
      ZenTaoListFoldNotifier.new,
    );
