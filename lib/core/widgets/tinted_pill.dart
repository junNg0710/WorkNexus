import 'package:flutter/material.dart';

import '../theme/app_borders.dart';
import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../theme/semantic.dart';
import '../util/labels.dart';
import '../util/zentao_labels.dart';

/// A compact tinted pill (optional leading icon + label), tinted from [color].
/// The shared building block for status/severity/meta chips in the detail panel.
class TintedPill extends StatelessWidget {
  const TintedPill({
    super.key,
    required this.color,
    required this.label,
    this.icon,
    this.pill = false,
    this.large = false,
    this.bordered = true,
  });

  final Color color;
  final String label;
  final IconData? icon;
  final bool pill;

  /// The roomier size for a prominent spot (the detail header).
  final bool large;

  /// Off for the 2.0 chips: the tint alone, a little squarer.
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = large
        ? context.typography.badgeXl
        : (bordered ? context.typography.badge : context.typography.chip);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? context.spacing.md : context.spacing.sm,
        vertical: large ? context.spacing.xs : context.spacing.xxs,
      ),
      decoration: BoxDecoration(
        color: c.mixT(color, 0.15),
        borderRadius: BorderRadius.circular(
          pill
              ? context.radii.pill
              : (bordered ? context.radii.md : context.radii.sm),
        ),
        border: bordered && context.borders.showOutline
            ? Border.all(color: c.mixT(color, 0.40))
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            // A large pill's icon matches its text line, so a pill with an
            // icon stands as tall as the text-only tags beside it.
            Icon(icon, size: large ? style.fontSize : 12, color: color),
            SizedBox(width: context.spacing.xs),
          ],
          Text(label, style: style.copyWith(color: color)),
        ],
      ),
    );
  }
}

/// ZenTao severity tag (`S1 · Critical`), colored by severity. Renders nothing
/// for an unknown/absent severity.
class SeverityTag extends StatelessWidget {
  const SeverityTag(this.severity, {super.key, this.large = false});
  final int? severity;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = severityColor(c, severity);
    final name = zentaoSeverityLabel(severity);
    if (color == null || name == null) return const SizedBox.shrink();
    return TintedPill(
      color: color,
      label: '${severityCode(severity ?? 0)} · $name',
      large: large,
    );
  }
}
