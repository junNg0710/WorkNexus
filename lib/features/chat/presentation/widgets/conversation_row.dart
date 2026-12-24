import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/privacy_mask.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/usecases/mentions_user.dart';
import '../../domain/value_objects/message_content.dart';
import '../providers/chat_providers.dart';
import '../providers/chat_typing_providers.dart';
import 'chat_labels.dart';
import 'chat_typing_label.dart';
import 'conversation_menu.dart';
import 'conversation_tile.dart';

/// One chat in the list: its tile with the right-click menu, selecting it on
/// tap. Watches who is typing in this chat, and whether it is the open or
/// the search-picked one, itself: a typing signal or opening a chat redraws
/// only the rows it concerns, not the whole list.
class ConversationRow extends ConsumerWidget {
  const ConversationRow({
    super.key,
    required this.accountId,
    required this.chat,
    required this.title,
    required this.users,
    required this.compact,
  });

  final String accountId;
  final ChatConversation chat;
  final String title;
  final Map<int, ChatUser> users;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final typing = ref.watch(
      chatTypingUsersProvider((accountId: accountId, chatGid: chat.gid)),
    );
    final selected = ref.watch(
      selectedChatGidProvider(accountId).select((gid) => gid == chat.gid),
    );
    // Picked with ↑ / ↓ from the search box (only over search results);
    // scrolled into view.
    final highlighted =
        ref.watch(chatSearchProvider.select((q) => q.trim().isNotEmpty)) &&
        ref.watch(chatSearchHighlightProvider.select((g) => g == chat.gid));
    final withPeer = _withPeer(chat);
    final row = GestureDetector(
      onSecondaryTapUp: (d) =>
          showConversationMenu(context, ref, chat: chat, at: d.globalPosition),
      child: ConversationTile(
        chat: chat,
        title: title,
        avatar: chatAvatarStyle(chat, users),
        presence: withPeer ? chatPresenceOf(users, chat.peerUserId) : null,
        verified: withPeer
            ? chatVerifiedBadge(context, users, chat.peerUserId)
            : null,
        lastSender: _lastSender(context, chat, users),
        typing: _typingLabel(context, chat, users, typing),
        selected: selected,
        highlighted: highlighted,
        compact: compact,
        mentioned: _mentioned(ref),
        onTap: () =>
            ref.read(selectedChatGidProvider(accountId).notifier).state =
                chat.gid,
      ),
    );
    // Pointing anywhere on the row shows all of it while it is blurred.
    return _RevealWhenHighlighted(
      highlighted: highlighted,
      child: PrivacyRevealRegion(child: row),
    );
  }

  /// Whether the last message, still unread, names the user or, in a group,
  /// calls everyone (`@all`). Earlier unread ones are not looked at: a
  /// listed chat knows only its last message.
  bool _mentioned(WidgetRef ref) {
    final last = chat.lastMessage;
    final self = ref.watch(chatSelfUserIdProvider(accountId)).value;
    return chat.unreadCount > 0 &&
        last != null &&
        self != null &&
        const MentionsUser()(last, self, group: chat.type == ChatType.group);
  }
}

/// Scrolls [child] into view when it becomes [highlighted], so stepping with
/// the arrow keys never leaves the picked row off screen.
class _RevealWhenHighlighted extends StatefulWidget {
  const _RevealWhenHighlighted({
    required this.highlighted,
    required this.child,
  });

  final bool highlighted;
  final Widget child;

  @override
  State<_RevealWhenHighlighted> createState() => _RevealWhenHighlightedState();
}

class _RevealWhenHighlightedState extends State<_RevealWhenHighlighted> {
  @override
  void didUpdateWidget(_RevealWhenHighlighted old) {
    super.didUpdateWidget(old);
    if (!widget.highlighted || old.highlighted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A one-to-one chat with someone else: their presence and badge show.
bool _withPeer(ChatConversation chat) =>
    chat.type == ChatType.one2one && !chat.isMyCloud;

/// Who sent a group's last message, for its row; null for one-to-one
/// chats (always the other person or you) and for system notices.
String? _lastSender(
  BuildContext context,
  ChatConversation chat,
  Map<int, ChatUser> users,
) {
  final last = chat.lastMessage;
  if (chat.type == ChatType.one2one || last == null) return null;
  if (last.content is NotificationContent || last.isNotice) return null;
  // A bot only ever speaks for itself.
  if (chat.type != ChatType.group && !last.isMine) return null;
  return last.isMine
      ? AppL10n.of(context).chatYou
      : chatUserName(context, users, last.senderId);
}

/// Who is typing in [chat], for its row: just "typing…" in a one-to-one
/// chat (it can only be the other person), names in a group.
String? _typingLabel(
  BuildContext context,
  ChatConversation chat,
  Map<int, ChatUser> users,
  List<int> typing,
) {
  if (typing.isEmpty) return null;
  return chat.type == ChatType.one2one
      ? AppL10n.of(context).chatTyping
      : chatTypingLabel(context, users, typing);
}
