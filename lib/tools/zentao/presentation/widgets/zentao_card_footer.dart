import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/domain/usecases/find_ticket_due.dart';
import '../../../../core/domain/value_objects/unified_status.dart';
import '../../../../core/navigation/person_chip.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/ticket_due_label.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/zentao_quiet_columns.dart';
import '../providers/zentao_card_extras_provider.dart';
import 'zentao_card_people.dart';

/// A card's last line: when it is due, how far its subtasks are, why a bug
/// was not fixed, and what the Display menu adds; the faces of its people at
/// the end. [ring] is the card's own colour, cut round each face.
class ZenTaoCardFooter extends ConsumerWidget {
  const ZenTaoCardFooter({super.key, required this.ticket, required this.ring});

  final Ticket ticket;
  final Color ring;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final extras = ref.watch(zentaoCardExtrasProvider);
    final style = context.typography.bodySm.copyWith(color: c.textSecondary);
    final now = DateTime.now();
    final open = const DescribeTicketFlow()(ticket)?.open ?? true;
    final due = open ? const FindTicketDue()(ticket, now: now) : null;
    final dueLabel = due == null
        ? null
        : ticketDueLabel(
            l,
            Localizations.localeOf(context).toString(),
            due,
            open: open,
            now: now,
          );
    final entity = ticket.providerEntity;
    final subtasks = switch (entity) {
      ZenTaoTaskEntity(:final subtasks) when subtasks.isNotEmpty => subtasks,
      _ => null,
    };
    final why = switch (entity) {
      ZenTaoBugEntity(:final resolution?)
          when ticket.providerStatus == 'resolved' &&
              !zenTaoPlainResolutions.contains(resolution) =>
        ticketResolutionLabel(l, resolution),
      _ => null,
    };
    final left = switch (entity) {
      ZenTaoTaskEntity(:final left?) when open && left > 0 => left,
      _ => null,
    };
    final updated = ticket.updatedAt;
    final assignee = ticket.assignee;
    final nameOf = ref.watch(personNameBuilderProvider);

    final items = <Widget>[
      if (dueLabel != null)
        _Item(
          icon: LucideIcons.clock300,
          text: dueLabel.text,
          style: switch (dueLabel.tone) {
            TicketDueTone.late => style.copyWith(
              color: c.error,
              fontWeight: FontWeight.w600,
            ),
            TicketDueTone.soon => style.copyWith(color: c.caution),
            TicketDueTone.plain => style,
          },
        ),
      if (subtasks != null)
        _Item(
          icon: LucideIcons.listTree300,
          text: l.ticketSubtasksDone(
            subtasks.where((t) => t.status == UnifiedStatus.done).length,
            subtasks.length,
          ),
          style: style,
        ),
      if (why != null) Text(why, style: style),
      if (extras.contains(ZenTaoCardExtra.hoursLeft) && left != null)
        Text(l.taskHoursLeft(_hours(left)), style: style),
      if (extras.contains(ZenTaoCardExtra.updated) && updated != null)
        Text(_ago(l, updated, now), style: style),
    ];
    final name = extras.contains(ZenTaoCardExtra.assignee) ? assignee : null;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: context.sizes.boardFace),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: context.spacing.md,
          children: [
            Expanded(
              child: Wrap(
                spacing: context.spacing.xl,
                runSpacing: context.spacing.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: items,
              ),
            ),
            if (name != null)
              // As long as it is, up to a third of the card.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: constraints.maxWidth / 3),
                child: switch (nameOf) {
                  final nameOf? => nameOf(
                    context,
                    accountId: ticket.accountId,
                    name: name,
                    style: style,
                  ),
                  null => Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                },
              ),
            ZenTaoCardPeople(ticket: ticket, ring: ring),
          ],
        ),
      ),
    );
  }

  static String _hours(double h) =>
      h == h.roundToDouble() ? '${h.round()}' : '${(h * 100).round() / 100}';

  /// "5m ago", "3h ago", "2d ago".
  static String _ago(AppL10n l, DateTime at, DateTime now) {
    final d = now.difference(at);
    if (d.inHours < 1) return l.minutesAgo(d.inMinutes < 1 ? 1 : d.inMinutes);
    if (d.inDays < 1) return l.hoursAgo(d.inHours);
    return l.daysAgo(d.inDays);
  }
}

/// One fact on the last line, with its glyph.
class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.text, required this.style});

  final IconData icon;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: context.spacing.xs,
      children: [
        Icon(icon, size: context.sizes.iconSm, color: style.color),
        Text(text, style: style),
      ],
    );
  }
}
