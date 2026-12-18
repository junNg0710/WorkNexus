import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_radii.dart';

/// How much the window behind the image and video viewers is dimmed.
const double kChatViewerBarrierAlpha = 0.9;

/// The smaller window takes this share of the app's window each way…
const double _kWindowShare = 0.75;

/// …but no less and no more than these, and never more than the window. At
/// its narrowest the bar's dozen buttons still leave its title some room.
const Size _kWindowMin = Size(720, 420);
const Size _kWindowMax = Size(1200, 860);

/// The size of the viewer's smaller window in an app window of [room].
Size chatViewerWindowSize(Size room) => Size(
  math.min(
    room.width,
    (room.width * _kWindowShare).clamp(_kWindowMin.width, _kWindowMax.width),
  ),
  math.min(
    room.height,
    (room.height * _kWindowShare).clamp(_kWindowMin.height, _kWindowMax.height),
  ),
);

/// The image and video viewers' frame: the whole window, over what the
/// barrier leaves of it, or ([windowed]) a smaller window in its middle,
/// growing to the whole window and back with a short animation.
class ChatMediaViewerFrame extends StatelessWidget {
  const ChatMediaViewerFrame({
    super.key,
    required this.child,
    this.expanded = false,
    this.windowed = false,
    this.onTapOutside,
  });

  final Widget child;

  /// Nothing shows through (a video played full screen).
  final bool expanded;

  /// A smaller window over the dimmed app rather than the whole window.
  final bool windowed;

  /// A tap on the dimmed app around the smaller window: a press and release
  /// without moving, so a drag let go out there does not count.
  final VoidCallback? onTapOutside;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Dialog.fullscreen(
      backgroundColor: expanded ? c.scrim : Colors.transparent,
      child: LayoutBuilder(
        builder: (context, box) {
          final size = windowed
              ? chatViewerWindowSize(box.biggest)
              : box.biggest;
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: windowed ? onTapOutside : null,
                  // A drag here is taken, so it never ends as a tap.
                  onPanStart: windowed ? (_) {} : null,
                ),
              ),
              Center(
                child: AnimatedContainer(
                  key: const ValueKey('chat-viewer-window'),
                  duration: AppMotion.of(context, AppMotion.base),
                  curve: AppMotion.enter,
                  width: size.width,
                  height: size.height,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    // Opaque, so the window stands apart from the dimmed app.
                    color: windowed ? c.scrim : c.scrim.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(
                      windowed ? context.radii.lg : 0,
                    ),
                    border: windowed
                        ? Border.all(color: c.onScrim.withValues(alpha: 0.16))
                        : null,
                  ),
                  child: child,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
