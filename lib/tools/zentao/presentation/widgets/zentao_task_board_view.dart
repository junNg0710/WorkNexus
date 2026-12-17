import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/value_objects/zentao_task_column.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../../../shared/board/presentation/widgets/board_column_frame.dart';
import '../../../../shared/board/presentation/widgets/board_folded_column.dart';
import '../../../../shared/board/presentation/widgets/paged_column_footer.dart';
import '../../domain/usecases/build_zentao_task_board.dart';
import '../../domain/value_objects/zentao_quiet_columns.dart';
import '../providers/zentao_board_providers.dart';
import '../providers/zentao_task_streams.dart';
import 'zentao_board_card.dart';
import 'zentao_board_lanes.dart';
import 'zentao_bulk_bar.dart';
import 'zentao_task_column_parts.dart';

/// The ZenTao task Kanban board. Closed and Canceled start folded while they
/// hold tickets (see [ZenTaoBoardLanes]).
class ZenTaoTaskBoardView extends ConsumerWidget {
  const ZenTaoTaskBoardView({super.key, required this.look});

  /// The board it is and whether its columns' first looks can be kept.
  final ZenTaoBoardLook look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(zentaoTaskBoardProvider);
    final columns = {for (final c in board.columns) 'task:${c.column.name}': c};

    return ZenTaoBoardBulkLayer(
      tickets: [for (final col in board.columns) ...col.tickets],
      bugs: false,
      child: ZenTaoBoardLanes(
        lanes: [
          for (final col in board.columns)
            (
              id: 'task:${col.column.name}',
              count: col.count,
              view: ref.watch(zentaoTaskColumnStreamProvider(col.column)),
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
            }) => _TaskColumn(
              column: columns[lane.id]!,
              width: width,
              folded: folded,
              onFold: onFold,
            ),
      ),
    );
  }
}

/// One status column; its end loads the next page of the column's status view
/// while the view has more.
class _TaskColumn extends ConsumerWidget {
  const _TaskColumn({
    required this.column,
    required this.width,
    required this.folded,
    required this.onFold,
  });

  final ZenTaoTaskBoardColumn column;
  final double width;
  final bool folded;
  final VoidCallback onFold;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final more = ref.watch(
      zentaoTaskColumnStreamProvider(column.column).select((s) => s.hasMore),
    );
    final (label, color) = taskColumnVisual(context, column.column);
    final badge = PagedColumnCount(column.count, more: more, plain: true);
    final dot = BoardColumnDot(color, size: context.sizes.boardColumnDot);
    if (folded) {
      return BoardFoldedColumn(
        flat: true,
        dot: dot,
        label: label,
        badge: badge,
        onOpen: onFold,
      );
    }
    // A parent's hours are its subtasks', which are on the board too.
    final left = column.tickets.fold<double>(
      0,
      (sum, t) => switch (t.providerEntity) {
        ZenTaoTaskEntity(:final left?, isParent: false) => sum + left,
        _ => sum,
      },
    );
    return BoardColumnFrame(
      flat: true,
      width: width,
      onFold: onFold,
      dot: dot,
      label: label,
      badge: badge,
      side: switch (column.column) {
        ZenTaoTaskColumn.notStarted ||
        ZenTaoTaskColumn.inProgress ||
        ZenTaoTaskColumn.paused when left > 0 => l.taskHoursLeft(
          '${_hours(left)}${more ? '+' : ''}',
        ),
        ZenTaoTaskColumn.doneVerify => l.boardSideToVerify,
        _ => '',
      },
      itemCount: column.tickets.length + (more ? 1 : 0),
      itemBuilder: (context, i) => i == column.tickets.length
          ? ZenTaoTaskColumnFooter(
              column: column.column,
              visible: column.tickets.length,
            )
          : ZenTaoBoardCard(
              column.tickets[i],
              key: ValueKey(column.tickets[i].id),
            ),
    );
  }

  static String _hours(double h) =>
      h == h.roundToDouble() ? '${h.round()}' : '${(h * 10).round() / 10}';
}
