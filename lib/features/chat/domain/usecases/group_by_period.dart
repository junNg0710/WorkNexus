/// How long ago something was, as a heading over a list tells it: a week,
/// [earlier] this month, or a [month].
enum ChatPeriodKind { thisWeek, lastWeek, earlier, month }

/// A stretch of time things are listed under; [start] is its first day.
typedef ChatPeriod = ({ChatPeriodKind kind, DateTime start});

/// Splits items, newest first, into this week's, last week's, those earlier
/// this month and then month by month. Weeks start on Monday.
class GroupByPeriod {
  const GroupByPeriod();

  List<({ChatPeriod period, List<T> items})> call<T>(
    Iterable<T> items,
    DateTime Function(T item) at, {
    required DateTime now,
  }) {
    final groups = <({ChatPeriod period, List<T> items})>[];
    for (final item in items) {
      final period = periodOf(at(item), now: now);
      if (groups.lastOrNull?.period == period) {
        groups.last.items.add(item);
      } else {
        groups.add((period: period, items: [item]));
      }
    }
    return groups;
  }

  static ChatPeriod periodOf(DateTime at, {required DateTime now}) {
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    if (!at.isBefore(monday)) {
      return (kind: ChatPeriodKind.thisWeek, start: monday);
    }
    final before = DateTime(monday.year, monday.month, monday.day - 7);
    if (!at.isBefore(before)) {
      return (kind: ChatPeriodKind.lastWeek, start: before);
    }
    final month = DateTime(at.year, at.month);
    return (
      kind: month == DateTime(now.year, now.month)
          ? ChatPeriodKind.earlier
          : ChatPeriodKind.month,
      start: month,
    );
  }
}
