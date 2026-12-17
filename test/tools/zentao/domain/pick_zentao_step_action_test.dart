import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/provider_entity.dart';
import 'package:work_nexus/core/domain/entities/ticket.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/core/domain/value_objects/zentao_action.dart';
import 'package:work_nexus/tools/zentao/domain/usecases/pick_zentao_step_action.dart';
import 'package:work_nexus/tools/zentao/domain/value_objects/zentao_bug_action.dart';

Ticket _ticket(
  String type,
  String status, {
  UnifiedStatus unified = UnifiedStatus.todo,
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
  status: unified,
  providerStatus: status,
  sourceHash: '',
  providerEntity: entity,
);

void main() {
  const pick = PickZenTaoStepAction();

  test('an unconfirmed bug can be confirmed or resolved from its track', () {
    final bug = _ticket('Bug', 'active', unified: UnifiedStatus.inbox);
    expect(pick(bug, 0), isNull);
    expect(pick(bug, 1)?.bug, ZenTaoBugAction.confirm);
    expect(pick(bug, 2)?.bug, ZenTaoBugAction.resolve);
    expect(pick(bug, 3), isNull);
  });

  test('a resolved bug closes, or reopens from an earlier step', () {
    final bug = _ticket('Bug', 'resolved');
    expect(pick(bug, 1)?.bug, ZenTaoBugAction.activate);
    expect(pick(bug, 3)?.bug, ZenTaoBugAction.close);
  });

  test('a waiting task starts, finishes, but cannot close yet', () {
    final task = _ticket('Task', 'wait');
    expect(pick(task, 1)?.task, ZenTaoTaskAction.start);
    expect(pick(task, 2)?.task, ZenTaoTaskAction.finish);
    expect(pick(task, 3), isNull);
  });

  test('a paused task continues', () {
    expect(pick(_ticket('Task', 'pause'), 1)?.task, ZenTaoTaskAction.restart);
  });

  test("a parent task's steps follow its subtasks", () {
    final parent = _ticket(
      'Task',
      'wait',
      entity: const ZenTaoTaskEntity(isParent: true),
    );
    expect(pick(parent, 1), isNull);
    expect(pick(parent, 2), isNull);
  });
}
