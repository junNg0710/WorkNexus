import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/domain/value_objects/ticket_flow.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/platform/app_resume.dart';
import '../../../../core/platform/open_external.dart';
import '../../../../core/util/ticket_flow_labels.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/find_linked_ticket.dart';
import '../../domain/usecases/parse_merge_request_link.dart';
import '../providers/chat_work_providers.dart';
import '../providers/merge_request_providers.dart';
import 'chat_links.dart';

/// What a card or row for a linked ticket shows: the ticket and where it is
/// on its way, or until it is known [note] on why not, which changes soon
/// while it is [loading].
typedef LinkedTicketView = ({
  Ticket? ticket,
  TicketFlow? flow,
  String? stage,
  String note,
  bool loading,
});

/// The live ticket behind [url]: a change made here, beside the chat or on
/// the board shows in all of them. Called from a build.
LinkedTicketView watchLinkedTicket(WidgetRef ref, AppL10n l, String url) {
  final (:ticket, :loading, :failure) = ref.watch(
    chatLinkedTicketProvider(url),
  );
  final flow = ticket == null ? null : const DescribeTicketFlow()(ticket);
  // Coming back to the app refetches a merge request or an issue still open,
  // so what was done to it in the browser shows at once.
  if (FindLinkedTicket.parse(url) == null) {
    ref.listen(appResumeProvider, (_, _) {
      if (flow?.open ?? ticket?.providerStatus.toLowerCase() != 'closed') {
        ref.invalidate(chatMergeRequestFetchProvider(url));
      }
    });
  }
  return (
    ticket: ticket,
    flow: flow,
    stage: flow == null || ticket == null
        ? null
        : ticketStageLabel(l, flow, ticket),
    note: _missing(l, url, loading, failure),
    loading: loading,
  );
}

/// What stands in for the title while there is no ticket.
String _missing(AppL10n l, String url, bool loading, Failure? failure) {
  if (loading) return l.chatMrLoading;
  final host =
      FindLinkedTicket.parse(url)?.host ??
      const ParseMergeRequestLink()(url)?.host ??
      '';
  return failure is NotFoundFailure
      ? l.chatMrNoAccount(host)
      : l.chatMrUnavailable;
}

/// Opens the ticket behind [url] beside the chat, or its page while the app
/// does not have it.
void openLinkedTicket(WidgetRef ref, String url, Ticket? ticket) {
  if (ticket != null) {
    ref.read(appNavProvider.notifier).openTicket(ticket.id);
  } else if (FindLinkedTicket.parse(url) != null) {
    openChatLink(ref, url);
  } else {
    openExternally(url);
  }
}
