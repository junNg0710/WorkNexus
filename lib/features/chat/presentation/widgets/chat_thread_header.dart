import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/util/command_shortcuts.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_search_providers.dart';
import 'chat_avatar.dart';
import 'chat_header_offers.dart';
import 'chat_header_subtitle.dart';
import 'chat_labels.dart';
import 'chat_panel_toggle.dart';
import 'chat_panels.dart';
import 'chat_privacy_mask.dart';
import 'chat_search_actions.dart';

/// Top of an open chat: avatar, title and who is in it (a group's members
/// and how many are online, the other person's role and presence). Clicking
/// them shows the chat info; beside them are the open work and a summary of
/// what is new, then the buttons that search the chat and show or hide the
/// side panel.
class ChatThreadHeader extends ConsumerWidget {
  const ChatThreadHeader({
    super.key,
    required this.thread,
    required this.chat,
    required this.users,
  });

  final ChatThreadKey thread;
  final ChatConversation? chat;
  final Map<int, ChatUser> users;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final chat = this.chat;
    final searching = ref.watch(
      chatThreadSearchProvider(thread).select((s) => s.isOpen),
    );
    return LayoutBuilder(
      builder: (context, constraints) => Container(
        height: context.sizes.chatHeader,
        padding: EdgeInsets.only(left: s.xl3, right: s.lg),
        color: context.chatColors.canvas,
        child: Row(
          children: [
            Expanded(
              child: _InfoTap(
                onTap: chat == null
                    ? null
                    : () => openChatSidePanel(ref, thread, ChatSidePanel.info),
                child: chat == null
                    ? const SizedBox.shrink()
                    : _WhoItIsWith(thread: thread, chat: chat, users: users),
              ),
            ),
            if (chat != null) ...[
              SizedBox(width: s.md),
              ChatHeaderOffers(thread: thread, room: constraints.maxWidth),
              SizedBox(width: s.md),
              AppIconButton(
                icon: LucideIcons.search300,
                tooltip: AppL10n.of(
                  context,
                ).chatSearchInChatShortcut(commandShortcutLabel('F')),
                selected: searching,
                onPressed: () => toggleChatSearch(context, ref, thread),
              ),
              SizedBox(width: s.xs),
              ChatPanelToggle(thread: thread),
            ],
          ],
        ),
      ),
    );
  }
}

/// The chat's avatar, title and subtitle.
class _WhoItIsWith extends StatelessWidget {
  const _WhoItIsWith({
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
    final title = chatTitle(context, chat, users);
    final avatar = chatAvatarStyle(chat, users);
    // My Cloud's "peer" is you: no badge.
    final withPeer = chat.type == ChatType.one2one && !chat.isMyCloud;
    final side = context.sizes.controlLg;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: s.xs, vertical: s.xs),
      child: Row(
        children: [
          ChatPrivacyMask(
            part: ChatPrivacyPart.identity,
            mask: ChatAvatar(
              name: '',
              masked: true,
              icon: chat.type == ChatType.one2one ? null : LucideIcons.users300,
              shape: avatar.shape,
              diameter: side,
            ),
            child: ChatAvatar(
              name: title,
              imageUrl: avatar.imageUrl,
              label: avatar.label,
              background: avatar.background,
              icon: avatar.icon,
              shape: avatar.shape,
              diameter: side,
              verified: withPeer
                  ? chatVerifiedBadge(context, users, chat.peerUserId)
                  : null,
            ),
          ),
          SizedBox(width: s.xl),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ChatPrivacyText(
                  title,
                  part: ChatPrivacyPart.identity,
                  style: context.typography.title.copyWith(
                    color: context.colors.textPrimary,
                  ),
                ),
                ChatHeaderSubtitle(thread: thread, chat: chat, users: users),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The avatar and title: a click shows the chat (or group) info.
class _InfoTap extends StatelessWidget {
  const _InfoTap({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final label = AppL10n.of(context).chatInfo;
    return Tooltip(
      message: label,
      child: HoverSurface(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        semanticLabel: label,
        // The header stays flat under the pointer (the hand cursor and the
        // tooltip already say it opens the info panel); keyboard focus still
        // draws the ring.
        tintOnHover: false,
        borderRadius: BorderRadius.circular(context.radii.md),
        child: child,
      ),
    );
  }
}
