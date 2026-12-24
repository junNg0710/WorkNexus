import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/domain/adapters/zentao_workflow_service.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/zentao_board_status.dart';
import '../../../../core/domain/value_objects/zentao_bug_column.dart';
import '../../../../core/error/result.dart';
import '../../../../core/navigation/ticket_sequence.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../core/widgets/celebration_overlay.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../../../shared/board/presentation/widgets/board_column_frame.dart';
import '../../../../shared/board/presentation/widgets/board_folded_column.dart';
import '../../../../shared/board/presentation/widgets/paged_column_footer.dart';
import '../../../../shared/board/presentation/widgets/ticket_card_drag_feedback.dart';
import '../../domain/usecases/build_zentao_bug_board.dart';
import '../detail/non_fix_resolution_dialog.dart';
import '../providers/zentao_bug_streams.dart';
import 'zentao_board_card.dart';
import 'zentao_bug_column_footer.dart';
import 'zentao_bug_column_parts.dart';

/// One draggable status column on the ZenTao bug board. Dropping a card here
/// runs the matching bug transition (confirm / activate / resolve).
class ZenTaoBugColumnCard extends ConsumerStatefulWidget {
  const ZenTaoBugColumnCard({
    super.key,
    required this.column,
    required this.width,
    required this.folded,
    required this.onFold,
  });

  final ZenTaoBugBoardColumn column;
  final double width;

  /// Shown as a strip, which still takes a dropped card.
  final bool folded;
  final VoidCallback onFold;

  @override
  ConsumerState<ZenTaoBugColumnCard> createState() =>
      _ZenTaoBugColumnCardState();
}

