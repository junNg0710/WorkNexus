import '../entities/chat_conversation.dart';
import 'chat_list_tab.dart';

/// What the chat list shows, beyond the search text: a tab's slice, and only
/// chats under the picked categories (none picked: any).
final class ChatListFilter {
  const ChatListFilter({
    this.tab = ChatListTab.all,
    this.categories = const {},
    this.openGid,
  });

  final ChatListTab tab;
  final Set<String> categories;

  /// The chat that is open. It stays under the unread tab although opening it
  /// read it, rather than vanish under the pointer.
  final String? openGid;

  /// Whether the category filter narrows the list at all.
  bool get isNarrowed => categories.isNotEmpty;

  bool matches(ChatConversation chat) =>
      !chat.hidden &&
      !chat.archived &&
      (tab.matches(chat) ||
          (tab == ChatListTab.unread && chat.gid == openGid)) &&
      (categories.isEmpty || categories.contains(chat.category));
}
