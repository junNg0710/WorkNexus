import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/zentao_board_providers.dart';
import 'zentao_board_lanes.dart';
import 'zentao_bug_column_card.dart';
import 'zentao_bulk_bar.dart';

/// The ZenTao bug Kanban board. Every column starts open (see
/// [ZenTaoBoardLanes]); Closed loads only while it is open.
class ZenTaoBugBoardView extends ConsumerWidget {
  const ZenTaoBugBoardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(zentaoBugBoardProvider);
    final columns = {for (final c in board.columns) 'bug:${c.column.name}': c};

    return ZenTaoBoardBulkLayer(
      tickets: [for (final col in board.columns) ...col.tickets],
      bugs: true,
      child: ZenTaoBoardLanes(
        lanes: [for (final col in board.columns) 'bug:${col.column.name}'],
        lane:
            (context, id, {required width, required folded, required onFold}) =>
                ZenTaoBugColumnCard(
                  column: columns[id]!,
                  width: width,
                  folded: folded,
                  onFold: onFold,
                ),
      ),
    );
  }
}
