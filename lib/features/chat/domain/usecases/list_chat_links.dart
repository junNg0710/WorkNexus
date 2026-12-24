import '../entities/chat_message.dart';
import 'identify_linked_ticket.dart';
import 'list_message_links.dart';

/// A link sent in a chat: its address, whether it names a story or an issue
/// ([isTicket]) rather than a web page, and the newest message with it.
typedef ChatSharedLink = ({
  String url,
  bool isTicket,
  int? messageId,
  int senderId,
  DateTime at,
});

/// The links sent in a chat's messages (oldest first), the one sent last
/// first, each address once. Bugs, tasks and merge requests are left to
/// `ListChatWork`, which lists them with where they stand.
class ListChatLinks {
  const ListChatLinks();

  List<ChatSharedLink> call(Iterable<ChatMessage> messages) {
    const links = ListMessageLinks();
    final found = <String, ChatSharedLink>{};
    for (final message in messages.toList().reversed) {
      final (:tickets, :jobs, :pages) = links(message);
      for (final url in [
        ...jobs,
        ...pages,
        ...tickets.where((u) => !ListMessageLinks.hasFlow(u)),
      ]) {
        final ticket = const IdentifyLinkedTicket()(url);
        found.putIfAbsent(
          ticket ?? url,
          () => (
            url: url,
            isTicket: ListMessageLinks.isTicketLink(url),
            messageId: message.serverId,
            senderId: message.senderId,
            at: message.sentAt,
          ),
        );
      }
    }
    return found.values.toList();
  }
}
