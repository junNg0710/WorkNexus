import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/value_objects/zentao_task_column.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../../../shared/board/presentation/widgets/paged_column_footer.dart';
import '../providers/zentao_task_streams.dart';

/// A ZenTao task column's name and status-dot colour: the same words as a
/// task's steps everywhere else.
(String, Color) taskColumnVisual(
  BuildContext context,
  ZenTaoTaskColumn column,
) {
  final c = context.colors;
  final l = AppL10n.of(context);
  return switch (column) {
    ZenTaoTaskColumn.notStarted => (l.ticketStepNotStarted, c.textTertiary),
    ZenTaoTaskColumn.inProgress => (l.ticketStepDoing, c.caution),
    ZenTaoTaskColumn.paused => (l.ticketStepPaused, c.textSecondary),
    ZenTaoTaskColumn.doneVerify => (l.ticketStepDone, c.success),
    ZenTaoTaskColumn.closed => (l.ticketStepClosed, c.textTertiary),
    ZenTaoTaskColumn.canceled => (l.ticketStepCanceled, c.textTertiary),
  };
}

/// The end of a task status view that has more pages — a board column's, or
/// the task table's: loads the view's next pages.
class ZenTaoTaskColumnFooter extends ConsumerWidget {
  const ZenTaoTaskColumnFooter({
    super.key,
    required this.column,
    required this.visible,
  });

  final ZenTaoTaskColumn column;

  /// How many of the view's tasks are shown.
  final int visible;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(zentaoTaskStreamsProvider.notifier);
    return PagedColumnFooter(
      stream: ref.watch(zentaoTaskColumnStreamProvider(column)),
      visible: visible,
      filtered: ref.watch(filterStateProvider.select((f) => f.narrowsTickets)),
      errorText: AppL10n.of(context).taskColumnLoadFailed,
      onLoadMore: () => controller.loadMore(column, visible: visible),
      onRetry: () => controller.retry(column),
      // A switch to another product or execution draws its cards from the
      // database at once; their first page changes them in place.
      quietFirstPage: ref.watch(
        scopedTicketsProvider.select((t) => t.isNotEmpty),
      ),
    );
  }
}
