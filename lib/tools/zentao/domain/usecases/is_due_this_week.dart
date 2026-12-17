import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/domain/usecases/find_ticket_due.dart';

/// Extracts the target deadline from ticket metadata, labels, or task/bug entity.
DateTime? extractZenTaoDeadline(Ticket ticket) {
  final pe = ticket.providerEntity;
  final text = switch (pe) {
    ZenTaoBugEntity(:final deadline) => deadline,
    ZenTaoTaskEntity(:final deadline) => deadline,
    _ => null,
  };
  if (FindTicketDue.parseDay(text) case final day?) return day;
  for (final l in ticket.labels) {
    if (l.startsWith('deadline:')) {
      return FindTicketDue.parseDay(l.substring(9));
    }
  }
  return null;
}

/// Whether a ticket is due by the end of this week (Sunday, local time) and
/// still needs someone: what "Due this week" shows, so a ticket already late
/// counts too, and one done or closed doesn't.
class IsDueThisWeek {
  const IsDueThisWeek({
    this.findDue = const FindTicketDue(),
    this.describe = const DescribeTicketFlow(),
  });

  final FindTicketDue findDue;
  final DescribeTicketFlow describe;

  bool call(Ticket ticket, {required DateTime now}) {
    final due = findDue(ticket, now: now);
    if (due == null) return false;
    final today = now.toLocal();
    if (due.days > DateTime.daysPerWeek - today.weekday) return false;
    return describe(ticket)?.open ?? false;
  }
}
