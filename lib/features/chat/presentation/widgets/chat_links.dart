import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../../../../core/error/result.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/navigation/open_zentao_ticket.dart';
import '../../../../core/platform/open_external.dart';
import '../../domain/usecases/find_linked_ticket.dart';
import '../../domain/value_objects/ticket_reference.dart';
import '../providers/chat_providers.dart';
import 'chat_snack.dart';

/// Opens a link tapped in chat. A ZenTao bug/task/story opens in the detail
/// panel beside the chat — fetched from ZenTao first when the board has not
/// synced it; anything else (or a ticket that cannot be loaded) opens in the
/// browser.
Future<void> openChatLink(WidgetRef ref, String url) async {
  final nav = ref.read(appNavProvider.notifier);
  final ticket = ref
      .read(chatControllerProvider)
      .linkedTicket(url, ref.read(ticketsProvider).value ?? const []);
  if (ticket != null) {
    nav.openTicket(ticket.id);
    return;
  }
  // A build opens where its card does: in the CI/CD mini app when one is
  // set up for its site.
  if (parseCiJobLink(url) != null) {
    await openLinkExternally(url);
    return;
  }
  final link = FindLinkedTicket.parse(url);
  if (link == null) {
    await openLinkExternally(url, inApp: false);
    return;
  }
  final opened = await openZenTaoTicket(
    ref,
    host: link.host,
    type: link.type,
    id: link.id,
  );
  if (opened is Err) await openLinkExternally(url, inApp: false);
}

/// Opens the [ticket] a message names ("Bug 1092") beside the chat. It names
/// no server, so the one of the chat's own ZenTao [accountId] is meant; a
/// number that is no ticket there says so.
Future<void> openChatTicket(
  BuildContext context,
  WidgetRef ref, {
  required String accountId,
  required TicketReference ticket,
}) async {
  final account = ref.read(lookupsProvider).accounts[accountId];
  final opened = await openZenTaoTicket(
    ref,
    accountId: accountId,
    host: Uri.tryParse(account?.baseUrl ?? '')?.host ?? '',
    type: ticket.type,
    id: ticket.id,
  );
  if (opened case Err(:final failure) when context.mounted) {
    showChatFailure(context, failure);
  }
}
