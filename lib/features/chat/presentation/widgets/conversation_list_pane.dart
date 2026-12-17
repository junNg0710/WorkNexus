import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/navigation/open_account_profile.dart';
import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_state_view.dart';
import '../../../../core/widgets/inline_status.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/chat_conversation.dart';
import '../../domain/entities/chat_user.dart';
import '../../domain/value_objects/chat_list_tab.dart';
import '../providers/chat_category_providers.dart';
import '../providers/chat_providers.dart';
import 'chat_account_picker.dart';
import 'chat_labels.dart';
import 'chat_list_tabs.dart';
import 'chat_text_scale.dart';
import 'conversation_list_header.dart';
import 'conversation_list_view.dart';

/// Left pane of the chat view: account picker, search and the chat list.
class ConversationListPane extends ConsumerWidget {
  const ConversationListPane({
    super.key,
    required this.accountId,
    this.compact = false,
    this.onViewProfile,
  });

  final String accountId;
  final OpenAccountProfile? onViewProfile;

  /// Narrowed (narrow window): tighter side margins, the same controls.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final chatsAsync = ref.watch(chatConversationsProvider(accountId));
    final users =
        ref.watch(chatUsersProvider(accountId)).asData?.value ??
        const <int, ChatUser>{};
    final query = ref.watch(chatSearchProvider).trim().toLowerCase();
    final filter = ref.watch(chatListFilterProvider);
    final narrowed =
        query.isNotEmpty || filter.isNarrowed || filter.tab != ChatListTab.all;

    final listed =
        [
              // `value`: a failed refresh keeps the chats already listed.
              for (final chat in chatsAsync.value ?? const <ChatConversation>[])
                if (filter.matches(chat))
                  (chat: chat, title: chatTitle(context, chat, users)),
            ]
            .where(
              (e) => query.isEmpty || e.title.toLowerCase().contains(query),
            )
            .toList();
    // In the order they show, which the arrow keys step through: pinned first.
    final visible = [
      ...listed.where((e) => e.chat.starred),
      ...listed.where((e) => !e.chat.starred),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(right: context.hairlineSide),
      ),
      child: Column(
        children: [
          // Sized by its controls: under the tool pane's tabs, its bottom
          // line could never meet the chat header's beside it anyway.
          const ChatAccountPicker(),
          ConversationListHeader(
            accountId: accountId,
            compact: compact,
            onViewProfile: onViewProfile,
            // Only over search results: the full list is not a pick.
            onMove: (step) =>
                query.isEmpty ? null : _moveHighlight(ref, visible, step),
            onSubmitted: () => query.isEmpty
                ? null
                : _openHighlighted(ref, accountId, visible),
          ),
          const ChatListTabs(),
          // The list stays when a refresh fails; the failure shows above it.
          if (chatsAsync.hasError && chatsAsync.hasValue)
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.spacing.xl3,
                vertical: context.spacing.sm,
              ),
              child: AppInlineNote(
                text: l.chatConnectionOffline,
                isError: true,
              ),
            ),
          Expanded(
            child: switch (chatsAsync) {
              _ when chatsAsync.hasError && !chatsAsync.hasValue =>
                AppStateView.error(
                  compact: true,
                  message: l.chatConnectionOffline,
                  onRetry: () =>
                      ref.invalidate(chatConversationsProvider(accountId)),
                ),
              _ when !chatsAsync.hasValue => const AppStateView.loading(
                compact: true,
              ),
              _ when visible.isEmpty => AppStateView.empty(
                compact: true,
                icon: narrowed
                    ? LucideIcons.searchX300
                    : LucideIcons.messagesSquare300,
                title: narrowed ? l.chatListFilterEmpty : l.chatNoConversations,
              ),
              // The rows follow the chat text size, like the messages.
              _ => ChatTextScale(
                child: ConversationListView(
                  accountId: accountId,
                  chats: visible,
                  users: users,
                  compact: compact,
                ),
              ),
            },
          ),
        ],
      ),
    );
  }
}

/// Steps the search highlight by [step] through [visible], from the top (↓)
/// or the bottom (↑) when nothing listed is highlighted yet.
void _moveHighlight(WidgetRef ref, List<ListedChat> visible, int step) {
  if (visible.isEmpty) return;
  // Read now, not from the last build: keys can repeat faster than frames.
  final highlighted = ref.read(chatSearchHighlightProvider);
  final at = visible.indexWhere((e) => e.chat.gid == highlighted);
  final next = at < 0
      ? (step > 0 ? 0 : visible.length - 1)
      : (at + step).clamp(0, visible.length - 1);
  ref.read(chatSearchHighlightProvider.notifier).state = visible[next].chat.gid;
}

/// Opens the highlighted chat — the first listed when none is — as a tap on
/// its row would.
void _openHighlighted(
  WidgetRef ref,
  String accountId,
  List<ListedChat> visible,
) {
  if (visible.isEmpty) return;
  final highlighted = ref.read(chatSearchHighlightProvider);
  final pick =
      visible.where((e) => e.chat.gid == highlighted).firstOrNull ??
      visible.first;
  ref.read(selectedChatGidProvider(accountId).notifier).state = pick.chat.gid;
}
