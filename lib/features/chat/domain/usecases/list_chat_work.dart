import '../entities/chat_message.dart';
import 'find_linked_ticket.dart';
import 'identify_linked_ticket.dart';
import 'list_message_links.dart';

/// What a linked ticket is, as far as its address tells, in the order the
/// side panel offers them.
enum ChatWorkKind { task, bug, mergeRequest }

/// A ticket a chat mentions: its address, what it is, and the newest message
/// naming it and when that was sent.
typedef ChatWorkLink = ({
  String url,
  ChatWorkKind kind,
  int? messageId,
  DateTime at,
});

/// The bugs, tasks and merge requests mentioned in a chat's messages (oldest
/// first), the one mentioned last first, each once however often it was
/// linked. Stories and issues are among its links (`ListChatLinks`).
class ListChatWork {
  const ListChatWork();

  List<ChatWorkLink> call(Iterable<ChatMessage> messages) {
    const links = ListMessageLinks();
    final found = <String, ChatWorkLink>{};
    for (final message in messages.toList().reversed) {
      for (final url in links(
        message,
      ).tickets.where(ListMessageLinks.hasFlow)) {
        found.putIfAbsent(
          const IdentifyLinkedTicket()(url) ?? url,
          () => (
            url: url,
            kind: _kindOf(url),
            messageId: message.serverId,
            at: message.sentAt,
          ),
        );
      }
    }
    return found.values.toList();
  }

  static ChatWorkKind _kindOf(String url) =>
      switch (FindLinkedTicket.parse(url)?.type) {
        'bug' => ChatWorkKind.bug,
        'task' => ChatWorkKind.task,
        _ => ChatWorkKind.mergeRequest,
      };
}
