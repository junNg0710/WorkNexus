import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/privacy_mask.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../providers/chat_providers.dart';
import 'chat_files_panel.dart';
import 'chat_info_panel.dart';
import 'chat_layout.dart';
import 'chat_members_panel.dart';
import 'chat_panels.dart';
import 'chat_side_panel_frame.dart';
import 'chat_summary_panel.dart';
import 'chat_tab_chip.dart';
import 'chat_text_scale.dart';
import 'chat_work_panel.dart';
import 'pinned_messages_panel.dart';

/// Beside the chat, one tab at a time: the work it mentions, an AI summary,
/// its pinned messages, what was shared in it and who is in it.
class ChatSidePanelTabs extends ConsumerStatefulWidget {
  const ChatSidePanelTabs({
    super.key,
    required this.thread,
    required this.chat,
    required this.users,
    required this.tab,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;
  final Map<int, ChatUser> users;
  final ChatSidePanel tab;

  @override
  ConsumerState<ChatSidePanelTabs> createState() => _ChatSidePanelTabsState();
}

class _ChatSidePanelTabsState extends ConsumerState<ChatSidePanelTabs> {
  /// The Info tab shows everyone in the group instead.
  bool _members = false;

  @override
  void didUpdateWidget(ChatSidePanelTabs old) {
    super.didUpdateWidget(old);
    if (old.thread != widget.thread || old.tab != widget.tab) _members = false;
  }

  @override
  Widget build(BuildContext context) {
    final ChatSidePanelTabs(:thread, :chat, :users, :tab) = widget;
    final over = !ChatLayoutScope.of(context).infoRoom;
    // Resting beside the chat, the button in the chat's header hides it.
    final close = over ? () => closeChatSidePanel(ref, thread) : null;
    if (_members && tab == ChatSidePanel.info && chat.type == ChatType.group) {
      return ChatMembersPanel(
        thread: thread,
        chat: chat,
        users: users,
        onBack: () => setState(() => _members = false),
        onClose: close,
      );
    }
    return ChatSidePanelFrame(
      header: _Tabs(
        current: tab,
        onPick: (next) => openChatSidePanel(ref, thread, next),
      ),
      onClose: close,
      // Pointing anywhere on the panel shows all of it while it is hidden.
      child: PrivacyRevealRegion(
        child: switch (tab) {
          ChatSidePanel.assistant => ChatSummaryPanel(thread: thread),
          ChatSidePanel.pinned => ChatTextScale(
            child: PinnedMessagesPanel(
              thread: thread,
              chat: chat,
              users: users,
            ),
          ),
          ChatSidePanel.files => ChatFilesPanel(thread: thread),
          ChatSidePanel.info => ChatInfoPanel(
            thread: thread,
            chat: chat,
            users: users,
            onSeeMembers: () => setState(() => _members = true),
          ),
          ChatSidePanel.work ||
          ChatSidePanel.emoji => ChatWorkPanel(thread: thread),
        },
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.current, required this.onPick});

  final ChatSidePanel current;
  final ValueChanged<ChatSidePanel> onPick;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    String label(ChatSidePanel tab) => switch (tab) {
      ChatSidePanel.assistant => l.chatPanelSummary,
      ChatSidePanel.pinned => l.chatPanelPins,
      ChatSidePanel.files => l.chatPanelShared,
      ChatSidePanel.info => l.chatPanelInfo,
      ChatSidePanel.work || ChatSidePanel.emoji => l.chatPanelWork,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: context.spacing.xxs,
        children: [
          for (final tab in ChatSidePanel.values.where((t) => t.isTab))
            ChatTabChip(
              label: label(tab),
              selected: tab == current,
              height: context.sizes.controlMd,
              onTap: () => onPick(tab),
            ),
        ],
      ),
    );
  }
}
