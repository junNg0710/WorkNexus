import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/platform/desktop_window_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../l10n/app_localizations.dart';

/// Top bar of the image and video viewers: [title] and details on the left,
/// the way to its message, [actions] and close on the right.
class ChatMediaViewerBar extends StatelessWidget {
  const ChatMediaViewerBar({
    super.key,
    required this.title,
    required this.details,
    required this.actions,
    required this.onClose,
    this.onViewInChat,
    this.atWindowCorner = true,
  });

  final String title;

  /// Position, size, dimensions… joined on one line.
  final List<String> details;
  final List<Widget> actions;
  final VoidCallback onClose;

  /// Goes to the message it was sent in; null when that is not known.
  final VoidCallback? onViewInChat;

  /// Whether the bar starts at the window's top-left corner (the viewer fills
  /// the window), where macOS keeps its traffic lights.
  final bool atWindowCorner;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final l = AppL10n.of(context);
    final ink = c.onScrim;
    // macOS keeps its traffic lights over the window's corner.
    final isMac =
        atWindowCorner &&
        DesktopWindowService.isDesktop &&
        !DesktopWindowService.drawsCaptionButtons;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isMac ? context.sizes.macTrafficLights : s.xl4,
        s.md,
        s.xl,
        s.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.bodyStrong.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  details.join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.bodySm.copyWith(
                    color: ink.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          if (onViewInChat case final view?)
            ChatViewerButton(
              icon: LucideIcons.messageSquareShare300,
              tooltip: l.chatViewInChat,
              onPressed: view,
            ),
          ...actions,
          SizedBox(width: s.md),
          ChatViewerButton(
            icon: LucideIcons.x300,
            tooltip: l.chatClosePanel,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// An icon button in the viewers' light-on-dark style. Not `AppIconButton`:
/// that one's resting, hover and disabled inks are made for the app's
/// surfaces, not for a scrim over a photo.
class ChatViewerButton extends StatelessWidget {
  const ChatViewerButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
  });

  final IconData icon;
  final String tooltip;

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// Toggled on (e.g. loop): drawn in the accent colour.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final box = context.sizes.controlLg;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(width: box, height: box),
      mouseCursor: WidgetStateMouseCursor.clickable,
      iconSize: context.sizes.chatToolIcon,
      color: selected ? c.accent : c.onScrim,
      disabledColor: c.onScrim.withValues(alpha: 0.35),
      icon: Icon(icon),
    );
  }
}

/// Expand / Restore: the viewer fills the window or is a smaller window over
/// the app. The image and video viewers share it, after a divider.
class ChatViewerWindowButton extends StatelessWidget {
  const ChatViewerWindowButton({
    super.key,
    required this.fullWindow,
    required this.onPressed,
  });

  /// Whether the viewer fills the window now.
  final bool fullWindow;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ChatViewerDivider(),
        ChatViewerButton(
          icon: fullWindow ? LucideIcons.minimize300 : LucideIcons.maximize300,
          tooltip: fullWindow ? l.chatViewerRestore : l.chatViewerExpand,
          onPressed: onPressed,
        ),
      ],
    );
  }
}

/// A short vertical rule between groups of viewer buttons.
class ChatViewerDivider extends StatelessWidget {
  const ChatViewerDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return Container(
      width: 1,
      height: s.xl4,
      margin: EdgeInsets.symmetric(horizontal: s.md),
      color: context.colors.onScrim.withValues(alpha: 0.25),
    );
  }
}

/// A round previous/next button on the viewer's left or right edge.
class ChatViewerSideArrow extends StatelessWidget {
  const ChatViewerSideArrow({
    super.key,
    required this.alignment,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final Alignment alignment;
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: alignment,
      child: Padding(
        padding: EdgeInsets.all(context.spacing.xl3),
        child: IconButton.filled(
          tooltip: tooltip,
          onPressed: onPressed,
          constraints: BoxConstraints.tight(
            Size.square(context.sizes.controlLg + context.spacing.md),
          ),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(
            backgroundColor: c.scrim.withValues(alpha: 0.6),
            foregroundColor: c.onScrim,
          ),
          mouseCursor: WidgetStateMouseCursor.clickable,
          iconSize: context.sizes.iconLg,
          icon: Icon(icon),
        ),
      ),
    );
  }
}
