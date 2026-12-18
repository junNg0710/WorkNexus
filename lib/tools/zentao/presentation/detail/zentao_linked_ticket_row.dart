import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/semantic.dart';
import '../../../../core/util/labels.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../core/widgets/tinted_pill.dart';
import '../../../../l10n/app_localizations.dart';
import '../widgets/person_face.dart';

/// Another ticket listed on a ticket's page: its steps in small, its number
/// and title over where it is, its severity and who has it. A tap opens it
/// (back returns).
class ZenTaoLinkedTicketRow extends ConsumerWidget {
  const ZenTaoLinkedTicketRow({super.key, required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final t = context.typography;
    final l = AppL10n.of(context);
    final flow = const DescribeTicketFlow()(ticket);
    final tone = flow == null ? c.textSecondary : ticketToneColor(c, flow.tone);
    final severity = ticket.severity;
    final hue = severityColor(c, severity);
    return InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      onTap: () => ref.read(appNavProvider.notifier).openTicket(ticket.id),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: s.xl3, vertical: s.sm),
        child: Row(
          spacing: s.lg,
          children: [
            if (flow != null)
              SizedBox(
                width: s.xl6 + s.xs,
                child: Row(
                  spacing: s.xxs,
                  children: [
                    for (final (i, _) in flow.steps.indexed)
                      Expanded(
                        child: Container(
                          height: s.xs,
                          decoration: BoxDecoration(
                            color: i <= flow.current ? tone : c.borderStrong,
                            borderRadius: BorderRadius.circular(
                              context.radii.dot,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '#${ticket.externalKey} ',
                          style: t.body.copyWith(color: c.textSecondary),
                        ),
                        TextSpan(text: ticket.title),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.body.copyWith(color: c.textPrimary),
                  ),
                  if (flow != null)
                    Text(
                      ticketStageLabel(l, flow, ticket),
                      style: t.bodySm.copyWith(color: tone),
                    ),
                ],
              ),
            ),
            if ((severity, hue) case (final level?, final hue?))
              TintedPill(color: hue, label: severityCode(level)),
            PersonFace(
              accountId: ticket.accountId,
              who: ticket.assignee,
              diameter: context.sizes.ticketAvatar,
            ),
          ],
        ),
      ),
    );
  }
}
