import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/usecases/mentions_user.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';

ChatMessage _message(
  String gid,
  MessageContent content, {
  bool isMine = false,
  bool deleted = false,
}) => ChatMessage(
  accountId: 'a',
  chatGid: 'c',
  gid: gid,
  senderId: 2,
  sentAt: DateTime(2026, 5),
  content: content,
  isMine: isMine,
  deleted: deleted,
);

void main() {
  const mentions = MentionsUser();
  const named = MessageContent.text('[@Minh](@#40) xem giúp');

  test('names the user and nobody else', () {
    expect(mentions(_message('m', named), 40), isTrue);
    expect(mentions(_message('m', named), 4), isFalse);
    expect(
      mentions(_message('m', const MessageContent.text('@Minh')), 40),
      isFalse,
    );
  });

  test("the user's own and taken back messages do not count", () {
    expect(mentions(_message('m', named, isMine: true), 40), isFalse);
    expect(mentions(_message('m', named, deleted: true), 40), isFalse);
  });
}
