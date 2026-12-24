import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ticket.dart';
import '../../../../core/domain/value_objects/translation_state.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/semantic.dart';
import '../../../../core/util/labels.dart';
import '../../../../core/util/priority_labels.dart';
import '../../../../core/util/zentao_labels.dart';
import '../../../../core/widgets/priority_bars.dart';
import '../../../../core/widgets/tinted_pill.dart';
import '../../../../features/translation/presentation/translation_providers.dart';
import '../../../../l10n/app_localizations.dart';

/// A card's first line: its number, how bad a bug is, how urgent it is, and
/// whether it has a translation. Its right end stays free for the buttons
/// that come up on hover.
class ZenTaoCardTopLine extends ConsumerWidget {
  const ZenTaoCardTopLine(this.ticket, {super.key});

  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppL10n.of(context);
    final severity = ticket.severity;
    final severityName = zentaoSeverityLabel(severity);
    final translated = ref.watch(
      translationStatusProvider(ticket.id).select(
        (t) =>
            t.state == TranslationState.done ||
            t.state == TranslationState.outdated,
      ),
    );
    final level = ticket.priority.level + 1;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: context.sizes.ticketAvatar),
      child: Row(
        spacing: context.spacing.md,
        children: [
          Text(
            '#${ticket.externalKey}',
            style: context.typography.bodySm.copyWith(
              color: c.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if ((severity, severityName) case (
            final level?,
            final name?,
          ) when severityColor(c, level) != null)
            Tooltip(
              message: l.ticketSeverityName(level, name),
              waitDuration: const Duration(milliseconds: 400),
              child: TintedPill(
                color: severityColor(c, level) ?? c.textTertiary,
                label: severityCode(level),
                bordered: false,
              ),
            ),
          if (hasExplicitPriority(ticket))
            PriorityBars(
              ticket.priority,
              label: l.ticketPriorityName(
                level,
                priorityName(l, ticket.priority),
              ),
            ),
          if (translated)
            Tooltip(
              message: l.ticketHasTranslation,
              child: Icon(
                LucideIcons.languages300,
                size: context.sizes.iconSm,
                color: c.accent,
              ),
            ),
        ],
      ),
    );
  }
}
