import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/value_objects/zentao_bug_column.dart';
import '../../../../core/domain/value_objects/zentao_task_column.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/inline_status.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/domain/entities/paged_view_state.dart';
import '../../../../shared/board/domain/value_objects/paging_policy.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../domain/value_objects/zentao_bug_stream.dart';
import '../providers/zentao_board_providers.dart';
import '../providers/zentao_bug_streams.dart';
import '../providers/zentao_bug_view_visible_provider.dart';
import '../providers/zentao_task_streams.dart';

/// Where a band's rows end while the view behind [column] has more pages:
/// how far it has got and a button for the next pages, a spinner while they
/// load, a retry when one failed. Its first page loads by itself once the
/// band is open and has scrolled into reach (Closed waits for that).
class ZenTaoListBandEnd extends ConsumerWidget {
  const ZenTaoListBandEnd({super.key, required this.column});

  /// A bug or a task column.
  final Enum column;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final related = ref.watch(zentaoBugRelatedProvider);
    final (stream, load, retry) = switch (column) {
      final ZenTaoBugColumn col => _bugPaging(ref, col, related),
      final ZenTaoTaskColumn col => _taskPaging(ref, col),
      _ => (const PagedViewState(hasMore: false), () {}, () {}),
    };
    // A failed refresh of a view that had every page still offers its retry.
    if (!stream.hasMore && stream.failure == null) {
      return const SizedBox.shrink();
    }
    final l = AppL10n.of(context);
    final s = context.spacing;
    final c = context.colors;
    final soft = context.typography.secondary.copyWith(color: c.textSecondary);
    if (stream.failure != null) {
      return _Line(
        note: AppInlineNote(
          text: column is ZenTaoBugColumn
              ? l.bugTabLoadFailed
              : l.taskColumnLoadFailed,
          isError: true,
        ),
        action: l.retry,
        onPressed: retry,
      );
    }
    if (stream.loading || !stream.started) {
      if (!stream.started && stream.canLoadMore) {
        WidgetsBinding.instance.addPostFrameCallback((_) => load());
      }
      // Rows from the database are on screen: the first page changes them
      // in place, with nothing drawn while it comes.
      final cached = ref.watch(
        scopedTicketsProvider.select((t) => t.isNotEmpty),
      );
      if (!stream.started && cached) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: s.lg, vertical: s.xl),
        child: Row(
          spacing: s.lg,
          children: [
            const AppInlineSpinner(),
            Text(l.listLoadingMore, style: soft),
          ],
        ),
      );
    }
    final scanned = math.min(stream.page * kPagedViewPageSize, stream.total);
    final narrowed = ref.watch(
      filterStateProvider.select((f) => f.narrowsTickets),
    );
    return _Line(
      note: Text(
        narrowed
            ? l.pagedScanned(scanned, stream.total)
            : l.listShown(scanned, stream.total),
        style: soft,
      ),
      action: l.pagedLoadMore,
      onPressed: load,
    );
  }

  (PagedViewState, VoidCallback, VoidCallback) _bugPaging(
    WidgetRef ref,
    ZenTaoBugColumn col,
    bool related,
  ) {
    final view = ZenTaoBugStream.of(col, related: related);
    final visible = ref.watch(zentaoBugViewVisibleProvider(view));
    final controller = ref.read(zentaoBugStreamsProvider.notifier);
    return (
      ref.watch(zentaoBugColumnStreamProvider(col)),
      () => controller.loadMore(view, visible: visible),
      () => controller.retry(view),
    );
  }

  (PagedViewState, VoidCallback, VoidCallback) _taskPaging(
    WidgetRef ref,
    ZenTaoTaskColumn col,
  ) {
    final visible = ref.watch(
      zentaoTaskBoardProvider.select(
        (board) =>
            board.columns.where((c) => c.column == col).firstOrNull?.count ?? 0,
      ),
    );
    final controller = ref.read(zentaoTaskStreamsProvider.notifier);
    return (
      ref.watch(zentaoTaskColumnStreamProvider(col)),
      () => controller.loadMore(col, visible: visible),
      () => controller.retry(col),
    );
  }
}

/// A note and a text button after it, set in from the rows' edge.
class _Line extends StatelessWidget {
  const _Line({
    required this.note,
    required this.action,
    required this.onPressed,
  });

  final Widget note;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return Padding(
      // Set in as far as the design's 36: the tick column and a little.
      padding: EdgeInsets.symmetric(
        horizontal: context.sizes.listTick + s.sm,
        vertical: s.sm,
      ),
      child: Row(
        spacing: s.md,
        children: [
          Flexible(child: note),
          AppButton.text(
            size: AppButtonSize.small,
            onPressed: onPressed,
            child: Text(action),
          ),
        ],
      ),
    );
  }
}
