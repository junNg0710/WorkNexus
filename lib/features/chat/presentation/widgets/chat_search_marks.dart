import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/text_marks.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_search_providers.dart';

/// The words a search of the chat looks for, for the text of a message to
/// mark in itself.
class ChatSearchMarks extends InheritedWidget {
  const ChatSearchMarks({super.key, required this.marks, required super.child});

  final TextMarks? marks;

  /// Null where there is nothing to mark.
  static TextMarks? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatSearchMarks>()?.marks;

  @override
  bool updateShouldNotify(ChatSearchMarks old) => marks != old.marks;
}

/// Gives [child], the text of [message], the words to mark while the chat is
/// searched and it has them; stronger in the result gone to last. Only such
/// messages are drawn again as the user types.
class MessageSearchMarks extends ConsumerWidget {
  const MessageSearchMarks({
    super.key,
    required this.accountId,
    required this.message,
    required this.child,
  });

  final String accountId;
  final ChatMessage message;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = switch (message.content) {
      TextContent(:final text) => text,
      LinkContent(:final url, :final title) => '$title $url',
      CodeContent(:final code) => code,
      _ => null,
    };
    // A message is searched by its text alone.
    if (text == null) return child;
    final chat = (accountId: accountId, chatGid: message.chatGid);
    final words = ref.watch(
      chatSearchWordsProvider(
        chat,
      ).select((words) => words?.hasMatch(text) ?? false ? words : null),
    );
    final picked = ref.watch(
      chatThreadSearchProvider(chat).select((s) => s.picked == message.gid),
    );
    final c = context.chatColors;
    return ChatSearchMarks(
      marks: words == null
          ? null
          : TextMarks(
              words: words,
              style: picked
                  ? TextStyle(
                      color: c.onSearchHit,
                      backgroundColor: c.searchHit,
                    )
                  : TextStyle(backgroundColor: c.searchHitOther),
            ),
      child: child,
    );
  }
}
