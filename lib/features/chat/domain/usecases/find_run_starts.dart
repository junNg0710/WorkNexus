import '../entities/chat_message.dart';

/// Splits a chat's messages into runs: what one sender wrote in a few
/// minutes, shown under one name, avatar and time.
class FindRunStarts {
  const FindRunStarts();

  static const _span = Duration(minutes: 5);

  /// The gids of the [messages] (oldest first) that start a run. A null among
  /// them stands for something shown in between, like a day or the
  /// new-messages line: it ends a run, and so does a server notice.
  ///
  /// A run lasts until its sender pauses for five minutes or, [fromFirst],
  /// until five minutes after its first message.
  Set<String> call(Iterable<ChatMessage?> messages, {required bool fromFirst}) {
    final starts = <String>{};
    ChatMessage? since;
    for (final message in messages) {
      if (message == null) {
        since = null;
        continue;
      }
      final goesOn =
          since != null &&
          !since.isNotice &&
          !message.isNotice &&
          since.senderId == message.senderId &&
          message.sentAt.difference(since.sentAt).abs() <= _span;
      if (!goesOn) starts.add(message.gid);
      if (!goesOn || !fromFirst) since = message;
    }
    return starts;
  }
}
