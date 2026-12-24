import 'package:flutter/material.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/domain/usecases/find_ticket_due.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/semantic.dart';
import '../../../../core/util/labels.dart';
import '../../../../core/util/priority_labels.dart';
import '../../../../core/util/ticket_due_label.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../core/util/zentao_labels.dart';
import '../../../../core/widgets/priority_bars.dart';
import '../../../../core/widgets/tinted_pill.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/zentao_list_column.dart';
import '../util/zentao_list_format.dart';
import '../widgets/zentao_card_people.dart';
import 'zentao_list_status_cell.dart';

/// [ticket]'s cell under [column] in a list row; [ring] is the row's fill,
/// cut round the faces of its people.
class ZenTaoListCell extends StatelessWidget {
  const ZenTaoListCell({
    super.key,
    required this.ticket,
    required this.column,
    required this.ring,
  });

  final Ticket ticket;
  final ZenTaoListColumn column;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final entity = ticket.providerEntity;
    return switch (column) {
      ZenTaoListColumn.status => ZenTaoListStatusCell(ticket),
      ZenTaoListColumn.severity => _SeverityCell(ticket),
      ZenTaoListColumn.priority => _PriorityCell(ticket),
      ZenTaoListColumn.people => Align(
        alignment: Alignment.centerLeft,
        child: ZenTaoCardPeople(ticket: ticket, ring: ring),
      ),
      ZenTaoListColumn.hours => _HoursCell(ticket),
      ZenTaoListColumn.due => _DueCell(ticket),
      ZenTaoListColumn.type => _TextCell(switch (entity) {
        ZenTaoBugEntity(:final bugType) => zentaoBugTypeLabel(bugType),
        ZenTaoTaskEntity(:final taskType) => zentaoTaskTypeLabel(taskType),
        _ => null,
      }),
      ZenTaoListColumn.resolution => _TextCell(switch (entity) {
        ZenTaoBugEntity(:final resolution) => ticketResolutionLabel(
          l,
          resolution,
        ),
        _ => null,
      }),
      ZenTaoListColumn.sprint => _TextCell(switch (entity) {
        ZenTaoTaskEntity(:final executionName) => executionName,
        _ => null,
      }),
      ZenTaoListColumn.updated => _TextCell(switch (ticket.updatedAt) {
        final at? => zenTaoListAge(l, at, DateTime.now()),
        null => null,
      }),
    };
  }
}

class _SeverityCell extends StatelessWidget {
  const _SeverityCell(this.ticket);

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final level = ticket.severity;
    final color = severityColor(c, level);
    final name = zentaoSeverityLabel(level);
    if (level == null || color == null || name == null) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Tooltip(
        message: AppL10n.of(context).ticketSeverityName(level, name),
        waitDuration: const Duration(milliseconds: 400),
        child: TintedPill(
          color: color,
          label: severityCode(level),
          bordered: false,
        ),
      ),
    );
  }
}

class _PriorityCell extends StatelessWidget {
  const _PriorityCell(this.ticket);

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    if (!hasExplicitPriority(ticket)) return const SizedBox.shrink();
    final l = AppL10n.of(context);
    final level = ticket.priority.level + 1;
    final name = l.ticketPriorityName(level, priorityName(l, ticket.priority));
    return Row(
      spacing: context.spacing.md,
      children: [
        PriorityBars(ticket.priority, label: name),
        Text(
          priorityCode(ticket.priority),
          style: context.typography.listCell.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// A task's hours logged of all it takes, over a bar of how far along.
class _HoursCell extends StatelessWidget {
  const _HoursCell(this.ticket);

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final (logged, left) = switch (ticket.providerEntity) {
      ZenTaoTaskEntity(:final consumed, :final left) => (
        consumed ?? 0,
        left ?? 0,
      ),
      _ => (0.0, 0.0),
    };
    final sum = logged + left;
    final c = context.colors;
    final z = context.sizes;
    final bar = BorderRadius.circular(z.listHoursBar);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.spacing.xxs,
      children: [
        Text(
          AppL10n.of(
            context,
          ).listHoursOf(zenTaoListHours(logged), zenTaoListHours(sum)),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.typography.bodySm.copyWith(color: c.textSecondary),
        ),
        Container(
          height: z.listHoursBar,
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(color: c.borderStrong, borderRadius: bar),
          child: FractionallySizedBox(
            widthFactor: sum > 0 ? (logged / sum).clamp(0, 1) : 0,
            child: DecoratedBox(
              decoration: BoxDecoration(color: c.accent, borderRadius: bar),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ],
    );
  }
}

/// When it is due; red and heavier once late, orange on the day.
class _DueCell extends StatelessWidget {
  const _DueCell(this.ticket);

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final due = const FindTicketDue()(ticket, now: now);
    if (due == null) return const SizedBox.shrink();
    final c = context.colors;
    final label = ticketDueLabel(
      AppL10n.of(context),
      Localizations.localeOf(context).toString(),
      due,
      open: const DescribeTicketFlow()(ticket)?.open ?? true,
      now: now,
    );
    final style = context.typography.listCell;
    return Text(
      label.text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: switch (label.tone) {
        TicketDueTone.late => style.copyWith(
          color: c.error,
          fontWeight: FontWeight.w600,
        ),
        TicketDueTone.soon => style.copyWith(color: c.caution),
        TicketDueTone.plain => style.copyWith(color: c.textSecondary),
      },
    );
  }
}

class _TextCell extends StatelessWidget {
  const _TextCell(this.text);

  final String? text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text ?? '',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.typography.listCell.copyWith(
        color: context.colors.textSecondary,
      ),
    );
  }
}
