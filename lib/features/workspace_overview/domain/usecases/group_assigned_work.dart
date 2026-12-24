import '../../../../core/util/calendar_days.dart';
import '../entities/assigned_work_item.dart';

/// How soon an assigned item needs the user, the most pressing first.
enum WorkUrgency { overdue, today, review, next }

typedef AssignedWorkGroup = ({
  WorkUrgency urgency,
  List<AssignedWorkItem> items,
});

/// Splits the assigned work by what to look at first: past its deadline, due
/// today, waiting for the user's review, then everything else. Each item is
/// in one group and keeps its order; empty groups are left out.
class GroupAssignedWork {
  const GroupAssignedWork();

  List<AssignedWorkGroup> call(
    Iterable<AssignedWorkItem> items, {
    required DateTime now,
  }) {
    final groups = {
      for (final u in WorkUrgency.values) u: <AssignedWorkItem>[],
    };
    for (final item in items) {
      groups[_urgencyOf(item, now)]?.add(item);
    }
    return [
      for (final MapEntry(key: urgency, value: items) in groups.entries)
        if (items.isNotEmpty) (urgency: urgency, items: items),
    ];
  }

  static WorkUrgency _urgencyOf(AssignedWorkItem item, DateTime now) {
    final days = switch (item.due) {
      final due? => calendarDaysUntil(due, now),
      null => null,
    };
    return switch (days) {
      final d? when d < 0 => WorkUrgency.overdue,
      0 => WorkUrgency.today,
      _ when item.reason == AssignedReason.reviewer => WorkUrgency.review,
      _ => WorkUrgency.next,
    };
  }
}
