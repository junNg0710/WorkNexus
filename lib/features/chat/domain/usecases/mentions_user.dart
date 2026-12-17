import '../entities/chat_message.dart';
import '../value_objects/message_content.dart';

/// Whether a message from someone else names [userId] (`[@Name](@#40)`).
class MentionsUser {
  const MentionsUser();

  bool call(ChatMessage message, int userId) => switch (message.content) {
    TextContent(:final text) =>
      !message.isMine && !message.deleted && text.contains('](@#$userId)'),
    _ => false,
  };
}
