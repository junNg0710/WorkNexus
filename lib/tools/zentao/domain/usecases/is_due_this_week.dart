import '../../../../core/domain/entities/provider_entity.dart';
import '../../../../core/domain/entities/ticket.dart';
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

/// Determines whether a [DateTime] deadline falls within the current ISO-8601 week
/// (Monday 00:00:00 to Sunday 23:59:59.999) in the local time zone.
class IsDueThisWeek {
  const IsDueThisWeek();

  bool call(DateTime dateTime, {DateTime? now}) {
    final current = (now ?? DateTime.now()).toLocal();
    final target = dateTime.toLocal();

    final monday = DateTime(
      current.year,
      current.month,
      current.day - (current.weekday - 1),
    );
    final sundayEnd = DateTime(
      current.year,
      current.month,
      current.day + (7 - current.weekday),
      23,
      59,
      59,
      999,
    );

    return !target.isBefore(monday) && !target.isAfter(sundayEnd);
  }
}
