import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';

/// Around the row of a message that is not the first of its run, whose time
/// only shows while it is pointed at: tells [MessageLaterTime], and nothing
/// else in the row, that the pointer is there.
class MessagePointed extends StatefulWidget {
  const MessagePointed({super.key, required this.child});

  final Widget child;

  /// The pointer came to, or left, a part of the row that hangs out of it.
  static void tell(BuildContext context, {required bool on}) =>
      context.getInheritedWidgetOfExactType<_Pointed>()?.notifier?.value = on;

  @override
  State<MessagePointed> createState() => _MessagePointedState();
}

class _MessagePointedState extends State<MessagePointed> {
  final _on = ValueNotifier(false);

  @override
  void dispose() {
    _on.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => _on.value = true,
    onExit: (_) => _on.value = false,
    child: _Pointed(notifier: _on, child: widget.child),
  );
}

class _Pointed extends InheritedNotifier<ValueNotifier<bool>> {
  const _Pointed({required super.notifier, required super.child});
}

/// When such a message was sent, in the empty place of the avatar and level
/// with its first line, while its row is pointed at ([MessagePointed]).
class MessageLaterTime extends StatelessWidget {
  const MessageLaterTime({
    super.key,
    required this.at,
    required this.lineHeight,
    required this.color,
    this.shadow,
  });

  final DateTime at;

  /// How tall a bubble of one line is.
  final double lineHeight;

  /// It stands on the wallpaper, like the time over the run.
  final Color color;
  final Color? shadow;

  @override
  Widget build(BuildContext context) {
    final on =
        context
            .dependOnInheritedWidgetOfExactType<_Pointed>()
            ?.notifier
            ?.value ??
        false;
    return AnimatedOpacity(
      opacity: on ? 1 : 0,
      // Read out with the message, pointed at or not.
      alwaysIncludeSemantics: true,
      duration: AppMotion.of(context, AppMotion.fast),
      child: SizedBox(
        height: lineHeight,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            DateFormat('HH:mm').format(at),
            style: context.typography.captionSm.copyWith(
              color: color,
              shadows: switch (shadow) {
                final tint? => [Shadow(color: tint, blurRadius: 3)],
                null => null,
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The same where there is no avatar's place to show it in: a tooltip just
/// over the message, clear of its words, or over its first lines on screen.
class MessageTimeTip extends StatelessWidget {
  const MessageTimeTip({
    super.key,
    required this.at,
    required this.on,
    required this.child,
  });

  final DateTime at;

  /// False for a message whose time is already shown.
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gap = context.spacing.xs;
    return TooltipVisibility(
      visible: on,
      child: Tooltip(
        message: DateFormat('HH:mm').format(at),
        excludeFromSemantics: !on,
        positionDelegate: (place) {
          final room = place.overlaySize - place.tooltipSize as Offset;
          return Offset(
            (place.target.dx - place.tooltipSize.width / 2).clamp(
              0,
              math.max(0, room.dx),
            ),
            (place.target.dy -
                    place.targetSize.height / 2 -
                    place.tooltipSize.height -
                    gap)
                .clamp(gap, math.max(gap, room.dy)),
          );
        },
        child: child,
      ),
    );
  }
}
