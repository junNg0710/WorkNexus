import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/usecases/list_chat_work.dart';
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
  test('each ticket once, the one mentioned last first, with the newest '
      'message naming it', () {
    final work = const ListChatWork()([
      _message(
        'm1',
        const MessageContent.text('$_zentao/bug-view-6466.html'),
        serverId: 1,
      ),
      _message(
        'm2',
        const MessageContent.text('$_zentao/task-view-311.html'),
        serverId: 2,
      ),
      _message('m3', const MessageContent.text('no link'), serverId: 3),
      _message(
        'm4',
        const MessageContent.text(
          'again $_zentao/index.php?m=bug&f=view&bugID=6466',
        ),
        serverId: 4,
      ),
    ]);
    expect(work.map((w) => (w.kind, w.messageId)), [
      (ChatWorkKind.bug, 4),
      (ChatWorkKind.task, 2),
    ]);
    expect(work.first.at, DateTime(2026, 5));
  });

  test(
    'tells the kind from the address, and leaves stories and issues out',
    () {
      ChatWorkKind? kindOf(String url) => const ListChatWork()([
        _message('m', MessageContent.text(url)),
      ]).firstOrNull?.kind;
      expect(kindOf('$_gitlab/merge_requests/482'), ChatWorkKind.mergeRequest);
      expect(kindOf('$_zentao/story-view-9.html'), isNull);
      expect(kindOf('$_gitlab/issues/7'), isNull);
    },
  );
}
