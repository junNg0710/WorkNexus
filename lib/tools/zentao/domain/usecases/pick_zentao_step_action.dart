import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/zentao_action.dart';
import '../value_objects/zentao_bug_action.dart';
import 'list_zentao_bug_actions.dart';
import 'list_zentao_task_actions.dart';

/// The ZenTao action that takes a ticket to one step of its flow.
typedef ZenTaoStepAction = ({ZenTaoBugAction? bug, ZenTaoTaskAction? task});

/// What clicking a step of a bug's or task's status track does: the action
/// ZenTao allows now that leads to that step, or null for the step it is on,
/// one behind it that no action reaches, or a ticket that is neither.
///
/// The steps are those of `DescribeTicketFlow`: a bug's not confirmed,
/// confirmed, resolved, closed; a task's not started, in progress (or
/// paused), done, closed (or canceled).
class PickZenTaoStepAction {
  const PickZenTaoStepAction();

  ZenTaoStepAction? call(Ticket ticket, int step) {
    switch ((ticket.externalType ?? '').toLowerCase()) {
      case 'bug':
        final can = const ListZenTaoBugActions()(ticket).actions;
        final leads = switch (step) {
          1 => const [ZenTaoBugAction.confirm, ZenTaoBugAction.activate],
          2 => const [ZenTaoBugAction.resolve],
          3 => const [ZenTaoBugAction.close],
          _ => const <ZenTaoBugAction>[],
        };
        final action = leads.where(can.contains).firstOrNull;
        return action == null ? null : (bug: action, task: null);
      case 'task':
        final can = const ListZenTaoTaskActions()(ticket).actions;
        final leads = switch (step) {
          1 => const [
            ZenTaoTaskAction.start,
            ZenTaoTaskAction.restart,
            ZenTaoTaskAction.activate,
          ],
          2 => const [ZenTaoTaskAction.finish],
          3 => const [ZenTaoTaskAction.close],
          _ => const <ZenTaoTaskAction>[],
        };
        final action = leads.where(can.contains).firstOrNull;
        return action == null ? null : (bug: null, task: action);
      default:
        return null;
    }
  }
}
