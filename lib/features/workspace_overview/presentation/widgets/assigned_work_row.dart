import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/ticket_sequence.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/semantic.dart';
import '../../../../core/util/calendar_days.dart';
import '../../../../core/widgets/badges.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../core/widgets/tinted_pill.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/assigned_work_item.dart';
import '../../domain/usecases/group_assigned_work.dart';
import '../util/my_work_status.dart';
import '../util/short_when.dart';
import '../util/work_urgency_look.dart';

/// A row in the assigned work: provider badge, key, title, what helps pick it
/// (the size of a change to review, priority, status), then its deadline or
/// age. Opens the ticket, and stays highlighted while it is open.
class AssignedWorkRow extends ConsumerWidget {
  const AssignedWorkRow({
    super.key,
    required this.item,
    required this.urgency,
    this.compact = false,
  });

  final AssignedWorkItem item;

  /// The group the row is in, which its deadline is coloured after.
  final WorkUrgency urgency;

  /// Little width: only the title and the deadline.
  final bool compact;

  static const double _keyWidth = 84;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final t = context.typography;
    final selected = ref.watch(
      openTicketIdProvider.select((id) => id == item.ticketId),
    );
    final priority = item.priority;
    return HoverSurface(
      onTap: () => ref
          .read(appNavProvider.notifier)
          .openTicket(item.ticketId, among: TicketSequence.of(context)),
      color: selected ? c.selectionFill : null,
      borderRadius: BorderRadius.circular(context.radii.sm),
      padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.md),
      child: Row(
        children: [
          ProviderBadge(item.provider),
          SizedBox(width: s.md),
          SizedBox(
            width: _keyWidth,
            child: Text(
              item.displayKey,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.monoSm.copyWith(color: c.textSecondary),
            ),
          ),
          SizedBox(width: s.sm),
          Expanded(
            child: Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodySm.copyWith(color: c.textPrimary),
            ),
          ),
          if (!compact) ...[
            if ((item.additions, item.deletions) case (
              final added?,
              final removed?,
            )) ...[
              SizedBox(width: s.md),
              _ChangeSize(added: added, removed: removed),
            ],
            if (priority != null) ...[
              SizedBox(width: s.md),
              PriorityTag(item.provider, priority),
            ],
            SizedBox(width: s.md),
            TintedPill(
              color: statusColor(c, item.status),
              label: assignedWorkStatusLabel(AppL10n.of(context), item),
            ),
          ],
          SizedBox(width: s.md),
          _When(item: item, urgency: urgency),
        ],
      ),
    );
  }
}

/// "+124 −38".
class _ChangeSize extends StatelessWidget {
  const _ChangeSize({required this.added, required this.removed});

  final int added;
  final int removed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '+$added',
            style: TextStyle(color: c.success),
          ),
          TextSpan(
            text: ' −$removed',
            style: TextStyle(color: c.error),
          ),
        ],
      ),
      style: context.typography.monoSm,
    );
  }
}

/// The deadline ("2 days late", "Due today", "3 days left", then the date),
/// or without one who wrote it and when it last changed.
class _When extends StatelessWidget {
  const _When({required this.item, required this.urgency});

  final AssignedWorkItem item;
  final WorkUrgency urgency;

  /// Fits the longest label in either language, so the pills line up.
  static const double _width = 128;

  /// Days ahead counted out; further off, the date says more.
  static const int _countedDays = 7;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pressing =
        item.due != null &&
        (urgency == WorkUrgency.overdue || urgency == WorkUrgency.today);
    return SizedBox(
      width: _width,
      child: Text(
        _text(context),
        textAlign: TextAlign.end,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.typography.caption.copyWith(
          color: pressing ? urgency.color(c) : c.textTertiary,
          fontWeight: pressing ? FontWeight.w600 : null,
        ),
      ),
    );
  }

  String _text(BuildContext context) {
    final l = AppL10n.of(context);
    if (item.due case final due?) {
      return switch (calendarDaysUntil(due, DateTime.now())) {
        final days when days < 0 => l.ticketDaysLate(-days),
        0 => l.workDueToday,
        final days when days <= _countedDays => l.dashboardDaysLeft(days),
        _ => l.dueRelative(
          DateFormat.MMMd(
            Localizations.localeOf(context).toString(),
          ).format(due.toLocal()),
        ),
      };
    }
    final age = shortWhen(context, item.updatedAt);
    final author = item.author;
    return urgency == WorkUrgency.review && author != null
        ? '$author, $age'
        : age;
  }
}
