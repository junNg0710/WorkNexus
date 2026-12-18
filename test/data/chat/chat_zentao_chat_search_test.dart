import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/app/di/chat_zentao_chat_search.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_conversation.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_repository.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_chat_hit.dart';

class _MockChats extends Mock implements ChatRepository {}

ChatMessage _message(MessageContent content, {int senderId = 7}) => ChatMessage(
  accountId: 'a1',
  gid: 'g-$senderId',
  chatGid: 'c1',
  senderId: senderId,
  sentAt: DateTime(2026, 12, 3, 9, 18),
  content: content,
  isMine: false,
  serverId: 42,
);

void main() {
  late _MockChats chats;

  setUp(() {
    chats = _MockChats();
    when(() => chats.watchConversations('a1')).thenAnswer(
      (_) => Stream.value(const [
        ChatConversation(
          accountId: 'a1',
          gid: 'c1',
          type: ChatType.group,
          name: 'DEV_Socialfi',
        ),
      ]),
    );
    when(() => chats.watchUsers('a1')).thenAnswer(
      (_) => Stream.value(const [
        ChatUser(
          accountId: 'a1',
          userId: 7,
          account: 'bot',
          realname: 'Dyno-VN-Flutter',
        ),
      ]),
    );
  });

  Future<List<ZenTaoChatHit>> search(List<ChatMessage> found) async {
    when(
      () => chats.searchMessages('a1', query: 'figma', limit: 5),
    ).thenAnswer((_) async => Ok(found));
    final res = await ChatZenTaoChatSearch(
      chats,
    ).search('a1', 'figma', limit: 5);
    return switch (res) {
      Ok(:final value) => value,
      Err(:final failure) => fail('$failure'),
    };
  }

  test('a Markdown message shows as its words, on one line', () async {
    final hits = await search([
      _message(
        const MessageContent.text(
          '**Figma changes: SocialFi_Paid_Channel**\n'
          '- [Frame 12](https://figma.com/x) by [@Thành](@#40)',
          markdown: true,
        ),
      ),
    ]);
    expect(
      hits.single.text,
      'Figma changes: SocialFi_Paid_Channel Frame 12 by @Thành',
    );
  });

  test('a plain message keeps its asterisks', () async {
    final hits = await search([
      _message(const MessageContent.text('figma **not markdown**')),
    ]);
    expect(hits.single.text, 'figma **not markdown**');
  });

  test('names the chat and the sender, and keeps where to jump', () async {
    final hit = (await search([
      _message(const MessageContent.text('figma')),
    ])).single;
    expect(hit.chatName, 'DEV_Socialfi');
    expect(hit.senderName, 'Dyno-VN-Flutter');
    expect(hit.serverId, 42);
  });

  test('a failed search is passed on', () async {
    when(
      () => chats.searchMessages('a1', query: 'figma', limit: 5),
    ).thenAnswer((_) async => const Err(StorageFailure('db')));
    final res = await ChatZenTaoChatSearch(
      chats,
    ).search('a1', 'figma', limit: 5);
    expect(res, isA<Err<List<ZenTaoChatHit>>>());
  });

  test('chats or members that cannot be read are a failure', () async {
    when(
      () => chats.watchUsers('a1'),
    ).thenAnswer((_) => Stream.error(Exception('db closed')));
    when(() => chats.searchMessages('a1', query: 'figma', limit: 5)).thenAnswer(
      (_) async => Ok([_message(const MessageContent.text('figma'))]),
    );
    final res = await ChatZenTaoChatSearch(
      chats,
    ).search('a1', 'figma', limit: 5);
    expect(res, isA<Err<List<ZenTaoChatHit>>>());
  });

  test('people: real name else login, deleted users left out', () async {
    when(() => chats.watchUsers('a1')).thenAnswer(
      (_) => Stream.value(const [
        ChatUser(
          accountId: 'a1',
          userId: 1,
          account: 'thanh',
          realname: 'Thành',
        ),
        ChatUser(accountId: 'a1', userId: 2, account: 'bot', realname: ''),
        ChatUser(
          accountId: 'a1',
          userId: 3,
          account: 'gone',
          realname: 'Gone',
          deleted: true,
        ),
      ]),
    );
    final res = await ChatZenTaoChatSearch(chats).people('a1');
    final people = switch (res) {
      Ok(:final value) => value,
      Err(:final failure) => fail('$failure'),
    };
    expect(people.map((p) => (p.login, p.name)), [
      ('thanh', 'Thành'),
      ('bot', 'bot'),
    ]);
  });
}
