/// Calendar days from [now] to [day]: 0 today, 1 tomorrow, negative once the
/// day has passed, whatever the time of day.
int calendarDaysUntil(DateTime day, DateTime now) {
  final d = day.toLocal();
  final n = now.toLocal();
  // UTC days are all 24 hours long, so a clock change never loses one.
  return DateTime.utc(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
}
