import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_conversation.dart';
import 'package:work_nexus/features/chat/domain/usecases/count_unread_chats.dart';

ChatConversation _chat(String gid, int unread, {bool hidden = false}) =>
    ChatConversation(
      accountId: 'a',
      gid: gid,
      type: ChatType.group,
      name: gid,
      unreadCount: unread,
      hidden: hidden,
    );

void main() {
  test('counts chats, not messages, and only those the list shows', () {
    expect(
      const CountUnreadChats()([
        _chat('1', 12),
        _chat('2', 1),
        _chat('3', 0),
        _chat('4', 3, hidden: true),
      ]),
      2,
    );
  });
}
