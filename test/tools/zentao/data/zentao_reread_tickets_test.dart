import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/data/mappers/mappers.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter.dart';
import 'package:work_nexus/core/domain/adapters/provider_adapter_registry.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/platform/credential_store.dart';
import 'package:work_nexus/core/util/synthetic_labels.dart';
import 'package:work_nexus/shared/sync/data/sync_coordinator.dart';
import 'package:work_nexus/tools/zentao/data/services/zentao_ticket_service_impl.dart';

class _Credentials extends CredentialStore {
  @override
  Future<String?> read(String ref) async => 'secret';

  @override
  Future<void> write(String ref, String secret) async {}
}

class _MockAdapter extends Mock implements ProviderAdapter {}

class _Registry implements ProviderAdapterRegistry {
  final adapter = _MockAdapter();

  @override
  ProviderAdapter? createAdapter(
    Account account,
    String secret, {
    dynamic zenClient,
  }) => adapter;
}

const _account = Account(
  id: 'zt',
  workspaceId: 'ws',
  providerType: ProviderType.zentao,
  handle: 'me',
  baseUrl: 'https://zentao.test',
  credentialsRef: 'secret:zt',
);

Ticket _bug(int id, {String status = 'active'}) => Ticket(
  id: 'zt:bug:$id',
  accountId: 'zt',
  projectId: 'zt:p',
  providerType: ProviderType.zentao,
  externalKey: '$id',
  externalType: 'Bug',
  title: 'Bug $id',
  body: '',
  priority: Priority.medium,
  status: status == 'closed' ? UnifiedStatus.done : UnifiedStatus.inbox,
  providerStatus: status,
  sourceHash: '$id-$status',
  labels: [zentaoProductLabel('1')],
);

/// A stored bug a view showed to be out of date is read again from its
/// detail and stored as ZenTao has it now — once a session.
void main() {
  late AppDatabase db;
  late _Registry registry;
  late ZenTaoTicketServiceImpl service;

  setUpAll(() => registerFallbackValue(_bug(0)));

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    registry = _Registry();
    final coordinator = SyncCoordinator(db, _Credentials(), registry: registry);
    await coordinator.upsert(_account, [_bug(1), _bug(2)]);
    service = ZenTaoTicketServiceImpl(coordinator: coordinator);
  });

  tearDown(() => db.close());

  Future<Ticket> stored(int id) async => ticketFromRow(
    await (db.select(
      db.tickets,
    )..where((t) => t.id.equals('zt:bug:$id'))).getSingle(),
  );

  test('stores what the detail says, keeping the board labels', () async {
    // The detail knows nothing of the product board the row was stored for.
    when(() => registry.adapter.getTicket(any())).thenAnswer(
      (_) async => Ok(_bug(1, status: 'closed').copyWith(labels: const [])),
    );

    expect(await service.rereadTickets([_bug(1)]), isA<Ok<void>>());

    final row = await stored(1);
    expect(row.providerStatus, 'closed');
    expect(row.labels, contains(zentaoProductLabel('1')));
  });

  test('reads each bug at most once a session', () async {
    when(
      () => registry.adapter.getTicket(any()),
    ).thenAnswer((_) async => Ok(_bug(1, status: 'closed')));

    await service.rereadTickets([_bug(1)]);
    await service.rereadTickets([_bug(1)]);

    verify(() => registry.adapter.getTicket(any())).called(1);
  });

  test('a bug the server no longer has keeps its row; the others are '
      'stored', () async {
    when(() => registry.adapter.getTicket(any())).thenAnswer(
      (call) async =>
          (call.positionalArguments.single as Ticket).externalKey == '1'
          ? const Err(NotFoundFailure('gone'))
          : Ok(_bug(2, status: 'closed')),
    );

    final res = await service.rereadTickets([_bug(1), _bug(2)]);

    expect(res, isA<Err<void>>());
    expect((await stored(1)).providerStatus, 'active');
    expect((await stored(2)).providerStatus, 'closed');
  });
}
