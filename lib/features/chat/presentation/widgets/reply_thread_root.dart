import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../providers/chat_providers.dart';
import 'chat_message_byline.dart';
import 'chat_panels.dart';
import 'chat_side_panel_frame.dart';
import 'chat_view_in_chat_button.dart';
import 'reply_thread_bubble.dart';

/// The message a thread starts from, set apart from its replies: who, when,
/// the way to it in the chat, and what it says over the panel's full width.
class ReplyThreadRoot extends ConsumerWidget {
  const ReplyThreadRoot({
    super.key,
    required this.chat,
    required this.message,
    required this.users,
    required this.rootId,
  });

  final ChatThreadKey chat;
  final ChatMessage message;
  final Map<int, ChatUser> users;
  final int rootId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final side = chatPanelPadding(context);
    return Container(
      padding: EdgeInsets.fromLTRB(side.left, s.xs, side.right, s.xl3),
      decoration: BoxDecoration(border: Border(bottom: context.hairlineSide)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: s.lg,
            children: [
              ChatMessageAvatar(message: message, users: users),
              Expanded(
                child: ChatMessageByline(message: message, users: users),
              ),
              ChatViewInChatButton(
                onTap: () => jumpFromPanel(context, ref, chat, rootId),
              ),
            ],
          ),
          SizedBox(height: s.lg),
          ReplyThreadBubble(
            chat: chat,
            message: message,
            users: users,
            rootId: rootId,
            alignEnd: false,
          ),
        ],
      ),
    );
  }
}
