import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/app_check_mark.dart';
import '../../../../core/widgets/hover_surface.dart';

/// A heading in the Display popover ("Group by", "Columns").
class ZenTaoDisplayHeading extends StatelessWidget {
  const ZenTaoDisplayHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: s.lg, vertical: s.sm),
      child: Text(
        text,
        style: context.typography.bodySm.copyWith(
          color: context.colors.textSecondary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// A line of the Display popover: a choice, in the selection tint while
/// [picked], or a thing to show, with a tick box when [checked] is set.
class ZenTaoDisplayItem extends StatelessWidget {
  const ZenTaoDisplayItem({
    super.key,
    required this.label,
    required this.onTap,
    this.checked,
    this.picked = false,
  });

  final String label;
  final VoidCallback onTap;

  /// Set for a line that turns something on or off.
  final bool? checked;
  final bool picked;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final chat = context.chatColors;
    final checked = this.checked;
    return HoverSurface(
      onTap: onTap,
      selected: picked || (checked ?? false),
      height: context.sizes.controlMd,
      padding: EdgeInsets.symmetric(horizontal: s.lg),
      color: picked ? chat.selected : null,
      borderRadius: BorderRadius.circular(context.radii.sm),
      child: Row(
        spacing: s.md,
        children: [
          if (checked != null) AppCheckMark(checked: checked, small: true),
          Text(
            label,
            style: context.typography.body.copyWith(
              color: picked ? chat.ink : c.textPrimary,
              fontWeight: picked ? FontWeight.w600 : null,
            ),
          ),
        ],
      ),
    );
  }
}
