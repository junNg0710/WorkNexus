import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/navigation/send_to_chat.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/detail_action_button.dart';
import '../../../../shared/detail/presentation/widgets/detail_header_title.dart';
import 'zentao_action_items.dart';

/// ZenTao's own toolbar for a bug or task, kept to the buttons used most:
/// Assign, the status actions ZenTao allows, "Send to chat", and the one
/// status action that moves the ticket on as the filled main button (see
/// `ZenTaoActionMenu.primary`). What is wanted now and then waits in the
/// detail's "⋯" menu (see `zenTaoDetailMenu`). A story offers Assign only.
class ZenTaoActions extends ConsumerWidget {
  const ZenTaoActions({super.key, required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final kind = (ticket.externalType ?? '').toLowerCase();
    final url = ticket.url ?? '';
    final (:canAssign, :primary, :others, more: _) = listZenTaoActionItems(
      context,
      ref,
      ticket,
    );
    final zentao = kind == 'bug' || kind == 'task';

    return Wrap(
      spacing: context.spacing.md,
      runSpacing: context.spacing.md,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (canAssign)
          DetailActionButton(
            icon: LucideIcons.userPlus300,
            label: l.assign,
            onTap: () => assignZenTaoTicket(context, ticket),
          ),
        for (final item in others)
          DetailActionButton(
            icon: item.look.icon,
            label: item.look.label,
            onTap: item.run,
          ),
        if (zentao && url.isNotEmpty)
          if (ref.watch(sendToChatProvider) case final sendToChat?)
            DetailActionButton(
              icon: LucideIcons.send300,
              label: l.sendToChat,
              onTap: () => sendToChat(
                context,
                accountId: ticket.accountId,
                title: ticketTitleWithRef(ticket),
                link: url,
              ),
            ),
        if (primary != null)
          AppButton.filled(
            size: AppButtonSize.small,
            icon: primary.look.icon,
            onPressed: primary.run,
            child: Text(primary.look.label),
          ),
      ],
    );
  }
}
