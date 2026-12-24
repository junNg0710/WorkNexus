import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/usecases/order_chat_roles.dart';
import '../providers/chat_providers.dart';
import 'chat_info_members.dart';
import 'chat_labels.dart';
import 'chat_member_row.dart';
import 'chat_role_tabs.dart';
import 'chat_side_panel_frame.dart';
import 'chat_tab_chip.dart';

/// Everyone in a group, in the side panel's place: the role chips stay put on
/// top while the people of the picked role scroll under them.
class ChatMembersPanel extends ConsumerStatefulWidget {
  const ChatMembersPanel({
    super.key,
    required this.thread,
    required this.chat,
    required this.users,
    required this.onBack,
    this.onClose,
  });

  final ChatThreadKey thread;
  final ChatConversation chat;
  final Map<int, ChatUser> users;
  final VoidCallback onBack;

  /// Closes the whole panel; null while it rests beside the chat.
  final VoidCallback? onClose;

  @override
  ConsumerState<ChatMembersPanel> createState() => _ChatMembersPanelState();
}

class _ChatMembersPanelState extends ConsumerState<ChatMembersPanel> {
  /// Takes the keyboard from the composer, so Esc goes back.
  final _focus = FocusNode(debugLabel: 'chat members');

  /// The role shown; null for everyone.
  String? _role;

  @override
  void initState() {
    super.initState();
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final thread = widget.thread;
    final chat = widget.chat;
    final users = widget.users;
    final members = watchChatMembers(ref, thread, chat, users);
    bool has(String? role, int id) => chatRoleMatches(role, users[id]?.role);
    // Back to everyone once nobody left has the role picked.
    final role = members.any((id) => has(_role, id)) ? _role : null;
    final shown = members.where((id) => has(role, id)).toList();
    return ChatSidePanelFrame(
      title: chatMembersTitle(AppL10n.of(context), members),
      backTooltip: AppL10n.of(context).chatMembersBack,
      onBack: widget.onBack,
      onClose: widget.onClose,
      action: ChatAddMembersButton(
        thread: thread,
        chat: chat,
        members: members,
      ),
      child: Focus(
        focusNode: _focus,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RoleChips(
              accountId: thread.accountId,
              roles: [for (final id in members) users[id]?.role],
              selected: role,
              onPick: (role) => setState(() => _role = role),
            ),
            Expanded(
              child: members.isEmpty
                  ? ChatMembersUnknown(thread: thread)
                  : ListView.builder(
                      // Another role starts at its top.
                      key: ValueKey(role),
                      padding: EdgeInsets.fromLTRB(s.lg, s.sm, s.lg, s.xl3),
                      itemCount: shown.length,
                      itemBuilder: (context, i) => ChatMemberRow(
                        key: ValueKey(shown[i]),
                        thread: thread,
                        chat: chat,
                        users: users,
                        userId: shown[i],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "All" and one chip per role with how many have it, wrapped so every one
/// shows; none for a single role.
class _RoleChips extends ConsumerWidget {
  const _RoleChips({
    required this.accountId,
    required this.roles,
    required this.selected,
    required this.onPick,
  });

  final String accountId;
  final List<String?> roles;
  final String? selected;
  final ValueChanged<String?> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final order = const OrderChatRoles()(roles);
    if (order.length < 2) return const SizedBox.shrink();
    final names = ref.watch(chatRoleNamesProvider(accountId)).value ?? const {};
    String label(String code) => code.isEmpty
        ? l.chatRoleNone
        : chatRoleLabel(context, code, serverNames: names);
    return Container(
      padding: EdgeInsets.fromLTRB(s.xl, 0, s.xl, s.lg),
      decoration: BoxDecoration(border: Border(bottom: context.hairlineSide)),
      child: Wrap(
        spacing: s.xs,
        runSpacing: s.xs,
        children: [
          ChatTabChip(
            label: l.chatTabAll,
            selected: selected == null,
            onTap: () => onPick(null),
          ),
          for (final code in order)
            ChatTabChip(
              label:
                  '${label(code)} '
                  '${roles.where((r) => chatRoleMatches(code, r)).length}',
              selected: selected == code,
              onTap: () => onPick(code),
            ),
        ],
      ),
    );
  }
}
