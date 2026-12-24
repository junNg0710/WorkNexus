import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/usecases/list_chat_links.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';

ChatMessage _message(String gid, MessageContent content, {int? serverId}) =>
    ChatMessage(
      accountId: 'a',
      chatGid: 'c',
      gid: gid,
      senderId: 2,
      sentAt: DateTime(2026, 5),
      content: content,
      isMine: false,
      serverId: serverId,
    );

const _zentao = 'https://zt.example.com/zentao';
const _gitlab = 'https://gitlab.example.com/app/mobile/-';

void main() {
  List<String> urls(List<ChatMessage> messages) => [
    for (final link in const ListChatLinks()(messages)) link.url,
  ];

  test('pages, stories and issues, the one sent last first; work has its own '
      'list', () {
    final found = const ListChatLinks()([
      _message(
        'm1',
        const MessageContent.text(
          'https://a.example/one and $_zentao/bug-view-6466.html',
        ),
        serverId: 1,
      ),
      _message(
        'm2',
        const MessageContent.text('$_zentao/story-view-9.html'),
        serverId: 2,
      ),
      _message(
        'm3',
        const MessageContent.text('$_gitlab/merge_requests/482'),
        serverId: 3,
      ),
      _message(
        'm4',
        const MessageContent.text('$_gitlab/issues/7'),
        serverId: 4,
      ),
    ]);
    expect(found.map((f) => (f.url, f.isTicket, f.messageId)), [
      ('$_gitlab/issues/7', true, 4),
      ('$_zentao/story-view-9.html', true, 2),
      ('https://a.example/one', false, 1),
    ]);
  });

  test('an address sent twice is one, at its newest message; a message with '
      'several gives each', () {
    final found = const ListChatLinks()([
      _message(
        'm1',
        const MessageContent.text('https://a.example/one'),
        serverId: 1,
      ),
      _message(
        'm2',
        const MessageContent.text(
          'https://a.example/one https://b.example/two',
        ),
        serverId: 2,
      ),
    ]);
    expect(found.map((f) => (f.url, f.messageId)), [
      ('https://a.example/one', 2),
      ('https://b.example/two', 2),
    ]);
  });

  test('a retracted message takes its links away', () {
    const text = MessageContent.text('https://a.example/one');
    expect(urls([_message('m1', text)]), hasLength(1));
    expect(urls([_message('m1', text).copyWith(deleted: true)]), isEmpty);
  });
}
