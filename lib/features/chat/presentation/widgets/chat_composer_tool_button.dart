import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';

/// A composer tool: an icon, with a word after it when [label] is given;
/// tinted while [selected]. [isLoading] shows a spinner for the icon and
/// takes no taps.
class ChatComposerToolButton extends StatelessWidget {
  const ChatComposerToolButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.label,
    this.selected = false,
    this.isLoading = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final String? label;
  final bool selected;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final chat = context.chatColors;
    final s = context.spacing;
    final box = context.sizes.controlMd;
    final glyph = context.sizes.chatToolIcon;
    final ink = selected ? chat.ink : context.colors.textSecondary;
    final label = this.label;
    final mark = isLoading
        ? SizedBox.square(
            dimension: glyph,
            child: const CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(icon, size: glyph, color: ink);
    return IconButton(
      tooltip: tooltip,
      onPressed: isLoading ? null : onPressed,
      isSelected: selected,
      padding: label == null
          ? EdgeInsets.zero
          : EdgeInsets.symmetric(horizontal: s.lg),
      constraints: BoxConstraints(
        minWidth: box,
        maxWidth: label == null ? box : double.infinity,
        minHeight: box,
        maxHeight: box,
      ),
      mouseCursor: WidgetStateMouseCursor.clickable,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: selected ? chat.selected : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.radii.md),
        ),
      ),
      icon: label == null
          ? mark
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: s.sm,
              children: [
                mark,
                Text(
                  label,
                  style: context.typography.secondary.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
    );
  }
}
