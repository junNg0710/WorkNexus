import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/app_segmented_tabs.dart';
import '../../../../l10n/app_localizations.dart';

import '../../../../shared/board/domain/value_objects/saved_view.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../domain/value_objects/zentao_bug_browse_type.dart';
import '../providers/zentao_board_providers.dart';

/// The views over a ZenTao page's tickets, the toolbar's first control.
enum ZenTaoQuickScope { all, related, dueThisWeek }

/// Which of [ZenTaoQuickScope] the bug page ([bugs]) or the task page is on.
ZenTaoQuickScope watchZenTaoQuickScope(WidgetRef ref, {required bool bugs}) {
  if (ref.watch(zentaoDueThisWeekProvider(bugs))) {
    return ZenTaoQuickScope.dueThisWeek;
  }
  return ref.watch(filterStateProvider.select((f) => f.savedView)) ==
          SavedView.related
      ? ZenTaoQuickScope.related
      : ZenTaoQuickScope.all;
}

/// Puts the bug page ([bugs]) or the task page on [scope]. Related to me is a
/// filter of its own: the other filters are set aside (the others bring them
/// back), the module picked in the side panel stays. Due this week looks
/// over the unclosed bugs: a closed one is never due.
void showZenTaoQuickScope(
  WidgetRef ref,
  ZenTaoQuickScope scope, {
  required bool bugs,
}) {
  final filter = ref.read(filterStateProvider.notifier);
  final related = scope == ZenTaoQuickScope.related;
  related ? filter.enterOwnView(SavedView.related) : filter.leaveOwnView();
  if (bugs) {
    ref
        .read(zentaoBugTabProvider.notifier)
        .set(
          related
              ? ZenTaoBugBrowseType.relatedToMe
              : ZenTaoBugBrowseType.unclosed,
        );
  }
  ref
      .read(zentaoDueThisWeekProvider(bugs).notifier)
      .set(scope == ZenTaoQuickScope.dueThisWeek);
}

/// The toolbar's tabs for the quick scopes, [current] on.
List<AppSegmentedTab> zenTaoQuickScopeTabs(
  BuildContext context,
  WidgetRef ref,
  ZenTaoQuickScope current, {
  required bool bugs,
}) {
  final l = AppL10n.of(context);
  return [
    for (final scope in ZenTaoQuickScope.values)
      AppSegmentedTab(
        label: switch (scope) {
          ZenTaoQuickScope.all => l.viewAll,
          ZenTaoQuickScope.related => l.relatedToMe,
          ZenTaoQuickScope.dueThisWeek => l.dueThisWeek,
        },
        active: scope == current,
        onTap: () => showZenTaoQuickScope(ref, scope, bugs: bugs),
      ),
  ];
}
