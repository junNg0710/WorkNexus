import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../core/widgets/unread_badge.dart';
import '../../../../l10n/app_localizations.dart';

const Duration _kDuration = AppMotion.base;

/// Round button over the bottom of the messages while the user has scrolled
/// up: jumps back to the newest message. [unseen] counts messages that
/// arrived since they scrolled away, shown as a badge on the button.
class ScrollToLatestButton extends StatelessWidget {
  const ScrollToLatestButton({
    super.key,
    required this.visible,
    required this.unseen,
    required this.onPressed,
  });

  /// Scales in and out as the user leaves and returns to the bottom.
  final bool visible;
  final int unseen;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final button = Tooltip(
      message: unseen > 0 ? l.chatNewMessages(unseen) : l.chatScrollToLatest,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: c.card,
            elevation: s.xs,
            shadowColor: c.scrim,
            shape: CircleBorder(side: BorderSide(color: c.borderStrong)),
            child: InkWell(
              mouseCursor: WidgetStateMouseCursor.clickable,
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: SizedBox.square(
                dimension: context.sizes.controlLg,
                child: Icon(
                  LucideIcons.chevronsDown300,
                  size: context.sizes.iconLg,
                  color: unseen > 0 ? context.chatColors.ink : c.textPrimary,
                ),
              ),
            ),
          ),
          if (unseen > 0)
            Positioned(
              top: -s.sm,
              left: 0,
              right: 0,
              child: Center(child: UnreadBadge(count: unseen)),
            ),
        ],
      ),
    );
    return AnimatedSwitcher(
      duration: _kDuration,
      transitionBuilder: (child, animation) =>
          ScaleTransition(scale: animation, child: child),
      child: visible ? button : const SizedBox.shrink(),
    );
  }
}
