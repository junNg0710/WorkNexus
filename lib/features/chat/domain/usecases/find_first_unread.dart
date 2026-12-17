import '../entities/chat_message.dart';

/// The oldest of the [unread] messages a chat was opened with: the newest
/// ones others sent, counted back from the end of [messages] (oldest first).
/// Null when there are none, or when they start before what is loaded.
class FindFirstUnread {
  const FindFirstUnread();

  String? call(List<ChatMessage> messages, int unread) {
    if (unread <= 0) return null;
    var left = unread;
    for (final message in messages.reversed) {
      // The user's own messages and server notices were never unread.
      if (message.isMine || message.isNotice) continue;
      if (--left == 0) return message.gid;
    }
    return null;
  }
}
