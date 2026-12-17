import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// How much the window behind the image and video viewers is dimmed.
const double kChatViewerBarrierAlpha = 0.9;

/// The image and video viewers' frame: the whole window, over what the
/// barrier leaves of it.
class ChatMediaViewerFrame extends StatelessWidget {
  const ChatMediaViewerFrame({
    super.key,
    required this.child,
    this.expanded = false,
  });

  final Widget child;

  /// Nothing shows through (a video played full screen).
  final bool expanded;

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: expanded ? context.colors.scrim : Colors.transparent,
    child: child,
  );
}
