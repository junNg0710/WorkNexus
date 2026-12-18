import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../providers/zentao_spotlight_providers.dart';
import 'show_zentao_spotlight.dart';

/// The title bar's way into ZenTao Spotlight, for the mouse: a search glyph
/// with the shortcut beside it. Hidden without a ZenTao account.
class ZenTaoSpotlightButton extends ConsumerWidget {
  const ZenTaoSpotlightButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(zentaoSpotlightAccountsProvider).isEmpty) {
      return const SizedBox.shrink();
    }
    final c = context.colors;
    final s = context.spacing;
    final open = ref.watch(zentaoSpotlightOpenProvider);
    final label = AppL10n.of(
      context,
    ).spotlightTooltip(zentaoSpotlightShortcutLabel);
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: HoverSurface(
          onTap: () => showZenTaoSpotlight(context, ref),
          color: open ? c.selectionFill : Colors.transparent,
          borderRadius: BorderRadius.circular(context.radii.sm),
          padding: EdgeInsets.symmetric(horizontal: s.md, vertical: s.xs),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: s.sm,
            children: [
              Icon(
                LucideIcons.search300,
                size: context.sizes.iconMd,
                color: open ? c.accent : c.textTertiary,
              ),
              Text(
                zentaoSpotlightShortcutLabel,
                style: context.typography.caption.copyWith(
                  color: c.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
