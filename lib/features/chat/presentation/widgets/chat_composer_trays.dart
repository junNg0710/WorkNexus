import 'package:flutter/material.dart';

import '../providers/chat_providers.dart';
import 'chat_auto_reply_trigger.dart';
import 'chat_composer_controller.dart';
import 'chat_reply_suggestions_bar.dart';
import 'chat_sticker_suggestions_bar.dart';

/// Over the composer's box: the replies the AI suggested, and stickers for
/// what is typed (or to answer with).
class ChatComposerTrays extends StatelessWidget {
  const ChatComposerTrays({
    super.key,
    required this.thread,
    required this.text,
    required this.focus,
  });

  final ChatThreadKey thread;
  final ChatComposerController text;
  final FocusNode focus;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ChatAutoReplyTrigger(thread: thread, text: text),
      ChatReplySuggestionsBar(thread: thread, text: text, focus: focus),
      ChatStickerSuggestionsBar(thread: thread, text: text, focus: focus),
    ],
  );
}
