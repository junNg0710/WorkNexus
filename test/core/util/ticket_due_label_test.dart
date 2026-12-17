import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:work_nexus/core/domain/usecases/find_ticket_due.dart';
import 'package:work_nexus/core/util/ticket_due_label.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

void main() {
  setUpAll(() => initializeDateFormatting('en'));
  final l = lookupAppL10n(const Locale('en'));
  // A Wednesday.
  final now = DateTime(2026, 12, 16, 15);
  TicketDueLabel label(int days, {bool open = true}) => ticketDueLabel(
    l,
    'en',
    (day: DateTime(2026, 12, 16 + days), days: days),
    open: open,
    now: now,
  );

  test('near days by name, far ones by date', () {
    expect(label(0).text, 'Today');
    expect(label(1).text, 'Tomorrow');
    expect(label(2).text, 'Friday');
    expect(label(10).text, 'Dec 26');
    expect(label(20).text, 'Jan 5, 2027');
  });

  test('late only while there is work left', () {
    expect(label(-1), (text: '1 day late', tone: TicketDueTone.late));
    expect(label(-3).text, '3 days late');
    expect(label(-3, open: false).tone, TicketDueTone.plain);
    expect(label(0).tone, TicketDueTone.soon);
    expect(label(0, open: false).tone, TicketDueTone.plain);
  });

  test('ZenTao\'s empty date is no date', () {
    expect(FindTicketDue.parseDay('0000-00-00'), isNull);
    expect(FindTicketDue.parseDay(''), isNull);
    expect(FindTicketDue.parseDay('2026-12-18'), DateTime(2026, 12, 18));
  });
}
