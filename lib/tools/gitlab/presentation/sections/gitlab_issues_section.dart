import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/account.dart';
import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/provider_type.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/ticket_sequence.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/tools/tool_module.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/board/domain/usecases/is_assigned_to_me.dart';
import '../../../../shared/board/presentation/widgets/board_toolbar.dart';
import '../../domain/value_objects/gitlab_item_kind.dart';
import '../providers/gitlab_board_providers.dart';
import '../providers/gitlab_scope.dart';
import '../util/watch_gitlab_items.dart';
import '../widgets/gitlab_board_refresh_button.dart';
import '../widgets/gitlab_board_view.dart';

/// The L5 Viewport section for GitLab Issues.
/// Supports List and Board view modes.
class GitlabIssuesSection extends ConsumerWidget {
  const GitlabIssuesSection({
    super.key,
    required this.account,
    required this.location,
  });

  final Account account;
  final ToolLocation location;

  static List<ToolViewMode> get modes => [
    ToolViewMode(
      id: const ViewModeId('list'),
      label: (l) => l.viewList,
      icon: LucideIcons.list300,
    ),
    ToolViewMode(
      id: const ViewModeId('board'),
      label: (l) => l.viewBoard,
      icon: LucideIcons.kanban300,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    watchGitLabItems(context, ref, GitLabItemKind.issue);
    final c = context.colors;
    final s = context.spacing;
    final viewMode =
        location.viewModes[location.section] ??
        ref.watch(rememberedViewModeProvider(location.section)) ??
        const ViewModeId('list');

    final allTickets =
        ref.watch(ticketsProvider).asData?.value ?? const <Ticket>[];

    final issues = allTickets.where((t) {
      if (t.accountId != account.id || t.providerType != ProviderType.gitlab) {
        return false;
      }
      final isMr = (t.externalType ?? '').toLowerCase() == 'mergerequest';
      if (isMr) return false;

      // Scoping: by project
      if (location.scopeId case final scopeId?) {
        if (!gitlabTicketInProject(t, scopeId)) return false;
      }

      // The scope list offers "Assigned to me" here too.
      if (location.quickScope == QuickScope.assignedToMe &&
          !const IsAssignedToMe()(t, account)) {
        return false;
      }

      return true;
    }).toList();

    final Widget body;
    if (viewMode.value == 'board') {
      body = const GitLabBoardView(kind: GitLabItemKind.issue);
    } else {
      if (issues.isEmpty) {
        body = Center(
          child: Text(
            AppL10n.of(context).noIssuesInView,
            style: context.typography.caption.copyWith(color: c.textSecondary),
          ),
        );
      } else {
        body = TicketSequence(
          ids: [for (final t in issues) t.id],
          child: ListView.separated(
            padding: EdgeInsets.all(s.md),
            itemCount: issues.length,
            separatorBuilder: (_, _) => SizedBox(height: s.xs),
            itemBuilder: (context, i) => _IssueRow(ticket: issues[i]),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BoardToolbar(
          refresh: const GitLabBoardRefreshButton(),
          modes: modes,
          viewMode: viewMode,
          onViewMode: (m) {
            if (m.value == 'board') {
              ref.read(gitlabKindProvider.notifier).set(GitLabItemKind.issue);
            }
            ref.read(appNavProvider.notifier).setViewMode(m);
          },
        ),
        Expanded(child: body),
      ],
    );
  }
}

class _IssueRow extends ConsumerWidget {
  const _IssueRow({required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final openId = ref.watch(openTicketIdProvider);
    final isSelected = openId == ticket.id;

    final project = ticket.providerEntity is GitLabItemEntity
        ? (ticket.providerEntity as GitLabItemEntity).projectPath ??
              ticket.projectId
        : ticket.projectId;
    final subtitle = '#${ticket.externalKey} · $project';

    return HoverSurface(
      onTap: () => ref
          .read(appNavProvider.notifier)
          .openTicket(ticket.id, among: TicketSequence.of(context)),
      selected: isSelected,
      borderRadius: BorderRadius.circular(context.radii.sm),
      padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.sm),
      child: Row(
        children: [
          Icon(LucideIcons.circleDot300, size: 18, color: c.accent),
          SizedBox(width: s.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ticket.title,
                  style: context.typography.body.copyWith(
                    fontWeight: FontWeight.w500,
                    color: isSelected ? c.accent : c.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: s.xxs),
                Text(
                  subtitle,
                  style: context.typography.caption.copyWith(
                    color: c.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
