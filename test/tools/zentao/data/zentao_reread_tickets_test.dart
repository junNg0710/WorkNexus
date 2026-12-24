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

final _board = zentaoProductLabel('1');

/// Bug [id] as stored for product 1's board, or as a detail answers it
/// ([labels] empty: the detail knows nothing of boards).
Ticket _bug(int id, {String status = 'active', List<String>? labels}) => Ticket(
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
  labels: labels ?? [_board],
);

/// A stored bug that a board's list left out is read again from its detail:
/// stored as ZenTao has it now, or taken off that board when ZenTao still has
/// it where the row said — read once a session.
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

  void answer(Result<Ticket> Function(String id) detail) =>
      when(() => registry.adapter.getTicket(any())).thenAnswer(
        (call) async =>
            detail((call.positionalArguments.single as Ticket).externalKey),
      );

  test(
    'a bug closed on the server is stored closed, still on its board',
    () async {
      answer((_) => Ok(_bug(1, status: 'closed', labels: const [])));

      expect(
        await service.rereadTickets([_bug(1)], boardLabel: _board),
        isA<Ok<void>>(),
      );

      final row = await stored(1);
      expect(row.providerStatus, 'closed');
      expect(row.labels, contains(_board));
    },
  );

  test('a bug ZenTao still has as stored left the board some other way '
      '(moved to another product): it comes off that board', () async {
    answer(
      (_) => Ok(
        _bug(1, labels: const []).copyWith(labels: [zentaoProductLabel('4')]),
      ),
    );

    await service.rereadTickets([_bug(1)], boardLabel: _board);

    final row = await stored(1);
    expect(row.providerStatus, 'active');
    expect(row.labels, isNot(contains(_board)));
    expect(row.labels, contains(zentaoProductLabel('4')));
  });

  test(
    'a bug the server no longer has comes off the board; its row stays',
    () async {
      answer(
        (id) => id == '1'
            ? const Err(NotFoundFailure('gone'))
            : Ok(_bug(2, status: 'closed', labels: const [])),
      );

      final res = await service.rereadTickets([
        _bug(1),
        _bug(2),
      ], boardLabel: _board);

      expect(res, isA<Err<void>>());
      // Kept, by the user's choice: only this board's marker goes.
      final rows = await (db.select(
        db.tickets,
      )..where((t) => t.id.equals('zt:bug:1'))).get();
      expect(rows, hasLength(1));
      final gone = await stored(1);
      expect(gone.providerStatus, 'active');
      expect(gone.labels, isNot(contains(_board)));
      expect((await stored(2)).providerStatus, 'closed');
    },
  );

  test('reads each bug once a session, unless the read failed', () async {
    answer((_) => const Err(NetworkFailure('offline')));
    await service.rereadTickets([_bug(1)], boardLabel: _board);
    expect((await stored(1)).labels, contains(_board));

    answer((_) => Ok(_bug(1, status: 'closed', labels: const [])));
    await service.rereadTickets([_bug(1)], boardLabel: _board);
    await service.rereadTickets([_bug(1)], boardLabel: _board);

    verify(() => registry.adapter.getTicket(any())).called(2);
    expect((await stored(1)).providerStatus, 'closed');
  });
}
