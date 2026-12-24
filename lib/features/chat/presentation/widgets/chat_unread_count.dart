import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/chat_colors.dart';

/// The count of unread messages on a chat's row (capped at 99+), quiet for a
/// [muted] chat. With [label] it says that instead, such as "@".
class ChatUnreadCount extends StatelessWidget {
  const ChatUnreadCount({
    super.key,
    this.count = 0,
    this.label,
    this.muted = false,
    this.semanticLabel,
  });

  final int count;
  final String? label;
  final bool muted;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final chat = context.chatColors;
    final s = context.spacing;
    final height = s.xl3 + s.xxs;
    return Container(
      height: height,
      constraints: BoxConstraints(minWidth: height),
      padding: EdgeInsets.symmetric(horizontal: label == null ? s.xs : 0),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: muted ? chat.inset : chat.fill,
        borderRadius: BorderRadius.circular(context.radii.pill),
      ),
      child: Text(
        label ?? (count > 99 ? '99+' : '$count'),
        semanticsLabel: semanticLabel,
        textHeightBehavior: const TextHeightBehavior(
          applyHeightToFirstAscent: false,
          applyHeightToLastDescent: false,
        ),
        style: context.typography.caption.copyWith(
          color: muted ? context.colors.textSecondary : chat.onFill,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
