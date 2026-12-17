import 'package:flutter/material.dart';

import '../theme/app_borders.dart';
import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../theme/app_sizes.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../theme/chat_colors.dart';
import 'app_count_badge.dart';
import 'hover_surface.dart';

/// One segment of [AppSegmentedTabs].
class AppSegmentedTab {
  const AppSegmentedTab({
    required this.label,
    required this.active,
    required this.onTap,
    this.count,
    this.loading = false,
    this.icon,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  /// Shown beside the label when set.
  final int? count;

  /// Shows a spinner in place of the count while the tab's view loads.
  final bool loading;

  /// Shown before the label when set.
  final IconData? icon;
}

/// View tabs (All / Unclosed, Issues / Merge Requests…) as a segmented
/// control: the active segment is raised on an inset track, at the toolbar's
/// control height, with an optional count (or a spinner while it loads).
class AppSegmentedTabs extends StatelessWidget {
  const AppSegmentedTabs({
    super.key,
    required this.tabs,
    this.iconOnly = false,
    this.flat = false,
  });

  final List<AppSegmentedTab> tabs;

  /// The 2.0 look: segments on a borderless inset track, the active one a
  /// plain raised fill.
  final bool flat;

  /// Draws a tab that has an icon as the icon alone, its label in a tooltip:
  /// for a narrow toolbar.
  final bool iconOnly;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final sizes = context.sizes;
    return Container(
      height: sizes.controlMd,
      padding: EdgeInsets.all(
        flat ? (sizes.controlMd - sizes.segmentTab) / 2 : s.xxs,
      ),
      decoration: BoxDecoration(
        color: flat ? c.inset : c.surfaceSubtle,
        borderRadius: BorderRadius.circular(context.radii.md),
        border: flat ? null : context.cardBorder,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final tab in tabs) _Segment(tab, iconOnly: iconOnly, flat: flat),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment(this.tab, {required this.iconOnly, required this.flat});

  final AppSegmentedTab tab;
  final bool iconOnly;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final radius = BorderRadius.circular(context.radii.sm);
    final ink = tab.active ? c.textPrimary : c.textSecondary;
    final fill = flat
        ? (tab.active ? context.chatColors.segment : null)
        : (tab.active ? c.surface : c.surfaceSubtle);
    final border = tab.active && !flat ? context.cardBorder : null;
    if (iconOnly && tab.icon != null) {
      return Tooltip(
        message: tab.label,
        child: HoverSurface(
          onTap: tab.onTap,
          selected: tab.active,
          padding: EdgeInsets.symmetric(horizontal: s.md),
          alignment: Alignment.center,
          color: fill,
          borderRadius: radius,
          border: border,
          child: Icon(tab.icon, size: context.sizes.iconMd, color: ink),
        ),
      );
    }
    return HoverSurface(
      onTap: tab.onTap,
      selected: tab.active,
      padding: EdgeInsets.symmetric(horizontal: s.lg),
      alignment: Alignment.center,
      color: fill,
      borderRadius: radius,
      border: border,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tab.icon case final icon?) ...[
            Icon(
              icon,
              size: context.sizes.iconMd,
              color: tab.active ? c.textPrimary : c.textSecondary,
            ),
            SizedBox(width: s.sm),
          ],
          // One weight for both states, so switching tabs moves nothing.
          Text(
            tab.label,
            style: flat
                ? context.typography.bodyStrong.copyWith(color: ink)
                : context.typography.bodySm.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
          ),
          if (tab.loading) ...[
            SizedBox(width: s.sm),
            SizedBox.square(
              dimension: context.sizes.iconXs,
              child: CircularProgressIndicator(color: c.textTertiary),
            ),
          ] else if (tab.count case final count?) ...[
            SizedBox(width: s.sm),
            AppCountBadge(count, active: tab.active),
          ],
        ],
      ),
    );
  }
}
