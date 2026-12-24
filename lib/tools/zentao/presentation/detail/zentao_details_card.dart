import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/domain/usecases/find_ticket_due.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/semantic.dart';
import '../../../../core/util/labels.dart';
import '../../../../core/util/priority_labels.dart';
import '../../../../core/util/ticket_due_label.dart';
import '../../../../core/util/zentao_labels.dart';
import '../../../../core/widgets/priority_bars.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/detail_section_card.dart';
import '../../domain/usecases/list_zentao_ticket_facts.dart';
import '../providers/bug_module_names_provider.dart';
import '../providers/task_module_names_provider.dart';
import 'zentao_detail_facts.dart';
import 'zentao_detail_field_row.dart';

/// A ZenTao bug's or task's Details: the fields most looked at first
/// (severity, priority, due, type, module), then "Show N more details" for
/// where it sits, where it happens or how it is planned, and how it moved.
/// Its people are under its title, not here. Read only.
class ZenTaoDetailsCard extends ConsumerStatefulWidget {
  const ZenTaoDetailsCard({super.key, required this.ticket});

  final Ticket ticket;

  @override
  ConsumerState<ZenTaoDetailsCard> createState() => _ZenTaoDetailsCardState();
}

class _ZenTaoDetailsCardState extends ConsumerState<ZenTaoDetailsCard> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final ticket = widget.ticket;
    final entity = ticket.providerEntity;
    final facts = const ListZenTaoTicketFacts()(ticket);
    final more = facts.groups.fold(0, (n, g) => n + g.$2.length);
    final severity = ticket.severity;
    final severityName = zentaoSeverityLabel(severity);
    final level = ticket.priority.level + 1;
    final priorityFull = l.ticketPriorityName(
      level,
      priorityName(l, ticket.priority),
    );
    final type = switch (entity) {
      ZenTaoBugEntity(:final bugType) => zentaoBugTypeLabel(bugType),
      ZenTaoTaskEntity(:final taskType) => zentaoTaskTypeLabel(taskType),
      _ => null,
    };
    final module = _module(entity);
    return DetailSectionCard(
      title: l.details,
      blocks: [
        Padding(
          padding: EdgeInsets.fromLTRB(s.xl3, s.sm, s.md, s.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (entity is ZenTaoBugEntity)
                ZenTaoDetailFieldRow(
                  label: l.fieldSeverity,
                  // S1…S4 as in the List; the name in the tooltip.
                  text: severityName == null || severity == null
                      ? l.none
                      : severityCode(severity),
                  tooltip: severityName == null || severity == null
                      ? null
                      : l.ticketSeverityName(severity, severityName),
                  lead: switch (severityColor(c, severity)) {
                    final hue? => Container(
                      width: context.sizes.severityDot,
                      height: context.sizes.severityDot,
                      decoration: BoxDecoration(
                        color: hue,
                        borderRadius: BorderRadius.circular(context.radii.xs),
                      ),
                    ),
                    null => null,
                  },
                ),
              ZenTaoDetailFieldRow(
                label: l.priority,
                // P1…P4 as in the List; the name in the tooltip.
                text: hasExplicitPriority(ticket)
                    ? priorityCode(ticket.priority)
                    : l.none,
                tooltip: hasExplicitPriority(ticket) ? priorityFull : null,
                lead: hasExplicitPriority(ticket)
                    ? PriorityBars(ticket.priority, label: priorityFull)
                    : null,
              ),
              _DueRow(ticket: ticket),
              ZenTaoDetailFieldRow(
                label: l.fieldType,
                text: type ?? l.none,
                color: type == null ? c.textTertiary : null,
              ),
              ZenTaoDetailFieldRow(
                label: l.fieldModule,
                text: module ?? l.none,
                color: module == null ? c.textTertiary : null,
              ),
            ],
          ),
        ),
        if (_all) ...[
          for (final (group, values) in facts.groups)
            ZenTaoFactGroupBlock(group: group, values: values),
          if (facts.unset.isNotEmpty) ZenTaoUnsetFacts(unset: facts.unset),
        ],
        if (more > 0 || facts.unset.isNotEmpty)
          InkWell(
            mouseCursor: WidgetStateMouseCursor.clickable,
            onTap: () => setState(() => _all = !_all),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: s.xl2, vertical: s.lg),
              child: Row(
                spacing: s.sm,
                children: [
                  AnimatedRotation(
                    turns: _all ? 0.25 : 0,
                    duration: AppMotion.of(context, AppMotion.fast),
                    child: Icon(
                      LucideIcons.chevronRight300,
                      size: context.sizes.iconSm,
                      color: c.accent,
                    ),
                  ),
                  Text(
                    _all
                        ? l.ticketShowFewerDetails
                        : l.ticketShowMoreDetails(more),
                    style: context.typography.body.copyWith(
                      color: c.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// The module's name where it is known, else its number; null for none.
  String? _module(TicketProviderEntity? entity) {
    final (id, scope, names) = switch (entity) {
      ZenTaoBugEntity(:final module, :final product?) => (
        module,
        product,
        bugModuleNamesProvider,
      ),
      ZenTaoTaskEntity(:final module, :final execution?) => (
        module,
        execution,
        taskModuleNamesProvider,
      ),
      _ => (null, null, null),
    };
    if (id == null || id.isEmpty || id == '0') return null;
    if (scope == null || names == null) return '#$id';
    return ref.watch(names((widget.ticket.accountId, scope))).value?[id] ??
        '#$id';
  }
}

/// When the ticket is due: its day, and how late it is while still open.
class _DueRow extends StatelessWidget {
  const _DueRow({required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final now = DateTime.now();
    final locale = Localizations.localeOf(context).toString();
    final due = const FindTicketDue()(ticket, now: now);
    if (due == null) {
      return ZenTaoDetailFieldRow(
        label: l.ticketDue,
        text: l.none,
        color: c.textTertiary,
      );
    }
    final open = const DescribeTicketFlow()(ticket)?.open ?? true;
    final label = ticketDueLabel(l, locale, due, open: open, now: now);
    final day = DateFormat.yMMMd(locale).format(due.day);
    final late = label.tone == TicketDueTone.late;
    return ZenTaoDetailFieldRow(
      label: l.ticketDue,
      text: late ? '$day, ${label.text}' : day,
      color: late ? c.error : null,
      bold: late,
    );
  }
}
