import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/ticket_sequence.dart';
import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/semantic.dart';
import '../../../../core/util/labels.dart';
import '../../../../core/util/priority_labels.dart';
import '../../../../core/widgets/badges.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../core/widgets/label_chips.dart';
import '../../../../features/translation/presentation/translation_providers.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../../../shared/board/presentation/widgets/ticket_card_meta.dart';

/// Dedicated board card for GitLab issues & merge requests.
///
/// Preserves 100% of the editorial GitLab board card layout,
/// isolated completely from other provider representations.
class GitLabTicketCard extends ConsumerWidget {
  const GitLabTicketCard(this.ticket, {super.key});
  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final lookups = ref.watch(lookupsProvider);
    final account = lookups.accounts[ticket.accountId];
    final ws = account == null ? null : lookups.workspaces[account.workspaceId];
    final wsColor = ws == null ? c.workspaceFallback : Color(ws.colorValue);
    final tint = ref.watch(appSettingsProvider).companyTint;
    final selected = ref.watch(openTicketIdProvider) == ticket.id;
    final pending = ref.watch(
      ticketActionPendingProvider.select((ids) => ids.contains(ticket.id)),
    );

    final trStatus = ref.watch(translationStatusProvider(ticket.id)).state;
    final cardLabels = visibleUserLabels(ticket.labels);
    final labelColors = labelColorsOf(ticket);

    final stripeWidth = selected ? 5.0 : 4.0;
    final bg = selected
        ? c.mix(c.card, wsColor, 0.16)
        : c.tintedCard(wsColor, enabled: tint);

    final border = context.borders.showOutline
        ? Border.all(color: c.border)
        : null;

    return Opacity(
      opacity: pending ? 0.48 : 1,
      child: HoverSurface(
        onTap: pending
            ? null
            : () => ref
                  .read(appNavProvider.notifier)
                  .openTicket(ticket.id, among: TicketSequence.of(context)),
        color: bg,
        borderRadius: BorderRadius.circular(context.radii.card),
        border: border,
        hoverBorder: border == null ? null : Border.all(color: c.borderStrong),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(context.radii.card),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: stripeWidth, color: wsColor),
                Expanded(
                  child: Padding(
                    padding: context.spacing.cardPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: context.spacing.sm,
                                vertical: context.spacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: c.surfaceSubtle,
                                borderRadius: BorderRadius.circular(
                                  context.radii.xs,
                                ),
                              ),
                              child: Text(
                                ticketRef(
                                  ticket.providerType,
                                  ticket.externalKey,
                                  ticket.externalType,
                                ),
                                style: context.typography.mono.copyWith(
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                            SizedBox(width: context.spacing.sm),
                            const Spacer(),

                            if (ticket.severity != null)
                              SeverityTag(ticket.severity!),
                            if (hasExplicitPriority(ticket)) ...[
                              if (ticket.severity != null)
                                SizedBox(width: context.spacing.sm),
                              PriorityTag(ticket.providerType, ticket.priority),
                            ],
                          ],
                        ),
                        SizedBox(height: context.spacing.md),
                        Text(
                          ticket.title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: context.typography.cardTitle.copyWith(
                            color: c.textPrimary,
                          ),
                        ),
                        if (cardLabels.isNotEmpty) ...[
                          SizedBox(height: context.spacing.md),
                          LabelChips(
                            labels: cardLabels,
                            colors: labelColors.background,
                            textColors: labelColors.text,
                          ),
                        ],
                        SizedBox(height: context.spacing.md),
                        Row(
                          children: [
                            Expanded(
                              child: AssigneeChip(
                                ticket.assignee,
                                wsColor,
                                accountId:
                                    ticket.providerType == ProviderType.zentao
                                    ? ticket.accountId
                                    : null,
                              ),
                            ),
                            SizedBox(width: context.spacing.sm),
                            TranslationDot(trStatus),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
