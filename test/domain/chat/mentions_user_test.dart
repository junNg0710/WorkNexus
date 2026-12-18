import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/usecases/mentions_user.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';

ChatMessage _message(
  String gid,
  MessageContent content, {
  bool isMine = false,
  bool deleted = false,
  bool isNotice = false,
}) => ChatMessage(
  accountId: 'a',
  chatGid: 'c',
  gid: gid,
  senderId: 2,
  sentAt: DateTime(2026, 5),
  content: content,
  isMine: isMine,
  deleted: deleted,
  isNotice: isNotice,
);

void main() {
  const mentions = MentionsUser();
  const named = MessageContent.text('[@Minh](@#40) xem giúp');

  test('names the user and nobody else', () {
    expect(mentions(_message('m', named), 40, group: true), isTrue);
    expect(mentions(_message('m', named), 4, group: true), isFalse);
    expect(
      mentions(
        _message('m', const MessageContent.text('@Minh')),
        40,
        group: true,
      ),
      isFalse,
    );
  });

  test("the user's own and taken back messages do not count", () {
    expect(
      mentions(_message('m', named, isMine: true), 40, group: true),
      isFalse,
    );
    expect(
      mentions(_message('m', named, deleted: true), 40, group: true),
      isFalse,
    );
  });

  test('@all in a group calls on everyone in it', () {
    const all = MessageContent.text('@all họp lúc 3h nhé');
    expect(mentions(_message('m', all), 40, group: true), isTrue);
    expect(mentions(_message('m', all), 40, group: false), isFalse);
    expect(
      mentions(_message('m', all, isMine: true), 40, group: true),
      isFalse,
    );
    expect(
      mentions(_message('m', all, deleted: true), 40, group: true),
      isFalse,
    );
    expect(
      mentions(_message('m', all, isNotice: true), 40, group: true),
      isFalse,
    );
  });

  test('an @all in code, a web address or a word calls nobody', () {
    for (final text in [
      'gõ `@all` để gọi',
      'https://example.com/@all',
      'team@all.vn',
      '@allen xem',
    ]) {
      expect(
        mentions(_message('m', MessageContent.text(text)), 40, group: true),
        isFalse,
        reason: text,
      );
    }
  });
}
