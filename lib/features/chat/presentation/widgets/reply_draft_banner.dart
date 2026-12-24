import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/chat_user.dart';
import '../providers/chat_providers.dart';
import 'chat_labels.dart';
import 'reply_media_thumb.dart';

/// On top of the composer's box while [thread] is being replied in: which
/// message — sender and a one-line preview — with a button to cancel.
class ReplyDraftBanner extends ConsumerWidget {
  const ReplyDraftBanner({
    super.key,
    required this.thread,
    required this.onCancel,
  });

  final ChatThreadKey thread;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final message = ref.watch(chatReplyDraftProvider(thread));
    if (message == null) return const SizedBox.shrink();
    final s = context.spacing;
    return Padding(
      padding: EdgeInsets.fromLTRB(s.md, s.md, s.md, 0),
      child: _ReplyDraftCard(
        message: message,
        accountId: thread.accountId,
        onCancel: onCancel,
      ),
    );
  }
}

class _ReplyDraftCard extends ConsumerWidget {
  const _ReplyDraftCard({
    required this.message,
    required this.accountId,
    required this.onCancel,
  });

  final ChatMessage message;
  final String accountId;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final users =
        ref.watch(chatUsersProvider(accountId)).asData?.value ??
        const <int, ChatUser>{};
    final name = message.isMine && !users.containsKey(message.senderId)
        ? l.chatYou
        : chatUserName(context, users, message.senderId);
    final style = context.typography.secondary;
    return Container(
      padding: EdgeInsets.fromLTRB(s.xl, s.sm, s.sm, s.sm),
      decoration: BoxDecoration(
        color: context.chatColors.inset,
        borderRadius: BorderRadius.circular(context.radii.md),
      ),
      child: Row(
        children: [
          if (!message.deleted && ReplyMediaThumb.shows(message.content)) ...[
            ReplyMediaThumb(accountId: accountId, content: message.content),
            SizedBox(width: s.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l.chatReplyingTo} $name',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(
                    color: context.chatColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  message.deleted
                      ? l.chatRetracted
                      : chatPreview(context, message),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
          AppIconButton(
            icon: LucideIcons.x300,
            size: AppIconButtonSize.small,
            tooltip: l.chatCancelReply,
            onPressed: onCancel,
          ),
        ],
      ),
    );
  }
}
