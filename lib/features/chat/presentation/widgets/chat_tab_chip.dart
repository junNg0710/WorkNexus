import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/hover_surface.dart';

/// A tab or filter of the chat section (chat list, side panel, categories):
/// a short label, tinted when [selected].
class ChatTabChip extends StatelessWidget {
  const ChatTabChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.height,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Before the label (a category chip's folder).
  final IconData? icon;

  /// Defaults to the small control height.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final chat = context.chatColors;
    final ink = selected ? chat.ink : context.colors.textSecondary;
    // Its label's width wherever it sits: `alignment` would otherwise
    // stretch it across a Wrap or a dialog.
    return IntrinsicWidth(
      child: HoverSurface(
        onTap: onTap,
        selected: selected,
        height: height ?? context.sizes.controlSm,
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: context.spacing.md),
        color: selected ? chat.selected : null,
        borderRadius: BorderRadius.circular(context.radii.md),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: context.spacing.sm,
          children: [
            if (icon case final icon?)
              Icon(icon, size: context.sizes.iconMd, color: ink),
            Text(
              label,
              maxLines: 1,
              style: context.typography.secondary.copyWith(
                color: ink,
                // Picked or not, so picking one never moves the next.
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
