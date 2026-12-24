import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/provider_detail_sections.dart';

/// The GitHub PR merge widget. Open PR → mergeable state + "Update branch" (when
/// `behind`) and Merge; closed (not merged) PR → Reopen; merged → hidden (the
/// header pill conveys the terminal state). GitHub's PAT API has no approve or
/// true rebase, so neither is offered.
class GitHubPrMergePanel extends StatelessWidget {
  const GitHubPrMergePanel({
    super.key,
    required this.ticket,
    required this.entity,
    required this.onMerge,
    required this.onUpdateBranch,
    required this.onReopen,
  });

  final Ticket ticket;
  final GitHubItemEntity entity;
  final VoidCallback onMerge;
  final VoidCallback onUpdateBranch;
  final VoidCallback onReopen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final raw = ticket.providerStatus.toLowerCase();
    if (raw == 'merged') return const SizedBox.shrink();

    final decoration = BoxDecoration(
      color: c.card,
      borderRadius: BorderRadius.circular(context.radii.lg),
      border: Border.all(color: c.border),
    );

    if (raw == 'closed') {
      return DecoratedBox(
        decoration: decoration,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.spacing.xl2,
            vertical: context.spacing.lg,
          ),
          child: Wrap(
            spacing: context.spacing.md,
            runSpacing: context.spacing.md,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                LucideIcons.info500,
                size: context.sizes.iconLg,
                color: c.info,
              ),
              Text(
                l.prClosed,
                style: context.typography.bodyStrong.copyWith(
                  color: c.textPrimary,
                ),
              ),
              AppButton.filled(
                size: AppButtonSize.small,
                onPressed: onReopen,
                child: Text(l.githubReopen),
              ),
            ],
          ),
        ),
      );
    }

    final mergeStatus = humanizeMergeState(entity.mergeableState);
    final needsUpdate = (entity.mergeableState ?? '').toLowerCase() == 'behind';
    return DecoratedBox(
      decoration: decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.spacing.xl2,
              vertical: context.spacing.lg,
            ),
            child: Wrap(
              spacing: context.spacing.md,
              runSpacing: context.spacing.md,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(
                  needsUpdate
                      ? LucideIcons.minusCircle300
                      : LucideIcons.info500,
                  size: context.sizes.iconLg,
                  color: needsUpdate ? c.warning : c.info,
                ),
                Text(
                  needsUpdate
                      ? l.prBehindBase
                      : (mergeStatus.isEmpty
                            ? l.mergeReady
                            : l.mergeStatusValue(mergeStatus)),
                  style: context.typography.bodyStrong.copyWith(
                    color: c.textPrimary,
                  ),
                ),
                if (needsUpdate)
                  AppButton.outlinedNeutral(
                    size: AppButtonSize.small,
                    onPressed: onUpdateBranch,
                    child: Text(l.updateBranch),
                  ),
                AppButton.filled(
                  size: AppButtonSize.small,
                  onPressed: onMerge,
                  child: Text(l.githubMerge),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: context.spacing.xl2,
              vertical: context.spacing.lg,
            ),
            decoration: BoxDecoration(
              border: Border(top: context.hairlineSide),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.mergeDetails,
                  style: context.typography.secondaryStrong.copyWith(
                    color: c.textPrimary,
                  ),
                ),
                SizedBox(height: context.spacing.sm),
                if ((entity.headBranch ?? '').isNotEmpty &&
                    (entity.baseBranch ?? '').isNotEmpty)
                  _DetailBullet('${entity.headBranch} → ${entity.baseBranch}'),
                if (mergeStatus.isNotEmpty)
                  _DetailBullet(l.mergeStatusValue(mergeStatus)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailBullet extends StatelessWidget {
  const _DetailBullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: context.spacing.xs),
      child: Text(
        '• $text',
        style: context.typography.secondary.copyWith(
          color: context.colors.textSecondary,
        ),
      ),
    );
  }
}
