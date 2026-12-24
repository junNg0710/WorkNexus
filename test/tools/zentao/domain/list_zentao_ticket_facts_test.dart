import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/list_zentao_ticket_facts.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_fact.dart';

Ticket _ticket(String type, TicketProviderEntity entity) => Ticket(
  id: 'acc:1',
  accountId: 'acc',
  projectId: 'acc:p',
  providerType: ProviderType.zentao,
  externalKey: '1',
  externalType: type,
  title: 't',
  body: '',
  priority: Priority.medium,
  status: UnifiedStatus.todo,
  providerStatus: 'active',
  sourceHash: '',
  providerEntity: entity,
);

void main() {
  const facts = ListZenTaoTicketFacts();

  test('a bug groups where it sits, where it happens and its history', () {
    final got = facts(
      _ticket(
        'Bug',
        ZenTaoBugEntity(
          productName: 'Shop app',
          branch: '0',
          task: '42',
          taskName: 'Build the cart',
          os: 'android',
          activatedCount: 2,
          openedDate: DateTime(2026, 3, 2),
        ),
      ),
    );
    expect(got.groups.map((g) => g.$1), [
      ZenTaoFactGroup.where,
      ZenTaoFactGroup.happens,
      ZenTaoFactGroup.history,
    ]);
    final where = got.groups.first.$2;
    expect(where.map((f) => f.text), ['Shop app', '#42 Build the cart']);
    expect(got.unset, contains(ZenTaoFact.branch));
    expect(got.unset, isNot(contains(ZenTaoFact.product)));
    final history = got.groups.last.$2;
    expect(history.first.count, 2);
  });

  test('a task tells its plan in hours and days', () {
    final got = facts(
      _ticket(
        'Task',
        const ZenTaoTaskEntity(
          estimate: 6,
          estStarted: '0000-00-00',
          fromBug: '0',
        ),
      ),
    );
    final plan = got.groups.firstWhere((g) => g.$1 == ZenTaoFactGroup.plan);
    expect(plan.$2.single.hours, 6);
    expect(
      got.unset,
      containsAll([ZenTaoFact.plannedStart, ZenTaoFact.fromBug]),
    );
  });

  test('a group with nothing set is left out', () {
    final got = facts(_ticket('Task', const ZenTaoTaskEntity()));
    expect(got.groups.map((g) => g.$1), isNot(contains(ZenTaoFactGroup.plan)));
  });
}
