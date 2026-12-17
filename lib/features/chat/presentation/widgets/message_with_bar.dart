import 'package:flutter/material.dart';

import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import 'message_action_bar.dart';
import 'message_hover_bar.dart';
import 'message_overhang.dart';
import 'message_room.dart';
import 'stick_to_view_bottom.dart';

/// A message with its buttons: beside it, in a space kept while they are
/// hidden so nothing shifts, or in a narrow chat over its lower corner.
class MessageWithBar extends StatelessWidget {
  const MessageWithBar({
    super.key,
    required this.child,
    required this.bar,
    required this.alignEnd,
    required this.isVisible,
    required this.isBuilt,
    required this.onFaded,
    required this.onHover,
    this.beside,
  });

  final Widget child;
  final MessageHoverBar bar;

  /// Own messages (right side) have them on their left.
  final bool alignEnd;
  final bool isVisible;

  /// They exist: shown, or still fading out ([onFaded] when that is done).
  final bool isBuilt;
  final VoidCallback onFaded;

  /// The pointer came to, or left, them.
  final ValueChanged<bool> onHover;

  /// One small button instead of the bar, where there is no room for it.
  final Widget? beside;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final beside = this.beside;
    final over = beside == null && MessageRoomScope.isNarrow(context);
    final kept = over
        ? s.xl5
        : 2 * s.sm +
              (beside == null ? bar.widthIn(context) : context.sizes.controlSm);
    final space = EdgeInsets.only(
      left: alignEnd ? kept : 0,
      right: alignEnd ? 0 : kept,
    );
    return ConstrainedBox(
      // However short the message, its buttons fit beside it.
      constraints: BoxConstraints(
        minHeight: MessageActionBar.heightOf(context),
      ),
      child: Stack(
        // Over a narrow chat's message, the bar reaches below it.
        clipBehavior: Clip.none,
        children: [
          Padding(padding: space, child: child),
          if (isBuilt)
            Positioned.fill(
              bottom: over ? -s.xl3 : 0,
              child: StickToViewBottom(
                within: over ? space : EdgeInsets.zero,
                atStart: alignEnd,
                // Fades in from nothing: it is built on the first hover.
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: isVisible ? 1 : 0),
                  builder: (_, opacity, bar) =>
                      Opacity(opacity: opacity, child: bar),
                  duration: AppMotion.of(context, AppMotion.fast),
                  curve: AppMotion.enter,
                  onEnd: onFaded,
                  // One shape for both places, so a pointer on it is not
                  // lost when the chat gets wider or narrower.
                  child: MessageOverhang(
                    child: IgnorePointer(
                      ignoring: !isVisible,
                      child: MouseRegion(
                        onEnter: (_) => onHover(true),
                        onExit: (_) => onHover(false),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: over ? 0 : s.sm,
                          ),
                          child: beside ?? bar,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
