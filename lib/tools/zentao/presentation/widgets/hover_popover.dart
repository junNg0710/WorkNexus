import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_popup_card.dart';

/// Shows [popover] on a card beside [child] while the pointer rests on it,
/// below it or, where there is no room, above. It takes no pointer: it only
/// says more about what is under the pointer.
class HoverPopover extends StatefulWidget {
  const HoverPopover({super.key, required this.popover, required this.child});

  final WidgetBuilder popover;
  final Widget child;

  @override
  State<HoverPopover> createState() => _HoverPopoverState();
}

class _HoverPopoverState extends State<HoverPopover> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  Timer? _wait;

  /// A pointer passing over opens nothing.
  static const _delay = Duration(milliseconds: 200);

  void _enter() {
    _wait?.cancel();
    _wait = Timer(_delay, () {
      if (mounted) _portal.show();
    });
  }

  void _exit() {
    _wait?.cancel();
    _portal.hide();
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => _enter(),
      onExit: (_) => _exit(),
      child: CompositedTransformTarget(
        link: _link,
        child: OverlayPortal(
          controller: _portal,
          overlayChildBuilder: (context) => _Placed(
            link: _link,
            anchor: this.context,
            child: widget.popover(context),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// The card, under the anchor when it fits below it on screen, else over it.
class _Placed extends StatelessWidget {
  const _Placed({
    required this.link,
    required this.anchor,
    required this.child,
  });

  final LayerLink link;
  final BuildContext anchor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gap = context.spacing.sm;
    final box = anchor.findRenderObject() as RenderBox?;
    final screen = MediaQuery.sizeOf(context).height;
    final bottom = box == null || !box.hasSize
        ? 0.0
        : box.localToGlobal(Offset(0, box.size.height)).dy;
    // A small card of a few lines; far enough from the edge, it goes below.
    final below = screen - bottom > 160;
    return Positioned(
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: link,
        targetAnchor: below ? Alignment.bottomLeft : Alignment.topLeft,
        followerAnchor: below ? Alignment.topLeft : Alignment.bottomLeft,
        offset: Offset(0, below ? gap : -gap),
        child: IgnorePointer(
          child: AppPopupCard(
            padding: EdgeInsets.symmetric(
              horizontal: context.spacing.lg,
              vertical: context.spacing.md,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
