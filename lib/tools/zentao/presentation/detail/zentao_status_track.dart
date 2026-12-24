import 'package:flutter/material.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/ticket_flow.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../l10n/app_localizations.dart';
import 'zentao_action_items.dart';

/// The steps of a bug's or task's flow side by side, filled up to where it
/// is in its colour. A step an allowed action leads to takes the ticket
/// there (through that action's dialog); the others only show.
class ZenTaoStatusTrack extends StatelessWidget {
  const ZenTaoStatusTrack({
    super.key,
    required this.ticket,
    required this.flow,
  });

  final Ticket ticket;
  final TicketFlow flow;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    return Row(
      spacing: context.spacing.xs,
      children: [
        for (final (i, step) in flow.steps.indexed)
          Expanded(
            child: _Step(
              label: i == flow.current
                  ? ticketStageLabel(l, flow, ticket)
                  : ticketStepLabel(l, step),
              reached: i <= flow.current,
              current: i == flow.current,
              tone: flow.tone,
              go: i == flow.current ? null : zenTaoStepItem(context, ticket, i),
            ),
          ),
      ],
    );
  }
}

class _Step extends StatefulWidget {
  const _Step({
    required this.label,
    required this.reached,
    required this.current,
    required this.tone,
    required this.go,
  });

  final String label;
  final bool reached;
  final bool current;
  final TicketTone tone;
  final ZenTaoItem? go;

  @override
  State<_Step> createState() => _StepState();
}

class _StepState extends State<_Step> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final tone = ticketToneColor(c, widget.tone);
    final go = widget.go;
    final step = Padding(
      padding: EdgeInsets.only(top: s.md, bottom: s.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: s.sm,
        children: [
          Container(
            height: context.sizes.statusStepBar,
            decoration: BoxDecoration(
              color: widget.reached ? tone : c.borderStrong,
              borderRadius: BorderRadius.circular(context.radii.xs),
            ),
          ),
          Text(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.typography.bodySm.copyWith(
              color: widget.current ? tone : c.textSecondary,
              fontWeight: widget.current ? FontWeight.w600 : FontWeight.w400,
              decoration: _hover ? TextDecoration.underline : null,
              decorationColor: c.textSecondary,
            ),
          ),
        ],
      ),
    );
    if (go == null) return Semantics(label: widget.label, child: step);
    return Tooltip(
      message: go.look.label,
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        borderRadius: BorderRadius.circular(context.radii.sm),
        hoverColor: Colors.transparent,
        onHover: (on) => setState(() => _hover = on),
        onTap: go.run,
        child: step,
      ),
    );
  }
}
