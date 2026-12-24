import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';
import '../../../../l10n/app_localizations.dart';

/// Above the first message that was unread when the chat opened.
final class ChatUnreadMarker {
  const ChatUnreadMarker();
}

/// "New messages" between two accent lines.
class ChatUnreadDivider extends StatelessWidget {
  const ChatUnreadDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final chat = context.chatColors;
    final s = context.spacing;
    final line = Expanded(
      child: Divider(height: 1, color: context.colors.accent),
    );
    return Padding(
      padding: EdgeInsets.only(top: s.xl3, bottom: s.xxs),
      child: Row(
        spacing: s.xl,
        children: [
          line,
          DecoratedBox(
            decoration: BoxDecoration(
              color: chat.fill,
              borderRadius: BorderRadius.circular(context.radii.pill),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: s.xl, vertical: s.xxs),
              child: Text(
                AppL10n.of(context).chatNewMessagesDivider,
                style: context.typography.bodySmStrong.copyWith(
                  color: chat.onFill,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          line,
        ],
      ),
    );
  }
}
