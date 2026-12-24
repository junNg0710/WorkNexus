import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../l10n/app_localizations.dart';
import '../util/gitlab_mr_phase.dart';
import 'gitlab_mr_commands.dart';

/// What an MR adds to its detail's "⋯" menu, as on GitLab: Mark as ready /
/// draft and Close while open, Reopen once closed, and Copy reference
/// (`group/project!42`).
List<AppMenuAction> gitLabMrMenu(
  BuildContext context, {
  required Ticket ticket,
  required GitLabItemEntity entity,
  required GitLabMrCommands commands,
}) {
  final l = AppL10n.of(context);
  final phase = gitLabMrPhase(ticket, entity);
  final open = phase.isActive;
  final path = entity.projectPath ?? '';

  Future<void> copyReference() async {
    await Clipboard.setData(ClipboardData(text: '$path!${ticket.externalKey}'));
    if (context.mounted) showAppSnack(context, l.referenceCopied);
  }

  return [
    if (open && phase == GitLabMrPhase.draft)
      (
        entry: AppMenuEntry(
          icon: LucideIcons.circleCheck300,
          label: l.markAsReady,
        ),
        run: () => commands.setDraft(false),
      ),
    if (open && phase != GitLabMrPhase.draft)
      (
        entry: AppMenuEntry(
          icon: LucideIcons.gitPullRequestDraft300,
          label: l.markAsDraft,
        ),
        run: () => commands.setDraft(true),
      ),
    if (path.isNotEmpty)
      (
        entry: AppMenuEntry(icon: LucideIcons.copy300, label: l.copyReference),
        run: copyReference,
      ),
    if (open)
      (
        entry: AppMenuEntry(
          icon: LucideIcons.gitPullRequestClosed300,
          label: l.closeMergeRequest,
          destructive: true,
          dividerBefore: true,
        ),
        run: commands.close,
      ),
    if (phase == GitLabMrPhase.closed)
      (
        entry: AppMenuEntry(
          icon: LucideIcons.rotateCw300,
          label: l.reopenMergeRequest,
          dividerBefore: true,
        ),
        run: commands.reopen,
      ),
  ];
}
