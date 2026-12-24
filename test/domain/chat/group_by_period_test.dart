import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/features/chat/domain/usecases/group_by_period.dart';

void main() {
  // A Wednesday; its week started on Monday the 14th.
  final now = DateTime(2026, 12, 16, 14);

  List<(ChatPeriodKind, int, String)> groups(List<DateTime> days) => [
    for (final g in const GroupByPeriod()(days, (d) => d, now: now))
      (
        g.period.kind,
        g.period.start.month,
        g.items.map((d) => d.day).join(' '),
      ),
  ];

  test('this week, last week, earlier this month, then by month', () {
    expect(
      groups([
        DateTime(2026, 12, 16, 9),
        DateTime(2026, 12, 14),
        DateTime(2026, 12, 13, 23, 59),
        DateTime(2026, 12, 7),
        DateTime(2026, 12, 6, 23),
        DateTime(2026, 11, 26),
        DateTime(2026, 11, 5),
        DateTime(2025, 11, 5),
      ]),
      [
        (ChatPeriodKind.thisWeek, 12, '16 14'),
        (ChatPeriodKind.lastWeek, 12, '13 7'),
        (ChatPeriodKind.earlier, 12, '6'),
        (ChatPeriodKind.month, 11, '26 5'),
        // The same month of another year is another group.
        (ChatPeriodKind.month, 11, '5'),
      ],
    );
  });

  test('last week may reach into the month before', () {
    final period = GroupByPeriod.periodOf(
      DateTime(2026, 9, 29),
      now: DateTime(2026, 10, 7),
    );
    expect(period, (
      kind: ChatPeriodKind.lastWeek,
      start: DateTime(2026, 9, 28),
    ));
  });

  test('nothing to group', () => expect(groups(const []), isEmpty));
}
