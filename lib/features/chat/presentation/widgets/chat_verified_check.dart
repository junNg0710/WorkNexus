import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import 'chat_verified_legend.dart';

/// The "verified" check on an avatar (a leading role's); hovering it
/// explains it.
class ChatVerifiedCheck extends StatelessWidget {
  const ChatVerifiedCheck({
    super.key,
    required this.color,
    required this.role,
    required this.size,
  });

  final Color color;
  final String role;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    return Tooltip(
      richMessage: WidgetSpan(child: ChatVerifiedLegend(role: role)),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(context.radii.md),
        border: Border.all(color: c.border),
        boxShadow: [
          BoxShadow(color: c.scrim.withValues(alpha: 0.18), blurRadius: s.xl4),
        ],
      ),
      padding: EdgeInsets.all(s.lg),
      // The glyph's check is a cut-out: a small white dot inside the badge
      // (not a ring around it) makes it read white on any photo.
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.5,
            height: size * 0.5,
            decoration: BoxDecoration(color: c.onScrim, shape: BoxShape.circle),
          ),
          Icon(Icons.verified_rounded, size: size, color: color),
        ],
      ),
    );
  }
}
