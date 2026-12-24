import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import 'chat_avatar.dart';
import 'chat_labels.dart';
import 'chat_privacy_mask.dart';

/// Over a message shown on its own beside the chat: who sent it, and on what
/// day and when.
class ChatMessageByline extends StatelessWidget {
  const ChatMessageByline({
    super.key,
    required this.message,
    required this.users,
  });

  final ChatMessage message;
  final Map<int, ChatUser> users;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ChatPrivacyText(
        chatUserName(context, users, message.senderId),
        part: ChatPrivacyPart.identity,
        style: context.typography.bodyStrong.copyWith(
          color: context.colors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      Text(
        chatWhen(context, message.sentAt),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.typography.bodySm.copyWith(
          color: context.colors.textSecondary,
        ),
      ),
    ],
  );
}

/// The small face of who sent [message].
class ChatMessageAvatar extends StatelessWidget {
  const ChatMessageAvatar({
    super.key,
    required this.message,
    required this.users,
  });

  final ChatMessage message;
  final Map<int, ChatUser> users;

  @override
  Widget build(BuildContext context) {
    final side = context.sizes.controlSm;
    return ChatPrivacyMask(
      part: ChatPrivacyPart.identity,
      mask: ChatAvatar(name: '', masked: true, diameter: side),
      child: ChatAvatar(
        name: chatUserName(context, users, message.senderId),
        imageUrl: chatAvatarUrl(users, message.senderId),
        diameter: side,
      ),
    );
  }
}
