import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/chat_colors.dart';

/// The one bar between a chat's header and its messages: a rounded strip on
/// the header's own surface. Holds the pins, or the search.
class ChatStripFrame extends StatelessWidget {
  const ChatStripFrame({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return ColoredBox(
      color: context.chatColors.canvas,
      child: Padding(
        padding: EdgeInsets.fromLTRB(s.xl, 0, s.xl, s.md),
        child: Material(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(context.radii.card),
          clipBehavior: Clip.antiAlias,
          child: Container(
            height: context.sizes.chatStrip,
            padding: padding ?? EdgeInsets.symmetric(horizontal: s.xs),
            child: child,
          ),
        ),
      ),
    );
  }
}
