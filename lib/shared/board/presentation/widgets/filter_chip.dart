import 'package:flutter/material.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/hover_surface.dart';
import 'filter_popover_look.dart';

/// A labeled group of filter chips (uppercase heading + wrapped chips). Shared by
/// the popover's facet and generic filter sections.
class FilterGroup extends StatelessWidget {
  const FilterGroup({
    required this.label,
    required this.children,
    this.note,
    super.key,
  });
  final String label;
  final List<Widget> children;

  /// Said after [label] in the 2.0 look (see [FilterPopoverLook.peopleNote]).
  final String? note;

  @override
  Widget build(BuildContext context) {
    // A single-option group can't filter anything (picking the only value is a
    // no-op), so hide it along with empty groups.
    if (children.length <= 1) return const SizedBox.shrink();
    final look = FilterPopoverLook.maybeOf(context);
    if (look?.flat ?? false) {
      return Padding(
        padding: EdgeInsets.only(top: context.spacing.xl2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: context.spacing.sm),
              child: _FilterGroupHeading(label: label, note: note),
            ),
            Wrap(
              spacing: context.spacing.sm,
              runSpacing: context.spacing.sm,
              children: children,
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: context.spacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSectionHeader(title: label),
          SizedBox(height: context.spacing.xs),
          Wrap(
            spacing: context.spacing.sm,
            runSpacing: context.spacing.sm,
            children: children,
          ),
        ],
      ),
    );
  }
}

/// A selectable filter chip: optional leading dot, label, optional trailing count.
class FilterOptionChip extends StatelessWidget {
  const FilterOptionChip({
    required this.label,
    required this.active,
    required this.onTap,
    this.dotColor,
    this.count,
    super.key,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color? dotColor;
  final int? count;

  @override
  Widget build(BuildContext context) {
    if (FilterPopoverLook.flatOf(context)) {
      return _FlatChip(
        label: label,
        active: active,
        onTap: onTap,
        count: count,
      );
    }
    final c = context.colors;
    return HoverSurface(
      onTap: onTap,
      selected: active,
      height: context.sizes.controlSm,
      padding: EdgeInsets.symmetric(horizontal: context.spacing.lg),
      color: active ? c.selectionFill : c.surfaceSubtle,
      borderRadius: BorderRadius.circular(context.radii.pill),
      border: context.borders.showOutline ? Border.all(color: c.border) : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: context.spacing.sm,
              height: context.spacing.sm,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: context.spacing.xs),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.typography.meta.copyWith(
                fontWeight: FontWeight.w500,
                color: active ? c.textPrimary : c.textSecondary,
              ),
            ),
          ),
          if (count != null) ...[
            SizedBox(width: context.spacing.xs),
            Text(
              '$count',
              style: context.typography.meta.copyWith(color: c.textTertiary),
            ),
          ],
        ],
      ),
    );
  }
}

/// A 2.0 group's name, then (lighter) what applies to it.
class _FilterGroupHeading extends StatelessWidget {
  const _FilterGroupHeading({required this.label, this.note});

  final String label;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = context.typography.filterChip.copyWith(
      color: c.textPrimary,
      fontWeight: FontWeight.w600,
    );
    return Text.rich(
      TextSpan(
        text: label,
        children: [
          if (note case final note?)
            TextSpan(
              text: ' $note',
              style: style.copyWith(
                color: c.textSecondary,
                fontWeight: FontWeight.w400,
              ),
            ),
        ],
      ),
      style: style,
    );
  }
}

/// The 2.0 chip: an outline at rest, the accent's quiet fill and ink when
/// picked; an option nothing carries reads fainter. No dot: its name says it.
class _FlatChip extends StatelessWidget {
  const _FlatChip({
    required this.label,
    required this.active,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final chat = context.chatColors;
    final ink = active
        ? chat.ink
        : (count == 0 ? c.textTertiary : c.textPrimary);
    final style = context.typography.filterChip.copyWith(
      color: ink,
      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
    );
    return HoverSurface(
      onTap: onTap,
      selected: active,
      height: context.sizes.controlSm,
      padding: EdgeInsets.symmetric(horizontal: context.spacing.lg),
      color: active ? chat.selected : null,
      borderRadius: BorderRadius.circular(context.radii.pill),
      border: active ? null : Border.all(color: c.borderStrong),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: context.spacing.sm,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (count case final count?)
            Text(
              '$count',
              style: style.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}
