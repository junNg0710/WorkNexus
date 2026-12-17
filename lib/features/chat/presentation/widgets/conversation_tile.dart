import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/privacy_mask.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/value_objects/chat_presence.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import 'chat_avatar.dart';
import 'chat_labels.dart';
import 'chat_privacy_mask.dart';
import 'chat_unread_count.dart';
import 'conversation_preview_line.dart';

/// One row of the chat list: avatar, title, last message, time and unread.
class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.chat,
    required this.title,
    required this.selected,
    this.highlighted = false,
    required this.onTap,
    required this.avatar,
    this.presence,
    this.verified,
    this.lastSender,
    this.typing,
    this.compact = false,
    this.mentioned = false,
  });

  /// Tighter side margins, for the narrowed chat list.
  final bool compact;

  /// The unread messages name the user.
  final bool mentioned;

  final ChatConversation chat;
  final String title;
  final bool selected;

  /// Picked with the arrow keys from the search box: Enter opens it.
  final bool highlighted;
  final VoidCallback onTap;

  /// See `chatAvatarStyle`.
  final ChatAvatarStyle avatar;

  /// The other person's presence (one-to-one chats).
  final ChatPresence? presence;

  /// The other person's "verified" check (one-to-one chats, leading roles).
  final ChatVerifiedBadge? verified;

  /// Who sent the last message, shown before its preview (groups).
  final String? lastSender;

  /// Who is typing, shown in place of the last message while set.
  final String? typing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final unread = chat.unreadCount > 0;
    final loud = unread && !chat.muted;
    final s = context.spacing;
    final side = context.sizes.controlMd + s.md;
    final avatarWidget = ChatAvatar(
      name: title,
      imageUrl: avatar.imageUrl,
      label: avatar.label,
      background: avatar.background,
      icon: avatar.icon,
      presence: presence,
      verified: verified,
      shape: avatar.shape,
      diameter: side,
    );
    return _TileInk(
      selected: selected,
      highlighted: highlighted,
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? s.sm : s.md,
          vertical: s.md,
        ),
        child: Row(
          children: [
            ChatPrivacyMask(
              part: ChatPrivacyPart.identity,
              mask: ChatAvatar(
                name: '',
                masked: true,
                icon: chat.type == ChatType.one2one
                    ? null
                    : LucideIcons.users300,
                presence: presence,
                verified: verified,
                shape: avatar.shape,
                diameter: side,
              ),
              child: avatarWidget,
            ),
            SizedBox(width: context.spacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ChatPrivacyText(
                          title,
                          part: ChatPrivacyPart.identity,
                          style: context.typography.subtitle.copyWith(
                            color: c.textPrimary,
                            fontWeight: loud
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                      Text(
                        chatListTime(context, chat.lastActiveAt),
                        style: context.typography.captionSm.copyWith(
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: context.spacing.xxs),
                  Row(
                    children: [
                      Expanded(
                        child: ChatPrivacyMask(
                          part: ChatPrivacyPart.preview,
                          mask: Text(
                            kPrivacyMaskText,
                            maxLines: 1,
                            style: context.typography.secondary.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                          child: ConversationPreviewLine(
                            chat: chat,
                            lastSender: lastSender,
                            typing: typing,
                          ),
                        ),
                      ),
                      if (chat.muted) ...[
                        SizedBox(width: context.spacing.sm),
                        Icon(
                          LucideIcons.bellOff300,
                          size: context.sizes.iconSm,
                          color: c.textTertiary,
                        ),
                      ],
                      if (unread && mentioned) ...[
                        SizedBox(width: s.sm),
                        ChatUnreadCount(
                          label: '@',
                          semanticLabel: AppL10n.of(context).chatMentionedYou,
                        ),
                      ],
                      if (unread) ...[
                        SizedBox(width: s.sm),
                        ChatUnreadCount(
                          count: chat.unreadCount,
                          muted: chat.muted,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The row's own ink layer. The list pane paints an opaque surface between
/// the tile and the app's Material, which would hide the InkWell's hover and
/// splash; a local Material carries them instead, over the selection fill,
/// which eases between rows as the open chat changes.
class _TileInk extends StatelessWidget {
  const _TileInk({
    required this.selected,
    required this.highlighted,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final bool highlighted;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(context.radii.card);
    return AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.fast),
      curve: AppMotion.enter,
      decoration: BoxDecoration(
        color: selected
            ? context.chatColors.selected
            : highlighted
            ? context.colors.hoverFill
            : Colors.transparent,
        borderRadius: radius,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: WidgetStateMouseCursor.clickable,
          onTap: onTap,
          borderRadius: radius,
          child: child,
        ),
      ),
    );
  }
}
