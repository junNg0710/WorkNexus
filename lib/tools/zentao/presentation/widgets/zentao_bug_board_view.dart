import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/value_objects/zentao_bug_column.dart';
import '../../../../shared/board/domain/entities/paged_view_state.dart';
import '../../domain/value_objects/zentao_bug_stream.dart';
import '../providers/zentao_board_providers.dart';
import '../providers/zentao_bug_streams.dart';
import 'zentao_board_lanes.dart';
import 'zentao_bug_column_card.dart';
import 'zentao_bulk_bar.dart';

/// The ZenTao bug Kanban board; the table is `ZenTaoBugTableView`.
/// Postponed, Non-fix and Closed start folded, as does a column with nothing
/// in it; Closed loads only once it is opened.
class ZenTaoBugBoardView extends ConsumerWidget {
  const ZenTaoBugBoardView({super.key});

  static const _foldedAtFirst = {
    ZenTaoBugColumn.postponed,
    ZenTaoBugColumn.nonFix,
    ZenTaoBugColumn.closed,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(zentaoBugBoardProvider);
    final streams = ref.watch(zentaoBugStreamsProvider);
    final related = ref.watch(zentaoBugRelatedProvider);
    final columns = {for (final c in board.columns) 'bug:${c.column.name}': c};

    return ZenTaoBoardBulkLayer(
      tickets: [for (final col in board.columns) ...col.tickets],
      bugs: true,
      child: ZenTaoBoardLanes(
        lanes: [
          for (final col in board.columns)
            (
              id: 'bug:${col.column.name}',
              stream:
                  streams[ZenTaoBugStream.of(col.column, related: related)] ??
                  const PagedViewState(),
              foldedAtFirst: _foldedAtFirst.contains(col.column),
            ),
        ],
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
