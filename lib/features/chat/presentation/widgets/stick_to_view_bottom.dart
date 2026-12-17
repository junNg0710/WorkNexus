import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import 'message_room.dart';
import 'messages_behind_input.dart';

/// Puts [child] at the bottom of the space it is given or, while that goes on
/// below the visible part of the list around it, at the bottom of what shows:
/// what belongs to a long message stays in reach as the list scrolls.
class StickToViewBottom extends StatelessWidget {
  const StickToViewBottom({
    super.key,
    required this.child,
    this.within = EdgeInsets.zero,
    this.atStart = true,
  });

  final Widget child;

  /// The part of the space, measured in from its sides, that [child] lines up
  /// with: at its near side or, unless [atStart], its far one. A child wider
  /// than that part starts at the other side and goes on past it.
  final EdgeInsets within;
  final bool atStart;

  @override
  Widget build(BuildContext context) => Flow(
    clipBehavior: Clip.none,
    delegate: _Stick(
      list: Scrollable.maybeOf(context),
      moves: MessageRoomScope.moves(context),
      space: context,
      gap: context.spacing.md,
      within: within,
      atStart: atStart,
    ),
    children: [child],
  );
}

/// Places the child while painting, which is when the list knows how far it
/// is scrolled; a scroll moves it without a rebuild.
class _Stick extends FlowDelegate {
  _Stick({
    required this.list,
    required this.moves,
    required this.space,
    required this.gap,
    required this.within,
    required this.atStart,
  }) : super(repaint: Listenable.merge([list?.position, moves]));

  final ScrollableState? list;
  final Listenable? moves;
  final BuildContext space;
  final double gap;
  final EdgeInsets within;
  final bool atStart;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      const BoxConstraints();

  @override
  void paintChildren(FlowPaintingContext context) {
    var bottom = context.size.height;
    final seen = CoveredListBottom.visibleListOf(space);
    final box = space.findRenderObject();
    if (seen != null && box is RenderBox) {
      bottom = math.min(bottom, box.globalToLocal(seen.bottomLeft).dy - gap);
    }
    final child = context.getChildSize(0) ?? Size.zero;
    final start = within.left;
    final end = context.size.width - within.right - child.width;
    final left = atStart ? math.min(start, end) : math.max(start, end);
    context.paintChild(
      0,
      transform: Matrix4.translationValues(
        left,
        math.max(0, bottom - child.height),
        0,
      ),
    );
  }

  @override
  bool shouldRepaint(_Stick old) =>
      list != old.list ||
      moves != old.moves ||
      space != old.space ||
      gap != old.gap ||
      within != old.within ||
      atStart != old.atStart;
}
