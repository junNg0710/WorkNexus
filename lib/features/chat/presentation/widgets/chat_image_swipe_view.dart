import 'package:flutter/material.dart';

import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_spacing.dart';
import 'chat_image_swipe.dart';

/// How far a drag goes before its direction counts.
const double _kAxisSlop = 6;

/// The image viewer's picture under the pointer. Fitted, a sideways drag
/// swipes to the previous or next image: the picture follows the pointer
/// sideways only, then slides away for the new one, or back. Zoomed in, a
/// drag pans it up to its edges instead. The wheel, a pinch and a
/// double-click zoom it ([transform]) either way.
class ChatImageSwipeView extends StatefulWidget {
  const ChatImageSwipeView({
    super.key,
    required this.transform,
    required this.minScale,
    required this.maxScale,
    required this.onDoubleTap,
    required this.onPrevious,
    required this.onNext,
    required this.child,
    this.onContextMenu,
  });

  final TransformationController transform;
  final double minScale;
  final double maxScale;
  final VoidCallback onDoubleTap;

  /// Null at the first / last image.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  /// Right-click on the picture, with the pointer's global position.
  final void Function(Offset at)? onContextMenu;
  final Widget child;

  @override
  State<ChatImageSwipeView> createState() => _ChatImageSwipeViewState();
}

class _ChatImageSwipeViewState extends State<ChatImageSwipeView>
    with SingleTickerProviderStateMixin {
  /// How far the picture is moved sideways.
  late final _slide = AnimationController.unbounded(vsync: this);
  late bool _zoomed = _isZoomed;
  bool _grabbed = false;

  /// Sliding away for another image: a new drag waits for it.
  bool _switching = false;

  /// The drag so far, before the give at the first or last image.
  double _dx = 0;

  /// A one-pointer drag of the fitted picture is going on.
  bool _swiping = false;

  /// Whether the drag went sideways (a swipe) or up or down (nothing); null
  /// until it has gone far enough to tell.
  bool? _sideways;
  Offset _travel = Offset.zero;

  bool get _isZoomed => widget.transform.value.getMaxScaleOnAxis() > 1.01;

  @override
  void initState() {
    super.initState();
    widget.transform.addListener(_onTransform);
  }

  @override
  void didUpdateWidget(ChatImageSwipeView old) {
    super.didUpdateWidget(old);
    if (old.transform == widget.transform) return;
    old.transform.removeListener(_onTransform);
    widget.transform.addListener(_onTransform);
    _onTransform();
  }

  @override
  void dispose() {
    widget.transform.removeListener(_onTransform);
    _slide.dispose();
    super.dispose();
  }

  /// Rebuilds only when zooming in or back to the fit, not every step.
  void _onTransform() {
    final zoomed = _isZoomed;
    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
  }

  void _grab(bool grabbed) {
    if (grabbed != _grabbed) setState(() => _grabbed = grabbed);
  }

  // The viewer's own gestures, so a press-drag is not fought over with its
  // pinch: one pointer, fitted, swipes; zoomed, the viewer pans.
  void _start(ScaleStartDetails details) {
    _grab(details.pointerCount == 1);
    if (_zoomed || _switching || details.pointerCount != 1) return;
    _slide.stop();
    _dx = _slide.value;
    _travel = Offset.zero;
    _sideways = null;
    _swiping = true;
  }

  void _update(ScaleUpdateDetails details) {
    if (!_swiping) return;
    if (details.pointerCount != 1) {
      // A second finger: a pinch, not a swipe.
      _swiping = false;
      return _settle();
    }
    var dx = details.focalPointDelta.dx;
    if (_sideways == null) {
      _travel += details.focalPointDelta;
      if (_travel.distance < _kAxisSlop) return;
      _sideways = _travel.dx.abs() >= _travel.dy.abs();
      dx = _travel.dx;
    }
    // Up or down, the picture stays put.
    if (_sideways != true) return;
    _dx += dx;
    _slide.value = chatImageDragOffset(
      _dx,
      hasPrevious: widget.onPrevious != null,
      hasNext: widget.onNext != null,
    );
  }

  Future<void> _end(ScaleEndDetails details) async {
    _grab(false);
    if (!_swiping) return;
    _swiping = false;
    final width = context.size?.width ?? 0;
    final to = _sideways == true
        ? decideChatImageSwipe(
            dx: _dx,
            velocity: details.velocity.pixelsPerSecond.dx,
            width: width,
            hasPrevious: widget.onPrevious != null,
            hasNext: widget.onNext != null,
          )
        : ChatImageSwipe.stay;
    final go = switch (to) {
      ChatImageSwipe.next => widget.onNext,
      ChatImageSwipe.previous => widget.onPrevious,
      ChatImageSwipe.stay => null,
    };
    if (go == null) return _settle();
    final duration = AppMotion.of(context, AppMotion.base);
    _switching = true;
    final away = to == ChatImageSwipe.next ? -width : width;
    await _slide.animateTo(away, duration: duration, curve: AppMotion.exit);
    if (!mounted) return;
    go();
    // The new image comes in from the side the drag went from.
    _slide.value = -away;
    await _slide.animateTo(0, duration: duration, curve: AppMotion.enter);
    if (mounted) _switching = false;
  }

  /// Back to the middle.
  void _settle() {
    _dx = 0;
    _slide.animateTo(
      0,
      duration: AppMotion.of(context, AppMotion.base),
      curve: AppMotion.enter,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: _grabbed ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
      child: GestureDetector(
        onDoubleTap: widget.onDoubleTap,
        onSecondaryTapUp: widget.onContextMenu == null
            ? null
            : (d) => widget.onContextMenu?.call(d.globalPosition),
        child: AnimatedBuilder(
          animation: _slide,
          builder: (context, child) => Transform.translate(
            offset: Offset(_slide.value, 0),
            child: child,
          ),
          child: InteractiveViewer(
            transformationController: widget.transform,
            minScale: widget.minScale,
            maxScale: widget.maxScale,
            // Fitted, nothing pans: a drag swipes. Zoomed, a drag pans up to
            // the picture's edges; fitted, the margin lets the wheel and a
            // pinch zoom out below the fit.
            panEnabled: _zoomed,
            boundaryMargin: _zoomed
                ? EdgeInsets.zero
                : EdgeInsets.all(context.spacing.xl6 * 10),
            onInteractionStart: _start,
            onInteractionUpdate: _update,
            onInteractionEnd: _end,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
