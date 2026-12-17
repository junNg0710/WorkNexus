import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../domain/value_objects/zentao_quiet_columns.dart';
import '../providers/zentao_board_providers.dart';
import '../providers/zentao_bug_streams.dart';
import 'zentao_board_lanes.dart';
import 'zentao_bug_column_card.dart';
import 'zentao_bulk_bar.dart';

/// The ZenTao bug Kanban board. Postponed, Non-fix and Closed start folded
/// while they hold tickets (see [ZenTaoBoardLanes]).
/// Postponed, Non-fix and Closed start folded, as does a column with nothing
/// in it; Closed loads only once it is opened.
class ZenTaoBugBoardView extends ConsumerWidget {
  const ZenTaoBugBoardView({super.key, required this.look});

  /// The board it is and whether its columns' first looks can be kept.
  final ZenTaoBoardLook look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(zentaoBugBoardProvider);
    final columns = {for (final c in board.columns) 'bug:${c.column.name}': c};

    return ZenTaoBoardBulkLayer(
      tickets: [for (final col in board.columns) ...col.tickets],
      bugs: true,
      child: ZenTaoBoardLanes(
        lanes: [
          for (final col in board.columns)
            (
              id: 'bug:${col.column.name}',
              count: col.count,
              view: ref.watch(zentaoBugColumnStreamProvider(col.column)),
              foldedAtFirst: zenTaoQuietColumns.contains(col.column),
            ),
        ],
        look: look,
        shown: ref.watch(
          scopedTicketsProvider.select((t) => {for (final x in t) x.id}),
        ),
        lane:
            (
              context,
              lane, {
              required width,
              required folded,
              required onFold,
            }) => ZenTaoBugColumnCard(
              column: columns[lane.id]!,
              width: width,
              folded: folded,
              onFold: onFold,
            ),
      ),
    );
  }
}
