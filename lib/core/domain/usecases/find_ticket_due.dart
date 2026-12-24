import '../entities/provider_entity.dart';
import '../entities/ticket.dart';

/// The day a ticket is due and how many days from today that is (negative
/// once past).
typedef TicketDue = ({DateTime day, int days});

/// When a ZenTao bug or task is due; null without a deadline.
class FindTicketDue {
  const FindTicketDue();

  TicketDue? call(Ticket ticket, {required DateTime now}) {
    final text = switch (ticket.providerEntity) {
      ZenTaoBugEntity(:final deadline) => deadline,
      ZenTaoTaskEntity(:final deadline) => deadline,
      _ => null,
    };
    final day = parseDay(text);
    if (day == null) return null;
    // In UTC, where every day is 24 hours long.
    final days = DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
    return (day: day, days: days);
  }

  /// A ZenTao date: null when there is none, which ZenTao may write as
  /// `0000-00-00` (Dart would read that as a day in the year -1).
  static DateTime? parseDay(String? text) {
    final day = DateTime.tryParse(text?.trim() ?? '');
    return day == null || day.year < 1 ? null : day;
  }
}
