import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/relative_time.dart';
import '../../../../core/widgets/merge_request_state_pill.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/detail_header_frame.dart';
import '../../../../shared/detail/presentation/widgets/detail_header_title.dart';
import '../../../../shared/detail/presentation/widgets/detail_top_bar.dart';
import '../../../../shared/detail/presentation/widgets/repository_breadcrumb.dart';

/// The PR detail's header, in the order every ticket's is: the shared top bar
/// (repository, actions), the title, then a metadata line — state pill,
/// "{author} requested to merge", head → base branch pills, and the opened-at
/// time.
class GitHubPrHeader extends StatelessWidget {
  const GitHubPrHeader({
    super.key,
    required this.ticket,
    required this.entity,
    required this.onClose,
  });

  final Ticket ticket;
  final GitHubItemEntity entity;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final head = entity.headBranch;
    final base = entity.baseBranch;
    final s = context.spacing;
    return DetailHeaderFrame(
      children: [
        DetailTopBar(
          ticket: ticket,
          place: RepositoryBreadcrumb(
            path: entity.repo ?? '',
            reference: '#${ticket.externalKey}',
            projectUrl: _repoUrl(ticket.url),
          ),
          onClose: onClose,
          onEdit: switch (ticket.url) {
            final url? when url.isNotEmpty => () => openLinkExternally(
              '$url/edit',
              inApp: false,
            ),
            _ => null,
          },
        ),
        SizedBox(height: s.xl),
        DetailHeaderTitle(ticket: ticket),
        SizedBox(height: s.lg),
        Wrap(
          spacing: context.spacing.sm,
          runSpacing: context.spacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MergeRequestStatePill(
              status: ticket.providerStatus,
              provider: ProviderType.github,
            ),
            if ((entity.author ?? '').isNotEmpty)
              Text(
                l.mrRequestedToMerge(entity.author!),
                style: context.typography.secondary.copyWith(
                  color: c.textSecondary,
                ),
              ),
            if (head != null && head.isNotEmpty) _BranchPill(head),
            if (head != null &&
                head.isNotEmpty &&
                base != null &&
                base.isNotEmpty)
              Icon(
                LucideIcons.arrowRight300,
                size: context.sizes.iconSm,
                color: c.textTertiary,
              ),
            if (base != null && base.isNotEmpty) _BranchPill(base),
            if (ticket.createdAt != null)
              Text(
                formatWhen(context, ticket.createdAt),
                style: context.typography.secondary.copyWith(
                  color: c.textTertiary,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// `https://github.com/acme/web/pull/42` → `https://github.com/acme/web`.
String? _repoUrl(String? prUrl) {
  if (prUrl == null) return null;
  final cut = prUrl.indexOf('/pull/');
  return cut > 0 ? prUrl.substring(0, cut) : null;
}

class _BranchPill extends StatelessWidget {
  const _BranchPill(this.branch);

  final String branch;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.spacing.sm,
        vertical: context.spacing.xs,
      ),
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(context.radii.sm),
      ),
      child: Text(
        branch,
        style: context.typography.mono.copyWith(color: c.accent),
      ),
    );
  }
}
