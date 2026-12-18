import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/adapters/provider_adapter.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/settings/app_settings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/presentation/assigned_counts_provider.dart';
import '../../../../shared/board/presentation/providers/board_providers.dart';
import '../../../../shared/shell_pane/sidebar_primitives.dart';
import '../../domain/value_objects/gitlab_item_kind.dart';
import '../providers/gitlab_board_providers.dart';

/// A single GitLab project row: a dot, the project name and a pin toggle.
/// Tapping opens the project's dedicated board (Merge Requests by default),
/// which then fetches that kind's recent items from GitLab.
class GitLabProjectRow extends ConsumerWidget {
  const GitLabProjectRow({
    super.key,
    required this.project,
    required this.pinned,
  });

  final ProviderProject project;
  final bool pinned;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      assignedCountsProvider.select(
        (c) => c.project(project.accountId, project.id),
      ),
    );
    final c = context.colors;
    final l = AppL10n.of(context);
    final selected = ref.watch(selectedGitLabProjectProvider);
    final active =
        selected?.accountId == project.accountId &&
        selected?.projectId == project.id;
    final loading = active && ref.watch(gitlabItemsSliceProvider).isLoading;

    return Opacity(
      opacity: loading ? 0.48 : 1,
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        onTap: loading ? null : () => _select(ref),
        borderRadius: BorderRadius.circular(context.radii.sm),
        child: Container(
          height: context.sizes.controlSm,
          padding: EdgeInsets.only(
            left: context.spacing.sm,
            right: context.spacing.xxs,
          ),
          decoration: BoxDecoration(
            color: active ? c.selectionFill : Colors.transparent,
            borderRadius: BorderRadius.circular(context.radii.sm),
          ),
          child: Row(
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: c.accent,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: context.spacing.sm),
              Expanded(
                child: Text(
                  project.name,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.bodySm.copyWith(
                    fontWeight: active ? FontWeight.w500 : FontWeight.w400,
                    color: c.textPrimary,
                  ),
                ),
              ),
              SizedBox(width: context.spacing.xs),
              if (count > 0) ...[
                SidebarCountBadge(count),
                SizedBox(width: context.spacing.xs),
              ],
              SidebarPinButton(
                pinned: pinned,
                tooltip: pinned ? l.unpinProject : l.pinProject,
                onTap: () => ref
                    .read(appSettingsProvider.notifier)
                    .togglePinnedProject('${project.accountId}:${project.id}'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Opens this project's board: clears any ZenTao selection, selects the
  /// project, resets to Merge Requests, and switches to the GitLab view mode.
  void _select(WidgetRef ref) {
    ref.read(appNavProvider.notifier).selectAccount(project.accountId);
    ref
        .read(appNavProvider.notifier)
        .selectSection(const SectionId('gitlab.mrs'));
    ref.read(appNavProvider.notifier).selectScope(project.id);
    ref.read(selectedGitLabProjectProvider.notifier).select(project);
    ref.read(gitlabKindProvider.notifier).set(GitLabItemKind.mergeRequest);
    ref
        .read(filterStateProvider.notifier)
        .openBoard(ref.read(boardKeyProvider));
  }
}
