import Foundation

/// What the chat list shows, beyond the search text: a tab's slice, only chats with unread messages, and only chats under
/// the picked categories (none picked: any).
/// Ported from: lib/features/chat/domain/value_objects/chat_list_filter.dart
public struct ChatListFilter: Hashable, Sendable {
    public var tab: ChatListTab
    public var unreadOnly: Bool
    public var categories: Set<String>
    /// The chat that is open. It stays in a list of unread chats although opening it read it, rather than vanish
    /// under the pointer.
    public var openGid: String?

    public init(tab: ChatListTab = .all, unreadOnly: Bool = false, categories: Set<String> = [], openGid: String? = nil) {
        self.tab = tab; self.unreadOnly = unreadOnly; self.categories = categories; self.openGid = openGid
    }

    /// Whether the "Categorize" filter narrows the list at all.
    public var isNarrowed: Bool { unreadOnly || !categories.isEmpty }

    public func matches(_ chat: ChatConversation) -> Bool {
        let kept = openGid != nil && chat.gid == openGid
        return !chat.hidden && !chat.archived && (tab.matches(chat) || (tab == .unread && kept))
            && (!unreadOnly || chat.unreadCount > 0 || kept) && (categories.isEmpty || categories.contains(chat.category))
    }
}
