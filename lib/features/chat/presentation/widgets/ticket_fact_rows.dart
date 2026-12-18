import 'package:flutter/material.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/contrast.dart';
import '../../../../core/util/ticket_due_label.dart' show TicketDueTone;
import '../../../../core/util/zentao_labels.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/describe_ticket_facts.dart';
import 'chat_style.dart';
import 'preview_ink.dart';
import 'ticket_fact_parts.dart';
import 'ticket_flow_labels.dart';

/// Under a ZenTao bug's or task's title: how bad and how urgent it is, its
/// module and kind, and when it is due; then where a bug happened and who
/// opened it, or how many hours a task has had and still needs. What ZenTao
/// did not say is left out, and a row with nothing to say too.
class TicketFactRows extends StatelessWidget {
  const TicketFactRows({super.key, required this.ticket, required this.facts});

  final Ticket ticket;
  final TicketFacts facts;

  /// How tall a row is, so a loading card can keep the room for both.
  static double rowHeight(BuildContext context) =>
      (MediaQuery.textScalerOf(
                context,
              ).scale(context.typography.bodySm.fontSize ?? 12) *
              kChatLineHeight)
          .ceilToDouble() +
      2 * context.spacing.xxs;

  /// Both rows and the room between them.
  static double heightOf(BuildContext context) =>
      2 * rowHeight(context) + context.spacing.sm;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final f = facts;
    final c = context.colors;
    final ink = PreviewInk.of(context);
    final s = context.spacing;
    final quiet = context.typography.bodySm.copyWith(color: ink.meta);
    final due = ticketDue(context, ticket);
    final type = f.bug
        ? zentaoBugTypeLabel(f.type)
        : zentaoTaskTypeLabel(f.type);
    final where = [
      ...f.systems.map(zentaoSystemLabel),
      if (f.browser case final browser?) zentaoBrowserLabel(browser),
      if (f.build case final build?)
        build == 'trunk' ? l.chatTicketTrunk : l.chatTicketBuild(build),
    ].join(', ');
    final opened = switch ((f.openedBy, f.openedAt)) {
      (final name?, final at?) => l.chatTicketOpenedAgo(
        name,
        l.chatTicketDaysAgo(_daysSince(at)),
      ),
      _ => null,
    };
    final hours = f.hours;
    Text quietText(String text, {Color? color, FontWeight? weight}) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: quiet.copyWith(color: color, fontWeight: weight),
    );
    final height = rowHeight(context);
    final dueText = due == null
        ? null
        : quietText(
            due.text,
            weight: due.tone == TicketDueTone.plain ? null : FontWeight.w500,
            color: switch (due.tone) {
              TicketDueTone.plain => null,
              TicketDueTone.soon => readableOn(
                c.warning,
                ink.fill,
                towards: ink.text,
              ),
              TicketDueTone.late => readableOn(
                c.error,
                ink.fill,
                towards: ink.text,
              ),
            },
          );
    final second = [
      if (hours != null) ...[
        TaskHoursBar(hours: hours),
        Flexible(
          child: quietText(
            l.chatTicketHours(_hours(hours.logged), _hours(hours.left)),
          ),
        ),
      ],
      if (where.isNotEmpty) Flexible(child: quietText(where)),
    ];
    final secondEnd = f.bug
        ? opened
        : (f.subtasks > 0 ? l.chatTicketSubtasks(f.subtasks) : null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: s.sm,
      children: [
        SizedBox(
          height: height,
          child: _Ends(
            start: [
              if (f.severity case final level?)
                TicketSeverityMark(level: level),
              TicketPriorityMark(priority: f.priority),
              if (f.module != null)
                Flexible(child: TicketModuleChip(ticket: ticket)),
              if (type != null) Flexible(child: quietText(type)),
            ],
            end: dueText,
          ),
        ),
        if (second.isNotEmpty || secondEnd != null)
          SizedBox(
            height: height,
            child: _Ends(
              start: second,
              end: secondEnd == null ? null : quietText(secondEnd),
            ),
          ),
      ],
    );
  }

  /// Whole days from [at] to today, by the calendar.
  static int _daysSince(DateTime at) {
    final now = DateTime.now();
    final from = DateTime.utc(at.year, at.month, at.day);
    final today = DateTime.utc(now.year, now.month, now.day);
    return today.difference(from).inDays.clamp(0, 99999);
  }

  static String _hours(double hours) => hours == hours.roundToDouble()
      ? hours.toStringAsFixed(0)
      : hours.toStringAsFixed(1);
}

/// A row's [start] at its left and [end] at its right; when they do not both
/// fit, each gives way down to half the row.
class _Ends extends StatelessWidget {
  const _Ends({required this.start, required this.end});

  final List<Widget> start;
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    final end = this.end;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: context.spacing.lg,
      children: [
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: context.spacing.lg,
            children: start,
          ),
        ),
        if (end != null) Flexible(child: end),
      ],
    );
  }
}
