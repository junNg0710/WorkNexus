import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/tools/ticket_action.dart';
import '../../../../core/tools/tool_module.dart';
import '../../../../core/tools/tool_registry_provider.dart';
import '../../../../core/widgets/app_check_mark.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/chat_providers.dart';
import 'chat_snack.dart';

/// What [ticket]'s tool offers for it right now: the action that moves it on
/// and the others. Called from a build.
({ToolTicketAction? main, List<ToolTicketAction> others}) watchTicketActions(
  WidgetRef ref,
  AppL10n l,
  Ticket ticket,
) {
  final actions =
      ref
          .watch(toolRegistryProvider)[ticket.providerType]
          ?.ticketActions(l, ticket) ??
      const <ToolTicketAction>[];
  final main = actions.where((a) => a.primary).firstOrNull;
  return (
    main: main,
    others: [
      for (final a in actions)
        if (a != main) a,
    ],
  );
}

/// Runs a ticket [action] from a card in [thread], asking in its form
/// whether to tell the chat, and posts that message once it is done.
Future<void> runTicketActionFromChat(
  BuildContext context,
  WidgetRef ref, {
  required ToolTicketAction action,
  required Ticket ticket,
  required String reference,
  required ChatThreadKey thread,
}) async {
  final l = AppL10n.of(context);
  final chat = ref.read(chatControllerProvider);
  final tell = ValueNotifier(false);
  try {
    final done = await action.run(
      context,
      extra: ref.read(chatCanSendProvider(thread))
          ? _TellTheChat(tell: tell)
          : null,
    );
    if (!done || !tell.value) return;
    final sent = await chat.send(
      thread.accountId,
      thread.chatGid,
      l.chatTicketPosted(action.label, reference, ticket.title),
    );
    if (sent case Err(:final failure) when context.mounted) {
      showChatFailure(context, failure);
    }
  } finally {
    tell.dispose();
  }
}

/// "Post a message in this chat to let everyone know".
class _TellTheChat extends StatelessWidget {
  const _TellTheChat({required this.tell});

  final ValueNotifier<bool> tell;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: tell,
    builder: (context, on, _) => MergeSemantics(
      child: InkWell(
        mouseCursor: WidgetStateMouseCursor.clickable,
        onTap: () => tell.value = !on,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: context.spacing.xs),
          child: Row(
            children: [
              AppCheckMark(checked: on),
              SizedBox(width: context.spacing.md),
              Expanded(
                child: Text(
                  AppL10n.of(context).chatTicketPostUpdate,
                  style: context.typography.body.copyWith(
                    color: context.colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
