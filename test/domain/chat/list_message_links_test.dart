import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/usecases/list_message_links.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';

ChatMessage _message(
  String gid,
  MessageContent content, {
  bool deleted = false,
}) => ChatMessage(
  accountId: 'a',
  chatGid: 'c',
  gid: gid,
  senderId: 2,
  sentAt: DateTime(2026, 5),
  content: content,
  isMine: false,
  deleted: deleted,
);

const _zentao = 'https://zt.example.com/zentao';
const _gitlab = 'https://gitlab.example.com/app/mobile/-';

void main() {
  const links = ListMessageLinks();

  test('splits tickets from other pages, in the order they were written', () {
    final found = links(
      _message(
        'm',
        const MessageContent.text(
          'see $_zentao/bug-view-6466.html then https://example.com/doc '
          'and $_gitlab/merge_requests/482',
        ),
      ),
    );
    expect(found.tickets, [
      '$_zentao/bug-view-6466.html',
      '$_gitlab/merge_requests/482',
    ]);
    expect(found.pages, ['https://example.com/doc']);
  });

  test('a message without links, or taken back, has none', () {
    for (final message in [
      _message('m', const MessageContent.text('plain words')),
      _message(
        'm',
        const MessageContent.text('$_zentao/bug-view-1.html'),
        deleted: true,
      ),
    ]) {
      final found = links(message);
      expect(found.tickets, isEmpty);
      expect(found.pages, isEmpty);
    }
  });

  test('bugs, tasks and merge requests have stages; stories and issues do '
      'not', () {
    expect(ListMessageLinks.hasFlow('$_zentao/bug-view-1.html'), isTrue);
    expect(ListMessageLinks.hasFlow('$_zentao/task-view-1.html'), isTrue);
    expect(ListMessageLinks.hasFlow('$_gitlab/merge_requests/1'), isTrue);
    expect(ListMessageLinks.hasFlow('$_zentao/story-view-1.html'), isFalse);
    expect(ListMessageLinks.hasFlow('$_gitlab/issues/1'), isFalse);
    expect(ListMessageLinks.hasFlow('https://example.com'), isFalse);
  });

  test('the tickets that get a card: each once, in order, no story, issue or '
      'page', () {
    final message = _message(
      'm1',
      const MessageContent.text(
        '$_zentao/task-view-7.html $_zentao/bug-view-1.html '
        'https://example.com $_zentao/story-view-3.html $_gitlab/issues/4 '
        '$_gitlab/merge_requests/2 '
        '$_zentao/index.php?m=bug&f=view&bugID=1 '
        '$_gitlab/merge_requests/2#note_9',
      ),
    );
    expect(const ListMessageLinks().flows(message), [
      '$_zentao/task-view-7.html',
      '$_zentao/bug-view-1.html',
      '$_gitlab/merge_requests/2',
    ]);
  });

  test('CI jobs apart from pages, one card for each job', () {
    final found = links(
      _message(
        'm',
        const MessageContent.text(
          'https://ci.example.com/#/jobs/j-1 '
          'https://ci.example.com/#/jobs/j-1/artifacts '
          'https://ci.example.com/#/jobs/j-2 '
          'https://ci.example.com/#/builds/actions',
        ),
      ),
    );
    expect(found.jobs, [
      'https://ci.example.com/#/jobs/j-1',
      'https://ci.example.com/#/jobs/j-2',
    ]);
    expect(found.pages, ['https://ci.example.com/#/builds/actions']);
    expect(found.tickets, isEmpty);
  });
}
