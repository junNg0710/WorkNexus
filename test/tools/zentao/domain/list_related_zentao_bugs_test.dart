import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/list_related_zentao_bugs.dart';

Ticket _ticket(
  String type,
  String key, {
  String account = 'acc',
  TicketProviderEntity? entity,
}) => Ticket(
  id: '$account:$type:$key',
  accountId: account,
  projectId: '$account:p',
  providerType: ProviderType.zentao,
  externalKey: key,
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
  test("a task's bugs are those reported against it, newest first", () {
    final task = _ticket('Task', '42');
    final tickets = [
      _ticket('Bug', '7', entity: const ZenTaoBugEntity(task: '42')),
      _ticket('Bug', '9', entity: const ZenTaoBugEntity(task: '42')),
      _ticket('Bug', '8', entity: const ZenTaoBugEntity(task: '41')),
      _ticket(
        'Bug',
        '10',
        account: 'other',
        entity: const ZenTaoBugEntity(task: '42'),
      ),
    ];
    final bugs = const ListRelatedZenTaoBugs()(task, tickets);
    expect(bugs.map((b) => b.externalKey), ['9', '7']);
  });

  test('a bug has no related bugs', () {
    final bug = _ticket('Bug', '1');
    expect(const ListRelatedZenTaoBugs()(bug, [bug]), isEmpty);
  });
}
