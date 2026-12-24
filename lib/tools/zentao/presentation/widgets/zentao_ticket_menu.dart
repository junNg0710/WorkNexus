import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/send_to_chat.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/assign_dialog.dart';
import '../../../../shared/detail/presentation/widgets/detail_header_title.dart';
import '../detail/zentao_card_actions.dart';
import '../detail/zentao_task_assign_dialog.dart';

/// Everything that can be done to a ZenTao bug or task from its card or row,
/// in groups: open it; move it on (the same actions, names and forms as in
/// its detail) or give it to someone; send it to a chat; copy or open it
/// elsewhere.
Future<void> showZenTaoTicketMenu(
  BuildContext context,
  WidgetRef ref,
  Offset at,
  Ticket ticket,
) async {
  final l = AppL10n.of(context);
  final url = ticket.url ?? '';
  final kind = (ticket.externalType ?? '').toLowerCase();
  final open = const DescribeTicketFlow()(ticket)?.open ?? true;
  final actions = zenTaoCardActions(l, ticket);
  final sendToChat = ref.read(sendToChatProvider);
  final items = <(AppMenuEntry, Future<void> Function())>[
    (
      AppMenuEntry(icon: LucideIcons.panelRight300, label: l.ticketMenuOpen),
      () async => ref.read(appNavProvider.notifier).openTicket(ticket.id),
    ),
    for (final (i, action) in actions.indexed)
      (
        AppMenuEntry(
          icon: action.icon,
          label: action.label,
          destructive: action.destructive,
          dividerBefore: i == 0,
        ),
        () async {
          await action.run(context);
        },
      ),
    // A closed or canceled ticket is not handed on.
    if (open)
      (
        AppMenuEntry(
          icon: LucideIcons.userPlus300,
          label: l.assign,
          dividerBefore: actions.isEmpty,
        ),
        () => showDialog<void>(
          context: context,
          builder: (_) => kind == 'task'
              ? ZenTaoTaskAssignDialog(ticket: ticket)
              : AssignDialog(ticket: ticket),
        ),
      ),
    if (sendToChat != null && url.isNotEmpty)
      (
        AppMenuEntry(
          icon: LucideIcons.send300,
          label: l.sendToChat,
          dividerBefore: true,
        ),
        () async => sendToChat(
          context,
          accountId: ticket.accountId,
          title: ticketTitleWithRef(ticket),
          link: url,
        ),
      ),
    (
      AppMenuEntry(
        icon: LucideIcons.copy300,
        label: l.copyTitle,
        dividerBefore: true,
      ),
      () => _copy(context, ticket.title, l.titleCopied),
    ),
    (
      AppMenuEntry(
        icon: LucideIcons.hash300,
        label: '${l.copyId} (#${ticket.externalKey})',
      ),
      () => _copy(context, '#${ticket.externalKey}', l.idCopied),
    ),
    (
      AppMenuEntry(icon: LucideIcons.fileCode300, label: l.copyMarkdownLink),
      () => _copy(
        context,
        url.isNotEmpty
            ? '[#${ticket.externalKey} ${ticket.title}]($url)'
            : '[#${ticket.externalKey}] ${ticket.title}',
        l.markdownLinkCopied,
      ),
    ),
    if (url.isNotEmpty) ...[
      (
        AppMenuEntry(icon: LucideIcons.link300, label: l.copyLink),
        () => _copy(context, url, l.linkCopied),
      ),
      (
        AppMenuEntry(
          icon: LucideIcons.squareArrowOutUpRight300,
          label: l.openInBrowser,
        ),
        () async => openLinkExternally(url, inApp: false),
      ),
    ],
  ];
  final picked = await showAppContextMenu(
    context,
    at: at,
    entries: [for (final (entry, _) in items) entry],
  );
  if (picked == null || !context.mounted) return;
  await items[picked].$2();
}

Future<void> _copy(BuildContext context, String text, String said) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showAppSnack(context, said);
}
