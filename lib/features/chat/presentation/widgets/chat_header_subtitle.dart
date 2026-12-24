import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/result.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/value_objects/chat_privacy_part.dart';
import '../providers/chat_providers.dart';
import 'chat_labels.dart';
import 'chat_privacy_mask.dart';

/// Under a chat's title: how many members a group has and how many are
/// online, the other person's role and presence, or what the chat is for.
class ChatHeaderSubtitle extends ConsumerWidget {
  const ChatHeaderSubtitle({
    super.key,
    required this.thread,
    required this.chat,
    required this.users,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;
  final Map<int, ChatUser> users;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final peer = chat.isMyCloud ? null : users[chat.peerUserId];
    final text = switch (chat.type) {
      _ when chat.isMyCloud => l.chatMyCloudHint,
      ChatType.one2one => _peerLine(context, ref, peer),
      ChatType.bot || ChatType.system => l.chatNotificationsFrom('ZenTao'),
      _ => _membersLine(l, ref),
    };
    if (text == null) return const SizedBox.shrink();
    return ChatPrivacyText(
      text,
      // The peer's account names them as much as the title does; a count, a
      // role or a status does not.
      part: text == peer?.account ? ChatPrivacyPart.identity : null,
      style: context.typography.bodySm.copyWith(
        color: context.colors.textSecondary,
      ),
    );
  }

  String? _peerLine(BuildContext context, WidgetRef ref, ChatUser? peer) {
    final role = peer?.role?.trim() ?? '';
    final presence = chatPresenceOf(users, chat.peerUserId);
    final parts = [
      if (role.isNotEmpty)
        chatRoleLabel(
          context,
          role,
          serverNames:
              ref.watch(chatRoleNamesProvider(thread.accountId)).value ??
              const {},
        ),
      if (presence != null) chatPresenceLabel(context, presence),
    ];
    if (parts.isEmpty) return peer?.account;
    return [
      parts.first,
      ...parts.skip(1).map((p) => p.toLowerCase()),
    ].join(', ');
  }

  String? _membersLine(AppL10n l, WidgetRef ref) {
    // `value`, not `asData`: keeps the last count while it refreshes.
    final members = ref.watch(chatMemberCountProvider(thread)).value;
    if (members is! Ok<int>) return null;
    final online = ref.watch(chatOnlineCountProvider(thread));
    return [
      l.chatMembers(members.value),
      if (online != null) l.chatOnlineCount(online),
    ].join(', ');
  }
}
