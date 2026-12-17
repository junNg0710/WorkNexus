import 'package:flutter/material.dart';

import '../../domain/entities/chat_message.dart';
import '../../domain/value_objects/message_content.dart';
import 'chat_bubble_theme.dart';
import 'chat_file_body.dart';
import 'chat_privacy_mask.dart';

/// A file sent as a message, as a card on the canvas instead of inside a
/// bubble (`ChatStyle.cardsOutside`).
class MessageStandaloneCard extends StatelessWidget {
  const MessageStandaloneCard({
    super.key,
    required this.accountId,
    required this.message,
    required this.file,
  });

  final String accountId;
  final ChatMessage message;
  final FileContent file;

  @override
  Widget build(BuildContext context) => ChatPrivacyFade(
    child: ChatBubbleTheme(
      ink: ChatBubbleInk.fromTheme(context),
      child: FileBody(
        accountId: accountId,
        message: message,
        file: file,
        card: true,
      ),
    ),
  );
}
