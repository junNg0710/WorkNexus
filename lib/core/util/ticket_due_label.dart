import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../domain/usecases/find_ticket_due.dart';

/// How a due date stands: [late] past it while the work is open, [soon] due
/// today, [plain] otherwise.
enum TicketDueTone { plain, soon, late }

/// A due date as a card or a row shows it: "Today", "Tomorrow", a weekday
/// within the week, a date further off, or "2 days late" while still open.
typedef TicketDueLabel = ({String text, TicketDueTone tone});

/// The label of [due], read on [now]'s day, in [locale]; [open] says whether
/// the ticket still has work left (a done one is never late).
TicketDueLabel ticketDueLabel(
  AppL10n l,
  String locale,
  TicketDue due, {
  required bool open,
  required DateTime now,
}) {
  final days = due.days;
  if (days < 0 && open) {
    return (text: l.ticketDaysLate(-days), tone: TicketDueTone.late);
  }
  return switch (days) {
    0 => (
      text: l.ticketDueToday,
      tone: open ? TicketDueTone.soon : TicketDueTone.plain,
    ),
    1 => (text: l.ticketDueTomorrow, tone: TicketDueTone.plain),
    > 1 && < 7 => (
      text: DateFormat.EEEE(locale).format(due.day),
      tone: TicketDueTone.plain,
    ),
    _ when due.day.year == now.year => (
      text: DateFormat.MMMd(locale).format(due.day),
      tone: TicketDueTone.plain,
    ),
    _ => (
      text: DateFormat.yMMMd(locale).format(due.day),
      tone: TicketDueTone.plain,
    ),
  };
}
