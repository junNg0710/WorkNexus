import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/value_objects/zentao_task_column.dart';
import '../../../../core/navigation/ticket_sequence.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/presentation/widgets/board_column_frame.dart';
import '../../../../shared/board/presentation/widgets/board_folded_column.dart';
import '../../../../shared/board/presentation/widgets/paged_column_footer.dart';
import '../../domain/usecases/build_zentao_task_board.dart';
import '../providers/zentao_board_providers.dart';
import '../providers/zentao_task_streams.dart';
import 'zentao_board_card.dart';
import 'zentao_board_lanes.dart';
import 'zentao_bulk_bar.dart';
import 'zentao_task_column_parts.dart';

/// The ZenTao task Kanban board. Every column starts open (see
/// [ZenTaoBoardLanes]).
class ZenTaoTaskBoardView extends ConsumerWidget {
  const ZenTaoTaskBoardView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(zentaoTaskBoardProvider);
    final columns = {for (final c in board.columns) 'task:${c.column.name}': c};

    return ZenTaoBoardBulkLayer(
      tickets: [for (final col in board.columns) ...col.tickets],
      bugs: false,
      child: ZenTaoBoardLanes(
        lanes: [for (final col in board.columns) 'task:${col.column.name}'],
        lane:
            (context, id, {required width, required folded, required onFold}) =>
                _TaskColumn(
                  column: columns[id]!,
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
    // "+" only for what the server said; the footer also while the view can
    // still load (its first page, by itself) or shows a failure to retry.
    final (:more, :footer) = ref.watch(
      zentaoTaskColumnStreamProvider(column.column).select(
        (s) => (more: s.showsMore, footer: s.hasMore || s.failure != null),
      ),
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
    return TicketSequence(
      ids: [for (final t in column.tickets) t.id],
      child: BoardColumnFrame(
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
        itemCount: column.tickets.length + (footer ? 1 : 0),
        itemBuilder: (context, i) => i == column.tickets.length
            ? ZenTaoTaskColumnFooter(
                column: column.column,
                visible: column.tickets.length,
              )
            : ZenTaoBoardCard(
                column.tickets[i],
                key: ValueKey(column.tickets[i].id),
              ),
      ),
    );
  }

  static String _hours(double h) =>
      h == h.roundToDouble() ? '${h.round()}' : '${(h * 10).round() / 10}';
}
