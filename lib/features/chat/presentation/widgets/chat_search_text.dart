import 'package:flutter/widgets.dart';

import '../../domain/entities/chat_message.dart';
import '../../domain/usecases/preview_message_text.dart';
import '../../domain/value_objects/message_content.dart';
import 'chat_text_labels.dart';
import 'message_body.dart';

/// What the results of a search show of [message], on one line: its text as
/// the chat shows it. [words] found only in what that leaves out (the address
/// under a link's own words, a block of code) bring the text as it was written.
String chatSearchText(
  BuildContext context,
  ChatMessage message,
  RegExp? words,
) {
  final (written, shown) = switch (message.content) {
    final TextContent content => (
      content.text,
      const PreviewMessageText()(
        content.text,
        markdown: chatRendersMarkdownContent(content),
      ),
    ),
    LinkContent(:final title, :final url) => (
      title == null ? url : '$title $url',
      title ?? url,
    ),
    CodeContent(:final code) => (code, ''),
    _ => ('', chatPreview(context, message)),
  };
  if (written.isEmpty || (words?.hasMatch(shown) ?? true)) return shown;
  return const PreviewMessageText()(written, markdown: false);
}
