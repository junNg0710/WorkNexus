import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../providers/chat_providers.dart';
import 'chat_avatar.dart';
import 'chat_labels.dart';
import 'chat_member_menu_button.dart';
import 'chat_user_profile_dialog.dart';

/// A group member: picture, name, role and whether they run the group; a tap
/// opens their profile, "…" what the group's owner may do with them.
class ChatMemberRow extends ConsumerWidget {
  const ChatMemberRow({
    super.key,
    required this.thread,
    required this.chat,
    required this.users,
    required this.userId,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;
  final Map<int, ChatUser> users;
  final int userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final c = context.colors;
    final s = context.spacing;
    final accountId = thread.accountId;
    final user = users[userId];
    final name = chatUserName(context, users, userId);
    final owner = user != null && user.account == chat.ownerAccount;
    final self = ref.watch(chatSelfUserIdProvider(accountId)).value;
    final role = user?.role?.trim() ?? '';
    final names = ref.watch(chatRoleNamesProvider(accountId)).value ?? const {};
    return Row(
      children: [
        Expanded(
          child: HoverSurface(
            onTap: () => ChatUserProfileDialog.show(
              context,
              accountId: accountId,
              userId: userId,
            ),
            semanticLabel: name,
            padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.sm),
            borderRadius: BorderRadius.circular(context.radii.md),
            child: Row(
              children: [
                ChatAvatar(
                  name: name,
                  imageUrl: chatAvatarUrl(users, userId),
                  presence: chatPresenceOf(users, userId),
                  verified: chatVerifiedBadge(context, users, userId),
                  diameter: context.sizes.controlLg - s.xxs,
                ),
                SizedBox(width: s.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.typography.bodyStrong.copyWith(
                          color: c.textPrimary,
                        ),
                      ),
                      if (user != null)
                        Text(
                          [
                            '@${user.account}',
                            if (role.isNotEmpty)
                              chatRoleLabel(context, role, serverNames: names),
                          ].join(', '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.typography.bodySm.copyWith(
                            color: c.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (owner)
                  _Tag(l.chatOwner, strong: true)
                else if (chat.adminIds.contains(userId))
                  _Tag(l.chatAdminBadge),
              ],
            ),
          ),
        ),
        if (!owner && userId != self)
          ChatMemberMenuButton(
            thread: thread,
            chat: chat,
            userId: userId,
            name: name,
          ),
      ],
    );
  }
}

/// "Owner" or "Admin" after a member's name.
class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final chat = context.chatColors;
    final s = context.spacing;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.xxs),
      decoration: BoxDecoration(
        color: strong ? chat.selected : chat.inset,
        borderRadius: BorderRadius.circular(context.radii.card),
      ),
      child: Text(
        text,
        style: context.typography.meta.copyWith(
          color: strong ? chat.ink : context.colors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
