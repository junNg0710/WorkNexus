import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/usecase/usecase.dart';
import 'check_zentao_assign_left.dart';
import 'list_zentao_bug_actions.dart';
import 'list_zentao_task_actions.dart';

/// Tickets a bulk assign hands over, and the ones it leaves out.
typedef ZenTaoAssignablePick = ({
  List<Ticket> assignable,
  List<Ticket> skipped,
});

/// Splits picked bugs and tasks into those ZenTao would take an assign for
/// and those it would refuse: a closed bug, a closed or cancelled task (their
/// toolbars offer no Assign), and an unfinished task with no hours left — its
/// assign form requires them, and a bulk assign sends each task's own.
class PickZenTaoAssignable extends UseCase<ZenTaoAssignablePick, List<Ticket>> {
  const PickZenTaoAssignable();

  @override
  ZenTaoAssignablePick call(List<Ticket> tickets) {
    final assignable = <Ticket>[];
    final skipped = <Ticket>[];
    for (final t in tickets) {
      (_takes(t) ? assignable : skipped).add(t);
    }
    return (assignable: assignable, skipped: skipped);
  }

  bool _takes(Ticket ticket) {
    switch ((ticket.externalType ?? '').toLowerCase()) {
      case 'bug':
        return const ListZenTaoBugActions()(ticket).canAssign;
      case 'task':
        if (!const ListZenTaoTaskActions()(ticket).canAssign) return false;
        // A done task has no hours left to hand over (its form hides them).
        if (ticket.providerStatus.trim().toLowerCase() == 'done') return true;
        final left = switch (ticket.providerEntity) {
          ZenTaoTaskEntity(:final left) => left ?? 0,
          _ => 0.0,
        };
        return const CheckZenTaoAssignLeft()(left) == null;
      default:
        return true;
    }
  }
}