class _ZenTaoBugColumnCardState extends ConsumerState<ZenTaoBugColumnCard> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    final col = widget.column;
    // "+" only for what the server said; the footer also while the view can
    // still load (its first page, by itself) or shows a failure to retry.
    final (:more, :footer) = ref.watch(
      zentaoBugColumnStreamProvider(col.column).select(
        (s) => (more: s.showsMore, footer: s.hasMore || s.failure != null),
      ),
    );
    final (label, color) = bugColumnVisual(context, col.column);
    final l = AppL10n.of(context);
    return DragTarget<Ticket>(
      onWillAcceptWithDetails: (details) {
        final accepted = _canDrop(details.data, col.column);
        if (accepted) setState(() => _over = true);
        return accepted;
      },
      onLeave: (_) => setState(() => _over = false),
      onAcceptWithDetails: (details) async {
        setState(() => _over = false);
        await _handleDrop(details.data, col.column);
      },
      builder: (context, _, _) => widget.folded
          ? BoardFoldedColumn(
              flat: true,
              highlighted: _over,
              dot: BoardColumnDot(color, size: context.sizes.boardColumnDot),
              label: label,
              badge: PagedColumnCount(col.count, more: more, plain: true),
              onOpen: widget.onFold,
            )
          : TicketSequence(
              ids: [for (final t in col.tickets) t.id],
              child: BoardColumnFrame(
                flat: true,
                width: widget.width,
                onFold: widget.onFold,
                side: switch (col.column) {
                  ZenTaoBugColumn.confirmedToFix => l.boardSideToFix,
                  ZenTaoBugColumn.resolvedVerify => l.boardSideToVerify,
                  _ => '',
                },
                highlighted: _over,
                dot: BoardColumnDot(color, size: context.sizes.boardColumnDot),
                label: label,
                badge: PagedColumnCount(col.count, more: more, plain: true),
                itemCount: col.tickets.length + (footer ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i == col.tickets.length) {
                    return ZenTaoBugColumnFooter(column: col.column);
                  }
                  final ticket = col.tickets[i];
                  return Draggable<Ticket>(
                    key: ValueKey(ticket.id),
                    data: ticket,
                    feedback: TicketCardDragFeedback(
                      child: ZenTaoBoardCard(ticket),
                    ),
                    childWhenDragging: Opacity(
                      opacity: 0.35,
                      child: ZenTaoBoardCard(ticket),
                    ),
                    child: ZenTaoBoardCard(ticket),
                  );
                },
              ),
            ),
    );
  }

  bool _canDrop(Ticket ticket, ZenTaoBugColumn target) {
    final current = zentaoBugColumnFor(ticket);
    if (current == target) return false;
    return switch (target) {
      // ZenTao has no "un-confirm": nothing can move back into New/Unconfirmed.
      ZenTaoBugColumn.newUnconfirmed => false,
      // Reachable two ways: confirming a New/Unconfirmed bug (confirmed = 1), or
      // reopening a resolved/closed bug (activate) — a reopened bug is active
      // AND still confirmed. Either way it lands active in Confirmed/To Fix.
      ZenTaoBugColumn.confirmedToFix =>
        current == ZenTaoBugColumn.newUnconfirmed ||
            current == ZenTaoBugColumn.resolvedVerify ||
            current == ZenTaoBugColumn.postponed ||
            current == ZenTaoBugColumn.nonFix ||
            current == ZenTaoBugColumn.closed,
      // Resolving is allowed from any non-resolved state.
      ZenTaoBugColumn.resolvedVerify ||
      ZenTaoBugColumn.postponed ||
      ZenTaoBugColumn.nonFix => true,
      ZenTaoBugColumn.closed => false,
    };
  }

  Future<void> _handleDrop(Ticket ticket, ZenTaoBugColumn target) async {
    if (target == ZenTaoBugColumn.confirmedToFix) {
      // A New/Unconfirmed bug is confirmed (confirmed = 1); a resolved/closed
      // one is reopened (activate). Both land active in Confirmed/To Fix.
      if (zentaoBugColumnFor(ticket) == ZenTaoBugColumn.newUnconfirmed) {
        await _confirm(ticket);
      } else {
        await _activate(ticket);
      }
      return;
    }

    final resolution = switch (target) {
      ZenTaoBugColumn.resolvedVerify => 'fixed',
      ZenTaoBugColumn.postponed => 'postponed',
      ZenTaoBugColumn.nonFix => await showDialog<String>(
        context: context,
        builder: (_) => const NonFixResolutionDialog(),
      ),
      ZenTaoBugColumn.newUnconfirmed ||
      ZenTaoBugColumn.confirmedToFix ||
      ZenTaoBugColumn.closed => null,
    };
    if (resolution == null || !mounted) return;

    final l = AppL10n.of(context);
    ref.read(ticketActionPendingProvider.notifier).start(ticket.id);
    final Result<void> result;
    try {
      result = await getIt<ZenTaoWorkflowService>().resolveBug(
        ticket,
        resolution: resolution,
        build: 'trunk',
      );
    } finally {
      ref.read(ticketActionPendingProvider.notifier).finish(ticket.id);
    }
    if (!mounted) return;
    // Dropped into Resolved / Verify: the bug is fixed.
    if (result.isOk && target == ZenTaoBugColumn.resolvedVerify) {
      ref.read(celebrationProvider.notifier).celebrate();
    }
    final label = zentaoBugResolutionLabels[resolution] ?? resolution;
    showAppSnack(context, switch (result) {
      Ok() => l.boardBugResolvedAs(label),
      Err(:final failure) => l.boardBugResolveFailed(failure.message),
    }, isError: !result.isOk);
  }

  Future<void> _activate(Ticket ticket) async {
    final l = AppL10n.of(context);
    ref.read(ticketActionPendingProvider.notifier).start(ticket.id);
    final Result<void> result;
    try {
      // A reopened bug is active + confirmed → it lands in Confirmed/To Fix
      // (activateBug's default optimistic status).
      result = await getIt<ZenTaoWorkflowService>().activateBug(
        ticket,
        build: 'trunk',
      );
    } finally {
      ref.read(ticketActionPendingProvider.notifier).finish(ticket.id);
    }
    if (!mounted) return;
    showAppSnack(context, switch (result) {
      Ok() => l.boardBugActivated,
      Err(:final failure) => l.boardBugActivateFailed(failure.message),
    }, isError: !result.isOk);
  }

  Future<void> _confirm(Ticket ticket) async {
    final l = AppL10n.of(context);
    ref.read(ticketActionPendingProvider.notifier).start(ticket.id);
    final Result<void> result;
    try {
      // Confirming keeps the bug active + assigned to me → it lands in
      // Confirmed/To Fix (confirmBug's optimistic status).
      result = await getIt<ZenTaoWorkflowService>().confirmBug(ticket);
    } finally {
      ref.read(ticketActionPendingProvider.notifier).finish(ticket.id);
    }
    if (!mounted) return;
    showAppSnack(context, switch (result) {
      Ok() => l.boardBugConfirmed,
      Err(:final failure) => l.boardBugConfirmFailed(failure.message),
    }, isError: !result.isOk);
  }
}
