import '../entities/chat_message.dart';
import '../value_objects/all_mention.dart';
import '../value_objects/message_content.dart';

/// Whether a message from someone else calls on [userId]: names them
/// (`[@Name](@#40)`) or, in a [group], calls everyone with `@all` (not in
/// code or a web address). A notice the server posted calls on nobody.
class MentionsUser {
  const MentionsUser();

  bool call(ChatMessage message, int userId, {required bool group}) =>
      switch (message.content) {
        TextContent(:final text) when !message.isMine && !message.deleted =>
          text.contains('](@#$userId)') ||
              group && !message.isNotice && allMentionsIn(text).isNotEmpty,
        _ => false,
      };
}
