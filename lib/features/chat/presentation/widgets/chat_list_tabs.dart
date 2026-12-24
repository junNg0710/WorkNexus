import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/value_objects/chat_list_tab.dart';
import '../providers/chat_providers.dart';
import 'chat_tab_chip.dart';

/// Above the chat list: all chats, the unread ones (and how many), groups,
/// direct chats or bots.
class ChatListTabs extends ConsumerWidget {
  const ChatListTabs({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final current = ref.watch(chatListTabProvider);
    final unread = ref.watch(chatUnreadChatsProvider);
    String label(ChatListTab tab) => switch (tab) {
      ChatListTab.all => l.chatTabAll,
      ChatListTab.unread when unread > 0 => '${l.chatTabUnread} $unread',
      ChatListTab.unread => l.chatTabUnread,
      ChatListTab.groups => l.chatTabGroups,
      ChatListTab.direct => l.chatTabDirect,
      ChatListTab.bots => l.chatTabBots,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.fromLTRB(s.lg, 0, s.lg, s.md),
      child: Row(
        spacing: s.xxs,
        children: [
          for (final tab in ChatListTab.values)
            ChatTabChip(
              label: label(tab),
              selected: tab == current,
              onTap: () => ref.read(chatListTabProvider.notifier).state = tab,
            ),
        ],
      ),
    );
  }
}
