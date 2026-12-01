import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/features/chat/data/datasources/chat_local_datasource.dart';
import 'package:work_nexus/features/chat/data/datasources/xxd/xxd_packet.dart';
import 'package:work_nexus/features/chat/data/repositories/chat_packet_ingestor.dart';

const _self = 40;

XxdResponse _packet(String method, Map<String, Object?> data) =>
    XxdResponse({'method': method, 'result': 'success', 'data': data});

Map<String, Object?> _group(List<Object?> members) => {
  'gid': 'g1',
  'type': 'group',
  'name': 'Lang_Evidence',
  'members': members,
};

void main() {
  late AppDatabase db;
  late ChatLocalDatasource local;
  late ChatPacketIngestor ingestor;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    local = ChatLocalDatasource(db);
    ingestor = ChatPacketIngestor(local);
  });
  tearDown(() => db.close());

  Future<ChatConversationRow?> chat() => local.conversation('acc', 'g1');

  group('chatgetbygid', () {
    test('skips a group this account is not a member of', () async {
      await ingestor.ingest(
        'acc',
        _packet('chatgetbygid', _group([32, 41])),
        selfUserId: _self,
      );
      expect(await chat(), isNull);
    });

    test('skips a group with no members left', () async {
      await ingestor.ingest(
        'acc',
        _packet('chatgetbygid', _group([])),
        selfUserId: _self,
      );
      expect(await chat(), isNull);
    });

    test('stores a group this account is in (ids or user objects)', () async {
      await ingestor.ingest(
        'acc',
        _packet(
          'chatgetbygid',
          _group([
            32,
            {'id': _self},
          ]),
        ),
        selfUserId: _self,
      );
      expect(await chat(), isNotNull);
    });

    test('stores a group whose packet has no member list', () async {
      await ingestor.ingest(
        'acc',
        _packet('chatgetbygid', {'gid': 'g1', 'type': 'group', 'name': 'G'}),
        selfUserId: _self,
      );
      expect(await chat(), isNotNull);
    });
  });

  test('chatleave with an empty member list archives the group', () async {
    await local.upsertConversations([
      const ChatConversationsCompanion(
        accountId: Value('acc'),
        gid: Value('g1'),
        type: Value('group'),
        name: Value('Lang_Evidence'),
      ),
    ]);
    await ingestor.ingest(
      'acc',
      _packet('chatleave', _group([])),
      selfUserId: _self,
    );
    expect((await chat())?.archived, isTrue);
  });
}
