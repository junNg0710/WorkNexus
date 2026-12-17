import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../domain/usecases/build_zentao_bug_board.dart';
import '../../domain/usecases/build_zentao_module_tree.dart';
import '../../domain/usecases/build_zentao_task_board.dart';
import '../../domain/value_objects/zentao_bug_browse_type.dart';
import 'task_module_names_provider.dart';
import 'zentao_board_providers.dart';

/// Whether the module tree hides modules with nothing open in them: yes at
/// first, as the 2.0 design rests on "Show empty modules". Kept for the
/// session, so it survives switching products and sections.
class ZenTaoHideEmptyModules extends Notifier<bool> {
  @override
  bool build() => true;

  void toggle() => state = !state;
}

final zentaoHideEmptyModulesProvider =
    NotifierProvider<ZenTaoHideEmptyModules, bool>(ZenTaoHideEmptyModules.new);

/// The module tree of the board on screen (the bug board's product when
/// [bugs], else the task board's execution) for the side panel, counted from
/// the open tickets the board would show with every filter but the module
/// one.
/// Loading or failed while the module names are.
final zentaoModuleTreeProvider = Provider.autoDispose
    .family<AsyncValue<ZenTaoModuleTree>, bool>((ref, bugs) {
      final query = ref.watch(boardQueryProvider);
      final picked = query.filter.modules;
      final hideEmpty = ref.watch(zentaoHideEmptyModulesProvider);
      final unpicked = query.withFilter(query.filter.copyWith(modules: {}));
      // Counted as the board shows them: its columns, so a view without
      // Closed does not count closed bugs.
      final List<Ticket> shown = bugs
          ? [
              for (final c in BuildZenTaoBugBoard(
                includeClosed:
                    ref.watch(zentaoBugTabProvider) == ZenTaoBugBrowseType.all,
                dueThisWeekOnly: ref.watch(zentaoDueThisWeekProvider(true)),
              )(unpicked).columns)
                ...c.tickets,
            ]
          : [
              for (final c in BuildZenTaoTaskBoard(
                dueThisWeekOnly: ref.watch(zentaoDueThisWeekProvider(false)),
              )(unpicked).columns)
                ...c.tickets,
            ];
      return ref
          .watch(zentaoBoardModuleNamesProvider(bugs))
          .whenData(
            (paths) => const BuildZenTaoModuleTree()(
              ZenTaoModuleTreeInput(
                paths: paths,
                tickets: shown,
                hideEmpty: hideEmpty,
                selected: picked.length == 1 ? picked.first : null,
              ),
            ),
          );
    });
