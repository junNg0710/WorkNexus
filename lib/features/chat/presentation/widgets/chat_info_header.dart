import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/privacy_mask.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import '../providers/chat_providers.dart';
import 'chat_avatar.dart';
import 'chat_group_edit_controls.dart';
import 'chat_header_subtitle.dart';
import 'chat_labels.dart';
import 'chat_privacy_mask.dart';

/// Top of the chat info: the big picture, the name — both editable by those
/// who may — and the same line as under the chat's title.
class ChatInfoHeader extends StatelessWidget {
  const ChatInfoHeader({
    super.key,
    required this.thread,
    required this.chat,
    required this.users,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;
  final Map<int, ChatUser> users;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final oneToOne = chat.type == ChatType.one2one;
    final withPeer = oneToOne && !chat.isMyCloud;
    final title = chatTitle(context, chat, users);
    final avatar = chatAvatarStyle(chat, users);
    final side = s.xl6 * 2;
    final style = context.typography.title.copyWith(
      color: context.colors.textPrimary,
    );
    return Padding(
      padding: EdgeInsets.only(top: s.lg, bottom: s.xl4),
      child: Column(
        children: [
          ChatPrivacyMask(
            part: ChatPrivacyPart.identity,
            mask: ChatAvatar(
              name: '',
              masked: true,
              icon: oneToOne ? null : LucideIcons.users300,
              shape: avatar.shape,
              diameter: side,
            ),
            child: ChatGroupAvatarEditor(
              thread: thread,
              chat: chat,
              title: title,
              child: ChatAvatar(
                name: title,
                imageUrl: avatar.imageUrl,
                label: avatar.label,
                background: avatar.background,
                icon: avatar.icon,
                shape: avatar.shape,
                presence: withPeer
                    ? chatPresenceOf(users, chat.peerUserId)
                    : null,
                verified: withPeer
                    ? chatVerifiedBadge(context, users, chat.peerUserId)
                    : null,
                diameter: side,
              ),
            ),
          ),
          SizedBox(height: s.xl),
          ChatPrivacyMask(
            part: ChatPrivacyPart.identity,
            mask: Text(
              kPrivacyMaskText,
              textAlign: TextAlign.center,
              style: style,
            ),
            child: ChatGroupTitleEditor(
              thread: thread,
              chat: chat,
              child: SelectableText(
                title,
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
          ),
          ChatHeaderSubtitle(thread: thread, chat: chat, users: users),
        ],
      ),
    );
  }
}
