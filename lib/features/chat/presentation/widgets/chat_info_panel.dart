import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../providers/chat_group_providers.dart';
import '../providers/chat_providers.dart';
import 'chat_group_actions.dart';
import 'chat_info_about.dart';
import 'chat_info_header.dart';
import 'chat_info_members.dart';
import 'chat_info_quick_actions.dart';
import 'chat_info_settings_link.dart';
import 'chat_info_storage_card.dart';
import 'chat_labels.dart';
import 'chat_profile_groups.dart';
import 'chat_profile_tickets.dart';
import 'chat_side_panel_frame.dart';

/// Who the other person is (one-to-one) or what the group is: its picture and
/// name, what can be done with the chat, details, members, the work and
/// groups shared with a person, and the storage it takes.
class ChatInfoPanel extends ConsumerWidget {
  const ChatInfoPanel({
    super.key,
    required this.thread,
    required this.chat,
    required this.users,
    required this.onSeeMembers,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;
  final Map<int, ChatUser> users;

  /// Shows everyone in the group.
  final VoidCallback onSeeMembers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final group = chat.type == ChatType.group;
    // My Cloud's "peer" is you: nothing shared with yourself.
    final peerId = chat.type == ChatType.one2one && !chat.isMyCloud
        ? chat.peerUserId
        : null;
    final handle = users[peerId]?.account;
    return ListView(
      padding: chatPanelPadding(context),
      children: [
        ChatInfoHeader(thread: thread, chat: chat, users: users),
        ChatInfoQuickActions(thread: thread, chat: chat),
        SizedBox(height: s.xl),
        ChatInfoAbout(thread: thread, chat: chat, users: users),
        if (group)
          ChatInfoMembers(
            thread: thread,
            chat: chat,
            users: users,
            onSeeAll: onSeeMembers,
          ),
        if (peerId != null) ...[
          if (handle != null)
            ChatProfileTickets(
              accountId: thread.accountId,
              handle: handle,
              carded: true,
            ),
          ChatProfileGroups(
            person: (accountId: thread.accountId, userId: peerId),
            carded: true,
          ),
        ],
        ChatInfoStorageCard(thread: thread),
        if (ref.watch(chatGroupRightsProvider(thread)).editSettings)
          ChatInfoSettingsLink(thread: thread, chat: chat),
        if (group)
          ChatGroupExitButton(
            thread: thread,
            chat: chat,
            title: chatTitle(context, chat, users),
          ),
      ],
    );
  }
}
