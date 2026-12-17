import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/usecases/find_first_unread.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';

ChatMessage _message(
  String gid,
  MessageContent content, {
  bool isMine = false,
}) => ChatMessage(
  accountId: 'a',
  chatGid: 'c',
  gid: gid,
  senderId: 2,
  sentAt: DateTime(2026, 5),
  content: content,
  isMine: isMine,
);

void main() {
  const find = FindFirstUnread();
  const text = MessageContent.text('hi');

  test('counts back over what others sent', () {
    final messages = [
      _message('m1', text),
      _message('m2', text),
      _message('mine', text, isMine: true),
      _message('m3', text),
    ];
    expect(find(messages, 1), 'm3');
    expect(find(messages, 2), 'm2');
    expect(find(messages, 3), 'm1');
  });

  test('nothing unread, or more than is loaded: no place to mark', () {
    expect(find([_message('m1', text)], 0), isNull);
    expect(find([_message('m1', text)], 2), isNull);
    expect(find(const [], 1), isNull);
  });
}
