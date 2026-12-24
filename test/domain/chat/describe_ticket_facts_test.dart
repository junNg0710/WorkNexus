import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/features/chat/domain/usecases/describe_ticket_facts.dart';

Ticket _ticket(TicketProviderEntity entity, {int? severity}) => Ticket(
  id: 'zt:1',
  accountId: 'zt',
  projectId: 'zt:p',
  providerType: ProviderType.zentao,
  externalKey: '1',
  title: 'A sample ticket',
  body: '',
  priority: Priority.high,
  status: UnifiedStatus.todo,
  providerStatus: 'active',
  sourceHash: '',
  severity: severity,
  providerEntity: entity,
);

void main() {
  const describe = DescribeTicketFacts();

  test('a bug: severity, priority, module, type, where and who opened it', () {
    final opened = DateTime(2026, 12);
    final facts = describe(
      _ticket(
        TicketProviderEntity.zentaoBug(
          severity: 1,
          module: '12',
          bugType: 'codeerror',
          os: 'android,ios',
          browser: 'chrome',
          openedBuild: '4.8-312',
          openedBy: 'Sample Tester',
          openedDate: opened,
        ),
      ),
    );
    expect(facts?.bug, isTrue);
    expect(facts?.severity, 1);
    expect(facts?.priority, Priority.high);
    expect(facts?.module, '12');
    expect(facts?.type, 'codeerror');
    expect(facts?.systems, ['android', 'ios']);
    expect(facts?.browser, 'chrome');
    expect(facts?.build, '4.8-312');
    expect(facts?.openedBy, 'Sample Tester');
    expect(facts?.openedAt, opened);
    expect(facts?.hours, isNull);
  });

  test("ZenTao's \"none\" values say nothing", () {
    final facts = describe(
      _ticket(
        const TicketProviderEntity.zentaoBug(
          severity: 0,
          module: '0',
          bugType: ' ',
          os: 'all',
          browser: 'all',
        ),
      ),
    );
    expect(facts?.severity, isNull);
    expect(facts?.module, isNull);
    expect(facts?.type, isNull);
    expect(facts?.systems, isEmpty);
    expect(facts?.browser, isNull);
    expect(facts?.build, isNull);
  });

  test("a bug's severity falls back to the ticket's", () {
    expect(
      describe(
        _ticket(const TicketProviderEntity.zentaoBug(), severity: 3),
      )?.severity,
      3,
    );
  });

  test('a task: its hours and subtasks', () {
    final facts = describe(
      _ticket(
        const TicketProviderEntity.zentaoTask(
          taskType: 'devel',
          consumed: 11,
          left: 6,
          isParent: true,
          subtasks: [
            TicketSubtask(id: '2', title: 'One', status: UnifiedStatus.todo),
            TicketSubtask(id: '3', title: 'Two', status: UnifiedStatus.todo),
          ],
        ),
      ),
    );
    expect(facts?.bug, isFalse);
    expect(facts?.type, 'devel');
    expect(facts?.hours, (logged: 11.0, left: 6.0));
    expect(facts?.subtasks, 2);
    expect(
      DescribeTicketFacts.share((logged: 11, left: 6)),
      closeTo(0.647, 1e-3),
    );
  });

  test('a task never estimated nor worked on has no hours', () {
    expect(
      describe(_ticket(const TicketProviderEntity.zentaoTask()))?.hours,
      isNull,
    );
    expect(
      describe(_ticket(const TicketProviderEntity.zentaoTask(left: 2)))?.hours,
      (logged: 0.0, left: 2.0),
    );
    expect(DescribeTicketFacts.share((logged: 0, left: 0)), 0);
  });

  test('is null for a merge request', () {
    expect(describe(_ticket(const TicketProviderEntity.gitlabItem())), isNull);
  });
}
