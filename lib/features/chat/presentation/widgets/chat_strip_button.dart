import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/hover_surface.dart';

/// A flat button of the chat's header and the strip under it: an [icon], a
/// [label] or both.
class ChatStripButton extends StatelessWidget {
  const ChatStripButton({
    super.key,
    this.label,
    required this.onTap,
    this.icon,
    this.ink,
    this.semanticLabel,
  });

  final String? label;
  final VoidCallback onTap;
  final IconData? icon;

  /// Defaults to the ordinary text colour.
  final Color? ink;

  /// Said instead of [label] where that is missing or cut short.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final ink = this.ink ?? context.colors.textPrimary;
    return HoverSurface(
      onTap: onTap,
      semanticLabel: semanticLabel,
      height: context.sizes.controlMd,
      padding: EdgeInsets.symmetric(horizontal: s.lg),
      borderRadius: BorderRadius.circular(context.radii.md),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: s.sm,
        children: [
          if (icon case final icon?)
            Icon(icon, size: context.sizes.iconMd, color: ink),
          if (label case final label?)
            Text(
              label,
              maxLines: 1,
              style: context.typography.bodyStrong.copyWith(color: ink),
            ),
        ],
      ),
    );
  }
}
