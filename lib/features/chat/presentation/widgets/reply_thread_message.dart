import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import '../providers/chat_providers.dart';
import 'chat_labels.dart';
import 'chat_message_byline.dart';
import 'chat_panels.dart';
import 'chat_privacy_mask.dart';
import 'chat_style.dart';
import 'chat_view_in_chat_button.dart';
import 'message_previews.dart';
import 'reply_thread_bubble.dart';

/// One reply of a thread, on its sender's side as in the chat: who and when
/// over the first of a run, then its bubble. Pointed at, it offers the way to
/// it in the chat.
class ReplyThreadMessage extends ConsumerWidget {
  const ReplyThreadMessage({
    super.key,
    required this.chat,
    required this.message,
    required this.users,
    required this.rootId,
    this.firstOfRun = true,
    this.lastOfRun = true,
  });

  final ChatThreadKey chat;
  final ChatMessage message;
  final Map<int, ChatUser> users;
  final int rootId;
  final bool firstOfRun;
  final bool lastOfRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final alignEnd = ChatStyle.watch(
      ref,
      context,
    ).alignEnd(mine: message.isMine);
    final serverId = message.serverId;
    return Padding(
      padding: EdgeInsets.only(
        top: firstOfRun ? s.xl2 : s.xs,
        bottom: lastOfRun
            ? 0
            : spaceAfterPreviews(context, ref, message, gap: s.xs, most: s.xl2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!alignEnd) ...[
            SizedBox(
              width: context.sizes.controlSm,
              child: firstOfRun
                  ? ChatMessageAvatar(message: message, users: users)
                  : null,
            ),
            SizedBox(width: s.lg),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: alignEnd
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (firstOfRun)
                  Padding(
                    padding: EdgeInsets.only(bottom: s.xs),
                    child: _Head(
                      // On one's own side the time says enough.
                      name: alignEnd
                          ? null
                          : chatUserName(context, users, message.senderId),
                      at: message.sentAt,
                    ),
                  ),
                ReplyThreadBubble(
                  chat: chat,
                  message: message,
                  users: users,
                  rootId: rootId,
                  alignEnd: alignEnd,
                  beside: serverId == null
                      ? null
                      : ChatViewInChatButton(
                          onTap: () =>
                              jumpFromPanel(context, ref, chat, serverId),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.name, required this.at});

  final String? name;
  final DateTime at;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    spacing: context.spacing.md,
    children: [
      if (name case final name?)
        Flexible(
          child: ChatPrivacyText(
            name,
            part: ChatPrivacyPart.identity,
            style: context.typography.secondary.copyWith(
              color: context.colors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      Text(
        chatListTime(context, at),
        style: context.typography.meta.copyWith(
          color: context.colors.textSecondary,
        ),
      ),
    ],
  );
}
