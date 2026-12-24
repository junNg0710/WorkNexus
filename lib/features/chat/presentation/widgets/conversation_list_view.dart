import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import 'conversation_row.dart';
import 'list_row_widget_cache.dart';

/// A chat listed with the title it is shown (and searched) by.
typedef ListedChat = ({ChatConversation chat, String title});

/// The scrolling list of [chats], the pinned ones (which come first) under a
/// heading of their own. A new message re-emits every chat of the account;
/// only the rows whose chat changed are rebuilt — the others keep their
/// widget (see [ListRowWidgetCache]). Each row watches its own selection, so
/// opening a chat redraws two rows, not the list.
class ConversationListView extends StatefulWidget {
  const ConversationListView({
    super.key,
    required this.accountId,
    required this.chats,
    required this.users,
    required this.compact,
  });

  final String accountId;
  final List<ListedChat> chats;
  final Map<int, ChatUser> users;
  final bool compact;

  @override
  State<ConversationListView> createState() => _ConversationListViewState();
}

class _ConversationListViewState extends State<ConversationListView> {
  final _rows = ListRowWidgetCache();

  @override
  void didUpdateWidget(ConversationListView old) {
    super.didUpdateWidget(old);
    if (old.accountId != widget.accountId) _rows.clear();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final chats = widget.chats;
    _rows.retain({for (final e in chats) e.chat.gid});
    final pinned = chats.where((e) => e.chat.starred).length;
    // Headings (strings) among the chats, in the order they show.
    final items = <Object>[
      if (pinned > 0) l.chatSectionPinned,
      ...chats.take(pinned),
      if (pinned < chats.length) l.chatSectionRecent,
      ...chats.skip(pinned),
    ];
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(s.md, 0, s.md, s.xl),
      itemCount: items.length,
      itemBuilder: (context, i) => switch (items[i]) {
        final String label => _Heading(label, key: ValueKey('#$label')),
        final ListedChat item => _rows.row(
          item.chat.gid,
          [item.chat, item.title, widget.users, widget.compact],
          () => ConversationRow(
            key: ValueKey(item.chat.gid),
            accountId: widget.accountId,
            chat: item.chat,
            title: item.title,
            users: widget.users,
            compact: widget.compact,
          ),
        ),
        _ => null,
      },
      // Rows keep their element (hover, privacy reveal) as chats reorder.
      findChildIndexCallback: (key) {
        if (key is! ValueKey<String>) return null;
        final at = items.indexWhere(
          (e) => e is ListedChat ? e.chat.gid == key.value : '#$e' == key.value,
        );
        return at < 0 ? null : at;
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return Padding(
      padding: EdgeInsets.fromLTRB(s.md, s.lg, s.md, s.xs),
      child: Text(
        text,
        style: context.typography.meta.copyWith(
          color: context.colors.textTertiary,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
