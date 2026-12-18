import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:work_nexus/core/domain/adapters/ticket_detail_service.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/assign_zentao_tickets.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/pick_zentao_assignable.dart';

class _MockService extends Mock implements TicketDetailService {}

Ticket _ticket(
  String type,
  String key,
  String status, {
  TicketProviderEntity? entity,
}) => Ticket(
  id: 'zt:$type:$key',
  accountId: 'zt',
  projectId: 'p',
  providerType: ProviderType.zentao,
  externalKey: key,
  externalType: type,
  title: '$type $key',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: status,
  sourceHash: '',
  providerEntity: entity,
);

Ticket _task(String key, String status, {double? left}) =>
    _ticket('task', key, status, entity: ZenTaoTaskEntity(left: left));

List<String> _keys(Iterable<Ticket> tickets) => [
  for (final t in tickets) t.externalKey,
];

void main() {
  group('PickZenTaoAssignable', () {
    test('leaves out what ZenTao would refuse to assign', () {
      final pick = const PickZenTaoAssignable()([
        _ticket('bug', '1', 'active'),
        _ticket('bug', '2', 'resolved'),
        _ticket('bug', '3', 'closed'),
        _task('4', 'doing', left: 3),
        _task('5', 'wait', left: 0),
        _task('6', 'wait'),
        _task('7', 'done'),
        _task('8', 'cancel', left: 2),
        _task('9', 'closed', left: 2),
      ]);

      expect(_keys(pick.assignable), ['1', '2', '4', '7']);
      expect(_keys(pick.skipped), ['3', '5', '6', '8', '9']);
    });
  });

  group('AssignZenTaoTickets', () {
    late _MockService service;

    setUpAll(() => registerFallbackValue(_ticket('bug', '0', 'active')));
    setUp(() => service = _MockService());

    void answer(String key, Result<void> result) => when(
      () => service.assignTicket(
        any(that: isA<Ticket>().having((t) => t.externalKey, 'key', key)),
        assignee: any(named: 'assignee'),
        comment: any(named: 'comment'),
        left: any(named: 'left'),
      ),
    ).thenAnswer((_) async => result);

    test('assigns one by one, carries on past a failure', () async {
      answer('1', const Ok(null));
      answer('2', const Err(NetworkFailure('timed out')));
      answer('4', const Ok(null));
      final progress = <(int, int)>[];

      final report = await AssignZenTaoTickets(service)(
        [
          _ticket('bug', '1', 'active'),
          _ticket('bug', '2', 'active'),
          _ticket('bug', '3', 'closed'),
          _task('4', 'doing', left: 2),
        ],
        assignee: 'son',
        comment: 'over to you',
        onProgress: (done, total) => progress.add((done, total)),
      );

      expect(_keys(report.assigned), ['1', '4']);
      expect([for (final f in report.failed) f.ticket.externalKey], ['2']);
      expect(report.failed.single.failure.message, 'timed out');
      expect(_keys(report.skipped), ['3']);
      expect(progress, [(0, 3), (1, 3), (2, 3), (3, 3)]);
      // Each task keeps its own hours left: none is sent for it.
      verify(
        () => service.assignTicket(
          any(),
          assignee: 'son',
          comment: 'over to you',
        ),
      ).called(3);
    });

    test('asks nothing of ZenTao when every ticket is skipped', () async {
      final report = await AssignZenTaoTickets(service)([
        _ticket('bug', '3', 'closed'),
      ], assignee: 'son');

      expect(report.assigned, isEmpty);
      expect(report.failed, isEmpty);
      expect(_keys(report.skipped), ['3']);
      verifyZeroInteractions(service);
    });
  });
}
