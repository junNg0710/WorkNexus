import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/list_zentao_ticket_people.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/ticket_role.dart';

Ticket _ticket({
  required String type,
  required String status,
  String? assignee,
  TicketProviderEntity? entity,
}) => Ticket(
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
  providerStatus: status,
  sourceHash: '',
  assignee: assignee,
  providerEntity: entity,
);

void main() {
  const people = ListZenTaoTicketPeople();
  List<(TicketRole, String?)> of(List<TicketRolePerson> list) => [
    for (final p in list) (p.role, p.handle ?? p.name),
  ];

  test('a bug names who has it, who opened it and who resolved it', () {
    final bug = _ticket(
      type: 'Bug',
      status: 'resolved',
      assignee: 'an',
      entity: const ZenTaoBugEntity(
        openedBy: 'Binh Le',
        openedByHandle: 'binh',
        resolvedBy: 'Chi Vu',
        resolvedByHandle: 'chi',
      ),
    );
    expect(of(people.roles(bug)), [
      (TicketRole.assignee, 'an'),
      (TicketRole.opener, 'binh'),
      (TicketRole.finisher, 'chi'),
    ]);
  });

  test('a task names who finished it', () {
    final task = _ticket(
      type: 'Task',
      status: 'done',
      assignee: 'an',
      entity: const ZenTaoTaskEntity(
        finishedBy: 'Dao',
        finishedByHandle: 'dao',
      ),
    );
    expect(of(people.roles(task)).last, (TicketRole.finisher, 'dao'));
  });

  test('a person with two roles is in the stack once, at their first', () {
    final bug = _ticket(
      type: 'Bug',
      status: 'active',
      assignee: 'binh',
      entity: const ZenTaoBugEntity(openedByHandle: 'Binh', openedBy: 'B'),
    );
    expect(of(people.stack(bug)), [(TicketRole.assignee, 'binh')]);
  });

  test('an open ticket nobody has starts with the empty slot', () {
    final bug = _ticket(
      type: 'Bug',
      status: 'active',
      entity: const ZenTaoBugEntity(openedByHandle: 'binh'),
    );
    expect(of(people.stack(bug)), [
      (TicketRole.assignee, null),
      (TicketRole.opener, 'binh'),
    ]);
    expect(people.roles(bug).first.handle, isNull);
  });

  test('a closed ticket has no empty slot, and "closed" is nobody', () {
    final bug = _ticket(
      type: 'Bug',
      status: 'closed',
      assignee: 'closed',
      entity: const ZenTaoBugEntity(
        openedByHandle: 'binh',
        resolvedByHandle: 'chi',
      ),
    );
    expect(of(people.stack(bug)), [
      (TicketRole.opener, 'binh'),
      (TicketRole.finisher, 'chi'),
    ]);
  });

  test('a name without a login still counts', () {
    final task = _ticket(
      type: 'Task',
      status: 'wait',
      assignee: 'an',
      entity: const ZenTaoTaskEntity(openedBy: 'Binh Le'),
    );
    expect(of(people.stack(task)), [
      (TicketRole.assignee, 'an'),
      (TicketRole.opener, 'Binh Le'),
    ]);
  });

  test('the page row keeps all three roles, nobody where none is named', () {
    final task = _ticket(type: 'Task', status: 'wait');
    expect(of(people.all(task)), [
      (TicketRole.assignee, null),
      (TicketRole.opener, null),
      (TicketRole.finisher, null),
    ]);
  });
}
