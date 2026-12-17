import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';

/// The small bar of icon buttons beside a message: opaque with a hairline, as
/// it floats over the chat wallpaper.
class MessageActionBar extends StatelessWidget {
  const MessageActionBar({super.key, required this.children});

  final List<Widget> children;

  /// How wide a bar of [count] buttons is (so its room can be kept).
  static double widthOf(BuildContext context, int count) =>
      count * context.sizes.controlSm + 2 * context.spacing.xxs;

  static double heightOf(BuildContext context) =>
      context.sizes.controlSm + 2 * context.spacing.xxs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.radii.card),
        side: BorderSide(color: c.border),
      ),
      child: Padding(
        padding: EdgeInsets.all(context.spacing.xxs),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

/// One button of a [MessageActionBar]; [onTap] is given its own box, to open
/// something beside it.
class MessageActionButton extends StatelessWidget {
  const MessageActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final void Function(RenderBox box) onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      mouseCursor: WidgetStateMouseCursor.clickable,
      borderRadius: BorderRadius.circular(context.radii.md),
      onTap: () {
        if (context.findRenderObject() case final RenderBox box) onTap(box);
      },
      child: SizedBox.square(
        dimension: context.sizes.controlSm,
        child: Icon(
          icon,
          size: context.sizes.iconSm,
          color: context.colors.textSecondary,
        ),
      ),
    ),
  );
}
