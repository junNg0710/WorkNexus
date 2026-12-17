import 'package:flutter/material.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/labels.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../l10n/app_localizations.dart';

/// Its flow as a short track of bars, lit up to where it is, and the word
/// for where it is, both in its tone.
class ZenTaoListStatusCell extends StatelessWidget {
  const ZenTaoListStatusCell(this.ticket, {super.key});

  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final z = context.sizes;
    final flow = const DescribeTicketFlow()(ticket);
    final l = AppL10n.of(context);
    if (flow == null) {
      return Text(
        statusLabel(l, ticket.status),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.typography.listCell.copyWith(color: c.textSecondary),
      );
    }
    final tone = ticketToneColor(c, flow.tone);
    return Row(
      spacing: context.spacing.md,
      children: [
        SizedBox(
          width: z.listTrack,
          child: Row(
            spacing: context.spacing.xxs,
            children: [
              for (var i = 0; i < flow.steps.length; i++)
                Expanded(
                  child: Container(
                    height: z.listTrackBar,
                    decoration: BoxDecoration(
                      color: i <= flow.current ? tone : c.borderStrong,
                      borderRadius: BorderRadius.circular(z.listTrackBar / 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Flexible(
          child: Text(
            ticketStageLabel(l, flow, ticket),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.typography.listCell.copyWith(color: tone),
          ),
        ),
      ],
    );
  }
}
