import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/domain/adapters/zentao_ticket_service.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/repositories/ticket_repository.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/shared/sync/data/sync_coordinator.dart';
import 'package:work_nexus/tools/zentao/data/repositories/classic_zentao_server_search.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_doc.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_search_hit.dart';
import 'package:work_nexus/tools/zentao/domain/entities/zentao_server_match.dart';
import 'package:work_nexus/tools/zentao/domain/repositories/zentao_doc_repository.dart';

class _MockCoordinator extends Mock implements SyncCoordinator {}

class _MockTickets extends Mock implements TicketRepository {}

class _MockTicketService extends Mock implements ZenTaoTicketService {}

class _MockDocs extends Mock implements ZenTaoDocRepository {}

const _bug = ZenTaoServerMatch(accountId: 'a1', type: 'bug', id: '42');

const _stored = Ticket(
  id: 'a1:bug:42',
  accountId: 'a1',
  projectId: 'a1:bug',
  providerType: ProviderType.zentao,
  externalKey: '42',
  externalType: 'Bug',
  title: 'Login fails',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'active',
  sourceHash: 'h',
);

void main() {
  late _MockCoordinator coordinator;
  late _MockTickets tickets;
  late _MockTicketService service;
  late _MockDocs docs;
  late ClassicZenTaoServerSearch search;

  setUp(() {
    coordinator = _MockCoordinator();
    tickets = _MockTickets();
    service = _MockTicketService();
    docs = _MockDocs();
    search = ClassicZenTaoServerSearch(coordinator, tickets, service, docs);
  });

  Future<ZenTaoSearchHit> loaded() async =>
      (await search.load(_bug) as Ok<ZenTaoSearchHit>).value;

  void fetchAnswers(Result<String> result) => when(
    () => service.fetchZenTaoTicket(
      host: any(named: 'host'),
      type: 'bug',
      id: '42',
      accountId: 'a1',
    ),
  ).thenAnswer((_) async => result);

  test('an account that is not signed in cannot be searched', () async {
    when(() => coordinator.rawClientFor('a1')).thenAnswer((_) async => null);
    expect(await search.find('a1', 'login'), isA<Err<Object?>>());
  });

  test('a ticket kept on this device is not fetched again', () async {
    when(() => tickets.getTicket('a1:bug:42')).thenAnswer((_) async => _stored);

    expect(await loaded(), const ZenTaoSearchHit.ticket(_stored));
    verifyNever(
      () => service.fetchZenTaoTicket(
        host: any(named: 'host'),
        type: any(named: 'type'),
        id: any(named: 'id'),
        accountId: any(named: 'accountId'),
      ),
    );
  });

  test('a ticket not on this device is fetched and read back', () async {
    var stored = false;
    when(
      () => tickets.getTicket('a1:bug:42'),
    ).thenAnswer((_) async => stored ? _stored : null);
    when(
      () => service.fetchZenTaoTicket(
        host: any(named: 'host'),
        type: 'bug',
        id: '42',
        accountId: 'a1',
      ),
    ).thenAnswer((_) async {
      stored = true;
      return const Ok('a1:bug:42');
    });

    expect(await loaded(), const ZenTaoSearchHit.ticket(_stored));
  });

  test('a ticket that cannot be fetched is a failure', () async {
    when(() => tickets.getTicket('a1:bug:42')).thenAnswer((_) async => null);
    fetchAnswers(const Err(NetworkFailure('down')));

    final loaded = await search.load(_bug);

    expect(loaded, isA<Err<ZenTaoSearchHit>>());
    expect((loaded as Err).failure, isA<NetworkFailure>());
  });

  test('a document kept on this device comes from its copy', () async {
    when(() => docs.watchDoc('a1', '7')).thenAnswer(
      (_) => Stream.value(
        const ZenTaoDoc(id: '7', title: 'Wallet spec', libId: 'l3'),
      ),
    );

    final loaded = await search.load(
      const ZenTaoServerMatch(accountId: 'a1', type: 'doc', id: '7'),
    );

    final hit = (loaded as Ok<ZenTaoSearchHit>).value as ZenTaoDocHit;
    expect(hit.doc.title, 'Wallet spec');
    expect(hit.doc.libId, 'l3');
  });
}
