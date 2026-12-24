import '../entities/chat_conversation.dart';

/// How many of the chats the list shows (not hidden or archived) have
/// something unread.
class CountUnreadChats {
  const CountUnreadChats();

  int call(Iterable<ChatConversation> chats) =>
      chats.where((c) => !c.hidden && !c.archived && c.unreadCount > 0).length;
}
