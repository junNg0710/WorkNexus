import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/group_assigned_work.dart';

/// How a group of assigned work is headed: its icon, name and colour.
extension WorkUrgencyLook on WorkUrgency {
  IconData get icon => switch (this) {
    WorkUrgency.overdue => LucideIcons.circleAlert300,
    WorkUrgency.today => LucideIcons.calendarClock300,
    WorkUrgency.review => LucideIcons.eye300,
    WorkUrgency.next => LucideIcons.listTodo300,
  };

  String label(AppL10n l) => switch (this) {
    WorkUrgency.overdue => l.workGroupOverdue,
    WorkUrgency.today => l.workGroupToday,
    WorkUrgency.review => l.workGroupReview,
    WorkUrgency.next => l.workGroupNext,
  };

  Color color(AppColors c) => switch (this) {
    WorkUrgency.overdue => c.error,
    WorkUrgency.today => c.warning,
    WorkUrgency.review => c.accent,
    WorkUrgency.next => c.textSecondary,
  };
}

/// "1 overdue, 2 due today, 1 waiting for your review" — what presses, or
/// that nothing does.
String workSummary(AppL10n l, List<AssignedWorkGroup> groups) {
  final parts = [
    for (final (:urgency, :items) in groups)
      ?switch (urgency) {
        WorkUrgency.overdue => l.workSummaryOverdue(items.length),
        WorkUrgency.today => l.workSummaryToday(items.length),
        WorkUrgency.review => l.workSummaryReview(items.length),
        WorkUrgency.next => null,
      },
  ];
  return parts.isEmpty ? l.workSummaryNothingUrgent : parts.join(', ');
}
