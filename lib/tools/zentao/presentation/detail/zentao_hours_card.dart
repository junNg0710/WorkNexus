import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/util/hours_text.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/detail/presentation/widgets/detail_section_card.dart';
import '../../domain/usecases/sum_zentao_task_hours.dart';

/// The bar of hours logged never grows past this: wider, a small share of it
/// would not read.
const double _kBarMax = 320;

/// A task's hours: logged against left as a bar, and how that stands to the
/// estimate. Nothing when no hours were logged or are left.
class ZenTaoHoursCard extends StatelessWidget {
  const ZenTaoHoursCard({super.key, required this.hours, required this.open});

  final ZenTaoTaskHours hours;

  /// Whether the task is still being worked on (else nothing is left).
  final bool open;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final t = context.typography;
    final l = AppL10n.of(context);
    final (:logged, :left, :estimate) = hours;
    final sum = logged + left;
    if (sum <= 0) return const SizedBox.shrink();
    final over = estimate > 0 && sum > estimate;
    final style = t.body.copyWith(color: c.textPrimary);
    return DetailSectionCard(
      title: l.ticketHours,
      trailing: [
        if (estimate > 0)
          Padding(
            padding: EdgeInsets.only(right: s.md),
            child: Text(
              over
                  ? l.ticketOverEstimate(
                      hoursText(sum - estimate),
                      hoursText(estimate),
                    )
                  : l.ticketEstimateOf(hoursText(estimate)),
              style: t.body.copyWith(color: over ? c.warning : c.textSecondary),
            ),
          ),
      ],
      blocks: [
        Padding(
          padding: DetailSectionCard.inset(context),
          child: Row(
            spacing: s.xl,
            children: [
              Text(l.ticketHoursLoggedShort(hoursText(logged)), style: style),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _kBarMax),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(context.radii.xs),
                      child: LinearProgressIndicator(
                        value: logged / sum,
                        minHeight: s.sm,
                        color: c.accent,
                        backgroundColor: c.border,
                      ),
                    ),
                  ),
                ),
              ),
              Text(
                open ? l.taskHoursLeft(hoursText(left)) : l.ticketNoHoursLeft,
                style: style,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
