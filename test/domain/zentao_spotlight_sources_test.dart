import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_chat_hit.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_doc_summary.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_person.dart';
import 'package:work_nexus/tools/zentao/domain/repositories/zentao_chat_search.dart';
import 'package:work_nexus/tools/zentao/domain/repositories/zentao_doc_repository.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/list_zentao_search_docs.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/list_zentao_search_people.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/search_zentao_messages.dart';

class _MockChatSearch extends Mock implements ZenTaoChatSearch {}

class _MockDocs extends Mock implements ZenTaoDocRepository {}

ZenTaoChatHit _hit(String accountId, String text, int day) => ZenTaoChatHit(
  accountId: accountId,
  chatGid: 'c',
  text: text,
  sentAt: DateTime(2026, 12, day),
);

void main() {
  group('SearchZenTaoMessages', () {
    late _MockChatSearch chats;
    late SearchZenTaoMessages search;

    setUp(() {
      chats = _MockChatSearch();
      search = SearchZenTaoMessages(chats, limit: 2, tabLimit: 4);
    });

    test('merges the accounts newest first, enough for the tab', () async {
      when(() => chats.search('a1', 'figma', limit: 4)).thenAnswer(
        (_) async => Ok([
          _hit('a1', 'one', 1),
          _hit('a1', 'three', 3),
          _hit('a1', 'five', 5),
        ]),
      );
      when(() => chats.search('a2', 'figma', limit: 4)).thenAnswer(
        (_) async => Ok([_hit('a2', 'two', 2), _hit('a2', 'four', 4)]),
      );

      final found = await search(['a1', 'a2'], ' figma ');

      expect(found.hits.map((h) => h.text), ['five', 'four', 'three', 'two']);
      expect(found.failure, isNull);
    });

    test('All shows the newest few, the Messages tab all found', () {
      final hits = [for (var d = 1; d <= 4; d++) _hit('a1', '$d', d)];
      expect(search.shown(hits, onTab: false), hasLength(2));
      expect(search.shown(hits, onTab: true), hasLength(4));
    });

    test('a failed account keeps the others and is reported', () async {
      when(
        () => chats.search('a1', 'figma', limit: 4),
      ).thenAnswer((_) async => const Err(StorageFailure('db')));
      when(
        () => chats.search('a2', 'figma', limit: 4),
      ).thenAnswer((_) async => Ok([_hit('a2', 'two', 2)]));

      final found = await search(['a1', 'a2'], 'figma');

      expect(found.hits.map((h) => h.text), ['two']);
      expect(found.failure, isA<StorageFailure>());
    });

    test('a too short query searches nothing', () async {
      expect(search.searches('đ'), isFalse);
      expect(search.searches('đi'), isTrue);
      expect((await search(['a1'], ' x ')).hits, isEmpty);
      verifyNever(() => chats.search(any(), any(), limit: any(named: 'limit')));
    });
  });

  group('ListZenTaoSearchDocs', () {
    test('every account\'s documents, a failed one reported', () async {
      final docs = _MockDocs();
      when(() => docs.cachedDocs('a1')).thenAnswer(
        (_) async => const Ok([
          (
            doc: ZenTaoDocSummary(id: 'd1', title: 'Spec', libId: 'l1'),
            libName: 'Specs',
          ),
        ]),
      );
      when(
        () => docs.cachedDocs('a2'),
      ).thenAnswer((_) async => const Err(StorageFailure('db')));

      final found = await ListZenTaoSearchDocs(docs)(['a1', 'a2']);

      expect(found.docs.single.accountId, 'a1');
      expect(found.docs.single.libName, 'Specs');
      expect(found.failure, isA<StorageFailure>());
    });
  });

  group('ListZenTaoSearchPeople', () {
    test('every account\'s people, a failed one reported', () async {
      final chats = _MockChatSearch();
      when(() => chats.people('a1')).thenAnswer(
        (_) async => const Ok([
          ZenTaoPerson(accountId: 'a1', userId: 1, login: 'lan', name: 'Lan'),
        ]),
      );
      when(
        () => chats.people('a2'),
      ).thenAnswer((_) async => const Err(StorageFailure('db')));

      final found = await ListZenTaoSearchPeople(chats)(['a1', 'a2']);

      expect(found.people.single.login, 'lan');
      expect(found.failure, isA<StorageFailure>());
    });
  });
}
