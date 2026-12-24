import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/navigation/send_to_chat.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/detail_header_title.dart';
import 'zentao_action_items.dart';

/// What can be done with a ZenTao bug or task from its page: the action that
/// moves it on, filled and first; the other status actions; sending it to a
/// chat. A parent task says its status follows its subtasks.
class ZenTaoDetailActions extends ConsumerWidget {
  const ZenTaoDetailActions({super.key, required this.ticket});

  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final (:primary, :others, canAssign: _, more: _) = listZenTaoActionItems(
      context,
      ref,
      ticket,
    );
    final url = ticket.url ?? '';
    final sendToChat = ref.watch(sendToChatProvider);
    final parent = switch (ticket.providerEntity) {
      ZenTaoTaskEntity(:final isParent) => isParent,
      _ => false,
    };
    return Wrap(
      spacing: context.spacing.md,
      runSpacing: context.spacing.md,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (primary != null)
          AppButton.filled(
            size: AppButtonSize.small,
            onPressed: primary.run,
            child: Text(primary.look.label),
          ),
        for (final item in others)
          AppButton.outlinedNeutral(
            size: AppButtonSize.small,
            onPressed: item.run,
            child: Text(item.look.label),
          ),
        if (sendToChat != null && url.isNotEmpty)
          AppButton.outlinedNeutral(
            size: AppButtonSize.small,
            icon: LucideIcons.messageCircle300,
            onPressed: () => sendToChat(
              context,
              accountId: ticket.accountId,
              title: ticketTitleWithRef(ticket),
              link: url,
            ),
            child: Text(l.sendToChat),
          ),
        if (parent)
          Text(
            l.ticketStatusFollowsSubtasks,
            style: context.typography.body.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
      ],
    );
  }
}
