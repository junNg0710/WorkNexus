import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/usecases/describe_ticket_flow.dart';
import '../../../../core/domain/usecases/find_ticket_due.dart';

/// Whether a ticket is past its due day and still needs someone: the red
/// due day on its card, and the header's "N late".
class IsLate {
  const IsLate({
    this.findDue = const FindTicketDue(),
    this.describe = const DescribeTicketFlow(),
  });

  final FindTicketDue findDue;
  final DescribeTicketFlow describe;

  bool call(Ticket ticket, {required DateTime now}) {
    final due = findDue(ticket, now: now);
    if (due == null || due.days >= 0) return false;
    // A status it cannot place counts as open, as the card's due day does.
    return describe(ticket)?.open ?? true;
  }
}
