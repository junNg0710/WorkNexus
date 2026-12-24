import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_borders.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/app_icon_button.dart';

/// Suggestions over the composer (AI replies, stickers): a card with an
/// icon, the suggestions ([child]) and a close button. [label] names them on
/// the icon's tooltip; with nothing to suggest (yet) it is written out.
class ChatSuggestionTray extends StatelessWidget {
  const ChatSuggestionTray({
    super.key,
    required this.icon,
    required this.label,
    required this.closeTooltip,
    required this.onClose,
    this.isError = false,
    this.child,
  });

  final IconData icon;
  final String label;
  final String closeTooltip;
  final VoidCallback onClose;

  /// Shows [label] as a failure.
  final bool isError;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    return Container(
      margin: EdgeInsets.only(bottom: s.md),
      padding: EdgeInsets.fromLTRB(s.xl, s.xs, s.sm, s.xs),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(context.radii.bubble),
        border: Border.fromBorderSide(context.hairlineSide),
      ),
      child: Row(
        children: [
          Tooltip(
            message: label,
            child: Icon(
              icon,
              size: context.sizes.iconMd,
              color: context.chatColors.ink,
            ),
          ),
          SizedBox(width: s.md),
          Expanded(
            child:
                child ??
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.secondary.copyWith(
                    color: isError ? c.error : c.textSecondary,
                  ),
                ),
          ),
          AppIconButton(
            icon: LucideIcons.x300,
            tooltip: closeTooltip,
            size: AppIconButtonSize.small,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}
