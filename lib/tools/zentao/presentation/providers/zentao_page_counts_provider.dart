import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/board/domain/entities/filter_state.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../domain/usecases/build_zentao_bug_board.dart';
import '../../domain/usecases/build_zentao_task_board.dart';
import '../../domain/usecases/count_zentao_open_and_late.dart';
import '../../domain/value_objects/zentao_bug_stream.dart';
import 'zentao_board_providers.dart';
import 'zentao_bug_streams.dart';
import 'zentao_task_streams.dart';

/// The bug page's ([bugs]) or the task page's open and late tickets, over
/// every ticket loaded for its product or execution whatever the filters;
/// null while it has none.
final zentaoPageCountsProvider = Provider.autoDispose
    .family<ZenTaoPageCounts?, bool>((ref, bugs) {
      final query = ref.watch(boardQueryProvider);
      final every = query.withFilter(
        FilterState(workspaceId: query.filter.workspaceId),
      );
      final int? serverOpen;
      final tickets = bugs
          ? [
              for (final c in const BuildZenTaoBugBoard()(every).columns)
                ...c.tickets,
            ]
          : [
              for (final c in const BuildZenTaoTaskBoard()(every).columns)
                ...c.tickets,
            ];
      if (bugs) {
        serverOpen = CountZenTaoOpenAndLate.serverOpenBugs(
          ref.watch(zentaoBugStreamsProvider)[ZenTaoBugStream.unresolved],
          related: ref.watch(zentaoBugRelatedProvider),
        );
      } else {
        serverOpen = CountZenTaoOpenAndLate.serverOpenTasks(
          ref.watch(zentaoTaskStreamsProvider),
        );
      }
      return const CountZenTaoOpenAndLate()(
        tickets,
        now: query.now,
        serverOpen: serverOpen,
      );
    });
