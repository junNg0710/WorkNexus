import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/navigation/navigation_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';

/// Steps to the ticket before or after in the list this one was opened from
/// ("2/9"). Absent for a ticket opened from anywhere else.
class DetailStepButtons extends ConsumerWidget {
  const DetailStepButtons({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (position, count) = ref.watch(
      appNavProvider.select((s) => (s.ticketPosition, s.ticketSequence.length)),
    );
    if (position < 0 || count < 2) return const SizedBox.shrink();
    final l = AppL10n.of(context);
    final s = context.spacing;
    void step(int by) => ref.read(appNavProvider.notifier).stepTicket(by);
    return Padding(
      padding: EdgeInsetsDirectional.only(end: s.lg),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIconButton(
            icon: LucideIcons.chevronUp300,
            tooltip: l.ticketPrevious,
            onPressed: position > 0 ? () => step(-1) : null,
          ),
          AppIconButton(
            icon: LucideIcons.chevronDown300,
            tooltip: l.ticketNext,
            onPressed: position < count - 1 ? () => step(1) : null,
          ),
          SizedBox(width: s.xs),
          Text(
            '${position + 1}/$count',
            style: context.typography.caption.copyWith(
              color: context.colors.textTertiary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
