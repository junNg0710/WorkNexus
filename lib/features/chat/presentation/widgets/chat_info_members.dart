import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../core/widgets/inline_status.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/usecases/count_online_members.dart';
import '../../domain/usecases/order_chat_members.dart';
import '../providers/chat_group_providers.dart';
import '../providers/chat_providers.dart';
import 'chat_add_members_dialog.dart';
import 'chat_face_stack.dart';
import 'chat_side_panel_frame.dart';

/// How many faces show before the rest are counted.
const _kFaces = 6;

/// A group's members, the owner and admins first; empty until they are known.
List<int> watchChatMembers(
  WidgetRef ref,
  ChatThreadKey thread,
  ChatConversation chat,
  Map<int, ChatUser> users,
) => const OrderChatMembers()(
  ref.watch(chatMembersProvider(thread)).value?.valueOrNull ?? const [],
  users,
  ownerAccount: chat.ownerAccount,
  adminIds: chat.adminIds,
);

/// The [members] whose faces show; the rest are counted.
List<int> chatFacesOf(List<int> members) => members
    // One more than fit is a face too: it takes the room "+1" would.
    .take(members.length > _kFaces + 1 ? _kFaces : members.length)
    .toList();

/// "Members 12", or "Members" until they are known.
String chatMembersTitle(AppL10n l, List<int> members) => members.isEmpty
    ? l.chatMembersTitle
    : '${l.chatMembersTitle} ${members.length}';

/// A group's members in the Info tab, always the same height however many
/// there are: a few faces and the way to the whole list
/// ([onSeeAll]).
class ChatInfoMembers extends ConsumerWidget {
  const ChatInfoMembers({
    super.key,
    required this.thread,
    required this.chat,
    required this.users,
    required this.onSeeAll,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;
  final Map<int, ChatUser> users;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final members = watchChatMembers(ref, thread, chat, users);
    return ChatPanelCard(
      padding: EdgeInsets.fromLTRB(s.sm, s.lg, s.sm, s.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(left: s.md, right: s.xs),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: context.sizes.controlSm),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      chatMembersTitle(l, members),
                      style: context.typography.body.copyWith(
                        color: context.colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ChatAddMembersButton(
                    thread: thread,
                    chat: chat,
                    members: members,
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: context.sizes.chatMembersRow,
            child: members.isEmpty
                ? ChatMembersUnknown(thread: thread)
                : _Faces(members: members, users: users, onTap: onSeeAll),
          ),
        ],
      ),
    );
  }
}

/// What stands in for the members while they are not known: a spinner, or
/// that they could not be had.
class ChatMembersUnknown extends ConsumerWidget {
  const ChatMembersUnknown({super.key, required this.thread});

  final ChatThreadKey thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fetched = ref.watch(chatMembersProvider(thread));
    if (fetched.hasError || fetched.value is Err) {
      return Padding(
        padding: EdgeInsets.all(context.spacing.md),
        child: AppInlineNote(
          text: AppL10n.of(context).chatMembersFailed,
          isError: true,
        ),
      );
    }
    return fetched.hasValue
        ? const SizedBox.shrink()
        : const AppInlineSpinner();
  }
}

/// Adds people to the group; nothing for who may not.
class ChatAddMembersButton extends ConsumerWidget {
  const ChatAddMembersButton({
    super.key,
    required this.thread,
    required this.chat,
    required this.members,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;
  final List<int> members;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(chatGroupRightsProvider(thread)).addMembers) {
      return const SizedBox.shrink();
    }
    return AppButton.text(
      size: AppButtonSize.extraSmall,
      onPressed: () => ChatAddMembersDialog.show(
        context,
        thread: thread,
        chat: chat,
        members: members.toSet(),
      ),
      child: Text(AppL10n.of(context).chatAddMembers),
    );
  }
}

class _Faces extends StatelessWidget {
  const _Faces({
    required this.members,
    required this.users,
    required this.onTap,
  });

  final List<int> members;
  final Map<int, ChatUser> users;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final c = context.colors;
    final l = AppL10n.of(context);
    final online = const CountOnlineMembers()(members, users);
    final shown = chatFacesOf(members);
    return HoverSurface(
      onTap: onTap,
      semanticLabel: l.chatSeeAllMembers(members.length, online),
      padding: EdgeInsets.symmetric(horizontal: s.md),
      borderRadius: BorderRadius.circular(context.radii.md),
      child: Row(
        spacing: s.md,
        children: [
          ChatFaceStack(
            users: users,
            ids: shown,
            more: members.length - shown.length,
            diameter: context.sizes.controlSm,
            surface: context.chatColors.tile,
          ),
          Expanded(
            child: Text(
              l.chatSeeAll,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: context.typography.body.copyWith(color: c.textSecondary),
            ),
          ),
          Icon(
            LucideIcons.chevronRight300,
            size: context.sizes.iconMd,
            color: c.textSecondary,
          ),
        ],
      ),
    );
  }
}
