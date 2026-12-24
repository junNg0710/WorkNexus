import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/compute_zentao_metrics.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/is_due_this_week.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/is_late.dart';

void main() {
  group('IsDueThisWeek (by the end of this week, still open)', () {
    const isDue = IsDueThisWeek();
    const isLate = IsLate();
    final wednesday = DateTime(2026, 10, 14, 15, 30);

    Ticket task(String deadline, {String status = 'doing'}) => Ticket(
      id: 't-$deadline-$status',
      accountId: 'a',
      projectId: 'p1',
      providerType: ProviderType.zentao,
      externalKey: '1',
      title: 'Write the report',
      body: '',
      priority: Priority.high,
      status: UnifiedStatus.inprogress,
      providerStatus: status,
      sourceHash: 'hash',
      externalType: 'task',
      providerEntity: ZenTaoTaskEntity(deadline: deadline),
    );

    test('due any day up to Sunday counts, late ones too', () {
      expect(isDue(task('2026-10-12'), now: wednesday), isTrue);
      expect(isDue(task('2026-10-18'), now: wednesday), isTrue);
      expect(isDue(task('2026-09-30'), now: wednesday), isTrue);
      expect(isDue(task('2026-10-19'), now: wednesday), isFalse);
    });

    test('on a Sunday only that day is left; Monday starts a new week', () {
      final sunday = DateTime(2026, 10, 18, 23, 30);
      expect(isDue(task('2026-10-18'), now: sunday), isTrue);
      expect(isDue(task('2026-10-19'), now: sunday), isFalse);
      final monday = DateTime(2026, 10, 19, 6);
      expect(isDue(task('2026-10-25'), now: monday), isTrue);
      expect(isDue(task('2026-10-26'), now: monday), isFalse);
    });

    test('a done task or one with no deadline does not count', () {
      expect(
        isDue(task('2026-10-13', status: 'done'), now: wednesday),
        isFalse,
      );
      expect(isDue(task('0000-00-00'), now: wednesday), isFalse);
    });

    test('late is past its day and still open', () {
      expect(isLate(task('2026-10-13'), now: wednesday), isTrue);
      expect(isLate(task('2026-10-14'), now: wednesday), isFalse);
      expect(
        isLate(task('2026-10-13', status: 'closed'), now: wednesday),
        isFalse,
      );
    });
  });

  group('ComputeZentaoMetrics', () {
    const compute = ComputeZentaoMetrics();
    const accountId = 'zentao-acc-1';
    const account = Account(
      id: accountId,
      workspaceId: 'ws',
      providerType: ProviderType.zentao,
      handle: 'thanh',
    );

    Ticket makeTicket({
      required String id,
      required String externalType,
      required UnifiedStatus status,
      required String providerStatus,
      String accId = accountId,
      String? assignee = 'Thanh',
      ProviderType provider = ProviderType.zentao,
      TicketProviderEntity? entity,
    }) {
      return Ticket(
        id: id,
        accountId: accId,
        projectId: 'p1',
        providerType: provider,
        externalKey: id,
        title: 'Ticket $id',
        body: '',
        priority: Priority.high,
        status: status,
        providerStatus: providerStatus,
        sourceHash: 'hash',
        externalType: externalType,
        providerEntity: entity,
        assignee: assignee,
      );
    }

    test('counts only my open tasks and bugs in the target account', () {
      final tickets = [
        // Open task
        makeTicket(
          id: '1',
          externalType: 'task',
          status: UnifiedStatus.todo,
          providerStatus: 'wait',
          entity: const TicketProviderEntity.zentaoTask(),
        ),
        // In-progress task
        makeTicket(
          id: '2',
          externalType: 'task',
          status: UnifiedStatus.inprogress,
          providerStatus: 'doing',
          entity: const TicketProviderEntity.zentaoTask(),
        ),
        // Closed/done task (should not count)
        makeTicket(
          id: '3',
          externalType: 'task',
          status: UnifiedStatus.done,
          providerStatus: 'done',
          entity: const TicketProviderEntity.zentaoTask(),
        ),
        // Cancelled task (should not count)
        makeTicket(
          id: '4',
          externalType: 'task',
          status: UnifiedStatus.blocked,
          providerStatus: 'cancel',
          entity: const TicketProviderEntity.zentaoTask(),
        ),
        // Open bug
        makeTicket(
          id: '5',
          externalType: 'bug',
          status: UnifiedStatus.todo,
          providerStatus: 'active',
          entity: const TicketProviderEntity.zentaoBug(),
        ),
        // Closed bug (should not count)
        makeTicket(
          id: '6',
          externalType: 'bug',
          status: UnifiedStatus.done,
          providerStatus: 'closed',
          entity: const TicketProviderEntity.zentaoBug(),
        ),
        // Task belonging to a different account (should not count)
        makeTicket(
          id: '7',
          accId: 'other-acc',
          externalType: 'task',
          status: UnifiedStatus.todo,
          providerStatus: 'wait',
        ),
        // Someone else's open task and bug (should not count)
        makeTicket(
          id: '9',
          externalType: 'task',
          status: UnifiedStatus.todo,
          providerStatus: 'wait',
          assignee: 'Kenny',
          entity: const TicketProviderEntity.zentaoTask(),
        ),
        makeTicket(
          id: '10',
          externalType: 'bug',
          status: UnifiedStatus.todo,
          providerStatus: 'active',
          assignee: 'thanhle',
          entity: const TicketProviderEntity.zentaoBug(),
        ),
        // Ticket from gitlab (should not count)
        makeTicket(
          id: '8',
          provider: ProviderType.gitlab,
          externalType: 'issue',
          status: UnifiedStatus.todo,
          providerStatus: 'opened',
        ),
      ];

      final metrics = compute(tickets: tickets, account: account);

      expect(metrics.primaryCount, equals(2)); // tasks 1 and 2
      expect(metrics.secondaryCount, equals(1)); // bug 5
    });
  });
}
