import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/tools/ticket_action.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/gitlab_detail_providers.dart';
import '../util/gitlab_mr_phase.dart';

/// What can be done to a merge request from its card outside the tool:
/// approve it, while that is up to you. It asks nothing, as in its detail.
List<ToolTicketAction> gitLabCardActions(AppL10n l, Ticket ticket) {
  final entity = ticket.providerEntity;
  if ((ticket.externalType ?? '').toLowerCase() != 'mergerequest' ||
      entity is! GitLabItemEntity ||
      !gitLabMrPhase(ticket, entity).isActive ||
      (entity.userHasApproved ?? false) ||
      !(entity.userCanApprove ?? true)) {
    return const [];
  }
  return [
    ToolTicketAction(
      label: l.approve,
      icon: LucideIcons.checkCircle300,
      primary: true,
      run: (context, {extra}) async {
        final approve = ProviderScope.containerOf(
          context,
          listen: false,
        ).read(approveGitLabMrProvider);
        final result = await approve(ticket);
        if (context.mounted) {
          showAppSnack(
            context,
            result.isOk
                ? l.gitlabMrApproved(ticket.externalKey)
                : l.actionFailed(
                    result.failureOrNull?.message ?? l.providerActionFailed,
                  ),
            isError: !result.isOk,
          );
        }
        return result.isOk;
      },
    ),
  ];
}
