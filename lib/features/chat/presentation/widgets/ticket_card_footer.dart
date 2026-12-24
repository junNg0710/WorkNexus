import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/tools/ticket_action.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_providers.dart';
import 'chat_view_in_chat_link.dart';
import 'preview_ink.dart';
import 'ticket_action_runner.dart';
import 'ticket_main_action.dart';
import 'ticket_person_label.dart';

/// The bottom of a ticket card: who has it, the action that moves it on and
/// the others under "…" — what its tool offers for it right now.
class TicketCardFooter extends ConsumerWidget {
  const TicketCardFooter({
    super.key,
    required this.ticket,
    required this.reference,
    required this.thread,
    this.compact = false,
    this.withHours = true,
    this.onViewInChat,
  });

  final Ticket ticket;
  final String reference;
  final ChatThreadKey thread;
  final bool compact;

  /// Whether the person's line says the hours a task still needs.
  final bool withHours;
  final VoidCallback? onViewInChat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final (:main, :others) = watchTicketActions(ref, l, ticket);
    Future<void> run(ToolTicketAction action) => runTicketActionFromChat(
      context,
      ref,
      action: action,
      ticket: ticket,
      reference: reference,
      thread: thread,
    );
    return Row(
      spacing: s.md,
      children: [
        Expanded(
          child: TicketPersonLabel(
            ticket: ticket,
            accountId: thread.accountId,
            nameOnly: compact,
            withHours: withHours,
          ),
        ),
        if (onViewInChat case final view?) ChatViewInChatLink(onTap: view),
        if (main != null)
          TicketMainAction(
            label: main.label,
            compact: compact,
            onTap: () => run(main),
          ),
        // Beside the chat there is no room: they are on the card in the chat.
        if (others.isNotEmpty && !compact)
          _MoreActions(reference: reference, actions: others, onPick: run),
      ],
    );
  }
}

class _MoreActions extends StatelessWidget {
  const _MoreActions({
    required this.reference,
    required this.actions,
    required this.onPick,
  });

  final String reference;
  final List<ToolTicketAction> actions;
  final void Function(ToolTicketAction action) onPick;

  @override
  Widget build(BuildContext context) => AppIconButton(
    icon: LucideIcons.ellipsis300,
    size: AppIconButtonSize.small,
    color: PreviewInk.of(context).meta,
    tooltip: AppL10n.of(context).chatTicketMore(reference),
    onPressed: () => _open(context),
  );

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final firstDestructive = actions.indexWhere((a) => a.destructive);
    final picked = await showAppContextMenu(
      context,
      at: box.localToGlobal(Offset(0, box.size.height + context.spacing.xs)),
      entries: [
        for (final (i, a) in actions.indexed)
          AppMenuEntry(
            icon: a.icon,
            label: a.label,
            destructive: a.destructive,
            dividerBefore: i > 0 && i == firstDestructive,
          ),
      ],
    );
    if (picked != null && context.mounted) onPick(actions[picked]);
  }
}
