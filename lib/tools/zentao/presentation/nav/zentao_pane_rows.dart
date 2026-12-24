import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/hover_surface.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/shell_pane/sidebar_primitives.dart';

/// A group's name in a ZenTao page's side pane: "Products", "Modules".
class ZenTaoPaneHeading extends StatelessWidget {
  const ZenTaoPaneHeading(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: s.lg, vertical: s.sm),
      child: Text(
        title,
        style: context.typography.bodySm.copyWith(
          color: context.colors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// One row of a ZenTao page's side pane: a product, an execution or a
/// module ([depth] steps in), with how many open tickets it holds. A row
/// that can be pinned shows its pin in place of the count while pointed at.
///
/// Its colours are the 2.0 accent roles that [ChatColors] carries for the
/// whole app (the selected fill and the ink on it).
class ZenTaoPaneRow extends StatelessWidget {
  const ZenTaoPaneRow({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.count,
    this.selected = false,
    this.depth = 0,
    this.pinned,
    this.onPin,
    this.quiet = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final int? count;
  final bool selected;
  final int depth;

  /// Whether it is pinned; with [onPin], the row can be pinned or unpinned.
  final bool? pinned;
  final VoidCallback? onPin;

  /// Greyed, like an empty module.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final chat = context.chatColors;
    // The 2.0 pill: grey at rest, the accent's ink on its quiet fill when
    // current.
    final ink = selected
        ? chat.ink
        : (quiet ? c.textTertiary : c.textSecondary);
    return HoverRegion(
      builder: (context, hovered, _) => HoverSurface(
        onTap: onTap,
        selected: selected,
        color: selected ? chat.selected : null,
        borderRadius: BorderRadius.circular(context.radii.md),
        height: context.sizes.paneRow,
        padding: EdgeInsets.fromLTRB(s.lg + s.xl3 * depth, 0, s.lg, 0),
        child: Row(
          spacing: s.md,
          children: [
            if (icon case final icon?)
              Icon(icon, size: context.sizes.iconMd, color: ink),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.typography.body.copyWith(
                  color: ink,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
            // The pin covers the count while pointed at; the count keeps its
            // room underneath, so the label never shifts.
            if (count != null || onPin != null)
              Stack(
                alignment: Alignment.centerRight,
                children: [
                  Visibility.maintain(
                    visible: count != null && !(hovered && onPin != null),
                    child: Text(
                      '${count ?? ''}',
                      style: context.typography.bodySm.copyWith(
                        color: c.textSecondary,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  // Always laid out, shown only while pointed at: the row's
                  // trailing room stays the same either way.
                  if (onPin case final pin?)
                    Visibility.maintain(
                      visible: hovered,
                      child: SidebarPinButton(
                        pinned: pinned ?? false,
                        onTap: pin,
                        tooltip: (pinned ?? false)
                            ? l.unpinProject
                            : l.pinProject,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
