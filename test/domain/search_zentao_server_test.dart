import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_doc_summary.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_search_hit.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_server_match.dart';
import 'package:work_nexus/tools/zentao/domain/repositories/zentao_server_search.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/search_zentao_server.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_search_kind.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_search_results.dart';

class _MockServer extends Mock implements ZenTaoServerSearch {}

ZenTaoServerMatch _match(String accountId, String id, [String type = 'bug']) =>
    ZenTaoServerMatch(accountId: accountId, type: type, id: id);

ZenTaoSearchHit _ticket(String accountId, String id) => ZenTaoSearchHit.ticket(
  Ticket(
    id: '$accountId:bug:$id',
    accountId: accountId,
    projectId: 'p',
    providerType: ProviderType.zentao,
    externalKey: id,
    externalType: 'Bug',
    title: 'Bug $id',
    body: '',
    priority: Priority.medium,
    status: UnifiedStatus.todo,
    providerStatus: 'active',
    sourceHash: 'h',
  ),
);

void main() {
  late _MockServer server;
  late SearchZenTaoServer search;

  setUpAll(() => registerFallbackValue(_match('a', '0')));

  setUp(() {
    server = _MockServer();
    search = SearchZenTaoServer(server, limit: 2);
    when(() => server.load(any())).thenAnswer((call) async {
      final m = call.positionalArguments.single as ZenTaoServerMatch;
      return Ok(_ticket(m.accountId, m.id));
    });
  });

  test('loads what every account finds, in rank order', () async {
    when(
      () => server.find('a1', 'login'),
    ).thenAnswer((_) async => Ok([_match('a1', '3'), _match('a1', '1')]));
    when(
      () => server.find('a2', 'login'),
    ).thenAnswer((_) async => Ok([_match('a2', '2')]));

    final found = await search(['a1', 'a2'], ' login ');

    expect(found.query, 'login');
    expect(found.hits, [
      _ticket('a1', '3'),
      _ticket('a1', '1'),
      _ticket('a2', '2'),
    ]);
    expect(found.failure, isNull);
  });

  test('a failed account or fetch keeps the rest and is reported', () async {
    when(
      () => server.find('a1', 'login'),
    ).thenAnswer((_) async => const Err(NetworkFailure('down')));
    when(
      () => server.find('a2', 'login'),
    ).thenAnswer((_) async => Ok([_match('a2', '2'), _match('a2', '4')]));
    when(
      () => server.load(_match('a2', '4')),
    ).thenAnswer((_) async => const Err(NotFoundFailure('gone')));

    final found = await search(['a1', 'a2'], 'login');

    expect(found.hits, [_ticket('a2', '2')]);
    expect(found.failure, isA<NetworkFailure>());
  });

  test('a query replaced while the servers searched fetches nothing', () async {
    when(
      () => server.find('a1', 'login'),
    ).thenAnswer((_) async => Ok([_match('a1', '3')]));

    final found = await search(['a1'], 'login', stale: () => true);

    expect(found.hits, isEmpty);
    verifyNever(() => server.load(any()));
  });

  test('a too short query searches nothing', () async {
    expect(search.searches('đi'), isFalse);
    expect(search.searches('lỗi'), isTrue);
    expect((await search(['a1'], ' x ')).hits, isEmpty);
    verifyNever(() => server.find(any(), any()));
  });

  test('shows only what the local search does not, the best few on All', () {
    const doc = ZenTaoSearchHit.doc(
      accountId: 'a1',
      doc: ZenTaoDocSummary(id: '7', title: 'Spec', libId: 'l'),
    );
    final hits = [
      _ticket('a1', '1'),
      _ticket('a1', '2'),
      doc,
      _ticket('a1', '3'),
    ];
    final local = ZenTaoSearchResults(
      groups: {
        ZenTaoSearchKind.tickets: [_ticket('a1', '1')],
      },
    );

    expect(search.shown(hits, local, onTab: true), [
      _ticket('a1', '2'),
      doc,
      _ticket('a1', '3'),
    ]);
    expect(search.shown(hits, local, onTab: false), [_ticket('a1', '2'), doc]);
  });
}
