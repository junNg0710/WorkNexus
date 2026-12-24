import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../l10n/app_localizations.dart';
import 'message_action_bar.dart';

/// One action on a message, offered on hover and in its right-click menu.
/// [destructive] ones (retract) are shown last, in the error colour.
typedef MessageAction = ({
  IconData icon,
  String tooltip,
  VoidCallback onTap,
  bool destructive,
});

/// The buttons beside a message: like, then [own] (reply, open thread), then
/// "…" for what else there is.
class MessageHoverBar extends StatelessWidget {
  const MessageHoverBar({
    super.key,
    required this.own,
    required this.onLike,
    required this.onMore,
  });

  final List<MessageAction> own;
  final VoidCallback? onLike;

  /// Opens the rest at a place on the screen; null when there is no rest.
  final void Function(Offset at)? onMore;

  /// How wide it is, so that its room can be kept.
  double widthIn(BuildContext context) => MessageActionBar.widthOf(
    context,
    own.length + (onLike == null ? 0 : 1) + (onMore == null ? 0 : 1),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final below = context.spacing.xs;
    return MessageActionBar(
      children: [
        if (onLike case final like?)
          MessageActionButton(
            icon: LucideIcons.thumbsUp300,
            tooltip: l.chatLike,
            onTap: (_) => like(),
          ),
        for (final a in own)
          MessageActionButton(
            icon: a.icon,
            tooltip: a.tooltip,
            onTap: (_) => a.onTap(),
          ),
        if (onMore case final more?)
          MessageActionButton(
            icon: LucideIcons.ellipsis300,
            tooltip: l.chatMoreActions,
            onTap: (box) =>
                more(box.localToGlobal(Offset(0, box.size.height + below))),
          ),
      ],
    );
  }
}
