import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/zentao_page_counts_provider.dart';
import '../util/zentao_quick_scope.dart';

/// Beside a ZenTao page's name: how many of its tickets are open, and how
/// many are late, which shows what is due this week.
class ZenTaoPageCountsLine extends ConsumerWidget {
  const ZenTaoPageCountsLine({super.key, required this.bugs});

  /// The bug page, else the task page.
  final bool bugs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final counts = ref.watch(zentaoPageCountsProvider(bugs));
    if (counts == null) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: context.spacing.md,
      children: [
        Text(
          l.ticketOpenCount(counts.open),
          style: context.typography.body.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        if (counts.late > 0)
          Tooltip(
            message: l.ticketShowDueThisWeek,
            // A red link, as quiet as the count beside it.
            child: HoverSurface(
              onTap: () => showZenTaoQuickScope(
                ref,
                ZenTaoQuickScope.dueThisWeek,
                bugs: bugs,
              ),
              height: context.sizes.segmentTab,
              padding: EdgeInsets.symmetric(horizontal: context.spacing.md),
              borderRadius: BorderRadius.circular(context.radii.sm),
              child: Text(
                l.ticketLateCount(counts.late),
                style: context.typography.body.copyWith(
                  color: context.colors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
