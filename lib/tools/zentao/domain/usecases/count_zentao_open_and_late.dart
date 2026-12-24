import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/domain/value_objects/zentao_task_column.dart';
import '../../../../shared/board/domain/entities/paged_view_state.dart';
import 'is_late.dart';

/// How many of a page's tickets still need someone, and how many of those
/// are past their due day: the page header's "12 open · 3 late".
typedef ZenTaoPageCounts = ({int open, int late});

/// Counts a page's open and late tickets from those loaded; the open count
/// is the server's when it is known ([serverOpen]), since the board loads a
/// page at a time. Null while the page has no tickets at all.
class CountZenTaoOpenAndLate {
  const CountZenTaoOpenAndLate({
    this.isLate = const IsLate(),
    this.describe = const DescribeTicketFlow(),
  });

  final IsLate isLate;
  final DescribeTicketFlow describe;

  ZenTaoPageCounts? call(
    Iterable<Ticket> tickets, {
    required DateTime now,
    int? serverOpen,
  }) {
    if (tickets.isEmpty && serverOpen == null) return null;
    var open = 0;
    var late = 0;
    for (final ticket in tickets) {
      if (describe(ticket)?.open ?? false) open++;
      if (isLate(ticket, now: now)) late++;
    }
    return (open: serverOpen ?? open, late: late);
  }

  /// The server's count of a bug page's open bugs: every active bug is one
  /// view ([active]), until the page shows only the user's ([related]).
  static int? serverOpenBugs(PagedViewState? active, {required bool related}) =>
      !related && (active?.started ?? false) ? active?.total : null;

  /// The server's count of a task page's open tasks, once every status view
  /// of an open task has loaded its first page.
  static int? serverOpenTasks(Map<ZenTaoTaskColumn, PagedViewState> views) {
    final open = [
      for (final c in ZenTaoTaskColumn.values)
        if (_openTaskColumns.contains(c)) views[c],
    ];
    return open.every((v) => v?.started ?? false)
        ? open.fold<int>(0, (n, v) => n + (v?.total ?? 0))
        : null;
  }

  /// The status views whose tasks still need someone, as
  /// [DescribeTicketFlow] has them (open).
  static const _openTaskColumns = {
    ZenTaoTaskColumn.notStarted,
    ZenTaoTaskColumn.inProgress,
    ZenTaoTaskColumn.paused,
  };
}
