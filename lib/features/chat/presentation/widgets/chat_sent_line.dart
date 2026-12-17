import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/privacy_mask.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import 'chat_labels.dart';
import 'chat_privacy_mask.dart';

/// Who sent something listed beside the chat, when, and [more] about it, on
/// one line.
class ChatSentLine extends StatelessWidget {
  const ChatSentLine({
    super.key,
    required this.users,
    required this.senderId,
    required this.at,
    this.more,
  });

  final Map<int, ChatUser> users;
  final int senderId;
  final DateTime at;
  final String? more;

  @override
  Widget build(BuildContext context) {
    Text line(String name) => Text(
      [name, chatWhen(context, at), ?more].join(', '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.typography.bodySm.copyWith(
        color: context.colors.textSecondary,
      ),
    );
    return ChatPrivacyMask(
      part: ChatPrivacyPart.identity,
      mask: line(kPrivacyMaskText),
      child: line(chatUserName(context, users, senderId)),
    );
  }
}
