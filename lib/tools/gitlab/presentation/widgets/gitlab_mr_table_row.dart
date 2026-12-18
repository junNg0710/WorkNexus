import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/unified_status.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/ticket_sequence.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../core/widgets/tinted_pill.dart';
import '../../../../l10n/app_localizations.dart';

/// One row in the GitLab Merge Requests table (specs S5.5).
/// Columns: MR, Title, State, and Updated.
class GitLabMrTableRow extends ConsumerWidget {
  const GitLabMrTableRow({
    super.key,
    required this.ticket,
    this.compact = false,
  });

  final Ticket ticket;

  /// Leaves out the date, so a narrow table keeps room for the title.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final openId = ref.watch(openTicketIdProvider);
    final isSelected = openId == ticket.id;

    final entity = ticket.providerEntity is GitLabItemEntity
        ? ticket.providerEntity as GitLabItemEntity
        : null;

    final (stateLabel, stateColor) = () {
      if (entity?.draft == true) {
        return (l.draft, c.textTertiary);
      }
      if (ticket.status == UnifiedStatus.done) {
        final isMerged = ticket.providerStatus.toLowerCase() == 'merged';
        return isMerged ? (l.viewMerged, c.accent) : (l.viewClosed, c.error);
      }
      if (entity?.reviewers.isNotEmpty == true) {
        return (l.inReview, c.warning);
      }
      return (l.viewOpen, c.success);
    }();

    final updatedDate = ticket.updatedAt;
    final updatedText = updatedDate != null
        ? '${updatedDate.year}-${updatedDate.month.toString().padLeft(2, '0')}-${updatedDate.day.toString().padLeft(2, '0')}'
        : '—';

    return HoverSurface(
      onTap: () => ref
          .read(appNavProvider.notifier)
          .openTicket(ticket.id, among: TicketSequence.of(context)),
      selected: isSelected,
      borderRadius: BorderRadius.circular(context.radii.sm),
      padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.sm),
      child: Row(
        children: [
          // MR key
          SizedBox(
            width: 80,
            child: Text(
              '!${ticket.externalKey}',
              style: context.typography.mono.copyWith(
                fontWeight: FontWeight.w600,
                color: isSelected ? c.accent : c.textSecondary,
              ),
            ),
          ),
          SizedBox(width: s.sm),
          // Title
          Expanded(
            child: Text(
              ticket.title,
              style: context.typography.body.copyWith(
                fontWeight: FontWeight.w500,
                color: isSelected ? c.accent : c.textPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(width: s.md),
          // State
          SizedBox(
            width: 120,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TintedPill(
                color: stateColor,
                label: stateLabel,
                pill: true,
              ),
            ),
          ),
          if (!compact) ...[
            SizedBox(width: s.sm),
            // Updated
            SizedBox(
              width: 110,
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  updatedText,
                  style: context.typography.caption.copyWith(
                    color: c.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
