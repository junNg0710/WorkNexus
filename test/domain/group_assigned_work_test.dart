import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/domain/value_objects/unified_status.dart';
import 'package:work_nexus/features/workspace_overview/domain/entities/assigned_work_item.dart';
import 'package:work_nexus/features/workspace_overview/domain/usecases/group_assigned_work.dart';

AssignedWorkItem _item(
  String id, {
  DateTime? due,
  AssignedReason reason = AssignedReason.assignee,
}) => AssignedWorkItem(
  ticketId: id,
  provider: ProviderType.zentao,
  displayKey: id,
  title: id,
  status: UnifiedStatus.todo,
  statusLabel: 'wait',
  reason: reason,
  due: due,
);

void main() {
  final now = DateTime(2026, 12, 16, 9);

  Map<WorkUrgency, List<String>> group(List<AssignedWorkItem> items) => {
    for (final g in const GroupAssignedWork()(items, now: now))
      g.urgency: [for (final i in g.items) i.ticketId],
  };

  test('splits by deadline, then review requests, in that order', () {
    final groups = group([
      _item('plain'),
      _item('review', reason: AssignedReason.reviewer),
      _item('tomorrow', due: DateTime(2026, 12, 17, 23, 59, 59)),
      _item('today', due: DateTime(2026, 12, 16, 23, 59, 59)),
      _item('yesterday', due: DateTime(2026, 12, 15, 23, 59, 59)),
    ]);

    expect(groups, {
      WorkUrgency.overdue: ['yesterday'],
      WorkUrgency.today: ['today'],
      WorkUrgency.review: ['review'],
      WorkUrgency.next: ['plain', 'tomorrow'],
    });
    expect(groups.keys, WorkUrgency.values, reason: 'most pressing first');
  });

  test('goes by the calendar day, not the hour', () {
    expect(group([_item('earlier today', due: DateTime(2026, 12, 16, 8))]), {
      WorkUrgency.today: ['earlier today'],
    });
    expect(group([_item('last night', due: DateTime(2026, 12, 15, 23, 59))]), {
      WorkUrgency.overdue: ['last night'],
    });
  });

  test('a review that is overdue counts as overdue only', () {
    expect(
      group([
        _item(
          'late review',
          due: DateTime(2026, 12, 10),
          reason: AssignedReason.reviewer,
        ),
      ]),
      {
        WorkUrgency.overdue: ['late review'],
      },
    );
  });

  test('keeps the order within a group and leaves empty groups out', () {
    expect(group([_item('b'), _item('a')]), {
      WorkUrgency.next: ['b', 'a'],
    });
    expect(group(const []), isEmpty);
  });
}
