import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/hover_surface.dart';

/// A switch across the side panel's width, its picked part raised.
class ChatSegmentedSwitch extends StatelessWidget {
  const ChatSegmentedSwitch({
    super.key,
    required this.labels,
    required this.selected,
    required this.onPick,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final chat = context.chatColors;
    final s = context.spacing;
    return Container(
      padding: EdgeInsets.all(s.xxs),
      decoration: BoxDecoration(
        color: chat.inset,
        borderRadius: BorderRadius.circular(context.radii.card),
      ),
      child: Row(
        spacing: s.xs,
        children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: HoverSurface(
                onTap: () => onPick(i),
                selected: i == selected,
                height: context.sizes.controlMd,
                alignment: Alignment.center,
                color: i == selected ? chat.segment : null,
                borderRadius: BorderRadius.circular(context.radii.md),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.body.copyWith(
                    color: context.colors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
