import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';

/// Spotlight's bottom line: the keys it answers to (moving, switching tabs,
/// opening, closing) and, when a source of results failed, a note that some
/// are missing.
class ZenTaoSpotlightFooter extends StatelessWidget {
  const ZenTaoSpotlightFooter({super.key, required this.partialFailure});

  final bool partialFailure;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final style = context.typography.caption.copyWith(color: c.textTertiary);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: s.xl3, vertical: s.md),
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Row(
        spacing: s.xl,
        children: [
          if (partialFailure) ...[
            Icon(
              LucideIcons.triangleAlert300,
              size: context.sizes.iconXs,
              color: c.warning,
            ),
            Flexible(
              child: Text(
                l.spotlightPartialFailure,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style.copyWith(color: c.warning),
              ),
            ),
          ],
          const Spacer(),
          _Hint(keys: '↑↓', label: l.spotlightKeyMove, style: style),
          _Hint(keys: 'tab', label: l.spotlightKeyTab, style: style),
          _Hint(keys: '↵', label: l.spotlightKeyOpen, style: style),
          _Hint(keys: 'esc', label: l.spotlightKeyClose, style: style),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.keys, required this.label, required this.style});

  final String keys;
  final String label;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: s.xs,
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: s.xs),
          decoration: BoxDecoration(
            color: c.card,
            border: Border.all(color: c.border),
            borderRadius: BorderRadius.circular(context.radii.xs),
          ),
          child: Text(keys, style: style.copyWith(color: c.textSecondary)),
        ),
        Text(label, style: style),
      ],
    );
  }
}
