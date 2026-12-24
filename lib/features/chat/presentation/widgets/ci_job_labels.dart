import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../../../../core/domain/value_objects/ci_job_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/contrast.dart';
import '../../../../core/tools/ci_jobs.dart';
import '../../../../l10n/app_localizations.dart';
import 'preview_ink.dart';

/// "Build #472", or "Build" for a job outside a run.
String ciBuildName(AppL10n l, CiJob? job) => switch (job?.number) {
  final number? => l.ciBuild(number),
  null => l.ciBuildUnnumbered,
};

String ciStateName(AppL10n l, CiJobState state) => switch (state) {
  CiJobState.queued => l.ciStateQueued,
  CiJobState.running => l.ciStateRunning,
  CiJobState.succeeded => l.ciStateSucceeded,
  CiJobState.failed => l.ciStateFailed,
  CiJobState.cancelled => l.ciStateCancelled,
};

/// A state's colour, readable on the card: done in green, failed in red,
/// still going in the CI colour, cancelled quiet.
Color ciStateColor(BuildContext context, CiJobState state) {
  final c = context.colors;
  final ink = PreviewInk.of(context);
  final color = switch (state) {
    CiJobState.succeeded => c.success,
    CiJobState.failed => c.error,
    CiJobState.running || CiJobState.queued => c.ci,
    CiJobState.cancelled => ink.meta,
  };
  return readableOn(color, ink.fill, towards: ink.text);
}

/// A still glyph for each state: a card in a scrolling chat never spins.
IconData ciStateGlyph(CiJobState state) => switch (state) {
  CiJobState.queued => LucideIcons.clock300,
  CiJobState.running => LucideIcons.loaderCircle300,
  CiJobState.succeeded => LucideIcons.circleCheck300,
  CiJobState.failed => LucideIcons.circleX300,
  CiJobState.cancelled => LucideIcons.circleSlash300,
};

/// `android` → "Android", `ios` → "iOS"; another as the server names it.
String ciPlatformName(AppL10n l, String platform) => switch (platform) {
  'android' => l.ciPlatformAndroid,
  'ios' => l.ciPlatformIos,
  '' => platform,
  _ => platform[0].toUpperCase() + platform.substring(1),
};

/// How long from [from] to [to] (now, while it still runs): "14 min",
/// "1 h 5 min"; null when it has not started.
String? ciDuration(AppL10n l, DateTime? from, DateTime? to) {
  if (from == null) return null;
  final minutes = (to ?? DateTime.now()).difference(from).inMinutes;
  if (minutes < 0) return null;
  return minutes < 60
      ? l.ciMinutes(minutes < 1 ? 1 : minutes)
      : l.ciHoursMinutes(minutes ~/ 60, minutes % 60);
}

/// "just now", "5 min ago", "3 h ago", "2 days ago".
String ciAgo(AppL10n l, DateTime at) {
  final gone = DateTime.now().difference(at);
  if (gone.inMinutes < 1) return l.justNow;
  if (gone.inHours < 1) return l.minutesAgo(gone.inMinutes);
  if (gone.inDays < 1) return l.hoursAgo(gone.inHours);
  return l.daysAgo(gone.inDays);
}

/// What a shared links list or a pinned message calls a job: "Build #470,
/// Failed".
String ciJobTitle(AppL10n l, CiJob job) =>
    l.ciBuildTitle(ciBuildName(l, job), ciStateName(l, job.state));

/// Whether [url] is a CI job's, whatever server it is on.
bool isCiJobLink(String url) => parseCiJobLink(url) != null;

/// The job [url] links to, once read; null for another link, a server not
/// set up, or while it is read.
CiJob? watchCiJob(WidgetRef ref, String url) {
  final jobs = ref.watch(ciJobsProvider);
  if (jobs == null || !isCiJobLink(url)) return null;
  return ref.watch(jobs.preview(url)).job;
}

/// A file's size as the CI shows it: "394.4 MB".
String ciFileSize(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(unit == 0 ? 0 : 1)} ${units[unit]}';
}
