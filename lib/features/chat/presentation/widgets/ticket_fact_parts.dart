import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/priority.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/semantic.dart';
import '../../../../core/tools/tool_registry_provider.dart';
import '../../../../core/util/labels.dart';
import '../../../../core/util/zentao_labels.dart';
import '../../../../core/widgets/priority_bars.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/describe_ticket_facts.dart';
import 'preview_ink.dart';

/// A bug's severity: its colour as a small square, then "S1"; the full name
/// in a tooltip.
class TicketSeverityMark extends StatelessWidget {
  const TicketSeverityMark({super.key, required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final c = context.colors;
    final side = context.sizes.severityDot;
    final name = zentaoSeverityLabel(level);
    return _Level(
      tooltip: name == null ? null : l.ticketSeverityName(level, name),
      code: severityCode(level),
      mark: DecoratedBox(
        decoration: BoxDecoration(
          color: severityColor(c, level) ?? c.textTertiary,
          borderRadius: BorderRadius.circular(context.radii.dot),
        ),
        child: SizedBox.square(dimension: side),
      ),
    );
  }
}

/// A priority: its bars, then "P1"; the full name in a tooltip.
class TicketPriorityMark extends StatelessWidget {
  const TicketPriorityMark({super.key, required this.priority});

  final Priority priority;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final name = l.ticketPriorityName(
      priority.level + 1,
      priorityName(l, priority),
    );
    return _Level(
      tooltip: name,
      code: priorityCode(priority),
      mark: PriorityBars(priority, label: name),
    );
  }
}

class _Level extends StatelessWidget {
  const _Level({required this.tooltip, required this.code, required this.mark});

  final String? tooltip;
  final String code;
  final Widget mark;

  @override
  Widget build(BuildContext context) {
    final ink = PreviewInk.of(context);
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: context.spacing.xs,
      children: [
        mark,
        Text(
          code,
          style: context.typography.bodySm.copyWith(
            color: ink.text,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
    final tooltip = this.tooltip;
    return tooltip == null
        ? row
        : Tooltip(
            message: tooltip,
            waitDuration: const Duration(milliseconds: 400),
            child: row,
          );
  }
}

/// The path of the module [ticket] sits in, as its tool names it; null until
/// it is known, or when it has none.
String? watchTicketModulePath(WidgetRef ref, Ticket ticket) {
  final module = ref.watch(toolRegistryProvider)[ticket.providerType];
  final named = module?.moduleName(ticket);
  final path = named == null ? null : ref.watch(named)?.trim();
  return path == null || path.isEmpty ? null : path;
}

/// "2", "1.5": hours as a ticket's facts say them.
String ticketHoursText(double hours) => hours == hours.roundToDouble()
    ? hours.toStringAsFixed(0)
    : hours.toStringAsFixed(1);

/// The module [ticket] sits in, as its tool names it: the last part of its
/// path in a chip, the whole path in a tooltip. Nothing until it is known.
class TicketModuleChip extends ConsumerWidget {
  const TicketModuleChip({super.key, required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = watchTicketModulePath(ref, ticket);
    if (path == null) return const SizedBox.shrink();
    final ink = PreviewInk.of(context);
    final s = context.spacing;
    return Tooltip(
      message: path,
      waitDuration: const Duration(milliseconds: 400),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: s.sm, vertical: s.xxs),
        decoration: BoxDecoration(
          color: ink.meta.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(context.radii.xs),
        ),
        child: Text(
          path.split('/').last.trim(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.typography.bodySm.copyWith(color: ink.text),
        ),
      ),
    );
  }
}

/// A task's hours as a short bar of a fixed width: the share logged, in the
/// success colour, over the track.
class TaskHoursBar extends StatelessWidget {
  const TaskHoursBar({super.key, required this.hours});

  final TicketHours hours;

  @override
  Widget build(BuildContext context) {
    final z = context.sizes;
    final radius = BorderRadius.circular(context.radii.dot);
    return ExcludeSemantics(
      child: SizedBox(
        width: z.taskHoursBar,
        height: z.taskHoursBarThick,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: PreviewInk.of(context).line,
            borderRadius: radius,
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: DescribeTicketFacts.share(hours),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.colors.success,
                borderRadius: radius,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
