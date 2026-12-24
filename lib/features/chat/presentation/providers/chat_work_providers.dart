import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/usecases/find_linked_ticket.dart';
import '../../domain/usecases/list_chat_links.dart';
import '../../domain/usecases/list_chat_work.dart';
import 'chat_providers.dart';
import 'merge_request_providers.dart';
import 'zentao_link_providers.dart';

/// A linked ticket as far as it is known: the ticket once there is one, else
/// whether it is still being asked for or why it could not be had.
typedef ChatLinkedTicket = ({Ticket? ticket, bool loading, Failure? failure});

/// The ticket behind a link, asking its provider for it when needed (a merge
/// request each time, as its state moves fast; a ZenTao ticket only when no
/// stored one answers the link).
final chatLinkedTicketProvider = Provider.autoDispose
    .family<ChatLinkedTicket, String>((ref, url) {
      if (FindLinkedTicket.parse(url) == null) {
        final fetch = ref.watch(chatMergeRequestFetchProvider(url));
        return _linked(ref.watch(chatMergeRequestProvider(url)), fetch);
      }
      final ticket = ref.watch(chatZenTaoTicketProvider(url));
      // Only asked for once the stored tickets are read and none answers.
      final read = ref.watch(ticketsProvider.select((t) => t.hasValue));
      if (ticket != null || !read) {
        return (ticket: ticket, loading: ticket == null, failure: null);
      }
      return _linked(null, ref.watch(chatZenTaoFetchProvider(url)));
    });

ChatLinkedTicket _linked(Ticket? ticket, AsyncValue<Result<String>> fetch) => (
  ticket: ticket,
  loading: ticket == null && fetch.isLoading,
  failure: switch (fetch.value) {
    Err(:final failure) when ticket == null => failure,
    _ => null,
  },
);

/// The stored messages of a chat with a link in them.
final chatLinkMessagesProvider = StreamProvider.autoDispose
    .family<List<ChatMessage>, ChatThreadKey>(
      (ref, thread) => ref
          .watch(chatRepositoryProvider)
          .watchLinkMessages(thread.accountId, thread.chatGid),
    );

/// The tickets and merge requests a chat's stored messages mention, the one
/// mentioned last first; loading until those are read.
final chatWorkLinksProvider = Provider.autoDispose
    .family<AsyncValue<List<ChatWorkLink>>, ChatThreadKey>(
      (ref, thread) => ref
          .watch(chatLinkMessagesProvider(thread))
          .whenData(const ListChatWork().call),
    );

/// The links a chat's stored messages hold, apart from that work, the one
/// sent last first; loading until those are read.
final chatSharedLinksProvider = Provider.autoDispose
    .family<AsyncValue<List<ChatSharedLink>>, ChatThreadKey>(
      (ref, thread) => ref
          .watch(chatLinkMessagesProvider(thread))
          .whenData(const ListChatLinks().call),
    );

/// The kind of work a chat's Work tab shows: the first there is any of when
/// its work is first known, else the one picked. Kept while the chat is open,
/// so what comes in later never switches it. Null until there is any.
class ChatWorkKindController extends Notifier<ChatWorkKind?> {
  ChatWorkKindController(this.thread);

  final ChatThreadKey thread;

  @override
  ChatWorkKind? build() {
    final links = chatWorkLinksProvider(thread);
    ref.listen(links, (_, next) => state ??= firstKindOf(next.value));
    return firstKindOf(ref.read(links).value);
  }

  void pick(ChatWorkKind kind) => state = kind;
}

/// The kind, in the panel's order, that comes first in [links].
ChatWorkKind? firstKindOf(List<ChatWorkLink>? links) => ChatWorkKind.values
    .where((kind) => links?.any((link) => link.kind == kind) ?? false)
    .firstOrNull;

final chatWorkKindProvider = NotifierProvider.autoDispose
    .family<ChatWorkKindController, ChatWorkKind?, ChatThreadKey>(
      ChatWorkKindController.new,
    );
