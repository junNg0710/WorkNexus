import '../../../../l10n/app_localizations.dart';

/// How long ago [at] was, as short as a list cell needs: "4h", "2d".
String zenTaoListAge(AppL10n l, DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inHours < 1) return l.listAgeMinutes(d.inMinutes < 1 ? 1 : d.inMinutes);
  if (d.inDays < 1) return l.listAgeHours(d.inHours);
  return l.listAgeDays(d.inDays);
}

/// Hours as ZenTao writes them: whole, else to two places.
String zenTaoListHours(double h) =>
    h == h.roundToDouble() ? '${h.round()}' : '${(h * 100).round() / 100}';
